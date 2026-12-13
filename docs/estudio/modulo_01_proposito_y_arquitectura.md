# Módulo 1 — Propósito de F.A.M.A. y arquitectura híbrida

**Objetivo:** explicar qué es F.A.M.A., qué problema resuelve, de qué piezas está compuesto y cómo circula la información entre ellas. Los detalles de cada pieza se desarrollan en los módulos siguientes.

**Base:** código de la rama `mvp`. El `README.md` raíz contiene afirmaciones históricas que el código ya no respalda; la sección 1.8 las enumera.

---

## 1.1 El problema

Caso típico de un grupo de investigación en bioacústica:

- 1.200 grabaciones MP3 descargadas de **Xeno-canto** (sitio comunitario donde se publican grabaciones de aves etiquetadas por especie), guardadas en carpetas como `Chucao/` y `Rayadito/` en un computador personal.
- Un script de Python que entrena una red neuronal desde la terminal y produce un archivo `modelo_final.pt`.

| Problema | Consecuencia práctica |
| --- | --- |
| Sin trazabilidad | Meses después no se sabe con qué audios ni parámetros se obtuvo `modelo_final.pt` |
| Datos frágiles | Una falla del equipo elimina grabaciones y modelos |
| Dependencia técnica | Quien no programa no puede reentrenar |
| Nube completa costosa | Servicios como Vertex AI (Google) o SageMaker (Amazon) arriendan GPU por hora, algo poco viable con presupuesto académico |

**Propuesta de F.A.M.A.:** almacenar en la nube (barato y durable), entrenar en la máquina local (cuya GPU ya está pagada) y operar todo el ciclo desde una interfaz web.

---

## 1.2 Vocabulario base

**Clasificación.** Tarea de Machine Learning en la que, dada una entrada, el sistema elige una categoría de una lista cerrada. Ejemplo: entra un audio de 5 s y sale `"Chucao"`. Cada categoría es una **clase** o **etiqueta**. F.A.M.A. clasifica audio: *clasificación acústica*.

**Machine Learning (aprendizaje automático).** En lugar de programar reglas manuales, se muestran al programa muchos ejemplos etiquetados y este ajusta sus parámetros internos hasta acertar.

**Deep Learning y red neuronal.** Deep Learning es Machine Learning con **redes neuronales profundas**: funciones matemáticas con millones de números ajustables (**pesos**) organizados en muchas capas encadenadas. F.A.M.A. usa **redes convolucionales (CNN)**, especializadas en detectar patrones en imágenes; el audio se convierte previamente en una imagen (espectrograma, Módulo 2).

**Dataset (conjunto de datos).** Colección de ejemplos etiquetados. En el código es `ConjuntoDatos` ([`dataset.py`](../../backend/app/models/dataset.py)).

**Entrenamiento.** Proceso en que la red recorre los ejemplos repetidamente y corrige sus pesos. Una **época** es una pasada completa por los audios de entrenamiento.

**Checkpoint (archivo de pesos).** Archivo `.pt` (formato de PyTorch) donde se guardan los pesos aprendidos. Sin él el modelo no existe.

**Inferencia o predicción.** Uso de un modelo entrenado sobre un audio nuevo. Entrenar tarda minutos u horas y se beneficia de una GPU; predecir tarda milisegundos o segundos.

**Confianza.** Probabilidad que el modelo asigna a su respuesta (por ejemplo `"Chucao", 0.87`). Según el glosario [`CONTEXT.md`](../arquitectura/CONTEXT.md), no equivale a certeza diagnóstica.

**MLOps (Machine Learning Operations).** Prácticas para gestionar el **ciclo de vida completo** de un modelo, no solo su entrenamiento:

```
 datos → preparar → entrenar → evaluar → publicar/activar → predecir → feedback ─┐
   ▲                                                                              │
   └──────────────── el feedback incorporado vuelve al dataset ◄──────────────────┘
```

**Framework.** Base reutilizable sobre la que se construye. F.A.M.A. lo es porque el mismo flujo sirve para varios dominios.

**Multidominio.** Un **dominio** es un tipo de problema acústico. F.A.M.A. trabaja con **bioacústica** (aves) y **diagnóstico de motores** (fallas mecánicas). Los dominios **no son intercambiables**:

