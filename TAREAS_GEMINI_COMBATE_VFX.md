# Encargo para Gemini — efectos de combate de NostOnline

**Objetivo:** convertir las dos láminas originales del Monje del Eclipse en una especificación de efectos de juego, sin copiar personajes, sprites, animaciones o recursos de otros títulos. NostOnline es un juego de fantasía 3D isométrico, render pixel art interno 640 × 360 y presentación con escalado nearest-neighbor, Godot Compatibility / WebGL 2 en Chrome. No modificar las reglas del combate ya verificadas, los controles, el modelo, el rig ni el desplazamiento.

## Material de referencia

- `design/combate-boceto/tablero-acciones.png`: identidad visual de J/K, guardia, Q/T.
- `design/combate-boceto/tablero-ocho-combos.png`: ocho cadenas y colores de sus etapas.
- `design/combate-boceto/catalogo-y-combos.md`: reglas y nombres provisionales. Las láminas son referencias conceptuales, no fotogramas finales.

## Tareas concretas

1. **Efectos de contacto**: proponer tres acentos suaves J1/J2/J3 (cian/turquesa) y tres fuertes K1/K2/K3 (ámbar/oro). Diferenciar sus tamaños, tiempos, contraste y formas abstractas: destello, arco, partículas, eco y corona. El efecto debe nacer donde se confirma el contacto del juego; no ser un proyectil, una onda permanente ni una explosión que tape al Monje. No sugerir métodos de combate real.
2. **Lectura de ocho cadenas**: JJJ, JJK, JKJ, JKK, KJJ, KJK, KKJ, KKK. Mantener el color de cada etapa y definir un acento final reconocible sin ocho sistemas completamente diferentes. Proponer una diferencia de firma gráfica entre las familias suaves, fuertes y mixtas.
3. **Guardia de dos cargas**: mantener G activa; impacto 1 consume una carga (2 → 1), impacto 2 consume la última (1 → 0), el tercer pulso no se absorbe. Diferenciar escudo azul vivo, pulso de confirmación y fragmentación de agotamiento. Al soltar G durante dos segundos, hacer visible la recuperación de ambas cargas mediante dos indicadores breves. El HUD siempre muestra el estado real; no usar exclusivamente el color para comunicarlo.
4. **Manipulación temporal**: Q = mundo al 28 % durante 4 s, tinte verde agua y trazos periféricos; T = mundo detenido durante 2.4 s, sello azul y sensación de suspensión. Los estados son excluyentes; el Monje conserva el control. Evaluar identidad visual sin desenfoque que destruya la nitidez de píxel. Separar tiempos de mundo, interfaz y efectos.
5. **Rendimiento y composición**: recomendar un presupuesto inicial de efectos y partículas simultáneos que sea medible en WebGL 2. Priorizar recursos reutilizables, transparencias moderadas, poco sobrepintado, pocas superficies, ausencia de pases de pantalla innecesarios y efectos que no degraden el texto. Definir cómo medir FPS/tiempo de fotograma con WebGL 2; nunca presentar una estimación como medición real.

## Entregables que Gemini debe devolver

- Tabla de efectos con ID, color (hex), familia visual, escala relativa al personaje, tiempo de vida en milisegundos, regla de aparición/fin y límite inicial de partículas o trazos.
- Propuesta de firma gráfica para cada una de las ocho cadenas usando componentes compartidos; incluir lectura de final mixto.
- Tabla para guardia 2/1/0/recuperación y para Q/T; indicar qué evidencia visual confirma cada transición.
- Lista priorizada de 6–10 verificaciones visuales: cámara fija isométrica, modelo legible, manos visibles, FX localizados, colores consistentes, HUD intacto, expiración y costo en navegador. Diferenciar propuesta, observación visual y medición pendiente.
- Ajustes de primera prioridad sugeridos. Sin generar recursos de pago, cambiar el modelo ni modificar mecánicas. La revisión de imágenes no equivale a una prueba del juego ejecutado.

## Criterio de cierre de producción

La respuesta técnica de Gemini no aprueba por sí sola los recursos. Verificar capturas de Godot y los estados en el prototipo, y medir luego el rendimiento real en Chrome. Las cifras propuestas son metas iniciales a validar, no garantías. Mantener una estética de fantasía original y la silueta del personaje limpia.

## Encargos siguientes derivados de la revisión real de Godot

Gemini comparó las dos láminas originales con `review_combat_vfx/ocho-remates.png` y `review_combat_vfx/guardia-y-tiempo.png`. La paleta J, las dos cargas de guardia y su recarga resultaron legibles. La revisión estática marcó K y la ruptura como parciales, y sugirió ajustar las mezclas cromáticas y diferenciar T de G. Estos son encargos de refinamiento y comprobación; si alguno se implementa durante esta iteración, actualizar su estado con capturas nuevas antes de solicitar otra revisión.

| Prioridad | Encargo para Gemini | Entregable y criterio de aceptación |
|---|---|---|
| P0 | Revisar opacidad de K y cierres mixtos, empezando por KKK y JKK. | Comparativa con siluetas y contacto visibles; probar una versión con pico de alpha K alrededor de 70 % como punto de partida. Colores J/K distinguibles sin acumulación blanca opaca. |
| P0 | Revisar jerarquía del texto del autómata frente a destellos/coronas y ruptura. | Capturas comparativas donde la etiqueta no desaparezca durante los efectos. Las manos y el cuerpo mantienen una zona de aire visual limpia. |
| P1 | Revisar T con variante azul-violácea o azul profundo desaturado frente a guardia azul clara; preservar Q verde agua. | Dos capturas lado a lado: lectura inmediata de cada modo por color y forma, HUD nítido y sin cambios de reglas de tiempo. |
| P1 | Revisar la rotura del último bloqueo. | Fragmentos breves y reconocibles alrededor del escudo, sin cubrir las extremidades ni el indicador 0/2. Recuperación inequívoca de ambas cargas tras dos segundos al soltar G. |
| P2 | Evaluar los efectos en movimiento y escala real, no solo los recortes. | Clip isométrico continuo con remates, dos bloqueos, tercer pulso no absorbido, recarga, Q y T. Comprobar expiración, estabilidad del encuadre, ausencia de parpadeo incómodo y contornos de píxel definidos. |
| P2 | Validar presupuesto WebGL 2. | Medición real de reposo y repetición de efectos en Chrome en una escena fija durante periodos equivalentes; informar versión, equipo, FPS/tiempo de frame y llamadas de dibujo cuando el monitor las exponga. No afirmar medición desde las láminas. |

**Estado de estas tareas:** revisión inicial, tabla de ocho firmas y auditoría de las capturas reales: entregadas por Gemini. Validación de movimiento y rendimiento real: pendiente. Archivo completo: `design/combate-boceto/revision-gemini-vfx.md`.

## Ajustes implementados después de la auditoría estática

El equipo implementó una reducción de opacidad de centros dorados y remates mixtos (72–78 %), diferenció T con un azul violáceo, aumentó la prioridad de dibujo y la altura de la etiqueta del autómata (0,16 m), y corrigió la captura G2 para mostrar la postura real de guardia. Estos son cambios reportados por el equipo de implementación tras el análisis. No constituyen una nueva aprobación visual de Gemini; queda comprobarlos en las capturas actualizadas, revisar la lectura de la ruptura y validar movimiento y rendimiento en navegador.
