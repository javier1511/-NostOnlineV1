# NostOnline — Santuario del Eclipse

Prototipo local Godot 4.7.2. Personaje original, modelo y clips Meshy existentes.

## Entrega actual — V10 Sync: Monje de Luna II

Luna II incorpora carga de energía desde las manos, brasa durante la preparación y descarga frontal de plasma violeta y dorado. Se preservan la animación Meshy de 7,2 s, el rumbo manual, el coste de 25 Alma, la entrega única de 30 Ritmo y la protección durante la canalización. La descarga es visual y no añade daño.

La revalidación independiente de Codex aprobó la entrega de Antigravity: 910 mediciones con física y animación automáticas a 30 y 60 FPS de simulación, sin desfases de anclaje superiores a 4 cm; regresiones orgánicas y de las 21 habilidades aprobadas. Calificación artística independiente: 8,8/10. [Vídeo de Luna II](design/animation-lab/luna-energy-v10-sync/Luna-II-energia.mp4) · [Auditoría QA-010](design/qa/codex/luna-v10-polish/QA_CODEX_LUNA_V10_SYNC.md).

## Movilidad Meshy — V9, conservada en V10

Cinco clases jugables, 18 criaturas humanoides y 28 animaciones Meshy en el catálogo. El paquete `Running.zip` aporta cinco clips retargeteados a 60 FPS; RunFast y Luna II se conservan sin duplicar sus fuentes. La movilidad incluye efectos orgánicos, estelas graduadas por velocidad y frenado automático.

- **Alt + WASD:** caminar. **WASD:** correr. **Ctrl + WASD:** RunFast en tierra. **Shift + WASD:** sprint. Suelta la dirección para frenar.
- **Espacio / F:** despegue y planeo. **Shift** en vuelo: sprint aéreo. **Ctrl** en vuelo: descender.
- **L:** laboratorio; selecciona una clase y pulsa **Usar Running.zip** para aplicar sus seis movimientos de movilidad sin cambiar habilidades, combos ni otras clases. **V:** asignaciones individuales. **U:** habilidades. **C:** cambiar clase.
- [Demostración real de la movilidad](design/animation-lab/meshy-mobility-v9/NostOnline-movilidad-v9.mp4), [entrega y pruebas V9](design/animation-lab/meshy-mobility-v9/ENTREGA_V9.md), [VFX V8](design/animation-lab/organic-vfx-v8/ENTREGA_V8.md).

Para desarrollar, importa `project.godot` en Godot 4.7.2. Los recursos nativos incluidos en el repositorio son suficientes para ejecutar el juego; Blender solo es necesario para editar o generar nuevas animaciones/mallas. Para exportar en Windows usa `python build-tools/build_windows.py --output luna-energy-v10-sync` (requiere el ejecutable y las plantillas de exportación de Godot; ver el script). Los EXE y ZIP de distribución se mantienen fuera de Git.

## Ejecutable Windows — versión principal

[**NostOnline.exe**](windows_build/NostOnline.exe) es la versión autónoma Windows x64: empaqueta el juego, permite iniciarlo sin el editor de Godot y utiliza Forward+ de manera predeterminada. [Paquete portátil ZIP](windows_build/NostOnline-Windows-x64.zip). Si el equipo no admite el renderizador avanzado, usa `windows_build/JugarCompatible.cmd`.

- **F9:** calidad Ligero, Equilibrado o Alto con preferencias guardadas.
- **F8:** contador FPS y resolución efectiva.
- **F11:** pantalla completa / ventana.
- **L / V / C:** catálogo, asignaciones, clases.
- Para generar una versión nueva, ejecutar `BuildWindows.cmd`. Para trabajar directamente en el proyecto, abrir `project.godot`.

Se retiró el destino web y el servidor de navegador. Los antiguos archivos se conservan únicamente en `design/archive/web-retired-2026-11-29/` como respaldo. No son un destino activo. [Detalles técnicos del escritorio](design/animation-lab/native-desktop/README.md).

## Renovación visual Santuario Astral V2

Cinco modelos creados y exportados desde Blender, 34 decoraciones refinadas y tres Ecos Astrales nuevos, materiales PBR propios a 2048×2048, iluminación local y ajustes de QA-001. [Comparación real y documentación](design/animation-lab/astral-sanctuary-v2/README.md). La compilación principal y el ZIP ya contienen este piloto; la versión anterior está preservada en `windows_build/qa001/`.

## Dirección artística actual — 3D estilizado

