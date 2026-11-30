# QA-008 — Auditoría Independiente de `organic-vfx-v8` (Cierre `QA-007-LUNA` y `P1` Acotados de `QA-006`)

- **Fecha:** 2026-11-30
- **Rol:** Responsable Independiente de Calidad (`Antigravity QA`) · Implementación y exportación por `Codex`
- **Método:** auditoría estática de código/shaders, registros y telemetría real en GPU (`Forward+` y `Compatibility`), capturas de `design/animation-lab/organic-vfx-v8/` y verificación criptográfica del paquete final en `windows_build/organic-vfx-v8/`, **sin ejecutar Godot ni alterar producción o perfiles reales**.

---

## 1. Veredicto Global e Integridad del Paquete V8

**Veredicto de la iteración `organic-vfx-v8`: `PASS` para el alcance de cierre `QA-007-LUNA` y VFX Orgánicos (`0 P0`, `0 P1` nuevos en el alcance V8, `4 P2` de pulido); brechas estructurales de mundo/geometría de `QA-006` documentadas por separado según encargo.**

### Verificación de `windows_build/organic-vfx-v8/release-manifest.json` (`PASS`)
- **`NostOnline.exe`:** `869,139,400` bytes (`828.9 MiB`) · SHA-256 verificado bit a bit: `fc03c1621707b6915669ad09787d3976da17de9f12111a76d5bdb91b4534e126`.
- **`NostOnline-Windows-x64.zip`:** `688,006,119` bytes (`656.1 MiB`, **`-109.8 MB` / `-13.8%`** frente al ZIP de V7) · SHA-256 verificado bit a bit: `5885c9c41ea830c1a04dd12394ef395fea23766b5bedb5629c9ba59b391792dd`.
- **Miembros del ZIP:** `NostOnline.exe` (`869,139,400 B`), `JugarCompatible.cmd` (`307 B`), `LEEME.txt` (`2,761 B`), `embedded_pck: true`.
- *Nota metodológica:* el humo interactivo directo sobre el `.exe` recién empaquetado queda como `NO VERIFICADO` en esta pasada por la restricción explícita de no lanzar procesos Godot durante el cierre de exportación; las pruebas sobre árbol fuente en `Forward+`, `Compatibility` y `headless` cerraron con `exit 0`.

---

## 2. Matriz de Contraste por Defecto (`PASS / FAIL / NO VERIFICADO`)

### 2.1 Cierre de `QA-007-LUNA`

| ID Defecto | Tema | Estado | Evidencia verificable |
| :--- | :--- | :---: | :--- |
| **`LUNA-DEF-01`** | Archivado reversible `L <-> U` (`4/5/6`) y exclusividad del Monje | **PASS** | `class_skill_loadout.gd:85-87, 102-105, 130, 209-220`, `class_skill_bar.gd:48`, `animation_lab.gd:360-364`, `qa-luna-forward-plus.log`. `U` oculta el clip archivado; la ranura conserva la asignación mostrando `"Archivada · restaurar en L"` y se reactiva al restaurar; clases `4..7` tienen `"Asignar habilidad"` deshabilitado. |
| **`LUNA-DEF-02`** | `billboard_keep_scale`, eliminación de corona rígida y legibilidad de silueta | **PASS** | `combate/revision_local.md`, `luna_antes_despues.jpg`, `luna/luna_en_juego.png`, `luna/luna_060.png`. Corregido `billboard_keep_scale = true` (`24` motas a escala real); sustituidas manchas azules de `1 m²` y corona de alambre por niebla turbulenta de suelo y filamentos orgánicos sin lavar rostro ni torso. |
| **`LUNA-DEF-03`** | Blindaje frente a eventos pasivos (`guard_recharge`/`time_exit`) y dedos FBX | **PASS** | `arena.gd:687-690, 899-901, 919-921`, `qa-luna-forward-plus.log`. `is_lunar_casting()` impide que recargas/cierres cortos apaguen la presentación y exime a `meshy_skill/*` de `hand_expression` para conservar las 30 pistas de dedos del FBX durante los `7.2 s`. |
| **`LUNA-DEF-04`** | `+30 Ritmo` único en clímax (`4.32 s`), reducción `75%` daño y seguridad `F9` | **PASS** | `class_skill_loadout.gd:236-240, 256-258`, `arena.gd:894-896, 972-975`, `arcade_view.gd:784`, `qa-hud-f9.log`, `luna/luna_en_juego.png` (`VIDA 94/100`, `"Eclipse culminado | +30 Ritmo"`). Coste `25 Alma`, entrega diferida exacta en `phase = 0.60`, daño reducido de `8 -> 2` y restauración previa del entorno antes de tomar snapshot en `F9`. |
| **`LUNA-DEF-05`** | Encuadre `0.65×`, etiqueta `"Canalización 7,2 s"` y captura `p = 0.60` en `U` | **PASS** | `class_skill_panel.gd:194, 293, 301`, `luna/habilidad_luna_editor.png`. La vista previa encaja sobre el pedestal sin desbordar y documenta duración y mitigación reales. |
| **`LUNA-DEF-06`** | Regresión limpia a `Idle` al concluir los `7.2 s` sin residuos | **PASS** | `luna/luna_100.png`, `qa-luna-forward-plus.log` (`Idle return` y limpieza de luces/mallas verificada). |

