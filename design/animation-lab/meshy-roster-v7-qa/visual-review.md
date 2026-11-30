# V7 — revisión visual independiente por candidato

Las capturas son del juego en ejecución, no renders de concepto. Se comparan con la previsualización entregada por Meshy y con el arte objetivo. Un aprobado técnico no implica identidad artística idéntica a la imagen original.

## Monje del Eclipse (candidato)

- Forward+ nativo: **PASS** de rig, skin, movilidad y ambas acciones J/K. 62 articulaciones (15 dedos por mano), 126148 vértices, 198887 triángulos, sin pesos inválidos. La huella de los tres mapas PBR coincide exactamente con la descarga de Meshy (albedo y normal 4096 × 4096; metálico/rugosidad 2048 × 2048).
- Pies: reposo y aterrizaje sin penetración del suelo; muestras de carrera y ambos combos muestran apoyo, y las acciones aéreas conservan la altura. Las capturas muestran un gesto de puños identificable, sin articulaciones grotescas y con posición natural de miembros.
- Ropa: no se observó una explosión de superficies ni roturas importantes en las muestras de reposo, carrera, planeo y combate. Las mediciones de aristas >3× quedan por debajo de 0,4% en los fotogramas muestreados.
- **Fidelidad de diseño:** Meshy generó una interpretación más sencilla que la imagen de concepto: vestuario azul oscuro y negro con el cinturón naranja y símbolos celestiales, pero sin el manto asimétrico, hombreras ornamentadas ni largos tabardos del arte original. Su propia vista previa `../meshy-roster-v7-exports/previews/Monje_del_Eclipse.png` muestra esa misma simplificación. No se deben presentar los desaparecidos ornamentos como si se hubieran integrado; no es una pérdida causada por el procesamiento de texturas o por el rig local.
- Evidencias: `candidates/forward_plus_03_idle_front.png`, `_03_idle_rear.png`, `_03_glide.png`, `_03_light_072.png`; JSON `candidates/qa-forward_plus-3.json` y `qa-original-textures-Monje_del_Eclipse.json`.

## Impulso, Arcanista y Centinela (candidatos)

Los tres tienen 66 articulaciones (15 dedos mapeados por mano), entre 196803 y 198487 triángulos, y conservan los tres mapas PBR de Meshy exactamente. Las tres rutas del juego pasaron las pruebas completas sin errores de peso, postura, suelo, animaciones o impactos; las capturas nativas de manos, pies, torsión y prendas fueron revisadas ampliadas. Impulso y Arcanista ejecutan todo movimiento sin grandes deformaciones; para Arcanista mejora especialmente la respuesta del abrigo respecto al V6. Centinela mantiene la armadura coherente y la postura sin una malla de arma pegada a las manos.

Meshy ha simplificado prendas y accesorios de los conceptos: Impulso lleva casaca azul y pañuelo en lugar del conjunto de capas largo, Arcanista abrigo burdeos en vez de manto completo, Centinela armadura negra/bronce sin espada ni gran capa. El origen de estas diferencias está en los modelos generados, no en la exportación local de texturas. El aspecto nuevo es reconocible; no es una reproducción exacta de cada accesorio ilustrado.

## Espectro — diagnóstico del primer candidato

El primer GLB de Meshy contenía 99 articulaciones, las tres texturas PBR intactas y pasaba el umbral global de aristas (máx. 2,139% por encima de 3×). Sin embargo, la revisión ampliada detectó distorsiones localizadas de mangas/hombreras y pecho en reposo y al correr. El máximo local era 13,6× y, por ejemplo, una arista del pecho de 6,6 mm pasaba a 8,4 cm. La prueba de la postura A original mostró la ropa limpia: el defecto venía del rig. El equipo de integración confirmó ramas auxiliares de mangas erróneamente relacionadas con cabeza/cabello y un pivote de torso colocado hacia atrás en el pelo. Evidencia congelada en `candidates/espectro-before/`.

**Resultado final de la corrección:** el primer ajuste de jerarquía eliminó gran parte de los estiramientos de mangas y cabello. El segundo ajuste corrigió el pivote del torso conservando la postura A y toda la geometría y mapas originales. La prueba headless y Forward+ pasó sin errores/observaciones; las capturas ampliadas muestran ropa y torso coherentes, sin las placas desproporcionadamente estiradas del primer candidato. En reposo no hay aristas muestreadas >3×, al correr solo 0,079% (1 arista), y sprint 0%. Se conserva el rig de 99 huesos y todos los dedos, 198436 triángulos y 3/3 mapas PBR exactos. Aprobado para activar la clase. Las capturas finales de Espectro están en `candidates/forward_plus_05_*.png`.

## Pase final de las rutas del juego (sin overrides)

`qa-headless.json` verifica los cinco GLB activos realmente seleccionables y sus propios retratos, con el controlador normal del juego. Los cinco pasaron 0 errores y 0 observaciones automáticas, todos los dedos mapeados (15 por mano), todos los clips de locomoción y ambos combos con 5 y 3 contactos reales respectivamente. Se conservaron los perfiles del jugador sin cambios.

| Clase | Huesos | Triángulos | Máxima fracción de aristas >3× | Suela mínima medida en tierra |
|---|---:|---:|---:|---:|
| Monje del Eclipse | 62 | 198887 | 0,397% | −2,2 mm |
| Impulso | 66 | 198304 | 0,238% | 0,1 mm |
| Espectro | 99 | 198436 | 0,396% | 3,0 mm |
| Arcanista | 66 | 196803 | 0,079% | 4,8 mm |
| Centinela | 66 | 198487 | 0,159% | 5,0 mm |

La auditoría de contenedores `qa-original-textures.json` confirmó **15 de 15 mapas PBR idénticos byte por byte** a los cinco GLB descargados de Meshy y sin pérdida de triángulos. Los resultados no dependen de asumir que el nombre de un archivo corresponde al modelo correcto; se compara la escena visible y el contenido de los archivos. La leve penetración de 2,2 mm de una muestra del Monje queda dentro de la tolerancia de suelo del juego. Los modelos no son una simulación continua de tela: el cabello/prendas siguen el rig de Meshy y las poses muestreadas; no se afirma ausencia de toda posible intersección entre mallas.

`playable/qa.json` registra también **20 habilidades reales** (las cuatro de cada clase), la barra de habilidades, el bono de movimiento, el cambio por selector, el laboratorio L, asignaciones de clips y persistencia en perfiles desechables. La última galería nativa de producción `qa-gallery-forward_plus.json` pasó las cinco clases sin errores. `forward_plus_00_selector.png` muestra el menú definitivo con sus cinco retratos nuevos y `galeria-modelos-integrados.jpg` presenta las cinco apariencias 3D reales seleccionadas en juego. No quedaron procesos Godot propios en ejecución tras completar la galería.
