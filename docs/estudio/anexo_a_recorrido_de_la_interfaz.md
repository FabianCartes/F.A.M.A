# Anexo A — Recorrido de la interfaz por secciones

**Objetivo:** saber qué muestra cada pantalla de F.A.M.A., qué significa cada indicador, de dónde sale el dato y qué se consigue con cada función. Sirve para operar la plataforma y para responder preguntas sobre ella en una defensa.

**Base:** código de la rama `mvp`. Las vistas están en [`frontend/components/views/`](../../frontend/components/views/) (`DashboardView`, `IngestionView`, `TrainingView`, `PredictionView`) y sus componentes en `frontend/components/{ingestion,training,prediction,account}/`. Los datos provienen de [`dashboard.py`](../../backend/app/services/dashboard.py), [`training.py`](../../backend/app/services/training.py), [`ingestion.py`](../../backend/app/services/ingestion.py) y los predictores de `backend/app/services/predictors/`.

---

## A.0 Mapa general

La barra lateral agrupa las pantallas en dos bloques:

| Grupo | Pantalla | Quién la ve | Para qué |
| --- | --- | --- | --- |
| Flujo | Dashboard | Todos | Resumen de solo lectura del estado del sistema |
| Flujo | Gestión de audios | Todos | Importar, subir, descargar y revisar audios |
| Flujo | Entrenamiento | Todos | Preparar particiones, configurar y entrenar modelos; historial |
| Flujo | Predicción | Todos | Clasificar un audio nuevo y corregir el resultado |
| Cuenta | Mi cuenta | Todos | Ver la identidad y cambiar la contraseña |
| Cuenta | Administración | Solo administrador | Cuentas, asignación de datasets, solicitudes y auditoría |

Al pie de la barra lateral se muestra el estado de conexión con GCP.

**Roles.** El **Investigador** trabaja solo con los datasets que tiene asignados. El **Administrador** ve todos los datasets, crea datasets, aprueba solicitudes de acceso y activa el modelo predeterminado.

**El ciclo que recorren las cuatro pantallas del flujo:**

```
Gestión de audios ──► Entrenamiento ──► Predicción
       ▲                                    │
       └────── corrección del usuario ◄─────┘
```

Los audios entran por Gestión de audios. Entrenamiento produce un modelo y Predicción lo usa. Si la predicción es errónea, la corrección vuelve a Gestión de audios como un audio etiquetado nuevo, disponible para el siguiente entrenamiento. Este ciclo es el núcleo MLOps del proyecto.

---

## A.1 Dashboard

**Propósito:** dar en una pantalla el estado del sistema sin ejecutar ninguna acción. Solo consulta y navega. Se actualiza solo cada 15 segundos, y el botón ↻ fuerza una consulta. Los datos vienen de `GET /api/dashboard/stats` y `GET /api/training/hardware`. Un investigador solo ve lo de sus datasets asignados.

### Encabezado

| Elemento | Significado |
| --- | --- |
| «BD consultada» | La consulta a PostgreSQL respondió. «BD no confirmada» indica que falló. |
| «GCS conectado / sin conexión / no configurado» | Resultado de la sonda al bucket de Google Cloud Storage. |

### Fila de indicadores (KPI)

| Tarjeta | Qué muestra | De dónde sale | Cuidado al interpretarla |
| --- | --- | --- | --- |
| **Precisión registrada** · «Último modelo» | Accuracy del modelo registrado más reciente y su arquitectura | `Modelo.precision` del modelo con el `id` más alto | Es la **accuracy de validación del entrenamiento** (por ventana). No es la evaluación final y no corresponde necesariamente al modelo activo. |
| **Pérdida registrada** | Pérdida (*loss*) de ese mismo modelo | `Modelo.perdida` | El texto lo aclara: «no implica activación». |
| **Volumen de datos** | Total de audios y número de datasets registrados | Conteo de las tablas `Audio` y `ConjuntoDatos` | Cuenta registros de la base de datos, no archivos en disco. |
| **Inferencias en campo** | Total de predicciones y confianza promedio | Tabla `Prediccion` | La confianza promedio es la media de la probabilidad *softmax* ganadora. No es una medida de acierto. |

### Mejor modelo por dataset

Muestra una tarjeta por dataset con el mejor modelo, su arquitectura, la **Accuracy** y el **Macro F1**. La etiqueta indica de dónde sale la cifra:

- **«Evaluación en test»** (verde): hay una evaluación final completada sobre el conjunto de prueba, hecha con el checkpoint actual (se compara su SHA-256).
- **«Validación del entrenamiento»** (ámbar): no hay evaluación final y se usa la accuracy de validación registrada al entrenar. En este caso el Macro F1 aparece como «No evaluado».

**Regla de ranking:** un modelo con evaluación en test siempre gana a uno que solo tiene validación, aunque su número sea menor (`_best_models`, `dashboard.py:34`). Un 40 % medido en test se prefiere a un 72 % de validación porque es una medición más exigente y honesta. Las tríadas importadas (`ImportedTriad`) no participan.

### Convergencia del modelo (época a época)

Muestra las curvas por época del **último modelo registrado**, tomadas de `MetricaEntrenamiento`:

- La línea continua morada es la **precisión de validación**, la línea punteada azul es la **pérdida**.
- El eje Y rotulado es el de la precisión, con una escala que se ajusta a los valores. La pérdida se dibuja en su propia escala, sin rótulos.
- Al pasar el cursor sobre un punto se ve la época con su Acc y su Loss. Con una sola época aparece el aviso de que hacen falta dos para ver la evolución.