| | Aves | Motores |
| --- | --- | --- |
| Clases | 15 especies | 13 condiciones |
| Frecuencia de muestreo | 22.050 Hz | 32.000 Hz |
| Ventana (preset web) | 5,0 s | 1,5 s |
| Rango de frecuencias | 800–10.000 Hz | 50–16.000 Hz |

Valores en [`audioDomainPresets.ts`](../../frontend/lib/utils/audioDomainPresets.ts); su significado se explica en el Módulo 2.

---

## 1.3 Arquitectura híbrida: nube y nodo local

**Nube (cloud).** Computadores de un proveedor (aquí Google) que se usan por internet y se pagan por consumo.

**Google Cloud Storage (GCS).** Servicio de almacenamiento de archivos.
- **Bucket:** contenedor con nombre único global (el oficial es `fama-audio-records-2026`).
- **Objeto:** cada archivo. GCS no tiene carpetas reales: el nombre del objeto incluye la ruta y las `/` simulan carpetas.
- Audios de entrenamiento: `datasets/{dataset}/{clase}/{archivo}`, por ejemplo `datasets/AvesChilenas/Chucao/XC12345.mp3` ([`ingestion.py`](../../backend/app/services/ingestion.py), función `list_datasets`).
- Audios enviados a predicción: `raw_audios/<identificador>.wav` ([`storage.py`](../../backend/app/services/storage.py)).

**Base de datos relacional.** Programa que guarda información en **tablas** (filas y columnas) relacionadas entre sí, consultadas con **SQL** (*Structured Query Language*). Ejemplo: `retroalimentacion.id_prediccion` apunta a una fila de `prediccion`.

**PostgreSQL.** Motor relacional libre que cumple **ACID**:
- **Atomicidad:** una operación ocurre completa o no ocurre.
- **Consistencia:** se respetan las restricciones de los datos.
- **Aislamiento:** operaciones simultáneas no interfieren.
- **Durabilidad:** lo confirmado sobrevive a un corte.

ACID sostiene la **trazabilidad**: quién entrenó qué modelo, con qué dataset, qué predijo y quién lo corrigió.

**Cloud SQL.** PostgreSQL administrado por Google. La base oficial es `fama_oficial`.

**Cloud SQL Auth Proxy.** Programa intermedio que abre una conexión cifrada y autenticada hacia Cloud SQL; el backend se conecta a él como si fuera un PostgreSQL local ([`docker-compose.cloud.yml`](../../docker-compose.cloud.yml)).

**CPU, GPU y CUDA.**
- **CPU:** procesador general; pocas tareas simultáneas de cualquier tipo.
- **GPU:** tarjeta gráfica con miles de núcleos simples que ejecutan multiplicaciones en paralelo, justo la operación dominante de una red neuronal.
- **CUDA:** plataforma de NVIDIA para programar sus GPU; PyTorch la usa internamente.

[`training.py`](../../backend/app/services/training.py) elige el dispositivo automáticamente:

```python
device = torch.device("cuda" if torch.cuda.is_available() else "cpu")
```

**Nodo.** Máquina que ejecuta F.A.M.A. El servidor universitario es el nodo oficial.

```
        NUBE (Google) — barato, durable, compartido
   ┌──────────────────────────┬───────────────────────────┐
   │ GCS (bucket)             │ Cloud SQL (PostgreSQL)    │
   │ audios, respaldo de .pt  │ usuarios, modelos,        │
   │                          │ predicciones, feedback    │
   └────────────▲─────────────┴────────────▲──────────────┘
                │                          │ (Cloud SQL Auth Proxy)
   ─────────────┼──────────────────────────┼──────────────────
        NODO LOCAL — cómputo
   ┌────────────┴──────────────────────────┴──────────────┐
   │ Backend FastAPI: orquesta, entrena (CPU/GPU), predice│
   │ Copia local de audios y checkpoints (directorio runtime)│
   └────────────▲─────────────────────────────────────────┘
                │ HTTP
   ┌────────────┴─────────────┐
   │ Frontend Next.js (web)   │
   └──────────────────────────┘
```

---

## 1.4 Componentes de software

