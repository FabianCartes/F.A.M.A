# Módulo 3 — Redes neuronales y entrenamiento

**Objetivo:** comprender qué es una red convolucional, cómo aprende y qué hace exactamente el entrenamiento web de F.A.M.A., desde el tensor `[lote, 1, 128, 216]` del Módulo 2 hasta el checkpoint registrado.

**Base:** código de la rama `mvp`, principalmente `TrainingService._run_training_worker` en [`training.py`](../../backend/app/services/training.py), los modelos de [`poc/train.py`](../../backend/poc/train.py) y [`panns_cnn14.py`](../../backend/training/models/panns_cnn14.py), y el aumento de datos de [`poc/preprocess.py`](../../backend/poc/preprocess.py). Los valores *observados* se obtuvieron el 22 de noviembre de 2026 ejecutando esos componentes con el entorno del backend en CPU; el mini-entrenamiento usa datos sintéticos y no mide la calidad de ningún modelo del proyecto.

---

## 3.1 Neurona, capa y red

Una **neurona artificial** calcula una suma ponderada de sus entradas, le suma un **sesgo** (*bias*) y aplica una **función de activación**:

```
salida = activación(w1·x1 + w2·x2 + ... + wn·xn + b)
```

Ejemplo: entradas `[0.5, 0.2]`, pesos `[0.8, -0.4]`, sesgo `0.1` → `0.4 − 0.08 + 0.1 = 0.42`.

- **Pesos (`w`) y sesgos (`b`):** los **parámetros** que se aprenden.
- **ReLU** (*Rectified Linear Unit*): `max(0, z)`. Deja pasar los positivos y anula los negativos; sin una activación no lineal, apilar capas equivaldría a una sola operación lineal.
- **Capa:** conjunto de neuronas que procesan la misma entrada. Una **capa lineal** (`nn.Linear`) conecta todas sus entradas con todas sus salidas.
- **Red profunda:** muchas capas encadenadas; las primeras detectan patrones simples y las siguientes los combinan en patrones complejos.
- **Logits:** valores de la última capa, uno por clase, antes de convertirlos en probabilidades.

**Parámetros frente a hiperparámetros.** Los parámetros los aprende la red. Los **hiperparámetros** los fija quien entrena: épocas, *learning rate*, tamaño de lote, *weight decay*, función de pérdida, Mixup y early stopping.

---

## 3.2 Redes convolucionales (CNN)

Una **convolución** desliza un **kernel** (filtro pequeño, por ejemplo de 3 × 3 pesos) sobre la imagen; en cada posición multiplica y suma, produciendo un **mapa de características** (*feature map*) que indica dónde aparece el patrón que el filtro detecta. En un espectrograma, un filtro puede responder a una línea ascendente (un trino que sube de tono) en cualquier momento del audio.

- **Canales:** cantidad de filtros de una capa; 32 filtros producen 32 mapas.
- **Padding:** borde de ceros que conserva el tamaño tras la convolución.
- **BatchNorm** (normalización por lote): reescala las activaciones para estabilizar y acelerar el entrenamiento.
- **MaxPool 2 × 2:** conserva el máximo de cada bloque 2 × 2 y reduce alto y ancho a la mitad.
- **Pooling global:** resume cada mapa completo en un número.
- **Dropout:** durante el entrenamiento apaga al azar una fracción de neuronas (0,3 = 30 %), lo que obliga a no depender de unas pocas.
- **Flatten:** convierte un tensor multidimensional en un vector.

### AudioCNN, línea por línea

`AudioCNN` ([`poc/train.py`](../../backend/poc/train.py)) es la arquitectura base del proyecto. Con entrada `[1, 1, 128, 216]`:

| Etapa | Operación | Forma resultante |
| --- | --- | --- |
| Bloque 1 | Conv 3×3 (32 filtros) + BatchNorm + ReLU + MaxPool | `[1, 32, 64, 108]` |
| Bloque 2 | Conv 3×3 (64) + BatchNorm + ReLU + MaxPool | `[1, 64, 32, 54]` |
| Bloque 3 | Conv 3×3 (128) + BatchNorm + ReLU + AdaptiveAvgPool(4×4) | `[1, 128, 4, 4]` |
| Flatten | | `[1, 2048]` |
| Clasificador | Dropout 0,3 + Linear(2048→128) + ReLU + Linear(128→N clases) | `[1, N]` |

---

## 3.3 De logits a probabilidades: softmax

