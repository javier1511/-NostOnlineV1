# Informe de Implementación y Verificación — Luna II V10 Sync (`QA-010`)

- **Fecha:** 2026-11-30
- **Responsable de implementación:** Antigravity
- **Responsable de QA independiente y aprobación final:** Codex ([QA_CODEX_LUNA_V10_POLISH.md](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/design/qa/codex/luna-v10-polish/QA_CODEX_LUNA_V10_POLISH.md))
- **Estado de entrega:** **IMPLEMENTACIÓN Y PRUEBAS LOCALES COMPLETADAS — PENDIENTE DE REVALIDACIÓN INDEPENDIENTE DE CODEX**
- **Alcance:** Estricto sobre `Monje de Luna II` y documentación `LEEME.txt` (cero cambios en mapas de mundo, criaturas u otras habilidades; cero modificaciones al arnés ni a las mediciones base de Codex; sin `git push` y con `APPDATA` aislado).

---

## 1. Diagnóstico de causa raíz y correcciones aplicadas en producción

### `[CODEX-LUNA-01]` (P1) — Desfase mano-emisor en escena real con física y animación automáticas
- **Causa raíz:** En el bucle real de Godot 4, `arena.gd:_physics_process()` invocaba `advance_combo(delta)` -> `_update_fantasy_presentation(delta)` **antes** de la fase `SceneTree::process`, donde `AnimationPlayer` (`ANIMATION_CALLBACK_MODE_PROCESS_IDLE`) avanza el clip `meshy_skill/monje_luna_2`, emite `mixer_applied` -> `_apply_sprint_foot_plant()` y ejecuta `avatar_display.sync(...)` sobre `avatar_display.target`. Como consecuencia, cada fotograma dibujado por `RenderingServer` mostraba mallas y brillos lunares construidos con las transformaciones óseas del fotograma **anterior** (`40.70 cm` de error máximo a `60 FPS` y `71.23 cm` a `30 FPS` durante el latigazo rápido en `p ≈ 0.53–0.57`).
- **Corrección en producción ([arena.gd](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/arena.gd#L952-L959), [arena.gd](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/arena.gd#L1191-L1197), [fantasy_combat_presentation.gd](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/fantasy_combat_presentation.gd#L90-L100)):**
  1. Cuando `skill_loadout.is_lunar_casting()` está activo en modo vivo (`is_physics_processing()` y `anim.callback_mode_process != MANUAL` con `anim.is_playing()`), `_update_fantasy_presentation()` difiere la evaluación visual lunar y evita reconstruir geometría antes de pose.
  2. Justo al terminar `avatar_display.sync(...)` dentro de `_apply_sprint_foot_plant()`, se enlaza `avatar_display.target` y se evalúa `fantasy_presentation.show_state(MESHY_SKILL.LUNA, skill_loadout.cast_phase(), guard_charges)` + `_update_lunar_cinematic(...)` **una única vez por fotograma renderizado**, manteniendo el único reloj autoritativo (`skill_loadout.cast_phase()`), sin reconstrucciones duplicadas y **sin reducir alfa** (de hecho, el alfa mínimo del puente subió de `0.1680` a `0.3024`).
  3. Al concluir la canalización (`cast_remaining == 0`), `is_lunar_casting()` pasa a `false` y `_update_fantasy_presentation()` limpia de inmediato mallas, luces, motas y entorno en ese mismo tick. En arneses manuales (`MANUAL` / sin física), la ruta síncrona original permanece intacta.

### `[CODEX-LUNA-02]` (P2) — Reinicio determinista de `_lunar_light` al volver a fases tempranas (`0.05 -> 0.60 -> 0.05`)
- **Causa raíz:** `_lunar_palm_energy(0.05)` retornaba temprano cuando `strength < 0.026` sin restaurar `_lunar_light.position` ni `_lunar_light.light_color`, dejando la posición desplazada `52.26 cm` y el tinte cálido `#ffcf9c` tras visitar el clímax.
- **Corrección ([fantasy_combat_presentation.gd](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/fantasy_combat_presentation.gd#L118-L120)):** Al inicio de la rama `resolved == LUNAR_SKILL` en `show_state()`, se restablecen de forma determinista `Vector3(0, 1.35, 0)` y `Color("b2a5ff")` antes de evaluar `_lunar_skill(p)`.

### `[CODEX-LUNA-03]` (P2) — Invalidación de caché al cambiar de rig/clase en el Laboratorio pausado (`L`)
- **Causa raíz:** `show_state()` retornaba temprano comprobando solo `(active_state, active_phase, active_charges)`, ignorando cambios de instancia de `_lunar_rig` o de pose palmar cuando el laboratorio estaba en pausa (`p = 0.60`, `Monje -> Impulso`).
- **Corrección ([fantasy_combat_presentation.gd](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/fantasy_combat_presentation.gd#L78-L102)):** `bind_lunar_rig()` invalida `active_phase` y `_active_palm_sig` cuando cambia la referencia de `Skeleton3D`, y `show_state()` incorpora `_active_rig_id` y firma espacial palmar (`0.5 mm` de umbral) en la guarda de caché, reposicionando al instante los emisores al nuevo rig mientras la asignación continúa bloqueada fuera del Monje.

### `[CODEX-LUNA-04]` (P2) — Contraste cromático violeta/dorado en Santuario y legibilidad general sin sobreexponer
- **Corrección ([fantasy_combat_presentation.gd](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/fantasy_combat_presentation.gd#L581-L586), [fantasy_combat_presentation.gd](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/fantasy_combat_presentation.gd#L644-L702), [lunar_skill_floor.gdshader](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/lunar_skill_floor.gdshader#L62-L69)):**
  - Separación espacial y espectral entre las 6 vainas exteriores de plasma violeta real (`#5b1fff`..`#8e2eff`, baja componente verde) y los 2 filamentos helicoidales dorados trenzados (`#ff9d1c`), evitando que la suma aditiva `R+G+B` lave el núcleo a gris/crema sobre la losa del Santuario.
  - Ajuste de `lunar_skill_floor.gdshader` hacia amatista astral con brasas ámbar (reduciendo el aporte cian-verde bajo el chorro) y tope estricto `_lunar_light.light_energy <= 1.8`.
  - Elevación del ascua palmar en el puente (`carry = 0.42`, `alpha >= 0.3024` en `p = 0.43–0.53`) y cuna en V más compacta por debajo del mentón (`Vector3.UP * 0.72 + Vector3.BACK * 0.60 + Vector3.RIGHT * ±0.36`), comprobada tanto en rumbo frontal `0 rad` como orientada hacia `ECO 01`.

### `[CODEX-LUNA-05]` (P2) — Actualización de `windows_build/LEEME.txt` a V9/V10
- **Corrección ([LEEME.txt](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/windows_build/LEEME.txt)):** Sustituida la guía heredada de V7 por los controles reales de V9/V10 (`Alt+WASD` caminar, `WASD` carrera natural Meshy, `Ctrl+WASD` `RunFast` en suelo y descenso en aire, `Shift` sprint terrestre/aéreo, `1/2/3` alias directos de `4/5/6`, `B` galería segura, archivo reversible en `L` y ficha de `Monje de Luna II` V10). `build_windows.py` propagó este archivo tanto a `windows_build/luna-energy-v10-sync/LEEME.txt` como al interior del ZIP.

---

## 2. Métricas Antes vs. Después (Arnés intacto de Codex `review_live_luna.gd`)

Se ejecutó [review_live_luna.gd](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/design/qa/codex/luna-v10-polish/review_live_luna.gd) sin modificar ni una línea y preservando [live_fps60.json](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/design/qa/codex/luna-v10-polish/live_fps60.json) y [live_fps30.json](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/design/qa/codex/luna-v10-polish/live_fps30.json), generando [live_after_fps60.json](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/design/qa/codex/luna-v10-polish/live_after_fps60.json) (`--fixed-fps 60 -- after_fps60`) y [live_after_fps30.json](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/design/qa/codex/luna-v10-polish/live_after_fps30.json) (`--fixed-fps 30 -- after_fps30`) en Vulkan Forward+ con `APPDATA` temporal:

| Métrica (`review_live_luna.gd`) | Antes `60 FPS` (`live_fps60`) | Después `60 FPS` (`after_fps60`) | Antes `30 FPS` (`live_fps30`) | Después `30 FPS` (`after_fps30`) | Objetivo QA-010 |
| :--- | :---: | :---: | :---: | :---: | :---: |
| `physics_active` / `renderer` | `true` / `forward_plus` | `true` / `forward_plus` | `true` / `forward_plus` | `true` / `forward_plus` | Escena real Forward+ |
| Muestras totales (`samples`) | `606` | `606` | `304` | `304` | Cobertura completa |
| Error medio palmar (`cm`) | `2.137 cm` | **`0.000007 cm`** | `4.215 cm` | **`0.000007 cm`** | Mínimo continuo |
| **Error máximo palmar (`cm`)** | **`40.698 cm`** | **`0.000025 cm` (`0.25 µm`)** | **`71.231 cm`** | **`0.000025 cm` (`0.25 µm`)** | **`<= 4–5 cm`** |
| Error máx. con `alpha > 0.45` (`cm`) | `15.290 cm` | **`0.000025 cm`** | `30.054 cm` | **`0.000025 cm`** | Sin ocultar con alfa |
| Alfa mínimo en puente (`0.43..0.53`) | `0.1680` | **`0.3024`** | `0.1680` | **`0.3024`** | `> 0.10` (sin ocultar) |
| Muestras `> 4 cm` (`samples_over_4cm`) | `79` | **`0`** | `90` | **`0`** | `0` |
| Muestras `> 9 cm` | `25` | **`0`** | `35` | **`0`** | `0` |
| Distancia máx. al centro `Hand` (`m`) | `0.4508 m` | **`0.065000 m`** | `0.7510 m` | **`0.065000 m`** | Offset palmar `0.065 m` |
| Desfase reloj clip (`max_abs_anim_phase_error_s`) | `0.0 s` | **`0.0 s`** | `0.0 s` | **`0.0 s`** | Único reloj `7.2 s` |
| `meter_first_phase` (`+30 Ritmo`) | `0.60185` | **`0.60185` (`4.33 s`)** | `0.60185` | **`0.60185` (`4.33 s`)** | `[0.595, 0.610]` |
| `scrub_light_position_drift_m` (`0.05->0.60->0.05`) | `0.5226 m` | **`0.0 m`** | `0.5226 m` | **`0.0 m`** | `0.0 m` |
| `scrub_light_color_changed` | `true` | **`false`** | `true` | **`false`** | `false` |
| `paused_class_rebind.glow_moved_m` | `0.0 m` | **`0.08983 m`** | `0.0 m` | **`0.08983 m`** | Reubicación inmediata |
| `paused_class_rebind.new_hand_offset_error_m` | `0.08983 m` (`8.98 cm`) | **`0.0 m`** | `0.08983 m` (`8.98 cm`) | **`0.0 m`** | `~0.0 m` |
| `paused_class_rebind.assignment_disabled` | `true` | **`true`** | `true` | **`true`** | `true` fuera de Monje |
| `failures` | `[]` | **`[]` (`ExitCode 0`)** | `[]` | **`[]` (`ExitCode 0`)** | `[]` |

---

## 3. Invariantes mecánicas, regresión orgánica y paquete Windows

1. **Invariantes de `Monje de Luna II` comprobadas ([review_luna_sync.gd](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/design/animation-lab/luna-energy-v10-sync/review_luna_sync.gd)):**
   - Duración exacta `7.2 s`, coste `25 Alma` (`100 -> 75`), pulso único `+30 Ritmo` en el clímax (`4.32 s`, reflejado en vivo en el HUD nativo `Ritmo 30%`), mitigación del `75%` ante pulso de práctica (`100 -> 98` Vida), rumbo manual inalterado (cero autoapuntado), `0` daño a objetivos (`ECO 01` conserva `100 HP`), dedos FBX intactos, archivado/restauración reversible `L <-> U`, `_lunar_light.light_energy <= 1.8`, limpieza total de superficies/motas/luces y retorno limpio a `Idle`.
2. **Regresión de VFX orgánicos V8 ([qa-organic-regression.log](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/design/animation-lab/luna-energy-v10-sync/qa-organic-regression.log)):**
   - `ORGANIC FX PASS 19 states | 1159 phase samples | 488 impacts | 101 Luna | 3 charge counts | clear` (`ExitCode = 0`).
3. **Compilación y validación de paquete autónomo ([windows_build/luna-energy-v10-sync/](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/windows_build/luna-energy-v10-sync/)):**
   - [release-manifest.json](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/windows_build/luna-energy-v10-sync/release-manifest.json):
     - `NostOnline.exe`: `869,899,032` bytes | SHA-256 `5af1f20bf70866fb404cd3ab08cc9c626f44ac968249ba1009ac0ecb9ac21142` (PE x86_64 + `GDPC` embebido validado).
     - `NostOnline-Windows-x64.zip`: `688,283,585` bytes | SHA-256 `c259c0323bb4091eaca8463aa6eb4c50fb4d98f6c4dafb790cdcf7631741a510` (`zipfile.testzip() == None`, miembros `NostOnline.exe`, `JugarCompatible.cmd`, `LEEME.txt` V10 actualizado).
   - Arranque aislado con `APPDATA` temporal (`--quit-after 8`, `0` errores):
     - `headless`: `ExitCode = 0` ([release-headless-check.log](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/design/animation-lab/luna-energy-v10-sync/release-headless-check.log))
     - `Vulkan 1.4.357 Forward+`: `ExitCode = 0` ([release-vulkan-check.log](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/design/animation-lab/luna-energy-v10-sync/release-vulkan-check.log))
     - `OpenGL 3.3 Compatibility`: `ExitCode = 0` ([release-opengl3-check.log](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/design/animation-lab/luna-energy-v10-sync/release-opengl3-check.log))

---

## 4. Rutas de evidencia entregadas

- **Código modificado:**
  - [arena.gd](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/arena.gd)
  - [fantasy_combat_presentation.gd](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/fantasy_combat_presentation.gd)
  - [lunar_skill_floor.gdshader](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/lunar_skill_floor.gdshader)
  - [LEEME.txt](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/windows_build/LEEME.txt)
- **Mediciones comparativas con el arnés intacto de Codex:**
  - [live_after_fps60.json](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/design/qa/codex/luna-v10-polish/live_after_fps60.json) y capturas `live_after_fps60_026..085.png`
  - [live_after_fps30.json](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/design/qa/codex/luna-v10-polish/live_after_fps30.json) y capturas `live_after_fps30_026..085.png`
- **Evidencia visual propia, vídeo en vivo y logs ([design/animation-lab/luna-energy-v10-sync/](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/design/animation-lab/luna-energy-v10-sync/)):**
  - [Luna-II-energia.mp4](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/design/animation-lab/luna-energy-v10-sync/Luna-II-energia.mp4) (`145` fotogramas grabados en escena viva con física y animación automáticas)
  - Orientación frontal `0 rad`: [santuario_frontal_026.png](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/design/animation-lab/luna-energy-v10-sync/santuario_frontal_026.png), [santuario_frontal_048.png](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/design/animation-lab/luna-energy-v10-sync/santuario_frontal_048.png), [santuario_frontal_060.png](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/design/animation-lab/luna-energy-v10-sync/santuario_frontal_060.png)
  - Secuencia en Santuario hacia `ECO 01`: [luna_en_juego_115.png](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/design/animation-lab/luna-energy-v10-sync/luna_en_juego_115.png), [luna_en_juego_208.png](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/design/animation-lab/luna-energy-v10-sync/luna_en_juego_208.png), [luna_en_juego_259.png](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/design/animation-lab/luna-energy-v10-sync/luna_en_juego_259.png), [luna_en_juego_291.png](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/design/animation-lab/luna-energy-v10-sync/luna_en_juego_291.png)
  - Laboratorio y editor: [laboratorio_luna.png](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/design/animation-lab/luna-energy-v10-sync/laboratorio_luna.png), [habilidad_luna_editor.png](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/design/animation-lab/luna-energy-v10-sync/habilidad_luna_editor.png)
- **Paquete Windows autónomo:** [windows_build/luna-energy-v10-sync/](file:///c:/Users/javie/Downloads/codigos/backend/-NostOnlineV1/windows_build/luna-energy-v10-sync/)

---

## 5. Pendientes reales

1. **Revalidación y aprobación final por Codex:** conforme a la asignación de roles de Javier, Codex debe repetir de forma independiente sus pruebas y dictaminar el cierre definitivo de `QA-010`.
2. **Fuera del alcance de `Luna II` (backlog general del proyecto, intacto por instrucción):** conexión modular de portales del mundo `P01–F01` y animaciones esqueléticas dedicadas para el bestiario estático.
3. **Estado Git local:** sin `commit` ni `push`, y sin tocar preferencias reales del usuario en `%APPDATA%`, tal como se solicitó.