### 2.2 Defectos `P1` Relevantes de `QA-006` Abordados en V8

| ID Defecto | Tema | Estado | Evidencia verificable |
| :--- | :--- | :---: | :--- |
| **`V7-DEF-01a`** | Texturas `BC7/BC5` con mipmaps, fuentes intactas y mejora de carga/VRAM | **PASS parcial** | `QA_RENDIMIENTO_VRAM_V8.md`, `qa-texturas-runtime-forward_plus.json`, `qa-texturas-runtime-gl_compatibility.json`. **69/69 mapas** comprimidos en GPU (`46 BC7_BPTC` + `23 BC5_RGTC`), mipmaps activos, resolución original (`4K`/`2K`) y SHA-256 de fuentes intactos (MAE `0.12%–0.50%`). En `1280×720 Alto`: instanciación cae de **`12,252.2 ms -> 2,234.5 ms`** (`-81.8%`, **cumple `≤ 2,500 ms`**; `1,650.6 ms` en Compatibility); texturas caen **`-50.0%`** (`1,949.0 -> 975.2 MiB`) y VRAM total cae **`-43.6%`** (`2,230.8 -> 1,258.8 MiB` Forward+ / `911.1 MiB` Compatibility). |
| **`V7-DEF-01b`** | Caché de suelas por modelo y *frustum culling* de animación en bestiario | **PASS** | `demo_avatar_display.gd:184-200, 320-335`, `meshy_bestiary_v7.gd:106-142, 203-210`, `qa006_performance_headless.json`. `5/5` aciertos de caché sin retener GLBs, suela exacta `5.000–5.001 mm` (`Δ < 0.0001 mm`, solo `6` huesos evaluados por frame); `0` actualizaciones de pose en `270` llamadas fuera de cámara y reentrada limpia (`0.00069 rad`, suelo `0.0 m`). |
| **`V7-DEF-02`** | Solapamiento `H` vs `BarraHabilidades`, atajos `2×2` y modales sin retardo | **PASS** | `arcade_view.gd:279, 308, 1132-1138, 1307-1360`, `qa-arcade-hud-luna.log`, `luna/luna_en_juego.png`. Intersección **`0.0 px²`** en `1280×720` y `960×540` (compacto y expandido); botonera `2×2` acotada a `x ≤ 368 px` (`720p`) / `275 px` (`540p`); ocultación inmediata en el mismo frame al abrir/cerrar `C`; fondo de `hud_card` a `alpha = 0.99`. |
| **`V7-DEF-03`** | Reubicación de 18 criaturas sin chocar con props V2 e inspección segura `B` | **PASS** | `arena.gd:526-530, 848, 876, 1017, 1417, 1694, 1720-1728`, `qa-bestiary-gallery.log`, `bestiario_mastin_inspeccion_segura.png`. `0` conflictos con 90 obstáculos del Santuario V2; `B` mantiene `VIDA 100/100` y sale automáticamente a entrenamiento al moverse, atacar o lanzar habilidad. |
| **`V7-DEF-04a`** | Eliminación de gasto oculto y anillo legado en teclas `1/2/3` | **PASS** | `arena.gd:1711-1715`, `arcade_view.gd:241`, `qa-bestiary-gallery.log` (`ALIAS 1->4`, `2->5`, `3->6`). `1/2/3` actúan como alias transparentes de `4/5/6` sin coste paralelo ni `TorusMesh` heredado. |
| **Rendimiento sostenido 30 min / 120 FPS en vivo y iGPUs** | Estabilidad prolongada y GPUs sin BC7 nativo | **NO VERIFICADO** | No medido en esta revisión sin ejecución de suite larga; documentado como pendiente para prueba integral en hardware objetivo. |