**Softmax** convierte logits en probabilidades positivas que suman 1:

```
p_i = e^(z_i) / Σ_j e^(z_j)
```

*Calculado:* logits `[2.0, 1.0, 0.1]` → `[0.659, 0.242, 0.099]`. La clase predicha es la de mayor probabilidad y su valor es la confianza reportada.

---

## 3.4 Funciones de pérdida

La **función de pérdida** (*loss*) mide cuán equivocada está una predicción; entrenar es reducirla.

**Entropía cruzada (cross-entropy):** `CE = −log(p_correcta)`. Si el modelo asigna 0,95 a la clase correcta la pérdida es baja; si asigna 0,05, es alta.

**Focal Loss** ([`poc/train.py`](../../backend/poc/train.py), clase `FocalLoss`):

```
FL = (1 − p_correcta)^γ · CE        con γ = 2 por defecto
```

El factor `(1 − p)^γ` reduce el peso de los ejemplos que ya se resuelven bien y concentra el aprendizaje en los difíciles o confusos. *Calculado* con γ = 2:

| p de la clase correcta | CE | Focal | Focal / CE |
| --- | --- | --- | --- |
| 0,95 (fácil) | 0,0513 | 0,0001 | 0,0025 |
| 0,70 | 0,3567 | 0,0321 | 0,0900 |
| 0,30 | 1,2040 | 0,5899 | 0,4900 |
| 0,05 (difícil) | 2,9957 | 2,7036 | 0,9025 |

Es útil cuando hay clases desbalanceadas o acústicamente parecidas (el solapamiento de especies se documenta en [`limites/01`](../limites/01_solapamiento_de_clases_bioacusticas.md)). El parámetro `alpha` (peso por clase) existe en la clase pero el entrenamiento web no lo usa. La petición permite elegir `loss_type`: `"focal"` (por defecto) o `"cross_entropy"`.

---

## 3.5 Cómo aprende la red

1. **Forward:** la red produce logits para un lote.
2. **Pérdida:** se compara con las etiquetas.
3. **Backpropagation (retropropagación):** `loss.backward()` calcula el **gradiente** de cada peso, es decir, en qué dirección y cuánto cambia la pérdida si ese peso aumenta.
4. **Optimizador:** `optimizer.step()` mueve cada peso un poco en la dirección que reduce la pérdida.
5. `optimizer.zero_grad()` borra los gradientes antes del siguiente lote, porque PyTorch los acumula.

**Learning rate (tasa de aprendizaje):** tamaño del paso. Muy grande hace oscilar o divergir; muy pequeño hace el aprendizaje lento.

**AdamW.** Optimizador que adapta el paso de cada peso según el historial de sus gradientes (momento y escala) y aplica **weight decay** desacoplado: en cada paso reduce levemente todos los pesos (0,01 por defecto), lo que desalienta pesos grandes y actúa como regularización.

**CosineAnnealingLR.** Reduce el learning rate siguiendo media curva coseno desde el valor inicial hasta `eta_min = 1e-6` a lo largo de las épocas de cada modelo; el código llama `scheduler.step()` una vez por época. *Calculado* para EfficientNet-B0 (1e-3, 10 épocas):

```
1.00e-03 9.76e-04 9.05e-04 7.94e-04 6.55e-04 5.01e-04 3.46e-04 2.07e-04 9.64e-05 2.54e-05
```

Pasos grandes al principio para avanzar rápido y pequeños al final para afinar.

**Época, lote e iteración.** El `DataLoader` de PyTorch entrega los audios en **lotes** (`batch_size`, por ejemplo 16) y, en entrenamiento, los baraja (`shuffle=True`). Cada lote es una iteración; recorrer todos los lotes es una época. El código usa `num_workers=0` (carga en el proceso principal) y `pin_memory` cuando hay GPU para acelerar la copia a la tarjeta.

---

## 3.6 Entrenamiento, validación y sobreajuste

El dataset se divide en **entrenamiento** (con el que la red aprende), **validación** (para decidir qué pesos guardar y cuándo detenerse) y **prueba** (evaluación final, Módulo 4).

- **Sobreajuste (overfitting):** la red memoriza el entrenamiento y empeora en datos nuevos; se observa cuando la pérdida de entrenamiento baja y la de validación sube.
- **Subajuste (underfitting):** la red no logra aprender ni el entrenamiento.
- **Regularización:** técnicas para generalizar mejor: dropout, weight decay, aumento de datos, Mixup y early stopping.