**Para qué sirve:** comprobar si el entrenamiento convergió. Lo esperado es que la precisión suba y la pérdida baje hasta estabilizarse. Si la pérdida de validación vuelve a subir, hay sobreajuste (Módulo 3, §3.6).

### Actividad reciente del pipeline

Muestra hasta cuatro eventos: las últimas predicciones («Inferencia: clase», con el archivo y la confianza) y el último modelo registrado. La etiqueta **Bioacústica / Industrial** identifica el dominio.

### Telemetría de cómputo

| Elemento | Significado |
| --- | --- |
| GPU / CPU Host | Si PyTorch detecta CUDA. Debajo aparece el nombre del dispositivo. |
| Uso de CPU | Porcentaje y número de núcleos lógicos (`psutil`). |
| Memoria RAM | RAM usada y total del servidor. |
| Estado | **Carga Normal**, **Carga Alta** si la memoria o la CPU llegan a 75 %, **Sobresaturado** si llegan a 90 %. Con GPU, la memoria considerada es la VRAM (`training.py:300`). |
| Temperatura | Solo se muestra si existe un sensor real. Nunca se inventa un valor. |

**Para qué sirve:** antes de entrenar, comprobar que el nodo local tiene recursos libres.

### Ensamble Tri-Modelo

Muestra la tríada **predeterminada** o, si no hay ninguna activa, la más reciente. Indica el dataset y la versión, y para cada componente su peso (barra y porcentaje) y su accuracy de validación.

- **«Cargada en el catálogo»:** el registro de modelos en memoria ya la tiene lista para predecir.
- **«No cargada en el catálogo»:** está registrada, pero aún no se ha cargado. El Dashboard nunca carga pesos por su cuenta.

### Accesos rápidos

Botones para ir a Ingesta, Entrenamiento y Predicción. «F.A.M.A. v3.0» es una etiqueta fija.

---

## A.2 Gestión de audios

**Propósito:** que los audios lleguen a la plataforma, estén en el lugar correcto (bucket GCS y disco del nodo de cómputo) y que las correcciones de los usuarios se incorporen de forma controlada. **Ninguna acción de esta pantalla inicia un entrenamiento.**

**Por qué hay «local» y «GCS».** Es la arquitectura híbrida (Módulo 1). GCS es el almacén durable y compartido. El entrenamiento, en cambio, lee los archivos desde el disco del nodo con GPU. Por eso la pantalla compara las dos copias y permite descargar del bucket al nodo.

### Encabezado

- **Administrador:** «GCP: Conectado (bucket)», junto al tamaño total y el número de objetos del bucket.
- **Investigador:** «Acceso a datasets asignados».
- Si GCS no responde, aparece el aviso **«Data Lake en modo local (Offline-First)»**: se muestran los datos de `data/raw/` y el sistema sigue funcionando sin la nube.

### Importar ZIP

Crea un dataset completo a partir de un archivo ZIP.

| Regla del ZIP | Motivo |
| --- | --- |
| Una carpeta por clase en la raíz, con archivos WAV dentro, sin subcarpetas | El nombre de la carpeta es la etiqueta de los audios que contiene. |
| Al menos un WAV válido y único | No se crean datasets vacíos. |
| Un duplicado dentro de la misma clase se omite | Evita contar dos veces la misma grabación. |
| El mismo audio en dos clases distintas **bloquea** la importación | Una misma grabación con dos etiquetas es una contradicción. La comparación es por bytes (hash), no por similitud acústica. |
| Las clases vacías o pequeñas generan advertencias | Se avisa del desbalance sin impedir la importación. |

**El flujo:** subida → validación en el servidor → guardado → publicación en GCS y en el inventario compartido. La persona que importa queda asignada al dataset, y el administrador lo asigna a los demás.

- El trabajo queda registrado en el servidor, así que no hace falta mantener abierta la ventana.
- Si falla la publicación, los audios siguen guardados en local y se puede usar «Reintentar trabajo». También se puede «Cancelar trabajo pendiente».
- El panel muestra los **límites de peso** y ofrece un **ZIP de ejemplo sintético** para ver el formato.

### Explorar datasets disponibles (investigador)

Es el catálogo de metadatos de todos los datasets. Para cada uno se ve el estado del acceso: Asignado, Solicitud pendiente o Rechazada. El botón **Solicitar acceso** envía la petición al administrador, que la aprueba en Administración.

### Subir audios

Agrega audios a un dataset existente. Se elige el **dataset de destino** y la **clase** (una existente o una nueva) y luego los archivos, que se suben al bucket. Solo el administrador puede crear un dataset nuevo desde aquí.

### Inventario: «Datasets locales y en GCS»

| Columna o acción | Significado |
| --- | --- |
| Dataset, Clases, Descripción | Identidad del conjunto de datos. |
| En este equipo / En GCS | Recuento y tamaño de la copia local y de la copia en el bucket. Las dos se consultan por separado. |
| «Coincide en recuento y tamaño» | Comparación rápida entre ambas copias. |
| **Verificar contenido** | Compara además los *checksums* de GCS, lo que detecta archivos distintos aunque tengan el mismo tamaño. |
| **Corregir descargando desde GCS** | Aparece cuando faltan archivos en local. |
| **Descargar desde GCS** | Copia el bucket al nodo y omite los archivos que ya coinciden. Pide confirmación e indica el tamaño máximo. |
| **Ver archivos** | Abre un explorador paginado por clase con el nombre, la clase y el tamaño de cada audio. Incluye el grupo «Retroalimentación» con los audios incorporados por corrección. En los datasets compartidos del inventario no ofrece descargar el audio al navegador; esa opción existe solo para las colecciones privadas. |

### Revisar audios (cola de curación)

Aquí llegan las correcciones guardadas en Predicción. Es la **revisión humana** antes de que un audio entre al dataset.

