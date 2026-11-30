# Encargo para Gemini — Dirección gráfica y movilidad de NostOnline

## Objetivo prioritario
Transformar la apariencia del prototipo: conservar el mundo 3D, cámara isométrica, modelos Meshy, esqueletos y desplazamiento tridimensional, pero lograr una identidad visual de pixel art arcade de alta calidad. Las tres imágenes GIF son referencias del lenguaje gráfico general, no personajes, sprites o animaciones que deban copiarse.

## 1. Gráficos pixel art de alta calidad
- Crear una estética original de luchadores arcade dibujados a mano: píxeles visibles y nítidos, siluetas expresivas, sombras escalonadas, pocos tonos por material, contrastes bien controlados y detalles selectivos en rostro, cabello y ropa.
- Mantener el Monje del Eclipse reconocible con su vestimenta y diseño propios. No reproducir personajes, escenarios, sprites ni paletas exactas de los GIF.
- Proponer un shader/pipeline para Godot 4.7.2 Compatibility/WebGL 2 con render interno de baja resolución, escalado nearest-neighbor, cuantización de iluminación, contorno discreto y estabilidad temporal de los píxeles. Comparar resoluciones internas y mostrar pruebas con cámara isométrica; evitar un simple desenfoque o filtro grueso sobre 3D realista.
- Aplicar coherentemente el mismo tratamiento a personajes, criaturas, edificios, terreno, vegetación y efectos. Mantener legibilidad durante carrera y vuelo. UI y texto nítidos a resolución de pantalla.
- Entregar un concepto comparativo frente/perfil/isométrico del Monje, un entorno original y una especificación técnica implementable. Priorizar rendimiento en navegador sin convertir el mundo a 2D ni cambiar controles o mecánicas.

## 2. Posturas y movilidad
Analizar los videos propios Blade & Soul 2026-11-28 11-49-16.mp4 y Blade & Soul 2026-11-28 11-55-39.mp4 como referencia general de energía y fluidez. Crear poses y curvas originales para NostOnline, sin trazar fotogramas.
- Carrera normal: postura natural, apoyo alternado de pies.
- Carrera astral: inclinación hacia delante, brazos bajos con sesgo hacia atrás, zancadas ágiles, estelas y transición rápida, sin patinaje evidente.
- Despegue: impulso breve y continuo desde carrera; evitar pose de salto congelada.
- Planeo: torso relativamente erguido, brazos abiertos lateralmente, piernas relajadas y extendidas con ligera asimetría, sin pedaleo. Giro con inclinación lateral suave.
- Propulsión aérea: aceleración diferenciada, pose más compacta, transiciones breves y energía visual propia.
- Aterrizaje: preparación de pies y retorno fluido a carrera o reposo. Vuelo y propulsión sin límite de energía o duración.

## 3. Entregables
1. Tres propuestas gráficas originales con comparación visual y recomendación para navegador.
2. Especificación del shader/pipeline, parámetros y criterios de rendimiento para Godot Compatibility.
3. Guía de posturas y transiciones para las seis modalidades, con prompts Meshy en inglés de máximo 400 caracteres y duración mínima de 2 segundos cuando corresponda. Reusar rig existente, no repetir rigging.
4. Plan de revisión visual: personaje en movimiento, nitidez de píxeles al girar, ausencia de deformaciones y legibilidad del planeo. Proponer ajustes antes de generar nuevos recursos de pago.

## Restricción corregida de altura (v5)
No existe ascenso continuo: un solo impulso de 1.35 m al salir de una superficie. El planeo y la propulsión mantienen la altura del despegue, sin límite temporal ni gasto de energía. Shift acelera solo horizontalmente; Ctrl reduce altura; F alterna planeo/descenso. No proponer mecánicas de acumulación vertical con Espacio.

## Evaluación dinámica adicional (v6)
La grabación 11-49-16 muestra en 1:34–1:42 carrera, impulso, planeo estable, giro y regreso a la carrera. La grabación 11-55-39 muestra en 1:44–1:51 un impulso aéreo breve seguido de propulsión sostenida. Evaluar secuencias completas, no solo poses aisladas. No copiar animaciones de terceros: crear una transición propia de flexión, extensión y recuperación desde la carrera real, conservar inercia horizontal, diferenciar la entrada y salida de la propulsión, mantener el límite de 1.35 m por salto y separar los emisores de manos y pies. La vista final sigue siendo isométrica.