**Frontend.** Parte que se ejecuta en el navegador.
- **React:** biblioteca de JavaScript para construir interfaces con componentes reutilizables (por ejemplo `PredictionView`).
- **Next.js 16:** framework sobre React con rutas, compilación y servidor propio.
- **TypeScript:** JavaScript con tipos declarados; el compilador detecta errores antes de ejecutar.

**Backend.** Programa del servidor que recibe solicitudes, aplica reglas, usa la base y GCS y ejecuta modelos.
- **Python:** lenguaje estándar en Machine Learning.
- **FastAPI:** framework de Python para APIs web; valida datos de entrada y genera documentación en `/docs`.

**API, HTTP, endpoint, JSON.**
- **API:** conjunto de operaciones que el backend ofrece a otros programas.
- **HTTP:** protocolo de comunicación web. Métodos principales: `GET` (leer), `POST` (enviar/crear).
- **Endpoint:** combinación método + ruta, por ejemplo `POST /api/predict`.
- **Códigos de estado:** `200` correcto, `400` solicitud inválida, `401` sin sesión, `403` sin permiso, `404` no encontrado, `409` conflicto, `503` servicio no disponible.
- **JSON:** formato de texto de las respuestas: `{"clase": "Chucao", "confianza": 0.87}`.

**Bibliotecas de ML** (Módulo 3): **PyTorch** (redes y entrenamiento), **timm** (arquitecturas preentrenadas), **torchaudio** y **librosa** (procesamiento de audio).

**SQLAlchemy (ORM).** Un ORM (*Object-Relational Mapper*) traduce entre clases de Python y tablas: `Prediccion(etiqueta_predicha="Chucao", ...)` seguido de `db.commit()` genera un `INSERT INTO prediccion ...`.

**Docker y Docker Compose.** Docker empaqueta un programa y sus dependencias en una **imagen**; al ejecutarla se obtiene un **contenedor** que se comporta igual en cualquier máquina. Compose levanta varios contenedores definidos en un archivo `.yml`.

---

## 1.5 Recorrido de una predicción de extremo a extremo

1. **Navegador.** [`PredictionView.tsx`](../../frontend/components/views/PredictionView.tsx) envía `fetch('/api/predict?model_id=...')` con el archivo (`fetch` es la función del navegador para solicitudes HTTP).
2. **Reenvío de Next.js.** [`next.config.ts`](../../frontend/next.config.ts) define un **rewrite**: toda ruta `/api/*` se reenvía al backend. El navegador solo ve un sitio (**mismo origen**), lo que simplifica la seguridad de las cookies de sesión (Módulo 7).
3. **Backend** — `predict_audio` en [`main.py`](../../backend/app/main.py):

| Paso | Acción | Fallo |
| --- | --- | --- |
| a | Exige extensión `.wav` | 400 |
| b | Resuelve el modelo en el **registro de modelos** (catálogo en memoria) | 404 |
| c | Verifica el **SHA-256** del checkpoint frente al registrado | 503, antes de cualquier efecto |
| d | Sube el audio a GCS | 500 |
| e | Ejecuta la red | 400/503/500 |
| f | Inserta la fila en `prediccion` | 500 |

4. **Predictor** — [`trained_predictor.py`](../../backend/app/services/predictors/trained_predictor.py): filtro de silencio (RMS), filtro de ruido (planitud espectral), espectrograma, red y `softmax` para obtener probabilidades.
5. **Respuesta:**

```json
{ "clase": "Chucao", "confianza": 0.87, "db_id": 152, "modelo": "Tríada AvesChilenas #1 ...", "gcp_upload": true }
```

En una sola predicción participan la nube (GCS y Cloud SQL) y el nodo local (cómputo). El paso c ilustra un principio transversal: no se afirma la identidad de un modelo sin comprobar sus pesos.

---

## 1.6 Flujos principales

| Flujo | Acción | Endpoint principal | Vista |
| --- | --- | --- | --- |
| Ingesta | Subir audios o ZIP; sincronizar GCS y copia local | `/api/ingestion/...`, `/api/dataset-imports/...` | Gestión de audios |
| Entrenamiento | Elegir dataset, arquitectura y épocas | `POST /api/training/start` | Entrenamiento |
| Predicción | Clasificar un `.wav` | `POST /api/predict` | Predicción |
| Feedback | Confirmar o corregir y luego incorporar | `POST /api/feedback`, `/api/feedback/{id}/approve` | Predicción |