La presentación jugable y el laboratorio utilizan exclusivamente 3D a resolución nativa (hasta 2560×1440 en calidad Alta). Se retiraron el filtro pixelado, el selector de estilo y los accesos F4/P. Los archivos anteriores se mantienen solo como referencia técnica de comparación. Personajes originales, mapas normales, luz suave, sombras de contacto, piedra continua y decoración volumétrica. Los ecos, el Inmutable y los 18 integrantes del bestiario se muestran con geometría 3D; los modelos nuevos del bestiario son provisionales low-poly.

Se mantuvieron cámara isométrica, reglas, clases, biblioteca y asignaciones. [Pruebas y video de la renovación 3D](design/animation-lab/isometric-pilot/README.md).

## Animaciones Meshy por clase (historial anterior a V9)

**V** abre las asignaciones: cinco clases activas, trece acciones compatibles y exclusivamente clips descargados de Meshy. **Vista previa** abre el laboratorio; **Aplicar y guardar** vincula la animación al personaje elegido. **Esc** vuelve al juego y **C** cambia de clase. Las preferencias se guardan por clase, y se conserva un respaldo exacto de cualquier asignación antigua que ya no sea compatible antes de volver a guardar.

La carrera predeterminada de WASD emplea el movimiento natural de Meshy; Shift usa el RunFast proporcionado por el usuario. Los dos son reasignables. **J** ejecuta Combo 1-2 y **K** el combo de patadas; `J/K` y cierre de cadena admiten ambos clips completos. Habilidades y mecánicas existentes se conservan, pero las poses sin equivalente Meshy no aparecen como animaciones elegibles.

## Laboratorio de animación (historial anterior a V9)

- Pulsa **L** en el juego. Hay 22 fuentes Meshy: reposo y giros, tierra, vuelo/planeo y combos. Los controles rápidos muestran las nuevas animaciones directamente.
- Puedes buscar, cambiar personaje, revisar cámara y velocidad, avanzar fotograma a fotograma y comparar A/B. Los movimientos sin acción equivalente aparecen solo como vista previa, sin asignarlos incorrectamente a un estado.
- [Procedencia de clips, migración y QA del nuevo catálogo](design/animation-lab/meshy-catalogue-qa/README.md).
- Los candidatos sintéticos anteriores quedaron fuera del catálogo activo (también en Avanzado). Sus archivos y la documentación histórica siguen archivados; no se borraron recursos.

## Ejecutar
- Abre `windows_build/NostOnline.exe` para jugar; abre `project.godot` en Godot para desarrollo.
- Consulta los controles de V9 al inicio de este documento. 1, 2, 3 son alias de las habilidades 4, 5, 6. R: reiniciar.
- Reúne las tres esencias del santuario para obtener XP, niveles y un punto Job de prueba.

## Alcance
Escenario de prueba, cámara ortográfica, locomoción, reposo, energía y demostraciones visuales de los supers. La simulación de habilidades, árbol completo, animaciones originales de poderes, enemigos y multijugador están pendientes. No se han utilizado créditos Meshy adicionales en esta fase.

## Regla del mundo: Inmutables
Un Inmutable invulnerable por cada mapa exterior, dungeon y zona de pruebas; ninguno en ciudades. No se puede derrotar ni obtener recompensa por vencerlo. El marcador flotante del santuario es temporal; aspecto, historia, comportamiento y animaciones se definirán más adelante. La regla está centralizada en world_rules.gd para futuros mapas.

## Movilidad
Shift activa carrera veloz; Espacio o F desde tierra inicia un solo salto de 1.35 m. Desde v9, el planeo desciende automáticamente y aterriza sin pulsar teclas, sin consumo de energía. WASD cambia el rumbo; Shift acelera horizontalmente sin subir, Ctrl aumenta el descenso y F permite interrumpir el planeo. Las animaciones de carrera y planeo son independientes.

## Movilidad — primera generación Meshy
Siete clips Meshy generados y retargeteados al rig existente. GLB compuesto en assets/characters/eclipse-monk/locomotion/monk_mobility.glb; originales y FBX a 60 FPS en assets/characters/eclipse-monk/mobility. Se corrigió el desplazamiento horizontal de la pelvis en la composición. Evidencia: review_mobility/contact-sheet.jpg. Coste: 70 créditos de generación + 21 de retargeting = 91. Pruebas automáticas de estados completadas; revisión continua de loops y ajuste de pies todavía pendiente.

