# Anexo B. Mejoras para la presentación de defensa

Lista de verificación de la presentación de defensa de título (deck "Defensa F.A.M.A.", 21 diapositivas). Reúne las recomendaciones del profesor guía sobre contenido, forma y preguntas probables, y las convenciones observadas en dos defensas anteriores de Ingeniería Civil en Informática.

Estados:

| Estado | Significado |
| --- | --- |
| ✅ | Ya está en el deck |
| 🔧 | Aplicado en esta revisión |
| ❌ | Descartado |
| ⏳ | Pendiente |

## B.1 Duración, reparto y formato

| # | Requisito | Estado | Nota |
| --- | --- | --- | --- |
| 1 | Duración objetivo de 20 min. Aceptable: 17 a 22 min. Pasados los 22 min la comisión empieza a mirar la hora. | 🔧 | Con las diapositivas agregadas en esta revisión las notas llegaron a sumar 26:20. Se recortó a 19:40 en 23 diapositivas expuestas: "Trabajos relacionados" se unió con "Problema", "El sonido también es un dato" pasó a lámina de respaldo (sus dos dominios se mencionan en "¿Qué es F.A.M.A.?") y se redujeron los tiempos de trece diapositivas. Hay que confirmarlo ensayando con cronómetro: se evalúa la capacidad de síntesis. |
| 2 | Repartir la exposición en dos partes, una por integrante. | ⏳ | Alternar varias veces solo si está muy ensayado; si no, entorpece. Propuesta: parte 1 de la portada a los objetivos y parte 2 de la metodología al cierre. |
| 3 | Letra no muy pequeña; diagramas en lugar de párrafos. | ✅ | El deck no usa texto bajo 24 px. |
| 4 | Presentación entretenida: el tema lo es, a diferencia de un sistema administrativo. Aprovechar gráficos, espectrogramas y audio. | ✅ | Tiene espectrograma, video y el gancho de audio con su cierre (B.2). |
| 5 | El público incluye la comisión y quizá compañeros o invitados: la defensa es pública y formal. | ⏳ | La introducción debe entenderla alguien que no sabe de aprendizaje automático. |

## B.2 Apertura con un audio y cierre del círculo

| # | Requisito | Estado |
| --- | --- | --- |
| 6 | Al inicio, reproducir un canto corto (3 a 5 s) y preguntar al público: "¿qué ave será?". Con un motor sirve igual: "todos oímos el motor, pero ¿qué falla tiene?". | 🔧 |
| 7 | Plantear que, con un dataset adecuado, la herramienta permite entrenar un modelo, controlar los parámetros y predecir ese audio. | 🔧 |
| 8 | Después del video, cerrar el círculo: "el audio que escuchamos al inicio, la herramienta lo clasificó como *X*". | 🔧 |
| 9 | Mostrar la flexibilidad: sirve para aves y motores, y también para música, voz humana o cualquier otro audio. | 🔧 |

Notas:

- Ítems 6 a 8: diapositiva "¿Qué ave es?" después de los contenidos, con 5 s de canto de churrín de la Mocha (*Eugralla paradoxa*) del conjunto de prueba ciego, y diapositiva "¿Qué ave era?" después del video. El recorte está en `docs/audio_gancho_churrin_mocha.wav`. En producción, con la Tríada 3 de Aves Chilenas como modelo activo, el recorte se clasificó como `churrín_de_la_mocha` con una puntuación de 61,11 % (predicción n.º 53). La interfaz rotula ese valor como "Puntuación del modelo (sin calibración acreditada)", por lo que en la diapositiva se presenta como puntuación y no como probabilidad o confianza.
- Ítem 9: la diapositiva "Un mismo modelo, cuatro datasets" sostiene la idea de flexibilidad con resultados reales.

## B.3 Contexto, problema y objetivos