| Columna | Significado |
| --- | --- |
| Audio | Nombre original y fecha de carga. |
| Etiqueta predicha | Lo que dijo el modelo. |
| Etiqueta final | La clase validada. Si el usuario confirmó la predicción, es la misma (verde). Si la corrigió, es la nueva clase, marcada como «Corrección Humana» (ámbar). |
| Confianza | La puntuación que dio el modelo. |
| Dataset | El dataset con el que se hizo la inferencia. |

- **Incorporar al dataset** guarda el audio en local con su clase y registra sus metadatos en PostgreSQL. La copia a GCS se confirma aparte. Solo se habilita si hay un dataset asociado y una clase validada.
- **Descartar de la cola** lo saca de la cola sin borrar el archivo.

**Qué se logra:** cerrar el ciclo de retroalimentación. Los errores del modelo se convierten en ejemplos etiquetados para reentrenarlo, siempre con revisión humana, para que no entren etiquetas sin revisar.

### Registro de audios incorporados

Es el historial de lo aceptado. Para cada audio muestra el dataset, el nombre original y el nombre en el dataset, el **estado local**, el registro SQL, la autoría (quién lo propuso y quién lo incorporó) y la **copia cloud** (confirmada o pendiente).

### Resultados de la última descarga GCS → Local

| Contador | Significado |
| --- | --- |
| Nuevos descargados | Archivos copiados en esta descarga. |
| Omitidos (ya al día) | Archivos que ya coincidían en local. |
| Tensores preprocesados | Espectrogramas `.npy` precalculados. Normalmente marca **0**, porque la interfaz no pide preprocesar (`preprocess=False`): el espectrograma Mel se calcula en la GPU durante el entrenamiento. |
| Errores de transferencia | Archivos que no se pudieron copiar. |

### Consola de logs

Muestra los mensajes de esta pantalla (INFO, WARN, ERROR, SUCCESS). Vive en el navegador y «Limpiar consola» solo borra la vista.

---

## A.3 Entrenamiento

**Propósito:** convertir un dataset en un modelo **trazable**: cada modelo queda ligado a una versión de partición, a una configuración de audio, a sus hiperparámetros, a sus métricas y a su checkpoint con hash. La pantalla se recorre de arriba abajo, en el mismo orden en que se prepara un entrenamiento.

### 1. Dataset para entrenamiento

Es un buscador del catálogo. Debajo se muestra la arquitectura elegida, si el dataset es compatible con el flujo actual, cuántas clases y audios tiene, y la nota «cada grabación cuenta como un grupo independiente; la independencia no está verificada por el número de archivos». La nota recuerda que tener muchos archivos no garantiza que sean independientes: diez recortes de una misma grabación no son diez ejemplos distintos.

### 2. Telemetría de cómputo

Muestra la VRAM (o la RAM si no hay GPU) y la carga de CPU, con los mismos umbrales que el Dashboard. Sirve para decidir el *batch size*: si la VRAM está casi llena, conviene bajarlo.

### 3. Revisión del dataset

Es un diagnóstico informativo que no bloquea nada. Señala:

- **audios no descargados** en este equipo;
- **grupos de duplicados**;
- **clases con menos de 10 audios**;
- **audios cortos**, que duran menos de la mitad de la ventana y se rellenan con silencio;
- **audios largos**, de los que se usa el tramo con más energía;
- **desbalance de duración** entre clases. En ese caso el modelo podría aprender a distinguir la duración en vez del sonido, como ocurre si una clase se graba siempre en 1 s y otra en 5 s.

### 4. Particiones de entrenamiento

Reparte los audios en tres grupos: **entrenamiento** (donde el modelo aprende), **validación** (para ajustar el entrenamiento y decidir cuándo detenerlo) y **prueba** (la evaluación final con audios que el modelo no vio).

- **Usar una partición guardada:** se elige una versión existente. Si se agregaron audios después, aparece «Hay N audios nuevos desde esta versión». La versión guardada no cambia: para incluirlos hay que crear otra.
- **Crear una partición nueva:**
  - El porcentaje de validación y el de prueba van de 10 % a 40 % cada uno, y entrenamiento conserva al menos 40 %. El valor predeterminado es 60/20/20.
  - La **semilla** fija el azar, de modo que la misma semilla con los mismos audios da el mismo reparto.
  - Los duplicados y los audios de un mismo origen o grabador se mantienen juntos en el mismo grupo, por eso el porcentaje real puede desviarse un poco del pedido.
  - **Previsualizar reparto** muestra una tabla por clase (cuántos audios van a entrenamiento, validación y prueba) y los audios excluidos con su motivo.
  - Si hay advertencias, hay que marcar «He revisado las advertencias» y luego **Guardar versión y seleccionarla**.
- Las versiones históricas 80/20 se pueden consultar, pero un entrenamiento nuevo exige los tres grupos.

**Qué se logra:** evitar la **fuga de datos**. Si el mismo grabador aparece en entrenamiento y en prueba, el modelo puede reconocer el entorno de grabación (el micrófono, el ruido de fondo) en lugar del sonido, y la métrica de prueba sale inflada. Además, al fijar la versión, el experimento se puede reproducir.

### 5. Física de audio y adaptación al dominio

Son los **presets** de un clic (`audioDomainPresets.ts`):

| Preset | SR | Ventana | Banda | Pérdida | Mixup |
| --- | --- | --- | --- | --- | --- |
| Bioacústica (Aves) | 22 050 Hz | 5 s | 800–10 000 Hz | Focal | Sí (α 0,2) |
| Diagnóstico Industrial | 32 000 Hz | 1,5 s | 50–16 000 Hz | Cross Entropy | No |
| Tos Médica | 16 000 Hz | 2 s | 50–4 000 Hz | Focal | No |
| Personalizado | 22 050 Hz | 5 s | 0–10 000 Hz | Focal | No |