## Movilidad v2 (ajuste tras revisar ambas referencias)
- Carrera astral: ciclo corto refinado, torso inclinado y brazos hacia atrás, transición rápida desde caminar; la cadencia sigue el desplazamiento real. No se usan los antiguos ciclos largos como sprint activo.
- Vuelo: despegue y aterrizaje suavizados, planeo con piernas extendidas hacia atrás, postura estacionaria independiente y leve balanceo al girar. No consume energía ni tiene límite de tiempo o altura.
- Arena de prueba de 96 x 96 m con plataformas a 3, 7, 11 y 15 m; el personaje puede aterrizar en ellas. Se mantuvieron velocidades y teclas.
- Nuevos clips de runtime en mobility_style.gd, reutilizando el rig existente. Sin nuevos créditos Meshy.
- Validación: bucles con poses inicial/final equivalentes, sprint continuo y aterrizaje automático a 15 m comprobados. Video de revisión: review_mobility_v2/movilidad-v2.mp4; capturas por ángulo: review_mobility_v2/poses. El bloqueo preciso de pies sigue siendo un criterio de pulido posterior.

## Revision arcade + movilidad v4
Render de 640 x 360 escalado nearest, sombreado toon, cuantizacion y bordes, UI nativa. Seis clips Meshy nuevos adaptados al rig existente, combinados con las poses refinadas para evitar giros bruscos y desplazamiento raiz. Coste: 60 + 18 = 78 creditos. Prueba nativa realizada; exportacion web pendiente.

## Movilidad y estilo arcade v5 (revisión tras volver a ver ambas grabaciones)
- Impulso único de 1.35 m respecto a la superficie de despegue. Mantener Espacio/Shift y reactivar el planeo en mitad de la caída no permite acumular altura. Ctrl reduce altura y finaliza el planeo al tocar suelo.
- Los ciclos activos de carrera normal y astral utilizan los clips Meshy existentes con cadencia ajustada. Las poses aéreas se articularon en el esqueleto existente, con brazos abiertos, piernas asimétricas, sin pedaleo ni inversión; transición de aterrizaje y cadencia suave.
- Art direction: contorno de geometría, rampa de cuatro tonos del personaje y textura original de piedra y follaje; píxeles nítidos de 640x360 escalados en múltiplos enteros, cámara alineada a rejilla de píxel, interfaz a resolución nativa. Los cristales de esencia siguen siendo recogibles.
- Plataformas de práctica a 0.75 / 1.50 / 2.25 / 3.0 m para saltos sucesivos desde superficies, no ascenso ilimitado en un único planeo. La distribución es provisional para pruebas, no un mapa final.
- Test `--self-test`: ciclos sin discontinuidad de pose, límite de altura bajo entradas repetidas, aceleración horizontal, reenganche sin ascenso, Ctrl y aterrizaje en plataforma. Render real a 30 FPS en `review_mobility_v5/movilidad-arcade-v5.mp4`; altura máxima registrada 1.35m, aterrizaje a 0.75m. Sin créditos Meshy nuevos. Exportación web aún no verificada.

## Revisión de movimiento v6 — continuidad, impulso y estelas articuladas
- Comparación con ambas grabaciones aportadas: se identificaron el salto desde carrera con impulso conservado, el planeo abierto con giro, el gesto breve de propulsión y el retorno directo a locomoción. La cámara de la referencia es de seguimiento en tercera persona; NostOnline conserva su propia cámara isométrica.
- Salto de un solo impulso a 1.35 m con breve anticipación y curva de desaceleración vertical; conserva la velocidad horizontal al despegar. No hay nuevo ascenso con Shift ni Espacio. Al soltar la dirección, el planeo conserva inercia y frena de forma gradual.
- Clips originales adicionales: `style/takeoff_run`, `style/boost_entry`, `style/boost_exit`, `style/land_run`. Los giros tienen balanceo progresivo; el aterrizaje con desplazamiento termina en carrera.
- Cuatro emisores esqueléticos en manos y pies, estelas individuales con desvanecimiento, partículas de impulso y cámara isométrica algo más próxima (35 grados de elevación).
- Render reproducible en `review_traversal_v6.gd`; video `review_mobility_v6/movilidad-arcade-v6.mp4`. Pruebas automatizadas comprueban altura, conservación de velocidad, transiciones y cuatro emisores. Sin créditos adicionales de Meshy.