| # | Requisito | Estado | Nota |
| --- | --- | --- | --- |
| 10 | Contar el problema en términos simples. El aprendizaje automático con audio no tiene una herramienta que integre el proceso y permita parametrizarlo. El cómputo local consume mucho hardware y tiempo. La propuesta es una arquitectura híbrida, con apoyo de la nube, que agiliza el proceso. | ✅ | Diapositivas "Problema" y "Lo que existe hoy". Conviene agregar la frase sobre integrar y parametrizar. |
| 11 | El objetivo general va **textual**, tal como fue aprobado en el informe. Es un compromiso y no se resume. | 🔧 | Texto literal de las secciones 1.5 y 1.6. |
| 12 | Objetivo general y objetivos específicos en la **misma diapositiva**. Se pueden leer en voz alta; no hace falta memorizarlos. | 🔧 | El general a la izquierda y los cinco específicos literales al lado. |
| 13 | Desde los objetivos en adelante, resumir todo lo posible. Puntear los temas y explicarlos de palabra, sin leer diapositivas cargadas. | ✅ | |

Texto literal del informe (secciones 1.5 y 1.6):

- **Objetivo general.** Implementar un pipeline MLOps de arquitectura híbrida que automatice la gestión y clasificación de señales acústicas, combinando el almacenamiento centralizado en Google Cloud Platform con la orquestación del entrenamiento en infraestructura local.
- **OE (a).** Analizar el estado del arte respecto a arquitecturas MLOps híbridas, plataformas de almacenamiento en la nube y técnicas de procesamiento digital de señales acústicas.
- **OE (b).** Levantar los requerimientos funcionales y de infraestructura necesarios para la orquestación segura entre el repositorio alojado en la nube y los entornos de ejecución locales.
- **OE (c).** Diseñar la arquitectura lógica y el modelo de flujo de datos del sistema, definiendo los puntos de integración, las responsabilidades de cada entorno y la estructura del ciclo de retroalimentación.
- **OE (d).** Construir los módulos de software encargados de la sincronización de archivos, preprocesamiento de características, la interfaz gráfica de validación local y el componente de captura de telemetría de errores para la mejora continua.
- **OE (e).** Evaluar el rendimiento, la viabilidad y la efectividad del ciclo de re-entrenamiento del pipeline híbrido mediante pruebas de concepto, analizando la evolución de la precisión del modelo y el ahorro de costos frente a alternativas puramente en la nube.

Las dos defensas de referencia incluyen además una diapositiva de **objetivos del software** (secciones 2.1 y 2.2 del informe). Puede ir como diapositiva propia o como respaldo.

## B.4 Metodología, diseño y propuesta

| # | Requisito | Estado | Nota |
| --- | --- | --- | --- |
| 14 | La metodología cuenta las etapas: primero el análisis (aprendizaje automático con audio, herramientas, arquitectura local frente a nube) y luego el desarrollo incremental con entregas parciales. | ✅ / ⏳ | Ya muestra 10 iteraciones; falta nombrar la etapa inicial de análisis. |
| 15 | Mostrar que hubo **diseño previo** y no "pura programación": el diagrama principal de casos de uso y los diagramas más importantes del informe. | 🔧 | Diapositiva "Antes del código: casos de uso" con el módulo de investigador redibujado (figuras 5.1–5.3) y lámina de respaldo con el modelo entidad-relación (figura 6.2). |
| 16 | Explicar la propuesta como arquitectura tecnológica (partes locales, partes en la nube y protocolos entre ellas) más la **secuencia de pasos**: desde que se tienen audios hasta que queda un modelo entrenado y guardado. | ✅ | Diapositivas "Arquitectura híbrida" y "Ciclo de vida de un modelo". |
| 17 | Antes del video, explicar qué puede configurar el investigador, para mostrar que el flujo es flexible. | 🔧 | Diapositiva "Lo que decide el investigador", justo antes del video, con los valores por defecto de la interfaz (`TrainingView.tsx`, `DatasetPartitions.tsx`, `audioDomainPresets.ts`). |
| 18 | Mostrar **fragmentos de código** breves, de lo que más curiosidad despierta: cómo se entrena con los parámetros elegidos, la conexión con la nube y cómo se incorpora la retroalimentación. | ❌ | Descartado. Se preparó una diapositiva con extractos de `services/training.py`, `services/storage.py` y `services/feedback.py`, pero se retiró del deck por decisión del equipo. Si la comisión pregunta por el código, se responde de palabra o se muestra el repositorio. |