Los campos se pueden editar uno a uno:

- **Tasa de muestreo:** cuántas muestras por segundo se usan. La frecuencia máxima nunca puede superar SR/2 (Nyquist); si se pide más, el panel marca **«Física Inválida»**.
- **Duración de ventana:** el largo de cada trozo que recibe la red.
- **f_min y f_max:** la banda de frecuencias en la que se colocan los filtros Mel.
- **Función de pérdida y gamma focal:** con γ = 0, la Focal Loss es igual a la entropía cruzada.
- **Mixup:** mezcla pares de espectrogramas y sus etiquetas para reducir el sobreajuste.

Cada campo tiene un ícono ⓘ que explica su efecto (`parameterExplanations.ts`).

**Qué se logra:** adaptar el mismo pipeline a otro dominio cambiando la física de la señal, sin tocar el código. Es la «clasificación multidominio» del título.

### 6. Hiperparámetros de modelado

- **Topología:** «1 Modelo (Individual)» o «3 Modelos (Tríada)».
- **Arquitectura** (en el modo individual):
  - EfficientNet-B0;
  - ConvNeXt-Nano;
  - ResNet-34d;
  - PANNs-CNN14;
  - AudioCNN, la referencia mínima del proyecto.

  Cada arquitectura trae sus valores sugeridos de LR, épocas y batch.
- **Learning rate, weight decay (AdamW), épocas, batch size y semilla aleatoria.**
- **Framework:** PyTorch. La opción TensorFlow aparece deshabilitada.
- **Early stopping:** vigila la pérdida de validación y se detiene si no mejora durante `max(5, 20 % de las épocas)` épocas seguidas (`training.py:1188`). Se conserva el mejor checkpoint.
- **Componentes de la tríada:** se elige la arquitectura de cada componente y su peso. Los pesos deben sumar exactamente 100 %, y el botón «Ajustar a 100%» corrige la suma.

### 7. Tiempo estimado e inicio

La pantalla muestra una estimación según haya GPU o CPU y según se entrene un modelo o tres en secuencia. Se necesita una partición seleccionada para habilitar **Iniciar**, y **Detener** corta el trabajo en curso.

El trabajo pasa por estos estados: `training` → `evaluating` → `completed` (o `failed` / `stopped`). El mensaje «Checkpoint persistido; evaluación pendiente» indica que el modelo ya quedó guardado pero la evaluación final todavía no termina. Guardar un modelo no equivale a publicarlo ni a activarlo.

### 8. Curvas y consola en tiempo real

- Hay cuatro tarjetas: **Train Loss, Val Loss, Train Acc y Val Acc** de la época actual.
- El gráfico muestra la accuracy y la pérdida. En una tríada, unas pestañas separan las curvas de cada componente.
- La consola transmite los mensajes del trabajo: época, métricas, early stopping y evaluación.

**Cómo leer las curvas:**

| Lo que se ve | Lo que indica |
| --- | --- |
| Train Acc alta y Val Acc baja | Sobreajuste |
| Ambas bajas | Subajuste: faltan épocas o capacidad |
| Val Loss sube mientras Train Loss baja | Momento en que el early stopping debería cortar |

### 9. Evaluación final automática

Al terminar el entrenamiento, el servidor evalúa el checkpoint registrado con `RecordingEvaluator` sobre **validación y prueba** (`training.py:872`). La evaluación es **por grabación completa**, no por ventana, y los rechazos cuentan como error. Por eso su accuracy suele ser menor que la Val Acc de las curvas: son mediciones distintas y no se deben comparar como si fueran la misma. En una tríada se evalúa la **salida combinada** de los tres modelos.

### 10. Historial de modelos guardados

Tiene un buscador por modelo, arquitectura, versión, dataset o partición.

| Columna | Significado |
| --- | --- |
| Modelo / Versión | Nombre y número de versión. Una tríada ocupa una sola fila que agrupa a sus tres componentes. |
| Dataset / Dominio | Dataset de origen. |
| Precisión (Val Acc) | Accuracy de validación del entrenamiento: verde si llega a 75 %, ámbar si no. En una tríada se muestra la evaluación conjunta sobre validación. |
| Partición | La versión de partición usada. |
| Sincronizar | «Sincronizar en GCS» respalda en el bucket el checkpoint `.pt` y verifica su tamaño y SHA-256. «Descargar desde GCS» aparece cuando solo existe la copia en la nube. |
| Acción | **Activar como predeterminado** (solo el administrador) y **Ficha técnica**. |

La **ficha técnica** reúne todo lo necesario para reproducir el modelo:

- hiperparámetros: LR, batch, optimizador, pérdida, épocas, Val Acc y Loss;
- física de audio: SR, ventana, bandas Mel y rango de frecuencias;
- especificaciones del artefacto: archivo `.pt`, arquitectura, tamaño y clases;
- taxonomía de clases;
- en una tríada, la evaluación conjunta y las métricas de cada componente.

**Qué se logra:** trazabilidad. Cualquier modelo se puede auditar (con qué datos, con qué configuración y con qué resultado) y se puede recuperar desde la nube si se pierde la copia local.

---

## A.4 Predicción

**Propósito:** clasificar un audio nuevo con un modelo elegido, ver con qué evidencia de calidad cuenta ese modelo y registrar si el resultado fue correcto.

### Selector y tarjeta del modelo seleccionado

El selector agrupa los modelos individuales y las tríadas disponibles, y tiene un buscador. La tarjeta del modelo elegido muestra:

