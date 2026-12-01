# QA-009 — Auditoría Independiente: `Monje de Luna II` Energía de Manos (`V10`)

- **Fecha:** 2026-11-30
- **Rol:** Responsable Independiente de Calidad (`Antigravity QA`) · Entrega evaluada: edición local V10 de `Codex` para Javier
- **Veredicto Global:** **`PASS`** (`0 P0`, `0 P1`, `4 P2` de pulido visual y de arnés de prueba)
- **Nota Artística Independiente:** **`8.4 / 10`**

---

## 1. Delimitación de Evidencia: Qué Comprobó QA Independientemente vs. Evidencia de Codex

### Comprobado de forma independiente por Antigravity QA
1. **Auditoría estática completa de código:** revisión línea por línea de `fantasy_combat_presentation.gd` (`líneas 55–116, 266–355, 560–730`), `arena.gd` (`líneas 511–513, 684–690, 903–998, 1688–1776`), `animation_lab.gd` (`líneas 470–510`), `class_skill_panel.gd` (`líneas 286–318`), `class_skill_loadout.gd`, `arcade_view.gd` y `design/animation-lab/luna-energy-v10/review_luna_energy.gd`.
2. **Integridad criptográfica del binario y paquete:** cálculo independiente de tamaños, contenido del ZIP y `SHA-256` sobre `windows_build/luna-energy-v10/NostOnline.exe` (`869,896,840 B`, `804ca95a5802a5121d1867e68994e42a4c9bfd903ba79dccc528516b8a511d0c`) y `NostOnline-Windows-x64.zip` (`688,281,929 B`, `60f4cf81c99de4ffbd3c376463149d6a9d3f2ff82b490b021b5b625b56462c6b`): **coincidencia exacta 100%** con `release-manifest.json` y cierre `[ DONE ] savepack` en `export-final.log`.
3. **Inspección visual directa:** análisis de `Luna-II-energia.mp4` (`7.25 s`, `20 fps`), `luna_en_juego_115.png`, `155.png`, `259.png`, `291.png`, `320.png`, `habilidad_luna_editor.png` y la serie de estudio `luna_026..100.png`.
4. **Contraste de registros:** lectura íntegra de `qa-headless.log`, `qa-forward-plus-final.log`, `qa-organic-regression.log` y los tres `release-*.log`.

### Observado únicamente en la evidencia de ejecución de Codex (no relanzado en vivo)
1. Ejecución activa del motor en `qa-headless.log`, `qa-forward-plus-final.log` (`1,748` muestras en `qa-organic-regression.log`) y arranque de humo del `.exe` en `Vulkan Forward+`, `OpenGL Compatibility` y `headless` (`release-*.log`).
2. Partida interactiva manual con `_physics_process` activo en el `.exe` empaquetado (ver hallazgo `[V10-DEF-04]` sobre el congelamiento de texto HUD en el vídeo grabado por script).

---

## 2. Evaluación Visual y Artística desde Cámara Isométrica (`8.4 / 10`)

| Criterio | Juicio | Observación detallada sobre capturas y `Luna-II-energia.mp4` |
| :--- | :---: | :--- |
| **Nacimiento en manos (`carga`)** | **PASS (`8.5/10`)** | En `luna_en_juego_115.png`, `155.png` y `luna_026.png` (`00:01–00:02` del vídeo), las dos esferas palmares y las 8 lenguas ascendentes violetas/doradas brotan inequívocamente de las manos juntas del Monje. *Matiz:* en el pico `p ≈ 0.20–0.28` las llamas verticales pasan delante de la cara durante `~0.8 s`. |
| **Liberación hacia delante (`clímax`)** | **PASS (`8.8/10`)** | En `luna_en_juego_259.png` (`4.32 s`), `291.png` (`4.85 s`) y `habilidad_luna_editor.png`, el chorro helicoidal de 9 filamentos sale directamente del puño izquierdo adelantado en la dirección exacta de la estocada (`1.1 m -> 3.55 m`), mientras el puño derecho elevado conserva su foco secundario. |
| **Sincronización carga / clímax / recuperación** | **PASS (`8.2/10`)** | El arco en tres actos casa bien con el FBX de `7.2 s`, y la disipación (`00:05–00:06`, `320.png`) deja completamente limpia la pose final de recuperación. *Matiz:* entre `p = 0.43` y `p = 0.53` (`00:03` del vídeo) el brillo de las manos cae a cero durante `~0.6 s` antes del disparo. |
| **Silueta, organicidad y legibilidad** | **PASS (`8.2/10`)** | Sin geometrías duras ni coronas de alambre; en el clímax (`259.png`, `291.png`) cabeza, hombros, torso, fajín y piernas se leen con total nitidez. Sobre el pavimento gris del Santuario, la suma aditiva del chorro pierde algo de saturación violeta/ámbar frente al contraste rico que exhibe en `habilidad_luna_editor.png` y `luna_060.png`. |