---

## 3. Evaluación Artística Independiente de VFX Orgánicos V8

1. **Salto de lenguaje visual (`PASS` sobresaliente):** la sustitución integral de jaulas de alambre, coronas poligonales, rombos seriados y toroides opacos (incluyendo la renovación de `combat_echo.gd` verificada en `combos/JJJ.png`, `JJK.png` y `KJK.png`) cohesiona por fin los efectos con el acabado PBR del Santuario V2 y de los modelos V7.
2. **Diferenciación de impactos y estados (`combate/ocho-impactos-organicos.jpg`, `combate/estados-de-energia-organica.jpg`):**
   - Los **8 impactos de clase** presentan siluetas y flujos distinguibles de un vistazo (*Lucero* espiral cálida ascendente, *Prisma* ondas cian bajas, *Luna* trazos lilas oblicuos, *Eclipse* roseta radial ámbar, *Aurora* cortinas verdes verticales, *Gravedad* corriente violeta rasante, *Nebulosa* doble hélice cian/violeta, *Portal* columnas doradas altas).
   - En **estados defensivos y temporales**, `organic_combat_shell.gdshader` logra una membrana de guardia translúcida basada en borde Fresnel (`alpha ≤ 0.30`) que deja completamente limpio el rostro y vestuario del personaje, mientras `Q` (campo cian fluido) y `T` (campo violeta suspendido) se distinguen sin estrobos de pantalla.
3. **Jerarquía de movilidad (`movilidad_compara_sprint.jpg`, `movilidad_forward_plus_00..03`):**
   - Progresión clara de energía cinética: *Reposo* limpio -> *Carrera natural* con brisa sutil en extremidades -> *Sprint RunFast* con cintas diagonales verde-agua -> *Planeo* con estelas laminares serenas -> *Sprint aéreo* (`03_sprint_aereo.png`) claramente superior en amplitud y calidez dorada/cian sin tapar la postura horizontal del avatar. Las inscripciones doradas fijas del pavimento permanecen claramente separadas de los efectos dinámicos.
4. **Contraste independiente frente a `gemini-review.md` (`7.8/10`):**
   - Coincidimos con la valoración positiva de organicidad (`8.5`) y variedad (`8.5`), así como en moderar levemente el brillo violeta central de *Sello | flor astral*.
   - Matizamos su crítica de solapamiento de `Luna II` con el HUD superior (`6.5`): en la captura actualizada `luna/luna_en_juego.png` (con botonera `2×2` y `hud_card` a opacidad `0.99`), la niebla lunar queda contenida en el círculo central del suelo y **ya no invade la tarjeta de estado ni los botones superiores**.

---

## 4. Hallazgos Menores Verificables en V8 (`P2` — Sin bloqueantes `P0`/`P1` nuevos)