- **Nombre y descripción.** En una tríada se agregan sus componentes con los porcentajes de peso. «Solo pesos ⓘ» marca una tríada importada, de la que solo se conocen los pesos.
- **Evaluación final**, una para validación y otra para test, con **Accuracy**, **F1 macro** y **Correspondencia**. La correspondencia indica si el informe se hizo con el mismo checkpoint registrado (en una tríada, con los mismos tres checkpoints, pesos y clases).
- El botón **Detalle de evaluación final**, que abre:
  - la fecha y el estado del último intento;
  - una tabla por clase con **Precision, Recall** y **audios evaluados** (este último es una cantidad, no una nota);
  - la **matriz de confusión**, con las clases reales en filas y las predichas en columnas;
  - la **cobertura de clases**: si todas las clases tuvieron audios de prueba;
  - los informes históricos, marcados como no aplicables al checkpoint actual.

En una tríada se agrega el panel **Composición de la tríada**, con los porcentajes fijados durante el entrenamiento.

### Especificaciones del modelo

| Tarjeta | Significado |
| --- | --- |
| Nombre / identidad de catálogo | Nombre e ID interno. |
| Estado de pesos | «Archivos de pesos disponibles» si el checkpoint existe y se puede cargar. Si no, la inferencia queda deshabilitada. |
| Contrato | Duración y tasa de muestreo con que se entrenó, por ejemplo «5 s @ 22 050 Hz». El audio que se clasifique se adapta a ese contrato. |
| Clases soportadas | Número de especies o de fallas que el modelo conoce. |

### Cargar audio y oscilograma

- Se arrastra o se elige un archivo `.wav`.
- El **oscilograma** dibuja la amplitud en el tiempo. Se puede escuchar el audio y hacer clic para moverse en él.
- **RMS** es la energía media de la señal y **Pico** el valor máximo en dBFS, donde 0 dBFS es el máximo digital.
- Todo esto se calcula en el navegador y **no es lo que ve el modelo**. El modelo recibe el espectrograma Mel de la ventana con más energía (`window_selection = "max_rms"`, `trained_predictor.py:133`).

### Ejecutar inferencia y resultado

El servidor carga el audio, lo adapta al contrato, extrae el espectrograma, pasa la red y aplica **softmax**. En una tríada combina las probabilidades de los tres modelos con sus pesos. El resultado muestra:

| Elemento | Significado |
| --- | --- |
| Clase predicha | En motores se muestra una etiqueta legible junto a la «clase técnica»: verde si es `normal_*`, ámbar si es una falla. |
| Modelo ejecutado | El modelo que realmente respondió. Aparece una alerta si difiere del solicitado o si el checkpoint cargado no coincide con el registrado. |
| Modelos activos | En una tríada, los componentes que participaron. |
| Dataset de inferencia | Necesario para poder incorporar después el audio corregido. |
| **Puntuación del modelo (sin calibración acreditada)** | La probabilidad softmax de la clase ganadora. «Sin calibración» significa que un 90 % no garantiza acertar el 90 % de las veces; es una puntuación relativa, no una probabilidad real verificada. |
| Predicción #id / «Guardado local · GCS diferido» | La predicción y el audio quedan registrados. La copia a la nube se hace después. |

### Validar la clase predicha

Se responde «¿La clase predicha es correcta?»: **Correcta**, o **Incorrecta** y se elige la clase verdadera. Luego se pulsa **Guardar corrección**. La corrección queda en la cola de **Revisar audios** de Gestión de audios; todavía no entra al dataset (A.2).

### Historial de predicciones

Muestra las predicciones guardadas del modelo seleccionado, con el archivo, el diagnóstico, el modelo y la confianza. Se puede cargar más.

---

## A.5 Mi cuenta y Administración

- **Mi cuenta:**
  - muestra el nombre, el correo y el rol, que gestiona el administrador;
  - permite cambiar la contraseña (mínimo 12 caracteres), lo que **cierra todas las sesiones**.
- **Administración**, solo para el administrador:
  - **Cuentas y asignaciones:** crear, suspender o reactivar cuentas y conceder o revocar el acceso a cada dataset. El administrador tiene acceso global por su rol.
  - **Solicitudes de datasets:** aprobar o rechazar las peticiones de acceso del catálogo.
  - **Auditoría y mantenimiento:** el registro de seguridad en UTC (inicios de sesión, cambios de rol, accesos concedidos, aportes de audios, etc.).

**Qué se logra:** que cada persona vea solo lo que le corresponde y que quede constancia de quién hizo qué.

---

## A.6 Preguntas frecuentes sobre datos, modelos y entrenamiento

### A.6.1 ¿Dónde se guarda un dataset descargado?

En la plataforma, **«local» significa el servidor donde se ejecuta F.A.M.A.** (el nodo de cómputo con GPU), no el computador de quien usa la interfaz. «Descargar desde GCS» copia los audios del bucket al disco de ese servidor.

| Ubicación | Ruta |
| --- | --- |
| Bucket GCS | `datasets/AvesChilenas/<especie>/archivo.wav` |
| Servidor | `<directorio de datos>/data/raw/AvesChilenas/<especie>/archivo.wav` |

El directorio de datos depende de la instalación: con el `docker-compose.yml` base es `backend/data/` (montado en `/app/data`), y con un directorio de runtime es `<FAMA_RUNTIME_DIR>/data/` (`backend/app/runtime.py:72`).

- La estructura es una carpeta por clase, y el nombre de la carpeta es la etiqueta.
- Solo se copian los archivos que faltan; los que ya coinciden se omiten.
- Cada audio queda registrado en PostgreSQL.

