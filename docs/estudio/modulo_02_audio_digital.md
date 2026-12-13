# Módulo 2 — Audio digital: de la onda sonora al tensor de entrada

**Objetivo:** comprender cada transformación que sufre un audio antes de llegar a la red neuronal.

**Base:** código de la rama `mvp`. Los valores marcados como *observados* se obtuvieron el 22 de noviembre de 2026 ejecutando las funciones del repositorio con el entorno del backend sobre los archivos de `audios_prueba/`; el procedimiento está en el [anexo](#anexo-reproducción-de-los-valores-observados). No son métricas de calidad de ningún modelo.

```
archivo .wav ─► decodificar ─► mono + remuestrear ─► ventana fija ─► filtros (silencio/ruido)
             ─► STFT ─► escala Mel ─► decibeles ─► z-score ─► tensor [1,1,128,216] ─► red
```

---

## 2.1 El sonido

El **sonido** es una vibración que se propaga como variaciones de presión. Un micrófono la convierte en una señal eléctrica cuya curva en el tiempo es la **forma de onda** (*waveform*).

- **Amplitud:** cuánto se desplaza la onda; se percibe como volumen.
- **Frecuencia:** repeticiones por segundo, medida en **hercios (Hz)**; 1 kHz = 1.000 Hz. Se percibe como tono (grave o agudo).
- **Tono puro:** una sola frecuencia (`control_tono_puro_1khz.wav`, 1.000 Hz).
- **Armónicos:** frecuencias múltiplos de una fundamental que, combinadas, forman el **timbre**. Los sonidos reales son mezclas de muchas frecuencias.

| Fuente | Frecuencias típicas |
| --- | --- |
| Audición humana | 20–20.000 Hz |
| Cantos de aves | ~1.000–10.000 Hz |
| Encendido de motor de 4 cilindros a 800 RPM | ~27 Hz, más golpes y silbidos mecánicos en otras bandas |

---

## 2.2 Digitalización

**Muestra (sample).** Medición de la amplitud en un instante.

**Frecuencia de muestreo (`sr`).** Muestras por segundo. *Observado:* `test_chucao_01.wav` tiene `sr = 22050`, 1 canal, 24,27 s, formato `PCM_16`.

**Teorema de Nyquist.** Con frecuencia de muestreo `sr` solo se representan frecuencias hasta `sr / 2` (**frecuencia de Nyquist**). Las superiores producen **aliasing**: aparecen como frecuencias falsas.

| Dominio | `sr` | Nyquist | `f_max` del preset | Cumple |
| --- | --- | --- | --- | --- |
| Aves | 22.050 Hz | 11.025 Hz | 10.000 Hz | Sí |
| Motores | 32.000 Hz | 16.000 Hz | 16.000 Hz | Sí, en el límite |

El frontend lo valida en [`audioDomainPresets.ts`](../../frontend/lib/utils/audioDomainPresets.ts):

```ts
export function validateNyquist(f_max: number, target_sr: number): boolean {
  return f_max <= target_sr / 2;
}
```

**PCM y profundidad de bits.** **PCM** (*Pulse-Code Modulation*) almacena la secuencia de muestras sin comprimir. En `PCM_16` cada muestra es un entero de 16 bits (−32.768 a 32.767, 65.536 niveles); las bibliotecas lo convierten a decimales en [−1, 1]. *Observado:* las primeras muestras del Chucao son `[0.0, -0.00003, 0.0, -0.00003, ...]`; −0,00003 ≈ −1/32.768, un solo nivel de cuantización: el inicio es prácticamente silencio.

**Canales.** Mono (una señal) o estéreo (izquierda y derecha). F.A.M.A. convierte siempre a mono promediando canales (`np.mean(y, axis=0)` en `load_and_fix_length`), porque la clase no depende de la posición espacial y la red requiere una forma de entrada constante.

**WAV y MP3.** WAV es un contenedor que suele guardar PCM sin pérdida. MP3 es **compresión con pérdida**: elimina información poco perceptible y reduce el tamaño unas diez veces. La ingesta admite MP3 (formato habitual de Xeno-canto); `POST /api/predict` solo admite `.wav` ([`main.py`](../../backend/app/main.py)). Restricción documentada en [`limites/05`](../limites/05_restriccion_formato_audio_y_captura_microfono.md).

---

## 2.3 Decodificación y remuestreo

**Decodificar:** leer el archivo y obtener la secuencia de muestras. **Remuestrear (resample):** recalcular la señal para otra frecuencia de muestreo, de modo que la red reciba siempre la misma resolución temporal. **librosa** es la biblioteca de análisis de audio que realiza ambas operaciones:

```python
y, _ = librosa.load(ruta, sr=22050, mono=True)   # decodifica, remuestrea y convierte a mono
```

*Observado:* el Chucao produce 535.255 muestras (535.255 / 22.050 = 24,27 s) con valores en [−0,950; 0,932].

Remuestrear hacia arriba no recupera información: un audio grabado a 16.000 Hz y llevado a 22.050 Hz sigue sin contenido sobre 8.000 Hz.

---

## 2.4 Ventana de duración fija

Una CNN requiere entradas del mismo tamaño, pero los audios tienen duraciones distintas. Se trabaja con una **ventana** de largo fijo:

```
Aves:    5,0 s × 22.050 = 110.250 muestras
Motores: 2,0 s × 32.000 =  64.000 muestras   (ensamble declarado; el preset web usa 1,5 s = 48.000)
```

Constantes en [`preprocess.py`](../../backend/poc/preprocess.py):

```python
TARGET_SR = 22050
DURATION_SECONDS = 5.0
TARGET_SAMPLES = int(TARGET_SR * DURATION_SECONDS)  # 110250
```

`load_and_fix_length` ajusta el largo:
- **Más corto:** rellena con ceros al final (**zero-padding**).
- **Más largo:** conserva el **trozo central**:

```python
start_idx = (current_samples - target_samples) // 2
y = y[start_idx : start_idx + target_samples]
```

Para el Chucao: (535.255 − 110.250) / 2 = 212.502 muestras, es decir, inicio en 9,64 s.

---

## 2.5 Energía RMS y detección de actividad

**RMS** (*Root Mean Square*) mide la energía promedio: cuadrado de cada muestra, promedio y raíz.

```python
def compute_rms(waveform):
    return float(np.sqrt(np.mean(np.square(waveform, dtype=np.float64))))
```

Ejemplo: `[0.5, -0.5, 0.5, -0.5]` → cuadrados 0,25 → promedio 0,25 → RMS 0,5. Silencio: RMS 0.

**VAD (detección de actividad).** En una grabación de campo el ave canta solo en algunos tramos; una ventana sin canto no aporta información. El repositorio tiene dos estrategias:

- **`extract_active_windows`** ([`preprocess.py`](../../backend/poc/preprocess.py)): ventanas de 5 s con avance (**hop**) de 2,5 s (50 % de solapamiento); conserva las que superan `max_rms × 10^(−top_db/20)`. Con `top_db = 25`, el umbral es ≈ 5,6 % del RMS de la ventana más fuerte. *Observado:* 9 ventanas activas en el Chucao, RMS `[0.0639, 0.0639, 0.0101, 0.0100, 0.0104, 0.0094, 0.0092, 0.0860, 0.0860]`.
- **`load_and_resample`** ([`dataset.py`](../../backend/training/pipelines/dataset.py)): recorre el audio con avance de `min(1 s, duración/2)` y elige **la ventana de mayor RMS**.

### Recorte en entrenamiento frente a inferencia

En un modelo entrenado desde la web:

| Etapa | Función | Criterio |
| --- | --- | --- |
| Entrenamiento (`GenericAudioDataset`, porque la vista de entrenamiento siempre envía `audio_config`) | `load_and_resample` | Ventana de máxima energía |
| Predicción y evaluación val/test (checkpoints con `job_id` y `preprocessing_contract`, en `TrainedModelPredictor._predict`) | `load_and_fix_length` | Trozo central |

*Observado* con el Chucao:

```
Centro (inferencia):     inicio  9,64 s   RMS 0,0102
Máx. RMS (entrenamiento): inicio 18,00 s   RMS 0,0860
```

En audios de hasta una ventana de duración no hay diferencia; en grabaciones largas, el modelo aprende con los tramos más energéticos y predice sobre el central. Como la evaluación val/test usa el mismo predictor que producción, las métricas publicadas describen el comportamiento real de inferencia. Unificar ambos criterios es una mejora posible que requeriría reevaluar los modelos publicados. [ADR 0084](../adr/0084-retiro-de-parametros-de-entrenamiento-no-aplicados.md) describe el entrenamiento como "recorte central fijo", lo que no coincide con este recorrido del código.

---

## 2.6 Decibeles

La percepción del volumen es logarítmica. El **decibel** expresa una razón de potencias en escala logarítmica:

```
dB = 10 · log10(potencia / referencia)
```

- `log10(1000) = 3` porque 10³ = 1000.
- +10 dB equivale a ×10 de potencia.

`T.AmplitudeToDB(top_db=80)` en `GPUAudioFrontEnd` fija un piso: todo valor más de 80 dB bajo el máximo se iguala a ese piso, evitando valores extremos producidos por ruido numérico.

---

## 2.7 Fourier y STFT

La forma de onda indica cuándo ocurre algo, no qué frecuencias contiene. La **transformada de Fourier** descompone un tramo de señal en sus frecuencias e intensidades. La **STFT** (*Short-Time Fourier Transform*) la aplica a tramos cortos consecutivos y produce un **espectrograma**: eje X tiempo, eje Y frecuencia, valor intensidad.

| Parámetro (aves) | Valor | Significado | Consecuencia |
| --- | --- | --- | --- |
| `n_fft` | 1024 | Muestras por tramo | Resolución en frecuencia 22.050/1.024 = 21,5 Hz; 513 frecuencias (`n_fft/2 + 1`) |
| `hop_length` | 512 | Avance entre tramos | Resolución temporal 512/22.050 = 23,2 ms |
| Columnas | — | 1 + 110.250 // 512 | 216 |

**Compromiso tiempo-frecuencia:** un `n_fft` mayor distingue mejor frecuencias cercanas pero localiza peor los eventos en el tiempo.

---

## 2.8 Escala Mel

El oído distingue bien diferencias en frecuencias bajas y mal en altas. La **escala Mel** refleja esa percepción:

```
mel(f) = 2595 · log10(1 + f / 700)
```

*Calculado:* 800–1.800 Hz abarcan 576 mels; 9.000–10.000 Hz abarcan 111 mels.

Un **banco de filtros Mel** de `n_mels = 128` filtros triangulares, espaciados uniformemente en mels, resume las 513 frecuencias en 128 bandas. *Calculado:* centros iniciales 819, 838, 857 y 875 Hz (separación ≈ 19 Hz); finales 9.433, 9.619 y 9.807 Hz (≈ 190 Hz).

`f_min = 800` Hz en aves excluye viento, tráfico y ruido de manipulación, donde no hay cantos relevantes.

---

## 2.9 Normalización z-score y tensor final

**Z-score:** restar la media y dividir por la **desviación estándar** (dispersión de los valores en torno a la media).

```python
mean = mel_db.mean(dim=(-2, -1), keepdim=True)
std  = mel_db.std(dim=(-2, -1), keepdim=True)
mel_db = (mel_db - mean) / (std + 1e-6)
```

El resultado tiene media 0 y desviación 1, de modo que grabaciones de distinto volumen quedan en la misma escala y la red atiende al patrón. `1e-6` evita dividir por cero.

*Observado:* `GPUAudioFrontEnd` sobre el Chucao produce un tensor `(1, 1, 128, 216)` con media 0,000 y desviación 1,000.

Un **tensor** es un arreglo numérico multidimensional. La forma `[lote, canales, alto, ancho]` indica 1 audio (**lote** o *batch*), 1 canal (escala de grises) y 128 bandas × 216 columnas: una imagen de 128 × 216 píxeles. Por eso arquitecturas diseñadas para imágenes funcionan con audio.

**Por qué en GPU.** `GPUAudioFrontEnd` usa **torchaudio** (biblioteca de audio de PyTorch), que puede ejecutarse en la GPU. Durante el entrenamiento el `DataLoader` (componente que entrega lotes de datos) suministra ondas crudas y el espectrograma se calcula para todo el lote en la GPU; calcularlo audio por audio en CPU convertía la CPU en cuello de botella ([ADR 0003](../adr/0003_pipeline_datos_gpu_raw_waveform.md)).

---

## 2.10 Filtros de silencio y ruido

Como el modelo es de conjunto cerrado, siempre respondería una clase. Antes de la red, `TrainedModelPredictor` aplica dos filtros ([`trained_predictor.py`](../../backend/app/services/predictors/trained_predictor.py)):

1. **Silencio:** `RMS < 1e-4` → `"Silencio / No detectado"`.
2. **Ruido:** planitud espectral `> 0.15` → `"Ruido / Señal no biológica"`.

**Planitud espectral (spectral flatness):** razón entre la media geométrica y la media aritmética del espectro. Cercana a 0: energía concentrada en pocas frecuencias (sonido tonal). Cercana a 1: energía repartida uniformemente (ruido blanco).

*Observado:*

| Archivo | RMS | Planitud | Resultado |
| --- | --- | --- | --- |
| `test_chucao_01.wav` | 0,0102 | 0,0328 | Pasa a la red |
| `test_rayadito_01.wav` | 0,1192 | 0,0367 | Pasa a la red |
| `control_ruido_blanco.wav` | 0,1000 | 0,5641 | Ruido |
| Ceros sintéticos (110.250 muestras) | 0,0 | — | Silencio |
| `control_tono_puro_1khz.wav` | 0,3536 | 0,0001 | Pasa a la red |
| `control_viento_ambiental.wav` | 0,1375 | 0,0031 | Pasa a la red |

Los filtros detienen el silencio y el ruido blanco, pero el tono puro y este archivo de viento concentran su energía y pasan: reducen las respuestas sin sentido, no resuelven el reconocimiento de conjunto abierto ([`limites/02`](../limites/02_limites_generalizacion_universal_y_conjunto_abierto.md)).

---

## 2.11 HPSS para motores

**HPSS** (*Harmonic-Percussive Source Separation*) separa:
- **Componente armónica:** sonidos sostenidos y tonales; líneas horizontales en el espectrograma.
- **Componente percusiva:** golpes breves con muchas frecuencias simultáneas; líneas verticales.

`HPSSAudioFrontEnd` ([`hpss_frontend.py`](../../backend/training/pipelines/hpss_frontend.py)) usa un **filtro de mediana** (reemplaza cada valor por la mediana de sus vecinos, descartando extremos aislados): a lo largo del tiempo conserva lo horizontal (armónico) y a lo largo de la frecuencia conserva lo vertical (percusivo). Máscaras suaves reparten la energía entre ambas partes. Salida de 3 canales: original, armónico y percusivo.

Parámetros: `sample_rate = 32000`, `n_fft = 2048`, `hop_length = 256`, `n_mels = 128`, 20–8.000 Hz. *Observado:* 2 s de señal producen `(1, 3, 128, 251)`, con 251 = 1 + 64.000 // 256 columnas.

**Uso en `mvp`:** el `EngineEnsemblePredictor` (ensamble de motores habilitado por la declaración de la instalación) usa HPSS. El entrenamiento web de motores usa `GPUAudioFrontEnd` de 1 canal con los parámetros del preset de motores.

---

## 2.12 Resumen del pipeline (valores observados)

```
test_chucao_01.wav  (24,27 s, PCM_16, 22.050 Hz, mono)
   │ librosa.load(sr=22050, mono=True)
   ▼
535.255 muestras en [-1, 1]
   │ ventana de 5 s → 110.250 muestras
   │   entrenamiento: máxima energía (inicio 18,00 s, RMS 0,086)
   │   predicción:    central          (inicio  9,64 s, RMS 0,010)
   ▼
Filtros: RMS ≥ 1e-4 · planitud 0,033 ≤ 0,15
   │ STFT (n_fft 1024, hop 512) → 513 frecuencias × 216 columnas
   │ banco Mel 128 bandas, 800–10.000 Hz
   │ dB (top_db 80) → z-score (media 0, desviación 1)
   ▼
tensor [1, 1, 128, 216] → red neuronal (Módulo 3)
```

---

## Preguntas de autoevaluación

1. Si un audio está grabado a 16.000 Hz, ¿cuál es la frecuencia más alta que puede representar? ¿Se podría entrenar aves con `f_max = 10.000` Hz y esa frecuencia de muestreo?
2. ¿Cuántas muestras tiene una ventana de motores de 2 s a 32.000 Hz? ¿Qué ocurre con un audio de 1,2 s?
3. ¿Por qué se usa la escala Mel y no las frecuencias en Hz directamente?
4. ¿Para qué sirve el z-score? Dar un ejemplo con dos grabaciones del mismo canto.
5. ¿Por qué el ruido blanco se detiene y el tono puro de 1 kHz no?
6. ¿Qué diferencia hay entre el tramo que ve el modelo al entrenar y al predecir?
7. ¿Qué fallas de motor se observarían mejor en el canal armónico y cuáles en el percusivo?

## Respuestas

**1.** La frecuencia de Nyquist es 16.000 / 2 = 8.000 Hz. Con `target_sr = 16000`, `f_max = 10.000` viola Nyquist y `validateNyquist` lo rechaza; habría que usar `f_max ≤ 8.000` y se perdería la parte alta de muchos cantos. Si en cambio el modelo usa 22.050 Hz y se le entrega un audio grabado a 16.000 Hz, `librosa.load` lo remuestrea, pero la banda de 8.000 a 10.000 Hz quedará vacía porque remuestrear hacia arriba no crea información.

**2.** 2 × 32.000 = 64.000 muestras. Un audio de 1,2 s tiene 38.400 muestras; tanto `load_and_fix_length` como `load_and_resample` agregan 25.600 ceros al final (zero-padding). El tramo rellenado aporta silencio al espectrograma.

**3.** Porque concentra la resolución donde el oído (y gran parte de la información discriminativa) es más sensible y comprime las frecuencias altas, donde diferencias de unos cientos de Hz son poco relevantes. Además reduce las 513 frecuencias de la STFT a 128 bandas, una entrada más compacta y estable para la red.

**4.** Elimina diferencias de nivel global y deja el patrón relativo. Ejemplo: el mismo canto grabado a 2 m y a 20 m; el segundo tiene valores en dB más bajos en todo el espectrograma. Tras el z-score ambos tienen media 0 y desviación 1, y lo que distingue a la especie (forma y posición de las líneas) queda comparable. El z-score no elimina diferencias en el ruido de fondo, que la grabación lejana tiene en mayor proporción.

**5.** El filtro mide cómo se distribuye la energía, no si el sonido es un ave. El ruido blanco reparte su energía de forma pareja en todas las frecuencias (planitud observada 0,5641 > 0,15). El tono puro concentra toda su energía en 1.000 Hz (planitud 0,0001), por lo que se considera tonal y llega a la red, que responderá alguna especie. El filtro detecta "ruido plano", no "señal no biológica" en general.

**6.** En el entrenamiento web, `GenericAudioDataset` usa `load_and_resample`, que elige la ventana de mayor energía RMS. En predicción y en la evaluación val/test, los checkpoints con `preprocessing_contract` usan `load_and_fix_length`, que toma el tramo central. En el Chucao, el entrenamiento vería el tramo que inicia en 18,00 s (RMS 0,086) y la predicción el que inicia en 9,64 s (RMS 0,010). Las métricas publicadas siguen siendo coherentes con producción porque la evaluación usa el mismo camino que la predicción.

**7.** En el canal **armónico**, fallas con sonido sostenido o tonal: silbido del tensor de correa, zumbido del alternador, rodamiento de la bomba de agua, compresor del aire acondicionado. En el canal **percusivo**, fallas impulsivas o golpes periódicos: picado de biela, luz de válvulas (tic metálico), golpeteo de la cadena de distribución y explosiones irregulares de un *misfire*. Es una orientación acústica general; la red aprende combinaciones de los tres canales y no reglas fijas.

---

## Anexo: reproducción de los valores observados

Desde `backend/`, con el intérprete del entorno del backend:

```python
import sys, numpy as np, librosa, soundfile as sf, torch
sys.path.insert(0, ".")
from poc.preprocess import compute_rms, load_and_fix_length, extract_active_windows, GPUAudioFrontEnd
from training.pipelines.dataset import load_and_resample
from training.pipelines.hpss_frontend import HPSSAudioFrontEnd

A = "../audios_prueba/"
print(sf.info(A + "test_chucao_01.wav"))
w = load_and_fix_length(A + "test_chucao_01.wav", 22050, 5.0)
t = load_and_resample(A + "test_chucao_01.wav", 22050, 5.0)
print(compute_rms(w), compute_rms(t))
print([round(compute_rms(x), 4) for x in extract_active_windows(A + "test_chucao_01.wav", 22050, 5.0, hop_seconds=2.5, top_db=25.0)])
fe = GPUAudioFrontEnd(sample_rate=22050, n_fft=1024, hop_length=512, n_mels=128, f_min=800, f_max=10000)
print(tuple(fe(torch.from_numpy(w).unsqueeze(0)).shape))
for f in ["control_ruido_blanco.wav", "control_tono_puro_1khz.wav", "control_viento_ambiental.wav"]:
    x = load_and_fix_length(A + f, 22050, 5.0)
    s = x[np.abs(x) > 1e-4]; s = s if len(s) > 512 else x
    print(f, compute_rms(x), float(np.mean(librosa.feature.spectral_flatness(y=s))))
print(tuple(HPSSAudioFrontEnd()(torch.randn(1, 64000) * 0.1).shape))
```