En cada época el código ejecuta `model.train()` (activa dropout y BatchNorm en modo entrenamiento) para el ciclo de entrenamiento y `model.eval()` con `torch.no_grad()` para la validación (comportamiento determinista y sin cálculo de gradientes).

---

## 3.7 Aumento de datos (data augmentation)

Genera variaciones aleatorias de los ejemplos **solo durante el entrenamiento**, para que la red aprenda lo esencial y no detalles accidentales.

**Sobre la onda** (`GenericAudioDataset`, [`dataset.py`](../../backend/training/pipelines/dataset.py), valores de `AugmentationConfig`):
- Ganancia aleatoria entre ×0,8 y ×1,2 con probabilidad 0,5.
- Ruido gaussiano de amplitud 0,002–0,010 con probabilidad 0,5.

**Sobre el espectrograma** (`GPUSpecAugment`, instanciado con `freq_mask_param=8`, `time_mask_param=16`, `prob=0.5`):
- **SpecAugment:** con probabilidad 0,5 por lote, borra una franja de hasta 8 bandas Mel y otra de hasta 16 columnas de tiempo, con máscaras independientes por muestra. Simula que parte del canto quedó tapada.
- **Pitch shift espectral:** el constructor conserva sus valores por defecto `pitch_shift_max_bins=2` y `pitch_shift_prob=0.3`, de modo que cada muestra se desplaza ±1 o ±2 bandas Mel con probabilidad 0,3. *Observado:* 8 de 8 muestras alteradas en un lote de prueba. [ADR 0084](../adr/0084-retiro-de-parametros-de-entrenamiento-no-aplicados.md) afirma que no existe Pitch Shift en el pipeline; lo que se retiró fue el **parámetro configurable** `pitch_shift_enabled`, mientras el desplazamiento fijo del constructor sigue activo.

**Mixup** (`apply_mixup`, opcional con `mixup_enabled`): mezcla pares de espectrogramas y sus etiquetas.

```
x_mix = λ·x_a + (1 − λ)·x_b       pérdida = λ·L(y_a) + (1 − λ)·L(y_b)
```

`λ` se sortea de una distribución Beta(α, α) con α = 0,2 y se fuerza `λ ≥ 0,5` para que la etiqueta principal domine. *Observado:* `[0.79, 0.624, 0.892, 0.972, 0.99]`. Enseña a la red a no sobreconfiar y a manejar cantos superpuestos. El preset de aves de la interfaz activa Mixup; el de motores no.

---

## 3.8 Early stopping y selección del checkpoint

**Early stopping (parada temprana):** detiene el entrenamiento cuando la validación deja de mejorar, para no gastar épocas ni sobreajustar.

- Métrica vigilada: **pérdida de validación**, con mejora mínima de 1e-4.
- **Paciencia:** `max(5, int(épocas × 0,20))` épocas consecutivas sin mejora. *Calculado:* 10 → 5, 15 → 5, 35 → 7, 50 → 10, 100 → 20.

**Pesos guardados:** independientemente del early stopping, el código guarda una copia de los pesos cada vez que la **exactitud de validación supera estrictamente** el mejor valor anterior (`val_acc > best_val_acc`). El checkpoint final contiene esos pesos, no los de la última época.

*Observado* en un mini-entrenamiento sintético (dos tonos, AudioCNN, Focal Loss, AdamW, coseno, 6 épocas):

```
Época 1/6 -> Loss: 0.0670 | Val Loss: 0.0395 | Acc: 85.9%  | Val Acc: 100.0%   <- mejor val_acc
Época 2/6 -> Loss: 0.0001 | Val Loss: 0.0002 | Acc: 100.0% | Val Acc: 100.0%
...
Época 6/6 -> Loss: 0.0000 | Val Loss: 0.0000 | Acc: 100.0% | Val Acc: 100.0%
```

Como el empate no supera estrictamente, se conservarían los pesos de la época 1 aunque las siguientes tengan menor pérdida de validación. Hay, por tanto, dos criterios distintos: la **parada** usa `val_loss` y la **selección** usa `val_acc`. El mensaje de registro "Restaurando mejores pesos (Mejor Val Loss: …)" se refiere a los pesos de mejor `val_acc`.

---

## 3.9 Transfer learning

**Transfer learning (aprendizaje por transferencia):** partir de una red ya entrenada en un problema grande y ajustarla (**fine-tuning**) al problema propio. Las primeras capas aprendidas (bordes, texturas, formas) sirven también para espectrogramas, por lo que se necesita menos datos y tiempo.