## Movilidad v7 — revisión de las observaciones de Gemini
- Despegue continuo con curva suave de altura y conservación de los 12 m/s de carrera, tope de 1.35 m. Sin ascenso adicional ni gasto de energía durante el planeo.
- Planeo de silueta abierta, propulsión compacta con mayor inclinación y aceleración a 15 m/s; cuatro estelas articuladas con longitud, intensidad y color dependientes del movimiento. Se eliminaron los aros flotantes de las plataformas.
- Preparación de apoyo antes del contacto mediante `style/land_prepare`, flexión y recuperación de carrera. `review_traversal_v7.gd` verifica el despegue, el límite de altura, la propulsión y el aterrizaje. Video: `review_mobility_v7/movilidad-arcade-v7.mp4`.

## Combos cuerpo a cuerpo v2 — Instante detenido
- `J`: golpe rápido; `K`: remate. `J → J → J` y `J → J → K` son cadenas de contacto arcade en tierra con poses originales diferenciadas, acercamiento limitado, destellos localizados y pausas breves de impacto. No se dispara energía a distancia.
- `T`: Instante detenido. Consume 60 puntos de Ritmo, congela el entorno durante 2.4 segundos y tiene 9 segundos de recarga. El Monje conserva el control; solo los contactos confirmados recargan Ritmo y producen hitstop.
- Tres autómatas humanoides de entrenamiento provisionales muestran reacción visual y se reconstruyen tras agotarse su integridad. No tienen IA enemiga ni afectan la progresión. El Inmutable conserva su invulnerabilidad.
- `review_combo.gd` comprueba ambas cadenas, siete contactos, un fallo fuera de alcance, los estados de animación, la pausa temporal, el control del Monje y la reconstrucción del autómata. Video: `review_combo/combos-cuerpo-a-cuerpo.mp4`. No se generaron clips de pago adicionales.

## Navegador / movilidad v8
- Exportación Web de Godot 4.7.2 Compatibility, monohilo. Solo recursos necesarios; biblioteca `ground_actions.res` de 39 KB para reutilizar los clips de carrera y marcha sin incluir dos modelos completos redundantes. PCK de 27.9 MB en vez de 82.8 MB; WASM de 39.5 MB. `JugarWeb.ps1` permite regenerar y servir la compilación en `http://127.0.0.1:8765/index.html`.
- Gemini autenticado mediante clave local cifrada de Windows (fuera del proyecto); revisión de referencias y prototipo en `review_mobility_v7/revision-gemini.md`. No se incorporan secretos al cliente Web.
- Pose de planeo con brazos orientados hacia atrás y piernas asimétricas; propulsión claramente inclinada y transición suavizada, sin ascenso adicional. Prueba `review_traversal_v8.gd`, video `review_mobility_v8/movilidad-arcade-v8.mp4`. Se mantienen controles y lógica de combate.
- Banco editable de Blender: `design/animation-workbench/monje-movilidad.blend` (24 huesos, clips originales existentes). La sustitución por nuevos clips profesionales de Blender/Mixamo aún está pendiente.
- Validación: exportación exitosa y servidor HTTP local. La comprobación visual en Chrome no se completó porque el control del navegador no recibió aprobación; queda pendiente la prueba de rendimiento y compatibilidad visual real.

## Movilidad v9 — planeo automático
- Planeo normal objetivo 5.5 m/s; descenso natural 0.22 m/s, propulsión 15 m/s con descenso de 0.30 m/s. El impulso inicial conserva los 12 m/s de carrera. El vuelo sin movimiento termina también en aterrizaje; nunca se añade altura.
- Brazos abiertos en diagonal hacia atrás, pies orientados hacia atrás, inclinación y balanceo en giros; preparación de aterrizaje sincronizada con el descenso. Tras contacto vuelve a correr o reposo según entrada.
- Estelas y partículas adicionales de velocidad: verde menta cerca del suelo para sprint, blanco azulado y violeta para propulsión aérea.
- Pruebas: `review_traversal_v9.gd`, descenso y aterrizaje sin Ctrl, velocidad normal de 5.5 m/s, propulsión de 15 m/s, altura máxima de 1.35 m y combos sin regresiones. Video `review_mobility_v9/planeo-automatico-v9.mp4`; compilación Web actualizada.

## Movilidad v10 — carrera astral más inclinada
Revisión de los fotogramas de las dos capturas originales: la carrera rápida se distingue por torso adelantado y brazos extendidos hacia atrás. Se aumentó la inclinación adicional de `Spine02` de 14 a 34 grados, se ajustaron brazos y se conservaron las zancadas de origen, el apoyo de pies y la velocidad de 12 m/s. El planeo automático v9 no cambia. Prueba de recorrido completa y exportación web actualizadas. Video: `review_mobility_v10/carrera-inclinada-v10.mp4`.

