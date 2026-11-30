# Revisión del sistema de efectos orgánicos V8

## Evidencia
- Godot 4.7.2, Vulkan Forward+ y OpenGL Compatibility con GeForce RTX 4070 Laptop; ambas ejecuciones sin errores. 28 imágenes reales en cada renderer, con el modelo V7 de Monje retargeteado.
- Prueba reproducible `review_organic_fantasy_fx.gd`: 19 estados × 61 fases = 1159; 8 impactos × 61 fases = 488; Luna × 101 fases; 3 recuentos de protección, limpieza de mallas/superficies/partículas/luz al terminar. Total 1748 muestras de fase. No se evaluó FPS de juego completo aquí.
- `ocho-impactos-organicos.jpg`: 8 firmas de color/forma. `estados-de-energia-organica.jpg`: 9 estados y clímax Luna.

## Cambios de dirección de arte
- Eliminadas jaulas, diamantes repetidos, polígonos rígidos y coronas de producción. Filamentos con curvatura irregular, menor grosor en extremos y núcleo diferenciado, partículas texturizadas suaves, ondas de suelo procedural, destellos locales de breve duración.
- Guardia: membrana curva, transparencias suaves y dos indicadores discretos; la cuenta real de cargas no se altera.
- Q cian móvil frente a T violeta suspendido. Modos de clase: energía compacta, refracción baja, luna ascendente, flor cálida expansiva, aurora verde vertical, gravedad lila baja, nebulosa azul/violeta y portal dorado alto.
- Luna: `billboard_keep_scale = true` (corrección de QA), 24 motas en vez de 38 de escala estable, flare y luz moderados lejos del rostro, acumulación/estallido/disipación sin corona geométrica.
- Dos batches reutilizables: hasta 38 chispas y 16 neblinas; una malla de filamentos, superficie de suelo y membrana opcional. Sin nueva mecánica ni posprocesado global.

## Limitaciones
Estudio visual fijo, no animación completa de cada habilidad; revisar los clips reales de Luna y el juego en otra prueba. La revisión externa Gemini/Antigravity queda separada de estas mediciones locales. No implica aprobación estética final del usuario.