- **ImageNet:** dataset de ~1,2 millones de fotos en 1.000 categorías, estándar para preentrenar redes de visión.
- **timm** (*PyTorch Image Models*): biblioteca con cientos de arquitecturas y sus pesos preentrenados. `BioacousticModel` usa `timm.create_model(model_name, pretrained=True, in_chans=1, drop_rate=0.3, num_classes=N)`.
- Los pesos se descargan desde **Hugging Face Hub** (repositorio público de modelos) la primera vez y quedan en caché local (por ejemplo `models--timm--efficientnet_b0.ra_in1k`). Un nodo sin esa caché necesita acceso a internet la primera vez que entrena cada arquitectura.
- `in_chans=1`: las redes de ImageNet esperan 3 canales (RGB); timm adapta la primera convolución sumando los pesos de los tres canales para aceptar el espectrograma de un canal.
- `num_classes=N` reemplaza la capa final de 1.000 salidas por una nueva de N salidas, que se entrena desde cero.

**PANNs-CNN14 en el entrenamiento web:** `_build_model_instance` crea `PannsCNN14(in_chans=1, num_classes=N)` y registra `initialization_mode = "constructor_default"`: parte de pesos **aleatorios**. La función `load_panns_cnn14_pretrained`, que cargaría pesos de AudioSet, existe en el repositorio pero el entrenamiento web no la invoca. AudioCNN también parte de pesos aleatorios. Las arquitecturas de timm registran `"pretrained_constructor"`.

---

## 3.10 Arquitecturas disponibles

*Observado:* parámetros con 15 clases y entrada `[2, 1, 128, 216]`; todas producen `[2, 15]`.

| Arquitectura | Parámetros | Inicialización web | Idea principal |
| --- | --- | --- | --- |
| AudioCNN | 0,36 M | Aleatoria | Tres bloques convolucionales; base rápida para CPU |
| EfficientNet-B0 | 4,03 M | ImageNet (timm) | Escalado equilibrado de profundidad, ancho y resolución; bloques MBConv con atención por canal (*squeeze-and-excitation*) y activación SiLU |
| ConvNeXt-Nano | 14,96 M | ImageNet (timm) | CNN modernizada con ideas de los Transformers: kernels 7×7 por canal, LayerNorm y GELU |
| ResNet-34d | 21,31 M | ImageNet (timm) | **Conexiones residuales**: cada bloque suma su entrada a su salida (`y = F(x) + x`), lo que permite entrenar redes profundas; la variante "d" usa un *stem* de tres convoluciones y reducción por promedio |
| PANNs-CNN14 | 79,70 M | Aleatoria | Seis bloques convolucionales hasta 2.048 canales; arquitectura diseñada para audio (AudioSet) |

**GeM pooling** (*Generalized Mean*, [`poc/preprocess.py`](../../backend/poc/preprocess.py)). `BioacousticModel` y `PannsCNN14` reemplazan el pooling global por:

```
GeM(x) = (promedio(x^p))^(1/p)       p inicial = 3, aprendible, acotado a [1, 10]
```

Con p = 1 es el promedio; con p → ∞ tiende al máximo. *Calculado* sobre activaciones `[0.1, 0.1, 0.1, 2.0]`: promedio 0,575; máximo 2,000; GeM(p = 3) 1,260. Un canto breve en un audio mayormente silencioso no se diluye como con el promedio ([ADR 0004](../adr/0004_gem_pooling_bioacoustic_efficientnet.md)).

**Presets por arquitectura** (`ARCHITECTURE_PRESETS`), aplicados a un componente de ensamble cuando la petición no fija sus propios valores:

| Arquitectura | lr | Épocas | Lote |
| --- | --- | --- | --- |
| EfficientNet-B0 | 0,001 | 10 | 16 |
| ConvNeXt-Nano | 0,0005 | 12 | 16 |
| ResNet-34d | 0,0003 | 15 | 8 |
| PANNs-CNN14 | 0,0005 | 15 | 16 |
| AudioCNN | 0,001 | 20 | 32 |

---

## 3.11 Ensambles y tríadas

Un **ensamble** combina varios modelos. Si cometen errores distintos (**diversidad**), la combinación es más robusta que cada uno. Por eso las tríadas mezclan arquitecturas con sesgos inductivos distintos (forma en que cada diseño tiende a generalizar):