## Movilidad v12 — líneas y chispas de velocidad
Tras revisar la captura 11-49-16 (1:32–1:43), se añadieron trazos finos de viento independientes de las estelas de manos/pies, chispas luminosas y dispersión lateral. Intensidad vinculada a sprint e impulso aéreo; el planeo normal mantiene trazos más cortos. Se conservan las posturas y velocidades de v11 y el descenso automático. `review_traversal_v12.gd` verifica los efectos en ambos estados rápidos y su desaparición al reposar. Video: `review_mobility_v12/lineas-y-chispas-v12.mp4`. Exportación Web actualizada.

## Combate — guardia de dos bloqueos
- J golpe suave; K golpe fuerte. La diferencia se refleja en tiempo y potencia del combo (10–18 frente a 18–28 según fase). Se conserva T y el tiempo detenido.
- Mantener G activa guardia en tierra; dos contactos como máximo, luego se agota. Soltar G durante dos segundos repone las dos cargas. Atacar requiere soltar la guardia. El HUD muestra cargas y estado.
- Los autómatas provisionales emiten pulsos de ensayo cercanos con aviso; cada pulso sin guardia resta ocho puntos de vida (mínimo 1 en el entorno de ensayo). No avanzan durante el tiempo detenido.
- QA: `review_guard.gd` verifica dos bloqueos sin pérdida de vida, tercero no bloqueado, recarga tras soltar y nuevo bloqueo. `review_combo.gd` sigue pasando. Video: `review_guard/bloqueo-doble.mp4`; exportación Web actualizada.

## Combate — cadenas suaves/fuertes y foco temporal
- Referencias aportadas: se revisaron muestras de las tres grabaciones. En Sifu destacan los cambios de ritmo, continuidad y reacción visual; en Enter the Matrix se aprecia el indicador FOCUS, contraste cromático y énfasis cinematográfico. El encuentro del agente aporta dirección visual para el futuro Inmutable, sin modificarlo en esta fase. No se reproduce coreografía ni recursos de los juegos.
- JJJ: cadena suave; KKK: tres etapas fuertes con poses diferentes; JJK y otras combinaciones mixtas. Se admiten tres pulsaciones rápidas mediante un búfer limitado a las etapas restantes. El HUD muestra la secuencia.
- G: dos bloqueos, recarga completa tras soltar G durante 2 s. Q: Foco temporal durante 4 s, el entorno avanza a 28% del ritmo normal y el personaje conserva sus controles; consume 30 de Ritmo, recarga de 8 s. T: detención total de 2.4 s, coste 60, recarga de 9 s. Ambos modos temporales son excluyentes.
- FX: tinte verde agua, rayos periféricos procedurales, acercamiento de cámara, partículas más lentas para Q; tinte azul y sello radial para T. Sin escena cinematográfica pregrabada, con geometría de bajo coste y shader compatible con Web.
- QA: `review_temporal.gd` verifica KKK/JJJ con pulsaciones consecutivas, ritmo temporal 28%, detención completa y restauración. `review_combo.gd` y `review_guard.gd` verifican contactos y guardia. Video `review_temporal/combos-y-foco-temporal.mp4`. Los modelos y clips siguen siendo provisionales.

## Combate — modo experimental Blender/Meshy
- Se exportaron las animaciones originales a Blender, se evaluaron dos revisiones de pulido (no aprobaron la lectura visual), y se importaron cinco recursos del catalogo de Meshy adaptados al mismo rig por 15 creditos. Blender produjo nueve acciones candidatas de 60 FPS, con desplazamiento horizontal de raiz eliminado y pose de transicion compartida. Banco editable: `design/combate-boceto/monje-catalogo-etapas-v2.blend`.
- Godot carga `catalog_stage_actions.res` (aprox. 179 KB) sobre el modelo original: seis etapas J/K y tres de guardia. No se incorpora otro modelo al paquete web. Modo experimental activado por defecto; F2 alterna el modo anterior cuando el personaje no esta ejecutando acciones o guardia. El HUD identifica el modo.
- Se verificaron ocho secuencias, 24 contactos, dos reacciones de bloqueo, los modos temporales, el selector F2 y la movilidad. Se conserva la regla de dos cargas. Sigue pendiente el pulido de manos (rig de 24 huesos sin dedos) y ajuste visual de algunos contactos; no es una animacion profesional terminada.
- Videos: `review_candidate_combat/combate-blender-meshy.mp4` y `review_guard/bloqueos-blender.mp4`. Exportacion Web actualizada y paquete verificado con Godot. No se completo validacion visual automatica en Chrome.