Completan la plataforma el **Dashboard** (métricas) y la **Administración** (cuentas y asignaciones de datasets).

---

## 1.7 Conceptos clave desarrollados

### La clase es la carpeta

La clase de un audio la decide una persona al ubicarlo en una carpeta; el sistema la lee de la ruta. En [`ingestion.py`](../../backend/app/services/ingestion.py), `list_datasets`:

```python
parts = blob.name.split("/")
# Jerarquía recomendada: datasets/{dataset}/{class}/{filename}
if len(parts) >= 4 and parts[3]:
    ds_name = parts[1]
    class_name = parts[2]
elif len(parts) == 3 and parts[2]:
    ds_name = parts[1]
    class_name = "General"
```

`split("/")` divide el texto en una lista; las posiciones se cuentan desde 0:

```
"datasets/AvesChilenas/Rayadito/XC999.mp3".split("/")
   [0] "datasets"   [1] "AvesChilenas"   [2] "Rayadito"   [3] "XC999.mp3"
        zona fija         DATASET             CLASE           archivo
```

Sin carpeta de clase (`datasets/AvesChilenas/XC999.mp3`) la clase es `"General"` (formato heredado). La etiqueta se mantiene en la copia local (`data/raw/AvesChilenas/Rayadito/...`), en la columna `audio.clase` y en el entrenamiento (`classes = sorted(train_df["clase"].unique())`).

**Límite:** el sistema conserva la etiqueta, no la valida. Un audio de Chucao en `Rayadito/` enseña algo incorrecto. Nombres que solo difieren en mayúsculas (`Chucao`/`chucao`) son clases distintas.

### Checkpoint y SHA-256

El checkpoint de un entrenamiento web contiene, además de los pesos, su procedencia (`checkpoint_payload` en [`training.py`](../../backend/app/services/training.py)):

```python
checkpoint_payload = {
    "state_dict": saved_state,         # pesos por capa
    "classes": classes,                # lista ordenada de clases
    "architecture": arch,
    "dataset_name": dataset_name,
    "partition_manifest": ...,         # audios exactos utilizados
    "preprocessing_contract": ...,     # preparación obligatoria del audio
    "seed": seed,                      # semilla que fija el azar
    "hyperparameters": {...},
    "runtime": {"torch_version": ..., "device": ...},
}
```

- `state_dict`: diccionario de PyTorch con los pesos de cada capa.
- **Semilla:** número que fija las operaciones aleatorias para poder repetirlas.
- **Procedencia:** capacidad de responder de dónde proviene un artefacto.

Una **función hash** produce una huella de longitud fija para cualquier contenido. **SHA-256** entrega 64 caracteres hexadecimales y cambia por completo ante un solo byte distinto. Ejemplo reproducible:

```python
import hashlib
for t in [b"pesos del modelo: 0.123456", b"pesos del modelo: 0.123457"]:
    print(hashlib.sha256(t).hexdigest())
# 0de7707ee1d41922b4b8ae3aa2b3fc8a430c4af92b035512a78a7e583d69de59
# c94c59f43e78300674ac9b0187e007a87af0153b77528976f3c36b309fa7a695
```

Al entrenar se guarda la huella en `modelo.hash_binario`. Antes de predecir, `verify_checkpoint` la recalcula:

```python
if digest != self.expected_checkpoint_sha256:
    raise ModelWeightsError(
        "El checkpoint disponible no coincide con el hash SHA-256 registrado para este modelo.")
```

Protege contra un archivo reemplazado (respaldo equivocado, copia con el mismo nombre): sin esta comprobación, el catálogo mostraría un modelo y sus métricas mientras predice otro, y el historial quedaría atribuido al modelo equivocado. Para no recalcular en cada solicitud, [`checkpoint_digest.py`](../../backend/app/services/checkpoint_digest.py) guarda la huella en una **caché** cuya clave es la identidad del archivo en el sistema operativo (dispositivo, inodo, tamaño, fechas de modificación y de cambio); cualquier escritura cambia esa identidad y obliga a recalcular (ADR 0077).

