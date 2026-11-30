# Bestiario Meshy V7 — importación local de los 18 humanoides

Este módulo permite registrar sustituciones del bestiario de forma gradual. Solo se activan los índices de `MESHY_APPROVED` en `isometric_bestiary.gd`, después de verificar cada modelo auténtico de Meshy. Los originales de alta calidad se conservan aparte del juego.

## Importación

1. Descargar el GLB **texturizado**, con mapa de normales y metálico/rugosidad cuando esos mapas estén presentes en Meshy, y el rig humanoide. Evitar la vista previa gris. Conservar el original sin modificaciones.
2. Por cada GLB: `blender -b --python build-tools/prepare_meshy_monster_model.py -- --index 6 --input ruta_del_modelo.glb`.
3. El conversor produce un GLB independiente y un informe JSON. Normaliza nombres de huesos, valida influencias y pesos de piel y limita la copia a 45.000 triángulos y texturas de hasta 2.048 píxeles por dimensión. No exporta las animaciones repetidas en cada archivo; se toma el movimiento del banco común. Conserva los canales PBR presentes y, si no es necesario reducir las texturas, intenta conservar exactamente las imágenes originales. No altera el GLB original.
4. Un fallo por rig significa que se debe revisar la malla y el esqueleto de origen. `--allow-static` sirve solo para una vista de inspección; no es una criatura lista para jugar. La transferencia local `--fallback-reference` es optativa y requiere inspección de poses y articulaciones. No usarla como aprobación automática de la calidad de un rig.
5. Godot importa los GLB con LOD automático, tangentes y mallas de sombra. Las texturas de cada criatura se conservan sin una segunda reinterpretación del material.

Para procesar todos los rigs descargados que todavía no tienen copia local, ejecutar `python build-tools/prepare_meshy_monster_batch.py`. Con suficiente RAM libre, usar `--jobs 2` o `--jobs 3`; se puede limitar el conjunto con `--indexes 5 6 7 8`. El lote no solicita modelos a Meshy, no sobrescribe archivos procesados y no cambia la lista de aprobación.

## Archivos y tamaños del catálogo

Carpeta de resultados: `assets/demo-almas/bestiary_models/roster_v7/`.

| Índice de importación | Criatura | Altura de juego (m) | GLB |
|---:|---|---:|---|
| 1 | Litóptero de Alba | 1.35 | `01_litoptero_de_alba.glb` |
| 2 | Zancudo de Brisa | 1.85 | `02_zancudo_de_brisa.glb` |
| 3 | Brote Caminante | 1.20 | `03_brote_caminante.glb` |
| 4 | Rescoldo Errante | 1.75 | `04_rescoldo_errante.glb` |
| 5 | Escarabajo de Coraza | 1.50 | `05_escarabajo_de_coraza.glb` |
| 6 | Autómata de Relojería | 2.20 | `06_automata_de_relojeria.glb` |
| 7 | Silfo de Resina | 1.40 | `07_silfo_de_resina.glb` |
| 8 | Mastín de Ceniza | 1.95 | `08_mastin_de_ceniza.glb` |
| 9 | Espora Nocturna | 1.65 | `09_espora_nocturna.glb` |
| 10 | Gólem de Mica | 2.45 | `10_golem_de_mica.glb` |
| 11 | Mantis de Pantano | 1.70 | `11_mantis_de_pantano.glb` |
| 12 | Centinela de Escarcha | 2.15 | `12_centinela_de_escarcha.glb` |
| 13 | Salamandra de Escoria | 1.80 | `13_salamandra_de_escoria.glb` |
| 14 | Espectro de Marea | 1.90 | `14_espectro_de_marea.glb` |
| 15 | Avispón de Cumbre | 1.60 | `15_avispon_de_cumbre.glb` |
| 16 | Arbolario de Esporas | 2.60 | `16_arbolario_de_esporas.glb` |
| 17 | Titán de Obsidiana | 2.70 | `17_titan_de_obsidiana.glb` |
| 18 | Coloso de Forja | 2.80 | `18_coloso_de_forja.glb` |

## Integración una vez verificados

`isometric_bestiary.gd` instancia un solo `MESHY_BESTIARY.Driver` y lo enlaza a la arena únicamente si hay modelos verificados. Por cada target aprobado, intenta `MESHY_BESTIARY.attach(t.body, i, height, driver)`; `i` es el índice **cero**-basado existente. El resultado válido contiene `binding.home` (reemplaza el modelo visual de la fila) y el `binding` (conservarlo en la fila). Las filas sin resultado mantienen el modelo anterior.

El `home` ya tiene la altura correcta. Conservar la visibilidad del sistema original; en `sync()` usar `row.binding.advance(row.target.clock)` solo cuando la criatura esté visible. El cuerpo existente ya recibe el retroceso y escala del impacto; no aplicar además la altura o el pivote del sprite al nuevo modelo. El driver es compartido e invisible; el muestreo de poses se almacena a 20 Hz, sin 18 bancos ni 18 modelos fuente. Los módulos tienen movimiento de reposo y la capacidad de probar carrera, no alteran la IA de las dianas estáticas. No cambian nombre, HP, posición, ID, temporizadores, retroceso, pulsos, etiquetas ni colisiones.

Incluir `res://meshy_bestiary_v7.gd` y los GLB validados en el preset de exportación que usa recursos seleccionados. No exportar los informes ni las descargas originales.

## Confirmación técnica y visual

Después de importar en el editor, ejecutar con Godot:

```
godot --headless --path . --script res://build-tools/review_meshy_bestiary_v7.gd
```

El análisis comprueba los 18 resultados, que el banco compartido está disponible, que las poses finitas cambian, y que el contacto aproximado de la suela se mantiene a menos de 6 cm. Mide además miles de aristas de la piel para detectar estiramientos >3× o colapsos graves. Una ruta ausente, rig insuficiente, deformación grave o contacto fallido hacen fallar la revisión. Para verificar individualmente se puede usar `-- --index 6 --report "ruta-del-informe.json"`. El modo `-- --proxy` comprueba solamente el software con un personaje de prueba ya existente y **no** acredita que un nuevo modelo haya sido recibido o aprobado.

Para inspeccionar poses de Godot Forward+, ejecutar sin `--headless` y añadir `-- --index 6 --capture-dir "ruta-absoluta-a-capturas"`; se muestran reposo frontal, reposo de tres cuartos y carrera. El script conserva los materiales de origen. Añadir el índice aprobado solo después de revisar visualmente y de probar `review_isometric_bestiary.gd` con las 18 dianas presentes.

Después, inspeccionar los modelos reales desde frente, perfil y atrás, en la escena y bajo la cámara isométrica. Revisar manos, piernas, hombros, cadera, silueta y texturas en reposo y locomoción; el control automático no detecta todas las deformaciones. Confirmar el rendimiento con las 18 criaturas visibles. Los modelos actuales permanecen mientras no exista una sustitución verificada.