La interfaz no entrega los WAV de un dataset compartido al navegador. La descarga sirve para que el servidor pueda entrenar, no para llevarse los audios a otro equipo.

### A.6.2 ¿Se puede entrenar con un dataset que solo está en GCS?

No. El entrenamiento solo usa audios con copia en el disco del servidor:

- Al crear una partición se excluyen los audios sin copia local, con el aviso «Se excluyen N audios sin copia local» (`partitions.py:242`).
- La revisión del dataset lo anticipa: «N audios no están descargados en este equipo».
- Si ningún audio tiene copia local, no se puede crear la partición y no hay entrenamiento.

El orden correcto es: **Gestión de audios → Descargar desde GCS → Entrenamiento → crear partición**.

**Motivo:** el entrenamiento lee cada audio una vez por época. Leer desde disco es rápido y no tiene costo; leer desde GCS en cada época sería lento y generaría costos de transferencia de salida. Es la separación de la arquitectura híbrida: la nube almacena y el nodo local calcula.

### A.6.3 ¿Dónde quedan los modelos entrenados?

| Lugar | Contenido |
| --- | --- |
| Servidor | El checkpoint `.pt` (pesos y contrato de audio) en `<directorio de runtime>/checkpoints/` |
| PostgreSQL | El registro del modelo: arquitectura, dataset, partición, hiperparámetros, métricas por época y SHA-256 del `.pt` |
| GCS, mediante «Sincronizar en GCS» | El respaldo en `models/checkpoints/sha256/…`, verificado por tamaño y SHA-256 (`checkpoints.py:28`) |

- La interfaz **no descarga el `.pt` al computador del usuario**.
- En el historial, «Descargar desde GCS» recupera el respaldo **hacia el servidor**.
- Para tener una copia fuera de la plataforma hay que copiarla desde el servidor o desde el bucket con herramientas de GCP (`gcloud storage cp`) y los permisos correspondientes.
- El `.pt` por sí solo no clasifica nada: necesita el código de F.A.M.A. para reconstruir la arquitectura y preparar el audio con el mismo contrato.

### A.6.4 Cross Entropy, Focal Loss, gamma y Mixup

**Cross Entropy (entropía cruzada).** Es el castigo que recibe el modelo por cada audio y depende solo de la probabilidad que asignó a la clase correcta: `castigo = −log(p)`.

| p asignada a la clase correcta | Castigo |
| --- | --- |
| 0,9 | 0,11 |
| 0,5 | 0,69 |
| 0,1 | 2,30 |

Mientras más seguro y equivocado está el modelo, más grande es el castigo. El problema aparece con clases desbalanceadas: cientos de ejemplos fáciles de una clase común suman mucho castigo pequeño, y el modelo dedica su esfuerzo a lo que ya sabe en vez de a la clase rara.

**Focal Loss.** Multiplica ese castigo por `(1 − p)^γ`, lo que funciona como un descuento para los casos fáciles. Con γ = 2:

| p | Cross Entropy | Factor `(1 − p)²` | Focal Loss |
| --- | --- | --- | --- |
| 0,9 (caso fácil) | 0,11 | 0,01 | 0,001 |
| 0,1 (caso difícil) | 2,30 | 0,81 | 1,87 |

Los casos fáciles casi no cuentan y los difíciles conservan casi todo su peso. Es como un profesor que deja de repasar lo dominado y dedica la clase a lo que sale mal.

**Gamma (γ).** Controla el tamaño del descuento:

- **γ = 0:** el factor vale 1 y la Focal Loss es exactamente Cross Entropy.
- **γ = 2:** el valor de referencia, usado en el preset de aves.
- **γ alto:** solo cuentan los casos más difíciles, con el riesgo de que el modelo se concentre en audios raros o mal etiquetados.

El preset de aves usa Focal porque son 15 especies desbalanceadas con cantos difíciles de separar. El preset industrial usa Cross Entropy.

**Mixup.** Mezcla dos espectrogramas y también sus etiquetas: 70 % de un audio de chucao con 30 % de uno de zorzal se entrena como «0,7 chucao + 0,3 zorzal». La proporción se sortea de una distribución Beta(α, α). Con **α = 0,2**, el valor del preset de aves, la mayoría de las mezclas son suaves: un audio domina y el otro queda de fondo.

Mixup tiene dos efectos:

- **Dificulta memorizar:** el modelo no ve dos veces exactamente la misma grabación.
- **Enseña a expresar duda** ante sonidos ambiguos o superpuestos, algo habitual en grabaciones de campo.

El preset industrial lo trae desactivado.

### A.6.5 Validación frente a prueba

Los dos conjuntos contienen audios con los que el modelo no aprende, pero se usan para cosas distintas:

| Conjunto | Analogía | Uso en F.A.M.A. |
| --- | --- | --- |
| Entrenamiento | Los ejercicios resueltos al estudiar | El modelo ajusta sus pesos |
| Validación | Los ensayos de práctica | Se consulta **en cada época** para decidir cuándo detenerse y qué época guardar como mejor checkpoint, y para comparar configuraciones |
| Prueba | El examen final | Se consulta **una sola vez, al final**, sin tomar decisiones con ella |

Como el modelo final se elige mirando la validación, su cifra queda algo optimista: el modelo elegido es justamente el que mejor resultó en ella. La prueba no influyó en ninguna decisión, por eso es la **estimación honesta** del rendimiento con audios nuevos y es la cifra que se reporta.

**Trampa a evitar:** si se ajustan los hiperparámetros hasta mejorar la cifra de prueba, la prueba pasa a cumplir el papel de la validación y deja de ser una medición independiente.

### A.6.6 Qué hace cada hiperparámetro