## Combate — corrección visual de manos
- El modelo original tenía 24 huesos y ninguno individual para los dedos, aunque la malla sí contiene geometría de manos. Se creó en Blender la clave de forma reversible `CombatClosed`, con 1,729 vértices de manos modificados y sin alterar muñecas, material, esqueleto ni los 19 recursos de animación originales.
- El GLB versionado `monk_mobility_hands_v1.glb` conserva el binario original y añade únicamente la deformación de posición y normales. Godot activa la forma durante acciones J/K y guardia, también en el modo anterior F2, y la desactiva en reposo, carrera, planeo y gesto temporal. La geometría sigue siendo low-poly; no se añadieron huesos de dedos en esta revisión.
- QA: `review_combat_hands.gd` valida forma abierta/cerrada en ambos modos; las ocho cadenas, guardia doble, efectos temporales y movilidad siguen aprobados. Comparativa capturada en Godot: `review_combat_hands/comparacion-manos.png`. Archivo editable: `design/combate-boceto/hands-fix/monje-combat-closed.blend`. Sin créditos Meshy adicionales.

## Combate - efectos arcade de los bocetos
- J: destellos cian y estelas de contacto; K: destellos dorados, particulas y anillos mas visibles. Cada secuencia de tres acciones tiene un remate visual propio: JJJ Eco triple, JJK Eclipse ascendente, JKJ Contraeco, JKK Doble resonancia, KJJ Oleada ligera, KJK Ritmo quebrado, KKJ Ruptura y eco, KKK Eclipse triple.
- JJJ y KKJ incluyen ecos de silueta del Monje original, capturados en Blender en ocho direcciones isometricas. Se limitan a tres sprites activos de 128x128, sin duplicar el rig ni crear nuevas entidades de juego.
- G: barrera azul de dos cargas, destello de bloqueo, fragmentacion cuando se agota y destello de recarga tras soltar G dos segundos. Q: sello y tinte verde; T: reloj radial y tinte azul-violeta para distinguirlo de la guardia. Se conservan los controles y duraciones existentes.
- FX procedurales y sprites compatibles con el render Compatibility; limites de particulas y efectos simultaneos definidos en el codigo. No se modificaron los contactos virtuales, los valores de juego ni la movilidad.
- QA: review_combat_vfx.gd valida 24 eventos de contacto, ocho firmas, ecos, guardia y sellos temporales. Capturas reales: review_combat_vfx/ocho-remates.png y review_combat_vfx/guardia-y-tiempo.png. Las pruebas de movilidad, manos, combos, guardia y tiempo tambien pasaron.
- Ajustes tras revision visual de Gemini: destello dorado con opacidad reducida al 72%, adornos mixtos al 78%, reloj azul-violeta, etiqueta de automata mas alta y prioridad de render.
- Revision externa y encargos de arte: TAREAS_GEMINI_COMBATE_VFX.md y design/combate-boceto/revision-gemini-vfx.md.

## Actualizacion de animacion y presentacion - AccuRIG / Cascadeur
- AccuRIG 2.1.1: se importo la malla original y se completo el rig corporal, cinco dedos por mano, calibracion y exportacion de personaje a FBX. Se guardo su INI y el FBX local en design/combate-boceto/rig-v2. El reemplazo integral de AccuRIG generaba cambios en la malla y nombres de huesos incompatibles con las animaciones originales; por eso se uso una variante hibrida AccuRIG + Blender.
- En el juego, monk_mobility_digits_v2.glb conserva el modelo, materiales y las 19 animaciones originales, con 54 huesos (24 originales + 30 articulaciones digitales). Los gestos relajados, de planeo y astrales tienen expresion adicional; durante CombatClosed todos los dedos se dejan en su postura neutra para evitar doble deformacion. El modelo anterior sigue disponible como respaldo. Pruebas independientes: 1368 poses de huesos originales identicas, diferencia maxima de malla 2.90 micrometros con dedos neutros; las geometrias de dedos de origen aun presentan puentes si se gesticulan de manera extrema.
- Cascadeur 2026.3 Indie: el programa reconocio el esqueleto base y genero QuickRig/AutoPosing. Archivos editables: design/cascadeur-mobility/monje-cascadeur-rig.casc y monje-cascadeur-despegue.casc (importacion FBX confirmada). El pulido numerico se realizo en Blender y se integro directamente en Godot, no se empleo simulacion AutoPhysics para generar las curvas.
- Cuatro transiciones de movilidad mejoradas, manteniendo duracion y extremos: entrada y salida del impulso aereo, despegue y despegue en carrera. Godot registro una reduccion de los picos de desplazamiento del pie entre fotogramas de 34-52%. Altura maxima 1.35 m, impulso horizontal inicial 12 m/s y descenso automatico sin cambios.
- HUD con barras y estados reales, adaptado a 640 y 1280; ornamentacion propia del Santuario y etiqueta del Inmutable mas discreta. Se agruparon 576 baldosas en 36 zonas MultiMesh: llamadas de dibujo del encuadre medido bajaron 231 a 162 antes de renovar los automatas (medicion nativa Godot, no FPS de Chrome).
- Los automatas de entrenamiento se redisenaron como constructos originales de bronce, visor y gema turquesa. El cuerpo tiene dos superficies compartidas; conserva gem/halo, etiquetas, dimensiones nominales, estados y logica. El Inmutable no cambio de diseno.
- QA: 8 secuencias/24 contactos, guardia doble/recarga, Q/T, morph de manos, 30 articulaciones digitales durante gestos, ocho efectos de remate, recorrido v13 y HUD pasaron. Documentacion y evidencia: design/combate-boceto/rig-v2, design/cascadeur-mobility y design/presentacion-v2.