---

## 3. Revisión Técnica de Código y Regresiones (`QA-007` / `QA-008`)

1. **Anclaje a huesos de la malla visible (`PASS`):**
   - `arena.gd:954`, `animation_lab.gd:491` y `class_skill_panel.gd:310` enlazan `avatar_display.target` (la malla V7 visible retargeteada, con fallback seguro a `hero_skeleton`/`rig`).
   - `_lunar_bone()` (`fantasy_combat_presentation.gd:591-595`) convierte `to_local(_lunar_rig.to_global(bone_pose.origin))` y añade `+6.5 cm` en la dirección antebrazo->mano (`líneas 645-647`), logrando que el origen palmar coincida también cuando `preview_fx.scale = 0.65` en el editor `U` (`habilidad_luna_editor.png`).
   - La selección de mano líder (`left.z > right.z`, `línea 648`) y el vector `axis` (`Vector3.BACK * 0.85 + lead_dir_xz * 0.35 + UP * 0.12`, `línea 650`) son coherentes con la convención `+Z` del frente de `hero` en los tres entornos.
2. **Limpieza determinista y ausencia de fugas (`PASS`):**
   - Todos los nodos (`2` brillos de palma, `36` motas de corriente, `24` motas lunares, `ImmediateMesh` de plasma) se preasignan una sola vez en `_initialize_mesh()` (`líneas 284-300`).
   - Cada llamada a `show_state()` (`líneas 93-105`) limpia superficies y oculta la totalidad de nodos antes de evaluar `p <= 0.001` o `p >= 0.995` (`líneas 107-108`).
3. **Techo de iluminación (`PASS`):**
   - `_lunar_light` reduce `omni_range` de `4.5 m` a `3.45 m` (`línea 268`) y limita estrictamente su energía a `minf(1.8, ...)` (`línea 691`), cumpliendo el tope de V8 para no quemar piel ni ropa.
4. **No regresión de mecánica ni de `QA-007/008` (`PASS`):**
   - Conservados sin cambios: clip Meshy `7.2 s`, `25 Alma`, `+30 Ritmo` único en `p = 0.60`, mitigación de daño `75%` (`8 -> 2`), protección de dedos FBX (`arena.gd:684-690`), blindaje ante `guard_recharge`/`time_exit` (`arena.gd:911`), restauración `F9` (`arcade_view.gd:787`), archivado `L <-> U` y los `19` estados + `8` impactos orgánicos (`qa-organic-regression.log`).

---

## 4. Defectos y Oportunidades de Pulido (`0 P0`, `0 P1`, `4 P2`)

> No existen defectos **P0** ni **P1** bloqueantes: el objetivo funcional y expresivo de V10 se cumple sin regresiones. Se documentan **4 mejoras `P2`** claras y accionables.