| Hiperparámetro | Qué controla | Si es muy alto | Si es muy bajo | Referencia |
| --- | --- | --- | --- | --- |
| Learning rate | Tamaño del paso con que se corrigen los pesos tras cada error | La pérdida oscila o diverge | Aprende muy lento o se estanca | EffNet 0,001 · ConvNeXt 0,0005 · ResNet 0,0003 |
| Weight decay | Freno que mantiene pequeños los pesos para no depender de detalles puntuales | El modelo aprende poco | Memoriza con más facilidad | 0,01–0,1 |
| Épocas | Cuántas veces se recorre completo el conjunto de entrenamiento | Sobreajuste (lo frena el early stopping) | Subajuste | 10–20 según la arquitectura |
| Batch size | Cuántos audios se procesan antes de cada corrección | Más estable, pero más VRAM | Cabe en GPUs pequeñas, pero aprende de forma más ruidosa | 16; bajar a 8 si aparece *CUDA out of memory* |
| Semilla | Fija el azar del entrenamiento: orden, inicialización y aumentos | — | — | Misma semilla y configuración: resultado reproducible |
| Early stopping | Detiene el entrenamiento si la pérdida de validación no mejora durante `max(5, 20 % de las épocas)` épocas | — | — | Conserva la mejor época, no la última |
| Arquitectura | Tipo de red | Las redes grandes aprenden patrones más ricos, pero tardan y consumen más | Las redes pequeñas son rápidas y livianas | EfficientNet-B0 como opción eficiente |
| Topología y pesos | 1 modelo o una tríada; el peso de cada componente fija cuánto vale su voto | — | — | Los tres pesos suman 100 % |
| Framework | Motor de cálculo | — | — | Siempre PyTorch |

Parámetros de audio, que se configuran junto a los anteriores aunque no pertenecen a la red:

| Parámetro | Qué controla | Ejemplo |
| --- | --- | --- |
| Tasa de muestreo | Muestras por segundo con que se representa el sonido; f_max ≤ SR/2 (Nyquist) | 22 050 Hz en aves |
| Ventana | Segundos de audio que la red ve de una vez | 5 s en aves; 1,5 s en el preset industrial |
| f_min / f_max | Banda de frecuencias que se analiza; el resto se ignora | 800–10 000 Hz en aves, para dejar fuera el viento y el ruido grave |

---

## A.7 Puntos que suelen olvidarse

**Datos y particiones**

- «Local» significa el servidor de F.A.M.A., no el computador del usuario.
- Sin descarga previa no hay partición y sin partición no hay entrenamiento.
- Una corrección guardada en Predicción **no entra sola al dataset**. Tiene que pasar por dos pasos:
  1. alguien la incorpora desde «Revisar audios»;
  2. se crea una partición nueva, porque las versiones guardadas no cambian.
- Las correcciones sin un grupo de origen trazable se excluyen de las particiones nuevas (`partitions.py:219`). Así se evita que un recorte de una grabación de prueba termine en el conjunto de entrenamiento.
- Los duplicados se detectan por **bytes** (hash), no por parecido acústico: el mismo canto recortado de otra forma no cuenta como duplicado.
- Las particiones agrupan por hash, grupo de origen, grabador y origen. Por eso los porcentajes reales pueden desviarse un poco de los pedidos. El reparto predeterminado es **60/20/20 con semilla 42**.
- Las versiones 80/20 son históricas y no sirven para entrenamientos nuevos.

**Audio**

- Un audio más corto que la ventana se rellena con silencio. Uno más largo se reduce a su ventana de mayor energía (`max_rms`), así que el modelo no escucha el audio completo.
- El oscilograma de Predicción se calcula en el navegador y **no es lo que recibe el modelo**.
- La frecuencia máxima nunca puede superar la mitad de la tasa de muestreo (Nyquist).

**Métricas**

- **Accuracy:** el porcentaje de aciertos sobre el total.
- **Precision de una clase:** de lo que el modelo llamó «X», cuánto era realmente X.
- **Recall de una clase:** de lo que realmente era X, cuánto encontró el modelo.
- **Macro F1:** el promedio del F1 de cada clase con el mismo peso para todas. Una clase rara cuenta lo mismo que una común, por eso es más exigente que la accuracy cuando hay desbalance.
- **Matriz de confusión:** las filas son la clase real y las columnas la predicha. La diagonal son los aciertos; fuera de ella se ve qué clases se confunden entre sí.
- **Nivel de azar:** 1/15 ≈ 6,7 % en aves (15 clases) y 1/13 ≈ 7,7 % en motores (13 clases). Una cifra solo tiene sentido comparada con esa referencia.
- **Val Acc de entrenamiento y evaluación final miden cosas distintas.** La Val Acc se calcula por ventana. La evaluación final se hace por grabación, con los rechazos contados como errores. No se deben comparar como si fueran la misma medición.
- La **puntuación de una predicción** es un softmax sin calibrar: un 90 % expresa preferencia del modelo, no 90 % de acierto comprobado.

**Modelos y tríadas**

- Los pesos de una tríada se fijan al entrenarla y **no se aprenden**. Con pesos casi iguales (0,34/0,33/0,33) no hay calibración de un componente frente a otro.
- Un modelo pasa por cuatro hitos distintos, y cada uno exige el anterior pero no implica el siguiente:
  1. **registrado**, con su checkpoint guardado;
  2. **evaluado**, con el informe final de validación y prueba;
  3. **respaldado**, con la copia verificada en GCS;
  4. **predeterminado**, activado por un administrador.