```python
TRIAD_ARCHITECTURES = ["EfficientNet-B0", "ConvNeXt-Nano", "ResNet-34d"]          # aves
ENGINE_TRIAD_ARCHITECTURES = ["ResNet-34d", "EfficientNet-B0", "PANNs-CNN14"]     # motores
```

- Los componentes se entrenan **en secuencia** sobre la misma partición; entre uno y otro se libera memoria (`torch.cuda.empty_cache()`, `gc.collect()`).
- Los **pesos del ensamble** se eligen al configurar el entrenamiento, suman 1 y no influyen en el entrenamiento de cada componente; con `is_tri_model` y sin lista explícita se usa 1/3 para cada uno. No se editan después ([ADR 0082](../adr/0082-pesos-fijos-de-entrenamiento-en-triadas.md)).
- Al terminar los tres se registra una **composición de tríada** (`triad_composition`, versión 1) y se evalúa en conjunto (Módulo 4).
- En inferencia, `TriadPredictor` ([`triad_predictor.py`](../../backend/app/services/predictors/triad_predictor.py)) suma las probabilidades ponderadas: `P = w1·P1 + w2·P2 + w3·P3`, y elige la clase máxima.

Ejemplo con pesos 0,4/0,3/0,3 y dos clases: P1 = [0,8; 0,2], P2 = [0,4; 0,6], P3 = [0,3; 0,7] → P = [0,32 + 0,12 + 0,09; 0,08 + 0,18 + 0,21] = [0,53; 0,47]. Gana la primera clase con confianza 0,53, aunque dos de los tres modelos preferían la segunda: el modelo con mayor peso y mayor seguridad decide.

---

## 3.12 El trabajo de entrenamiento dentro del sistema

1. **Admisión** (`POST /api/training/start` → `TrainingService.start_training`): valida la semilla y la petición, exige un registro único del dataset, resuelve la fuente (versión de particiones o preparación) y rechaza si ya hay un trabajo activo. Responde `"status": "started"`, que solo acredita la admisión.
2. **Proceso aislado:** el trabajo corre en un proceso hijo creado con `multiprocessing` en modo **spawn** ([`training_process.py`](../../backend/app/services/training_process.py), [ADR 0024](../adr/0024-entrenamiento-aislado-spawn.md)). Spawn inicia un intérprete de Python nuevo, de modo que un fallo o consumo de memoria del entrenamiento no compromete al servidor web. El progreso se comunica por una cola (`Queue`) y la detención por un evento (`Event`).
3. **Reproducibilidad:** se fijan las semillas de Python, NumPy y PyTorch (CPU y CUDA). El checkpoint declara `cuda_bitwise_reproducible: False`: en GPU algunas operaciones no son deterministas bit a bit.
4. **Bucle por componente:** datasets y DataLoaders → front-end GPU y SpecAugment → modelo, pérdida, AdamW y coseno → épocas con validación, registro de métricas y early stopping.
5. **Checkpoint:** escritura atómica en un temporal, `fsync` y publicación sin reemplazar archivos existentes; se calcula su tamaño y SHA-256.
6. **Registro SQL:** fila en `modelo` (`activo = False`, `estado = "standard_eval_pending"`) y una fila por época en `metrica_entrenamiento`. Si el registro falla y se comprueba que no quedó confirmado, el archivo se elimina.
7. **Evaluación estándar** en validación y prueba (Módulo 4). La **activación** como modelo predeterminado sigue siendo una decisión explícita de un administrador.

**Entrada que envía la interfaz** (esquema `StartTrainingRequest`, [`schemas/training.py`](../../backend/app/schemas/training.py)): `dataset_name`, `architecture` o `models` (con peso y, opcionalmente, épocas, lr y lote por componente), `epochs` (1–1000, defecto 10), `learning_rate`, `batch_size`, `weight_decay` (defecto 0,01), `seed` (defecto 42), `early_stopping` (defecto `true`), `audio_config` y `regularization_config` (`loss_type`, `focal_gamma`, `mixup_enabled`, `mixup_alpha`). `windowing_config` y `pitch_shift_enabled` se rechazan con 422.

---

## Preguntas de autoevaluación