Parámetros que conviene nombrar en el ítem 17:

- Audio en formato WAV.
- Duración de la ventana: más larga significa más procesamiento. Se recomienda trabajar cerca de los 5 segundos.
- Banda de frecuencias.
- Partición: porcentaje de validación y de prueba, más la semilla.
- Arquitectura del modelo.
- Épocas, tasa de aprendizaje y tamaño de lote.
- Función de pérdida y Mixup.
- Detención temprana.

## B.5 Resultados y conclusiones

| # | Requisito | Estado | Nota |
| --- | --- | --- | --- |
| 19 | Mostrar los modelos y porcentajes obtenidos en lugar de una sola cifra. | 🔧 | "Un mismo modelo, cuatro datasets" y "Cómo llegamos: versión a versión", con el historial de entrenamiento de producción. El dataset de tonos graves y agudos se excluye: su 100 % registrado no es una cifra válida. |
| 20 | Usar "autor del audio" en lugar de "autor" para que el público lo entienda. | 🔧 | Diapositivas de metodología, ciclo, evaluación y conclusiones, además de las notas. |
| 21 | Las conclusiones destacan que los objetivos se cumplieron y que la herramienta responde a lo que esperaban los investigadores. | ✅ / ⏳ | Conviene nombrar cada objetivo específico (OE a–e) con su evidencia. |
| 22 | Las conclusiones dicen también qué se puede mejorar y qué vendría en una segunda parte. La universidad valora que un proyecto deje la puerta abierta a otro estudiante. | ✅ | Diapositiva "Próximos pasos". |
| 23 | Mostrar lo escalable del proyecto y presentar las ideas de arquitectura no implementadas como trabajo futuro: otros modelos, otros dominios, la clase "Otros" (B.6). | 🔧 | "Clase «Otros»" agregada como primer paso de trabajo futuro. |
| 24 | Destacar que muchas aplicaciones con audio son posibles, pero el costo del cómputo no lo puede pagar cualquiera. Ese es el aporte del enfoque híbrido. | ✅ | Diapositivas "Problema", "Lo que existe hoy" y "Resultados del proyecto". |

## B.6 Preguntas probables según el perfil de la comisión

### Evaluación económica y modelo de negocio

Preguntas esperables:

- ¿Cuánto cuesta y cuánto beneficio deja?
- ¿Cómo se vendería?
- ¿Sería una suscripción mensual? ¿Qué precio tendría?

Datos de apoyo ya calculados:

- Almacenamiento estimado en unos $6.500 CLP al mes.
- Mantenimiento de $400.000 al año.
- Ahorro frente a la GPU en la nube: unos $450.000 CLP al mes.
- VAN a cinco años: $13,1 M (tasa del 10 %).

Pendiente: definir una propuesta de comercialización antes de la defensa. Por ejemplo, una licencia institucional o una suscripción por laboratorio según el almacenamiento usado. La propuesta y su precio no están en el informe; si se presentan, deben ir respaldados por un cálculo.

### Parámetros y retroalimentación: cómo se incorpora lo nuevo

Respuesta esperada, verificada en el código de la rama `mvp`:

1. La corrección del usuario queda como retroalimentación pendiente.
2. Un administrador la aprueba y la incorpora al dataset.
3. Entrenamiento la detecta como audio nuevo.
4. Se prepara una nueva versión de la partición. Los audios que ya estaban conservan su conjunto, así que la prueba anterior no se contamina.
5. Se reentrena, pudiendo **cambiar los parámetros**, y resulta una versión distinta del modelo (v2, v3…).
6. Esa versión se evalúa y un administrador decide si la activa.