- El KPI «Precisión registrada» del Dashboard corresponde al **último modelo registrado**, no al modelo activo.
- La «Correspondencia» de una evaluación confirma que el informe se hizo con el mismo checkpoint registrado (SHA-256). Un informe de un checkpoint anterior aparece como histórico.
- El motor de cálculo es siempre PyTorch. No hubo una comparación formal con TensorFlow; el motivo de la elección fue integrar torchaudio y timm en un solo stack sobre la GPU.

**Cuentas y operación**

- Un investigador solo ve sus datasets asignados. El acceso a otro dataset se pide desde el catálogo y lo aprueba el administrador.
- Cambiar la contraseña cierra todas las sesiones.
- Si GCS no responde, la plataforma sigue funcionando con los datos locales (modo *offline-first*).
- Ninguna acción de Gestión de audios inicia un entrenamiento.

---

## Preguntas de autoevaluación

1. El Dashboard muestra «Precisión registrada: 72 %», pero en Predicción el mismo modelo tiene 40 % de accuracy en test. ¿Por qué no se contradicen?
2. ¿Por qué la tarjeta «Mejor modelo» puede elegir un modelo con 40 % en lugar de otro con 72 %?
3. ¿Qué se consigue al mantener juntos los audios de un mismo grabador al crear una partición?
4. Un audio corregido en Predicción, ¿ya forma parte del dataset? ¿Qué falta?
5. ¿Por qué «Tensores preprocesados» suele marcar 0 y eso no es un error?
6. ¿Qué significa «sin calibración acreditada» junto a la puntuación?
7. ¿Qué advierte la revisión del dataset cuando las clases tienen duraciones muy distintas?
8. ¿Para qué sirve sincronizar un checkpoint con GCS si el modelo ya funciona en local?
9. Un dataset tiene 1.217 audios en GCS, pero solo 900 descargados en el servidor. ¿Cuántos puede usar una partición nueva?
10. ¿Qué diferencia práctica hay entre Focal Loss con γ = 0 y Cross Entropy?
11. ¿Por qué no conviene ajustar hiperparámetros mirando la cifra de prueba?
12. ¿Qué ocurre si se fija f_max = 12 000 Hz con una tasa de muestreo de 22 050 Hz?
13. Un modelo de aves tiene 40 % de accuracy en test. ¿Cómo se pone esa cifra en contexto?
14. ¿Qué suele indicar que la Train Acc suba mientras la Val Loss también sube?
15. ¿Qué hace falta para que un audio corregido termine usándose en un entrenamiento?
16. ¿Qué gana un modelo con un batch size de 8 frente a uno de 32, y qué pierde?

## Respuestas

1. Son dos mediciones distintas. El 72 % es la accuracy de validación **durante el entrenamiento**, calculada por ventana. El 40 % es la **evaluación final por grabación** sobre el conjunto de prueba, en la que los rechazos cuentan como error. La segunda es más exigente y es la que representa el uso real.
2. Porque el ranking da prioridad a la evaluación en test frente a la validación del entrenamiento. Una cifra medida con audios independientes es más confiable, aunque sea menor.
3. Evitar la fuga de datos. Si un grabador aparece en entrenamiento y en prueba, el modelo puede reconocer su micrófono o su entorno en lugar del sonido, y la métrica de prueba se infla.
4. No. Queda en la cola de **Revisar audios**. Una persona debe pulsar «Incorporar al dataset», lo que guarda el audio en local y lo registra en PostgreSQL. Además, para que un entrenamiento lo use hay que crear una nueva versión de partición, porque las versiones guardadas no cambian.
5. Porque la interfaz descarga los audios sin pedir preprocesamiento. El espectrograma Mel se calcula en la GPU durante el entrenamiento y la inferencia, por eso no hace falta guardar tensores `.npy`.
6. Que la probabilidad softmax no se ha verificado como frecuencia real de acierto. Un 90 % indica preferencia del modelo, no 90 % de seguridad comprobada.
7. Que el modelo podría aprender a reconocer la duración del audio en vez de su contenido acústico, lo que es un atajo que no generaliza.
8. Para tener un respaldo durable y verificado por SHA-256. Si se pierde o se reinstala el nodo, el checkpoint se recupera desde GCS sin volver a entrenar, y la trazabilidad del modelo se mantiene.
9. A lo sumo 900. Los audios sin copia local se excluyen («Se excluyen N audios sin copia local»), y pueden quedar fuera algunos más, como las correcciones sin grupo de origen. Para usar los demás hay que descargarlos desde GCS y crear otra partición.
10. Ninguna. Con γ = 0 el factor `(1 − p)^γ` vale 1 y la Focal Loss es exactamente la entropía cruzada.
11. Porque la prueba pasaría a influir en las decisiones, igual que la validación, y su cifra dejaría de ser una estimación independiente del rendimiento con audios nuevos.
12. La configuración no es válida: f_max no puede superar SR/2 = 11 025 Hz (Nyquist). El panel muestra «Física Inválida».
13. Comparándola con el nivel de azar: 1/15 ≈ 6,7 %. Un 40 % es unas seis veces el azar. Además, la evaluación es por grabación completa y cuenta los rechazos como errores, así que es más exigente que la Val Acc del entrenamiento.
14. Sobreajuste: el modelo sigue mejorando en los audios con que aprende, pero empeora en los que no ve. Es la situación que el early stopping detecta para detener el entrenamiento.
15. Tres pasos: guardar la corrección en Predicción, incorporarla desde «Revisar audios» y crear una nueva versión de partición que la incluya. Esto último solo es posible si la corrección tiene un grupo de origen trazable.
16. Con batch 8 cabe en GPUs con poca memoria y cada época hace más correcciones de pesos. A cambio, el gradiente es más ruidoso y el entrenamiento puede ser menos estable o más lento por época. Con batch 32 el gradiente es más estable, pero necesita más VRAM.
