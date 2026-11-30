# Bestiario Relojería Arcana — aprobación final de modelos

**18 de 18** criaturas de la colección V6 fueron generadas en Meshy, recibidas como GLB texturizado, riggeadas con el esqueleto humanoide de Meshy, optimizadas con Blender e integradas en el bestiario de NostOnline.

![Los 18 modelos reales en reposo de Godot Forward+](bestiario_18_idle_front.jpg)

## Evidencia

- [Las 18 criaturas en movimiento](bestiario_18_run_quarter.jpg): capturas nativas del mismo banco de locomoción compartido.
- [Autómata de Relojería en reposo](06_automata_de_relojeria_idle_front.png), [tres cuartos](06_automata_de_relojeria_idle_quarter.png) y [carrera](06_automata_de_relojeria_run_quarter.png).
- Escena original de arena de pruebas con las 18 dianas activas: [zona A](arena/bestiary_a.png), [zona B](arena/bestiary_b.png), [zona C](arena/bestiary_c.png). Estas imágenes muestran el banco de pruebas de arena sin su presentación final del mundo.
- [Auditoría independiente de las 18 fuentes, rigs y modelos locales](../monsters-source/sources-audit.json).
- [Recursos exactos para exportar](export-files.txt): 73 rutas en total, incluyendo 18 GLB optimizados, sus 54 texturas importadas y el script de bestiario.

## Calidad, rig y rendimiento

| Parámetro | Fuente Meshy | Copia local |
|---|---:|---:|
| Modelos de bestiario | 18 | 18 |
| Triángulos totales | 3.524.125 | 809.656 |
| Triángulos por criatura | 187.762–199.384 | 44.980–44.981 |
| Tamaño total de GLB | 821,3 MB | 392,0 MB |
| Canales PBR por modelo | Color, normales, metálico/rugosidad | Los tres conservados |
| Resolución de texturas | 4K color/normal, 2K metal/rugosidad | Máximo 2K |
| Modelo humanoide con skin | 18 rigs descargados por separado | 18 rigs nativos validados |

Las imágenes originales y los GLB de alta calidad permanecen separados, sin sobreescribirlos. La copia reducida tiene aproximadamente un 77% menos de triángulos y puede generar niveles de detalle en Godot.

Las pruebas dinámicas de todos los modelos examinaron más de 43.000 aristas de piel, posiciones finitas, cambios de pose, reposo y carrera. Las muestras de contacto de la suela quedaron a 0,0 m de separación del suelo; en Espora Nocturna y Coloso de Forja se detectó una arista de más de 3× de estiramiento de aproximadamente 2.411 examinadas por criatura (0,04%), sin deformación visible generalizada en las capturas. El análisis de poses complementa, no sustituye, la inspección visual.

## Integración

`isometric_bestiary.gd` contiene los 18 índices aprobados. Se mantiene un solo banco de animación oculto con caché de muestras compartidas a 20 Hz, preservando las dimensiones originales de 1,20 a 2,80 m. Las dianas usan reposo animado; el movimiento de carrera está disponible para pruebas y no modifica su IA estática original. Conservan los nombres, posiciones, salud, retroceso, entrenamiento, etiquetas, ID, físicas, pulsos y selección de modo visual.

Verificación completa de la escena: **PASS** bajo Godot 4.7.2 tanto headless como Forward+ (GeForce RTX 4070 Laptop). Se comprobaron 18 modelos únicos, modos reversibles, dianas, nombres y número de cuerpos de colisión sin cambios. La medición aislada de 90 actualizaciones del módulo visual dio 0,247–0,256 ms de promedio y 1,102–1,124 ms de pico; no representa los FPS totales del juego.

Registros de pose: [01](01_report.json), [02](02_report.json), [03](03_report.json), [04](04_report.json), [05–11](05_11_report.json) y [12–18](12_18_report.json).