### Por qué los dominios no son intercambiables

1. **Conjunto cerrado.** La última capa tiene una salida por clase (`num_classes=len(classes)`) y `softmax` reparte el 100 % entre ellas. Un modelo de aves ante un motor elige igualmente una especie. Límite documentado en [`limites/02`](../limites/02_limites_generalizacion_universal_y_conjunto_abierto.md).
2. **Preprocesamiento.** Un motor de 4 cilindros a 800 RPM tiene una frecuencia de encendido aproximada de (800/60) × (4/2) ≈ 27 Hz. El preset de aves descarta todo bajo 800 Hz, de modo que la información diagnóstica no llega a la red. El preprocesamiento queda fijado en el checkpoint (`preprocessing_contract`).
3. **Experiencia.** La red solo aprende patrones de los ejemplos que vio. Por eso cada modelo queda asociado a su dataset y las tríadas difieren por dominio:

```python
TRIAD_ARCHITECTURES = ["EfficientNet-B0", "ConvNeXt-Nano", "ResNet-34d"]          # aves
ENGINE_TRIAD_ARCHITECTURES = ["ResNet-34d", "EfficientNet-B0", "PANNs-CNN14"]     # motores
```

PANNs-CNN14 está preentrenada en AudioSet (millones de sonidos generales, incluidos sonidos mecánicos).

### El ciclo de retroalimentación

1. `POST /api/predict` registra la predicción (por ejemplo id 152, `"Chucao", 0.54`).
2. `POST /api/feedback` crea la retroalimentación: `{"id_prediccion": 152, "fue_correcta": false, "etiqueta_corregida": "Rayadito"}`. Una confirmación (`fue_correcta: true`) también aporta un ejemplo.
3. **Revisión humana (*human-in-the-loop*).** El registro queda pendiente (`procesado = False`) hasta que una persona con permiso sobre el dataset lo aprueba o rechaza.
4. **Incorporación** — `approve_feedback` en [`feedback.py`](../../backend/app/services/feedback.py):

```python
label = pred.etiqueta_predicha if feedback.fue_correcta else feedback.etiqueta_corregida
...
filename = f"feedback_{id_retroalimentacion}.wav"
```

El audio se publica en `data/raw/<dataset>/<clase>/feedback_<id>.wav`, se registra en `audio` y se deja una intención de sincronización. El destino es el dataset de la predicción; intentar cambiarlo produce 409.

5. **Sincronización en segundo plano.** `FeedbackSyncWorker` ([`feedback_sync_worker.py`](../../backend/app/services/feedback_sync_worker.py)) sube el audio a GCS y verifica los bytes; si falla la conexión, reintenta después.
6. **Particiones incrementales.** Los audios existentes conservan su partición (parámetro `inherited` en [`partitions.py`](../../backend/app/services/partitions.py)) y los nuevos se reparten.
7. **Reentrenamiento, evaluación y activación** explícita por un administrador.

```
 predicción ──► feedback ──► revisión humana ──► audio al dataset ──► GCS
     ▲                                                                  │
     │                                                                  ▼
  activación ◄── evaluación val/test ◄── entrenamiento ◄── nueva partición
```

Este ciclo corresponde al requisito RF_06 y al objetivo específico OE5 de la memoria.

---

## 1.8 Diferencias entre el README raíz y el código de `mvp`

| README raíz | Código o ADR vigente |
| --- | --- |
| Super-Ensamble de aves fijo, pesos 0.35/0.35/0.30 | Retirado ([ADR 0083](../adr/0083-retiro-del-super-ensamble-fijo.md)); el modelo por defecto es una tríada entrenada desde la web con pesos fijados al entrenar ([ADR 0082](../adr/0082-pesos-fijos-de-entrenamiento-en-triadas.md)) |
| Temperature scaling T = 1.5 | Solo en `AudioCNNPredictor` (legado) |
| Motores: F1 81,44 % y HPSS de 3 canales | `EngineEnsemblePredictor` declara f1_macro 0,8033 y pesos 0,60/0,10/0,30; el entrenamiento web de motores usa Mel de 1 canal |
| Next.js 14, carpetas `pages/` y `components/ui` | Next.js 16 y React 19 con App Router |
| "Ruido / Señal no acústica" | `"Ruido / Señal no biológica"` |

