# NostOnline V9 — Paquete cinematográfico de movilidad

## Importación y presentación

Se inspeccionaron las siete animaciones del archivo `Running.zip`. Los FBX de RunFast y Luna II eran duplicados exactos de las fuentes integradas previamente (SHA-256); se conservaron sin duplicar texturas, mallas ni la habilidad. Las otras cinco tomas se adaptaron en Blender a 60 fps al esqueleto canónico de 54 huesos y empaquetaron como una biblioteca nativa de Godot.

| Movimiento | Recurso | Duración del clip jugable |
|---|---|---:|
| Stage Walk | `meshy_mobility/walk` | 1,217 s, bucle |
| Run | `meshy_mobility/run` | 0,867 s, bucle |
| RunFast | `style/runfast` | 0,867 s, bucle, ya existente |
| Sprint | `meshy_mobility/sprint` | 0,900 s, bucle |
| Detenerse | `meshy_mobility/stop` | 1,417 s, una reproducción |
| Planear | `meshy_mobility/glide` | 3,117 s, bucle |
| Luna II | `meshy_skill/monje_luna_2` | 7,200 s, ya existente |

Se extrajeron los ciclos útiles de las tomas largas de Meshy (que incluyen entradas, giros y poses no destinadas a un ciclo repetido). La trayectoria y velocidad horizontal pertenecen al juego, no a la posición mundial del FBX. Las cuatro animaciones cíclicas nuevas cierran exactamente; se verificaron 456 muestras y 162 pistas por clip, con suela mínima de 4 mm en el rig canónico para las animaciones terrestres. Las mediciones del rig canónico no garantizan ausencia total de deslizamiento en todos los avatares visibles, especialmente durante sprint a 12 m/s.

## Cómo probarlo

- `Alt + WASD`: caminar (1,3 m/s). `WASD`: correr (3,2 m/s).
- `Ctrl + WASD` en tierra: RunFast (6,8 m/s). `Shift + WASD`: sprint (hasta 12 m/s).
- Suelta la dirección: frenada automática con Detenerse cuando corresponde.
- `Espacio / F`: despegue y planeo. `Shift` durante el vuelo: sprint aéreo (15 m/s); `Ctrl` en aire desciende.
- `L`: laboratorio de animaciones; `C`: selección de personaje. Pulsa **Usar Running.zip** en el laboratorio para aplicar las seis animaciones de movilidad del paquete a la clase seleccionada, sin modificar combos, habilidades ni otras clases. Las asignaciones explícitas anteriores se conservan hasta que decidas cambiarlas.

## Revisión artística

La primera revisión de Gemini evaluó nueve capturas nativas de Forward+ y otorgó 6,4/10. Destacó sprint terrestre (8/10) y sprint aéreo (9/10), y detectó problemas de peso visual, postura erguida, frenada y rigidez en planeo. Tras ese informe se añadieron inclinación hacia delante en carrera (+10° de pecho) y sprint (+8°), contrapeso de hasta 21° al frenar, bank y oscilación asimétrica en planeo y ajustes de apoyo. Las nuevas estelas tienen interpolación cúbica, transparencia al origen y disolución orgánica, acentos cálidos y polvo/partículas según la velocidad.

Gemini evaluó también la segunda iteración: 6,5/10 global; carrera pasó de 5 a 7, planeo de 6 a 7, frenado de 4 a 5, sprint terrestre se mantuvo en 8. Aún detectó peso visual insuficiente y demasiada energía cerca de la silueta en sprint aéreo. Se aplicó una última corrección comprobada localmente: anclaje horizontal limitado a 6 cm exclusivamente en los apoyos estables de caminar/correr, frenada con 0,63 s de desaceleración dentro de una transición de 0,90 s, menor opacidad cerca de la silueta y filamentos aéreos 15 % más finos. Se conservan intensidad y longitud de las colas distantes. El último pulido no fue puntuado de nuevo para no malgastar la cuota. La limitación de calidad de contacto de las tomas fuente permanece; no se afirma una calidad AAA ni se inventa una nueva puntuación.

- [Revisión inicial Gemini](gemini-review-v1.md)
- [Segunda revisión Gemini](gemini-review-v2.md)
- [Manifiesto de fuentes, hashes y métricas](source-manifest.json)
- [Prueba de VFX finales](qa-mobility-fx-final.log)
- [Demostración final del gameplay](NostOnline-movilidad-v9.mp4) (277 fotogramas renderizados, 13,85 s, 20 fps)
- [Siete etapas de movilidad en partida](movimientos-en-partida.jpg) y [detalle](movimientos-detalle.jpg)
- [Registro de ruta final](gameplay-release-final.log)
- [Laboratorio de movilidad](lab-catalogue/04-laboratorio-sprint.png)
- Regresiones: [Luna II](qa-luna-regression.log) y [21 habilidades](qa-skills-regression.log) correctas.

## Verificación de entrega

- [Ruta de las cinco clases](qa-locomotion-ground.log): caminar, correr, RunFast, sprint, freno, planeo y sprint aéreo con perfil de prueba independiente. El freno baja de 11,68 m/s al soltar a 0 en ~0,65 s; la fase de animación llega a 1,0 a los 0,90 s. Prueba de 55 muestras estables por clase/movimiento de suelo: suelas visibles cercanas a 5 mm, pero no demuestra ausencia de deslizamiento horizontal.
- [Catálogo y laboratorio en Vulkan](qa-catalogue-forward-plus.log): 28 fuentes Meshy, 15 ranuras y cinco clases, aplicación del paquete por clase, preferencias preservadas, vista previa funcional.
- [Ejecutable final headless](release-headless.log), [Forward+](release-forward_plus.log) y [Compatibility](release-gl_compatibility.log): arranque con salida 0 sin errores de script o shader detectados. Se corrigió antes de la entrega una omisión del shader de partículas en la primera exportación y un tamaño transitorio del visor del laboratorio.
- Ejecutable y ZIP Windows x64 en `windows_build/meshy-mobility-v9/`, con manifiesto SHA-256 y controles actualizados. No se reemplazó V8 y no se hizo push.