1. ¿Qué diferencia hay entre un parámetro y un hiperparámetro? Dar dos ejemplos de cada uno en F.A.M.A.
2. Describir qué le ocurre a la forma del tensor `[1, 1, 128, 216]` al pasar por AudioCNN.
3. ¿Por qué Focal Loss puede ser preferible a la entropía cruzada en bioacústica?
4. Explicar en orden qué hacen `zero_grad()`, `backward()` y `step()`.
5. ¿Para qué sirve el scheduler coseno?
6. ¿Qué técnicas de aumento de datos se aplican realmente en el entrenamiento web y cuáles son opcionales?
7. Con 35 épocas y early stopping activo, ¿cuántas épocas sin mejora detienen el entrenamiento y qué pesos quedan en el checkpoint?
8. ¿Qué significa que EfficientNet-B0 esté "preentrenado"? ¿Ocurre lo mismo con PANNs-CNN14 en el entrenamiento web?
9. ¿Qué ventaja tiene GeM frente al promedio para un audio con un canto breve?
10. ¿Por qué se entrena en un proceso spawn y no dentro del servidor web?

## Respuestas

**1.** Un **parámetro** lo aprende la red durante el entrenamiento: los pesos de las convoluciones y el exponente `p` de GeM. Un **hiperparámetro** lo fija quien entrena antes de empezar: número de épocas, learning rate, tamaño de lote, weight decay, `focal_gamma` o activar Mixup.

**2.** El bloque 1 aplica 32 filtros y MaxPool: `[1, 32, 64, 108]`. El bloque 2: `[1, 64, 32, 54]`. El bloque 3 aplica 128 filtros y un promedio adaptativo a 4 × 4: `[1, 128, 4, 4]`. Flatten produce `[1, 2048]` y el clasificador lo reduce a 128 y luego a `[1, N]` logits, uno por clase.

**3.** Porque reduce el peso de los ejemplos que el modelo ya clasifica con seguridad y concentra el aprendizaje en los difíciles. En bioacústica hay especies con cantos parecidos y clases con menos grabaciones; con entropía cruzada, los muchos ejemplos fáciles dominan la suma de la pérdida. Con γ = 2, un ejemplo con p = 0,95 aporta 0,25 % de su entropía cruzada y uno con p = 0,05 conserva el 90 %.

**4.** `zero_grad()` borra los gradientes del lote anterior (PyTorch los acumula). `backward()` calcula, mediante retropropagación, el gradiente de la pérdida respecto de cada peso. `step()` usa esos gradientes para actualizar los pesos según la regla de AdamW (incluido el weight decay).

**5.** Para usar pasos grandes al inicio, cuando los pesos están lejos de una buena solución, y pasos cada vez menores al final para afinar sin oscilar. En F.A.M.A. desciende desde el learning rate elegido hasta 1e-6 a lo largo de las épocas de cada componente.

**6.** Siempre en entrenamiento: ganancia aleatoria y ruido gaussiano sobre la onda (probabilidad 0,5 cada uno), SpecAugment de frecuencia y tiempo (probabilidad 0,5 por lote) y pitch shift espectral de ±1 o ±2 bandas Mel (probabilidad 0,3 por muestra, por los valores por defecto de `GPUSpecAugment`). Opcional: Mixup, que se activa con `mixup_enabled` (activado en el preset de aves).

**7.** La paciencia es `max(5, int(35 × 0,2)) = 7` épocas consecutivas sin que la pérdida de validación mejore en al menos 1e-4. El checkpoint contiene los pesos de la época con mayor exactitud de validación (la primera que alcanzó ese máximo, porque se exige mejora estricta), no necesariamente los de la última época ni los de menor pérdida.

**8.** Que sus pesos iniciales provienen de un entrenamiento previo en ImageNet, descargados mediante timm; solo la capa final se crea nueva para las N clases y luego toda la red se ajusta con el dataset propio. PANNs-CNN14 no: el entrenamiento web la crea con su constructor y pesos aleatorios (`initialization_mode = "constructor_default"`); la carga de pesos de AudioSet existe en el repositorio pero no se usa en ese flujo.

**9.** El promedio global diluye una activación fuerte entre muchas débiles (0,575 en el ejemplo `[0.1, 0.1, 0.1, 2.0]`), mientras que GeM con p = 3 la enfatiza (1,260) sin quedarse solo con el máximo (2,0), que sería sensible a un único valor aislado. Además, `p` se aprende y el modelo ajusta cuánto enfatizar los picos.

**10.** Para aislar el trabajo pesado del servidor que atiende solicitudes: un proceso spawn arranca un intérprete nuevo, sin compartir el estado del servidor, de modo que un error, un consumo excesivo de memoria o una detención del entrenamiento no afectan la API. El servidor supervisa el proceso, recibe el progreso por una cola y solicita la detención mediante un evento.