Es un ciclo. El reentrenamiento automático, sin intervención humana, es trabajo futuro. Conviene agrupar varias correcciones antes de reentrenar, porque cada entrenamiento tiene un costo de cómputo.

### Sonidos que no pertenecen a ninguna clase (conjunto abierto)

Pregunta tipo: "si el modelo aprendió diez aves y le paso el sonido de un pollo, ¿qué responde?".

Comportamiento actual:

- El predictor descarta el silencio (RMS bajo 10⁻⁴, "Silencio / No detectado") y el ruido plano (planitud espectral sobre 0,15).
- Cualquier otro sonido se asigna a la clase **más parecida** que conoce, con la confianza que corresponda.
- El usuario ve esa confianza y puede corregir la predicción.

Mejora reconocida: crear una clase **"Otros"**, entrenada con sonidos variados (otros animales, voz humana, ruido ambiental), para que lo desconocido caiga ahí y no en una clase falsa. Es más eficiente que reentrenar cada vez que aparece un caso nuevo. Se presenta como trabajo futuro.

### Tono de las respuestas

- Responder con formalidad ("Profesor, …") aunque haya confianza con la persona que pregunta. Se puede apoyar al compañero: "como dijo mi compañero…".
- Ir directo a la pregunta, sin rodeos. La comisión tiene defensas seguidas y poco tiempo.
- Ante una propuesta de la comisión: reconocerla ("es una buena observación"), explicar por qué se optó por otra solución y señalar que se considerará en una versión siguiente.
- Ante algo que no se consideró: decirlo con honestidad y plantearlo como trabajo futuro.
- El tiempo que la comisión use en preguntas no se descuenta de los 20 minutos de exposición.

## B.7 Logística del día

| # | Requisito | Estado |
| --- | --- | --- |
| 25 | Enviar la presentación y el video al profesor guía antes de la defensa, para revisión. | ⏳ |
| 26 | Llevar el archivo de tres formas: en la nube, enviado por correo y en un dispositivo USB. | ⏳ |
| 27 | Presentar desde un computador propio: así el video se ve con el formato y el audio correctos. | ⏳ |
| 28 | Pedir una sala para ensayar antes, aunque no sea la de la defensa. La sala puede estar ocupada hasta el minuto anterior. | ⏳ |
| 29 | Vestimenta formal (corbata). No está escrito en ningún reglamento, pero es la norma y la comisión lo nota. | ⏳ |
| 30 | Llegar a la hora, tranquilos y con algo comido. | ⏳ |

## B.8 Convenciones de defensas anteriores

Dos presentaciones de defensa de la misma carrera comparten estas secciones:

- Contenidos.
- Presentación de la institución.
- Problemática.
- Propuesta de solución.
- Objetivos del proyecto y objetivos del software.
- Metodología.
- Requisitos funcionales.
- Tecnologías.
- Casos de uso.
- Modelo de datos.
- Arquitectura.
- Factibilidad técnica, operativa y económica.
- Video.
- Conclusiones del proyecto y conclusiones personales.
- Trabajo futuro.
- Agradecimiento.

Ambas agregan **láminas de respaldo después del agradecimiento**: casos de uso detallados, cálculo del VAN, estructura del código, requisitos funcionales completos y flujo de caja. No se exponen, pero quedan a mano si la comisión pregunta.

Estado frente al deck actual:

| Sección | Estado |
| --- | --- |
| Problemática, propuesta, objetivos, metodología, arquitectura, video, conclusiones y trabajo futuro | ✅ |
| Objetivos del software, requisitos funcionales, tecnologías, casos de uso, modelo de datos, factibilidad agrupada y conclusiones personales | ⏳ |

Para las secciones pendientes, la opción más económica en tiempo es la siguiente:

- Casos de uso y tecnologías como diapositivas breves dentro de la exposición.
- Conclusiones personales en una diapositiva compartida, con dos ideas por integrante.
- El resto como láminas de respaldo.
