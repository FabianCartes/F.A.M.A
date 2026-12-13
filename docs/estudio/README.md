# Guía de estudio de F.A.M.A.

Material de estudio del proyecto organizado por módulos, desde la visión general hasta la operación. Cada módulo explica los conceptos y herramientas que utiliza el sistema, los vincula con el código de la rama `mvp` y termina con preguntas de autoevaluación y sus respuestas.

**Fuente de verdad:** el código del checkout `mvp`. Cuando un documento de `docs/` difiere del código, cada módulo lo señala y prevalece el código. Los valores numéricos marcados como *observados* provienen de ejecutar el código del repositorio sobre los audios de `audios_prueba/`; no son métricas de calidad de los modelos.

## Módulos

| # | Módulo | Contenido |
| --- | --- | --- |
| 1 | [Propósito y arquitectura híbrida](modulo_01_proposito_y_arquitectura.md) | Problema, vocabulario base de ML y MLOps, nube frente a cómputo local, componentes de software, recorrido de una predicción y ciclo de retroalimentación |
| 2 | [Audio digital](modulo_02_audio_digital.md) | Muestreo, Nyquist, PCM, remuestreo, ventanas, RMS y VAD, decibeles, STFT, escala Mel, z-score, filtros de silencio y ruido, HPSS |
| 3 | [Redes neuronales y entrenamiento](modulo_03_redes_y_entrenamiento.md) | Neurona y CNN, softmax, entropía cruzada y Focal Loss, retropropagación, AdamW y scheduler coseno, aumento de datos y Mixup, early stopping, transfer learning, arquitecturas y GeM, tríadas, proceso de entrenamiento |
| 4 | Evaluación y procedencia | Pendiente |
| 5 | Backend y patrones de diseño | Pendiente |
| 6 | Datos, ingesta y GCS | Pendiente |
| 7 | Seguridad, sesiones y roles | Pendiente |
| 8 | Frontend | Pendiente |
| 9 | Despliegue y operación | Pendiente |
| 10 | Repaso integral | Pendiente |
| A | [Recorrido de la interfaz por secciones](anexo_a_recorrido_de_la_interfaz.md) | Dashboard, Gestión de audios, Entrenamiento, Predicción, Mi cuenta y Administración: qué muestra cada indicador, de dónde sale el dato y para qué sirve cada función; preguntas frecuentes sobre datos, modelos e hiperparámetros, y puntos que suelen olvidarse |
| B | [Mejoras para la presentación de defensa](anexo_b_mejoras_de_la_presentacion.md) | Lista de verificación de la presentación: tiempos y formato, apertura con audio, objetivos literales, diseño y código, resultados, preguntas probables según el perfil de la comisión, logística y convenciones de defensas anteriores |