### `[V10-DEF-01]` **P2 — Arte / Colorimetría en Santuario:** El chorro frontal pierde croma violeta/dorado y tiende a blanco lechoso sobre la piedra gris del escenario
- **Evidencia:** comparar `luna_060.png` / `luna_068.png` / `habilidad_luna_editor.png` (donde destacan vetas violetas y doradas) contra `luna_en_juego_259.png`, `291.png` y `320.png` (donde las 9 cintas aditivas superpuestas sobre pavimento claro desaturan hacia humo blanco-grisáceo).
- **Corrección accionable:** en `fantasy_combat_presentation.gd:631`, reducir la mezcla hacia marfil del carril central de `0.72` a `~0.42` (`tint.lerp(Color("fff3de"), 0.42)`) y bajar ligeramente `veil` de `0.94` a `0.78` cuando `i >= 3`, preservando el núcleo cálido en las primeras hebras y dejando que el violeta `#7456ff` y el ámbar `#ffb85d` dominen los bordes sobre suelos claros.

### `[V10-DEF-02]` **P2 — Continuidad y Legibilidad Facial en Carga:** Oclusión parcial de la cara en `p = 0.20–0.28` y apagón palmar de `0.6 s` antes del disparo (`p = 0.43–0.53`)
- **Evidencia:** en `luna_en_juego_115.png` y `luna_026.png` las 8 cintas verticales suben delante del rostro; en `Luna-II-energia.mp4` (`00:03`, `p ≈ 0.48`) las manos quedan completamente apagadas (`strength < 0.026` en `fantasy_combat_presentation.gd:638-642`) mientras el Monje prepara el golpe.
- **Corrección accionable:**
  1. En `línea 660`, sesgar el vector `rise` ligeramente hacia delante (`+ Vector3.BACK * 0.28`) o atenuar el alfa inicial junto a la cara para despejar el rostro en la carga.
  2. En `línea 638`, mantener un piso suave de brasa palmar entre carga y disparo (p. ej. `var carry := 0.22 * smoothstep(0.20, 0.30, p) * (1.0 - smoothstep(0.54, 0.60, p))`) para que la energía acumulada permanezca viva en los puños mientras arma el brazo.

### `[V10-DEF-03]` **P2 — UX / Orientación al Lanzar (Opcional, solo visual):** La habilidad dispara en el rumbo previo del avatar aunque haya un objetivo pegado a su espalda
- **Evidencia:** en `Luna-II-energia.mp4` (`00:00–00:05`) y `luna_en_juego_259.png`, el Monje nace mirando hacia `+Z` (abajo-izquierda) con `ECO 01` a su espalda/costado y proyecta todo el chorro lunar hacia el vacío opuesto.
- **Corrección accionable:** sin añadir daño ni alterar mecánicas, en `arena.gd:request_class_skill()` (cuando `slot` ejecuta `eclipse_luna_2` y el jugador no está pulsando `WASD`), orientar opcionalmente `hero.rotation.y` hacia `choose_combo_target()` igual que `arena.gd:709-711` para que la liberación frontal luzca dirigida en combate cercano.

### `[V10-DEF-04]` **P2 — Arnés de Prueba y Cobertura de Logs Release:** `review_luna_energy.gd` deja congelado `Ritmo 0%` en la tarjeta del vídeo y `release-*.log` solo valida arranque
- **Evidencia:** en `luna_en_juego_259.png`, `291.png`, `320.png` y `Luna-II-energia.mp4` (`00:04–00:06`), `hud_card` sigue mostrando `Ritmo 0%` aunque `arena.combo.meter` ya vale `30.0` (`review_luna_energy.gd:94`). Causa: `review_luna_energy.gd:25` hace `arena.set_physics_process(false)` sin actualizar `arena.hud.text`, impidiendo que `arcade_view._refresh_native_interface()` refresque la tarjeta superior. Asimismo, `release-forward_plus.log` (`162 B`), `release-gl_compatibility.log` (`180 B`) y `release-headless.log` (`73 B`) solo registran la cabecera de inicio del `.exe`.
- **Corrección accionable:** extraer en `arena.gd` un helper público `refresh_hud_readout()` e invocarlo en cada paso del bucle de `review_luna_energy.gd` para que las capturas y vídeos de entrega reflejen en pantalla `Ritmo 30%` y `"Eclipse culminado | +30 Ritmo"`.