## Combos v3 - continuidad audiovisual
- Se revisaron los 3 videos de referencia entregados y capturas reales del juego. Se tomaron como referencia el ritmo audiovisual, la lectura de siluetas y la continuidad; no se reproducen coreografias, personajes ni recursos de Sifu/Matrix.
- Las ocho cadenas J/K conservan contactos y valores. El buffer se promociona atomicamente y la ventana de continuacion ahora es de 0.45 s. La pose se mantiene si el personaje espera inmovil una siguiente entrada; el desplazamiento y la guardia siguen disponibles conforme a las reglas anteriores. Cada contacto confirmado carga el ritmo una sola vez.
- combo_presentation.gd retimea las seis acciones y crea ocho variantes de remate con mezclas expresivas de la biblioteca fantastica propia y la biblioteca de animacion ya integrada. No cambia posiciones fisicas. Cada variante mantiene las poses de entrada y salida. El reloj de contacto del controlador fija el fotograma de acento durante la pausa visual; el cambio de animacion usa una mezcla real sin reiniciar el esqueleto. F2 conserva el modo comparativo.
- VFX v3: marcas tenues de anticipacion, destello breve de contacto, trazos localizados, ocho sellos y particulas de menor escala, sin llenar toda la silueta. La camara usa un acento de zoom breve sin temblores. Guardias y habilidades temporales intactas.
- Audio astral original: seis tonos y ocho finales melodicos (14 WAV, ~168 KB), tres voces limitadas; se reproducen solo al contacto confirmado. M activa o silencia sonido. No se reutilizan audios de referencia.
- QA: review_combo_clock.gd prueba las ocho cadenas a cinco pasos de tiempo; review_combo_presentation.gd prueba 24 eventos audiovisuales, sincronizacion, ocho variantes, entrada tardia, fallo y sonido; review_combo_variants.gd comprueba diferencias de las doce parejas de variantes de una misma familia en el acento, con extremos preservados. Tambien pasan pruebas de movilidad, manos, guardia, tiempo, VFX y HUD.
- Evidencia del juego real: review_combo_presentation/ocho-combos-v3.mp4 (captura de fotogramas de Godot con pista de audio original sincronizada desde los eventos) y review_combo_presentation/contactos-exactos.png. Auditoria: design/combate-boceto/revision-combos-av.md y design/combate-boceto/fx-v3.

## Combos v4 - ciclo de calidad externo
- Se entregaron a Gemini extractos representativos de los tres videos de referencia del usuario y la demostracion v3. Primera evaluacion: 5.5/10, no aprobada; revision mas capaz confirma oportunidades de mejora. Evaluaciones archivadas en design/combate-boceto/gemini-calidad.
- Pulido v4: reloj de pausas 67 ms/95 ms, retiming de 14 clips mediante cambio agregado de pose (del 4.8% al 47.2% menos cambio medio entre muestras), endpoints y acentos originales preservados. No se alteran valores de contacto, controles ni reglas.
- Camara de enfoque local ortografica: personaje aproximadamente 28.3% de la altura proyectada en prueba, sin recortar la pareja, manteniendo orientacion, salida suave y salvaguardas para vuelo/tiempo. Etiqueta del objetivo breve, ayuda atenuada durante cadena, casillas J/K activas/en cola/confirmadas/fallidas y barra de progreso; HUD verificado a 640 y 1280.
- Claridad visual: contorno sutil, menor contraste de las lineas de santuario durante foco, etiqueta periferica de Inmutable atenuada, nucleo de FX compacto, estelas/particulas localizadas, firma de suelo y ecos de opacidad reducida. Pool de 3 sprites de eco; pico de geometria de FX 1362 -> 1176 vertices en la revision aislada.
- Las ocho cadenas, 24 contactos AV, pausa, casos de fallo/cola, manos, guardia, Q/T, movilidad y UI pasaron las pruebas. Captura v4: review_combo_quality_v4/ocho-combos-v4.mp4. Se distinguen los cortes de las ocho muestras de una segunda captura continua de una sola escena.