1. **`[V8-DEF-01]` P2 — Textura de neblina con patrón punteado regular en vistas cercanas de estudio:**
   - *Evidencia:* en `combate/ocho-impactos-organicos.jpg` (*Eclipse*, *Portal*) y `combate/estados-de-energia-organica.jpg` (*Alma | liberación*, *Sello | flor astral*), los *billboards* de bruma muestran una trama vertical de puntos regulares perceptible sobre fondo oscuro.
   - *Sugerencia breve:* suavizar la frecuencia sinusoidal de la máscara procedural de neblina o rotar aleatoriamente cada partícula en `Z` para deshacer la cuadrícula visual.
2. **`[V8-DEF-02]` P2 — Corte horizontal tenue en el resplandor ámbar inferior de `Luna II` en estudio:**
   - *Evidencia:* en `luna/luna_060.png` (y miniatura inferior derecha de `estados-de-energia-organica.jpg`), entre ambas botas del Monje se percibe una línea recta horizontal donde el *flare* central ámbar intersecta el plano de suelo (`y = 0`).
   - *Sugerencia breve:* elevar `+0.12 m` el centro del *flare* cálido o desvanecer su borde inferior en UV (`smoothstep(0.0, 0.22, uv.y)`).
3. **`[V8-DEF-03]` P2 — Truncamiento por elipsis del aviso de inspección segura en `hud_card`:**
   - *Evidencia:* en `bestiario_mastin_inspeccion_segura.png`, `hud_labels.message` (`326 px`) corta `"Mastin de Ceniza | Inspección segura · muévete o ..."` ocultando `"ataca para salir"`.
   - *Sugerencia breve:* abreviar a `"%s · Inspección segura (muévete para salir)"` para que quepa íntegro en `1280×720` y `960×540`.
4. **`[V8-DEF-04]` P2 — Escaneo innecesario de `res://tmp/` durante exportación:**
   - *Evidencia:* `windows_build/organic-vfx-v8/export-final.log` registra advertencias `UID duplicate detected` dentro de `res://tmp/pdfs/deps/numpy/...`.
   - *Sugerencia breve:* añadir un archivo vacío `res://tmp/.gdignore` para acelerar reimportaciones y exportaciones del editor.

---

## 5. Brechas Estructurales Abiertas de `QA-006` (Separadas para Siguiente Fase)

Tal como establece `TAREAS_QA_ORGANIC_V8.md`, estas líneas **no invalidan el cierre de V8**, pero permanecen abiertas para la fase de arquitectura de mundo y contenido:
1. **Arquitectura modular `P01–F01` y presupuesto de VRAM por zona:** la VRAM inicial en Forward+ bajó a `1,258.8 MiB`, pero alcanzar `≤ 750 MiB` requiere implementar `WorldRouter` / `ZoneInstance3D` (`QA_MESHY_V7_FINAL.md §4`) para no instanciar las 18 criaturas simultáneamente fuera del mapa `TEST` (`0` en `P01`, solo `C01/C03/C05` en `F01`).
2. **Latencia de cambio de clase (`602–776 ms` headless frente a meta `≤ 180 ms`) y densidad geométrica (`~198k` tris/héroe, `~45k` tris/criatura):** la caché de suelas eliminó el reescaneo de vértices, pero `load(path).instantiate()` síncrono de mallas de alta densidad sigue dominando el cambio de personaje; evaluar precarga en hilo secundario (`ResourceLoader.load_threaded_request`) y comparar muestras visuales antes de decidir cualquier reducción de triángulos.
3. **Animaciones Meshy para las otras 20 habilidades de clase:** salvo `Monje de Luna II` (clip Meshy nativo), las 20 habilidades base siguen empleando poses procedurales (`fantasy_combat`, `class_style_fantasy`, `class_impact`).
4. **Postura, vestimenta y siluetas no-humanoides del bestiario (`V7-DEF-05`):** continúan pendientes la compensación del cabeceo hacia abajo en `Idle` (`-15°..-18°`), la recuperación de armas/accesorios icónicos (`Centinela`/`Arcanista`), la articulación de faldones largos y la diferenciación morfológica de familias no-humanoides (insectos, cuadrúpedos, hongos) más allá del rig bípedo compartido.