---

## Preguntas de autoevaluación

1. ¿Por qué F.A.M.A. no entrena en la nube si ya usa Google Cloud?
2. ¿Qué diferencia hay entre GCS y Cloud SQL? ¿Qué guarda cada uno?
3. Un audio está en `datasets/AvesChilenas/Rayadito/XC999.mp3`. ¿Cómo determina el sistema su clase?
4. ¿Qué es un checkpoint y por qué se calcula su SHA-256 antes de predecir?
5. Si se envía un audio de silencio, ¿se ejecuta la red neuronal?
6. ¿Por qué no se puede usar un modelo de aves para diagnosticar un motor?
7. ¿Qué aporta el flujo de feedback para considerar el proyecto como MLOps?

## Respuestas

**1.** Por costo y por diseño. Los servicios de entrenamiento en la nube cobran la GPU por hora, mientras que el almacenamiento cuesta del orden de centavos de dólar por GB al mes. F.A.M.A. usa la nube solo para persistir (GCS y Cloud SQL) y entrena en el nodo local, cuyo hardware ya está disponible. El entrenamiento lee la copia local de los audios en el directorio de datos del nodo, no los transmite desde GCS en cada época.

**2.** GCS guarda **archivos** (objetos binarios): audios de datasets (`datasets/...`), audios enviados a predicción (`raw_audios/...`) y respaldos de checkpoints. Cloud SQL guarda **registros estructurados y relacionados**: usuarios, datasets y metadatos de audios, modelos y métricas por época, evaluaciones, predicciones, retroalimentación, asignaciones y composiciones de tríadas. GCS responde "dónde están los bytes"; PostgreSQL responde "qué es cada cosa, quién la produjo y cómo se relaciona".

**3.** Por la ruta: `split("/")` produce `["datasets", "AvesChilenas", "Rayadito", "XC999.mp3"]`, de modo que el dataset es la posición 1 y la clase la posición 2 (`"Rayadito"`). Con solo tres segmentos la clase sería `"General"`. La etiqueta la asignó quien ubicó el archivo; el sistema la conserva pero no comprueba que el audio sea realmente un Rayadito.

**4.** Es el archivo `.pt` con los pesos aprendidos y la procedencia del entrenamiento (clases, arquitectura, dataset, partición, preprocesamiento, semilla e hiperparámetros). La huella SHA-256 registrada al entrenar se compara con la del archivo actual antes de leer el audio, subirlo o persistir nada. Si difieren, la solicitud falla con 503: se garantiza que el modelo que predice es exactamente el que se registró y evaluó, y no un archivo reemplazado.

**5.** No. Si la energía RMS de la ventana es menor que 10⁻⁴, el predictor responde `"Silencio / No detectado"` con confianza 0 sin ejecutar la red. El filtro está dentro del predictor, por lo que las etapas previas sí ocurren: se verifica el checkpoint, se sube el audio y se registra la predicción con esa etiqueta. En una tríada, el primer componente que rechaza la entrada determina la respuesta y no se fabrican probabilidades.

**6.** Por tres razones: (a) **conjunto cerrado**: el modelo solo puede responder una de sus 15 especies; (b) **preprocesamiento**: el preset de aves descarta frecuencias bajo 800 Hz, donde está el encendido de un motor (~27 Hz a 800 RPM), y ese preprocesamiento queda fijado en el checkpoint; (c) **experiencia**: la red nunca vio sonidos mecánicos, por lo que sus filtros internos no los representan.

**7.** Cierra el ciclo de vida: las predicciones confirmadas o corregidas, tras una revisión humana, se incorporan al dataset, se sincronizan con GCS, entran a una nueva versión de particiones y alimentan un reentrenamiento cuyo resultado se evalúa y se activa explícitamente. Aporta mejora continua frente a la deriva de los datos (*drift*), trazabilidad completa desde una predicción hasta el modelo que la aprovechó, y control humano en cada punto de decisión.