- Dictamen externo V4: Gemini 3.6 Flash APROBADO, 8.0/10 en los seis ejes (continuidad, sincronia, silueta, identidad, camara/HUD, cohesion). Revision real con tres extractos de referencia, demostracion de ocho cadenas, video continuo de 15 s y laminas de contacto. Informe: design/combate-boceto/gemini-calidad/gemini-v4.md. Pendientes menores no bloqueantes: contraste de marcas de suelo, transicion cromatica Q y margen de etiqueta Inmutable. Se conserva la compilacion revisada.

## Carrera astral y apoyos de pies

- WASD mueve al Monje y Shift activa la carrera hasta 12 m/s. La secuencia distingue salida desde reposo, impulso desde el trote, giro con apoyo exterior, salida del sprint y frenado fuerte con un paso de recuperación.
- Las puntas se estabilizan durante el apoyo y continúan fijas al entrar en reposo. Los puntos de talón y punta medidos en la malla guían el contacto vertical y la posición del polvo. En curva, cadera y torso se inclinan hacia el interior mientras el personaje se orienta hacia su trayectoria.
- La prueba `review_sprint.gd` registra el movimiento de los apoyos y la orientación. Las tomas de juego, de perfil y con cámara fija sobre el suelo están en `review_sprint/`. `Capturar.ps1` reproduce esas tomas con Godot y FFmpeg.
- Gemini recibió cuatro referencias de Blade & Soul sin audio y revisó las tomas del Monje. Los informes y manifiestos están en `review_sprint/gemini-*.md` y `review_sprint/gemini-*.json`.
- La mejor nota global confirmada fue 9.2/10 de Gemini 3.8 Flash en v13 y v16. La compilación actual corresponde a v19, que recibió 7.2/10 de Gemini 3.6 Flash. La revisión comparable con Gemini 3.8 Flash quedó pendiente por la cuota diaria del proveedor.

## Demo de las Almas

El selector C permite cambiar entre las ocho clases originales en reposo, conservando el estado de la partida. La energía se muestra como Alma. Eco Eterno es un autómata de práctica inmortal que registra contactos sin reconstrucción. Las clases comparten temporalmente el rig y el controlador existentes; no tienen aún modelos, vestuario ni habilidades individuales. Las propuestas A/B de ocho vestuarios, seis posturas de canalización y 18 monstruos se encuentran en [design/demo-almas/README.md](design/demo-almas/README.md). El procedimiento de revisión incluye `review_demo_classes.gd`, las pruebas de regresión de combate y la exportación Web.

### Vestuarios B, Comunión D y monstruos inmortales

C abre el selector B con las ocho miniaturas. B permite practicar con el siguiente de los 18 monstruos del catálogo inmortal: conserva vida y muestra contactos acumulados. En el Monje, 1/2/3 activa un gesto D con aura astral de preparación antes del efecto visual existente. Los mantos y tintes son adelantos sobre el rig compartido; los monstruos son sprites 2.5D de las imágenes aprobadas, no modelos ni animaciones independientes. Consultar design/demo-almas/README.md.

## Demo Almas B — modelos independientes y locomoción

Las cuatro clases de la lámina original `classes_b.png` (Impulso, Espectro, Arcanista, Centinela) tienen modelos 3D propios a partir de la imagen aprobada y se animan con el rig de juego. El Monje conserva el diseño existente y recibe la postura D. Los 21 objetivos del demo (18 monstruos y 3 ecos) son inmortales. Controles: C selector, B cambia monstruo, F3 Running Arc, Shift carrera original rápida, Z vista detalle, F4 estabilidad de píxeles. Consultar [control de calidad y evidencia](design/demo-almas/QUALITY-TRACK.md).
