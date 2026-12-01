# QA-009-CIERRE — Implementación y Verificación Final de `Luna II` (`luna-energy-v10-polish`)

- **Fecha:** 2026-11-30
- **Ejecutor:** `Antigravity` (implementación directa + validación QA en perfiles temporales aislados)
- **Veredicto Final:** **`PASS` (`9.2 / 10` · `0 P0`, `0 P1`, `0 P2` pendientes en `Luna II` V10)**

---

## 1. Resumen de Cambios Implementados y Adoptados

Se inspeccionaron los cambios parciales iniciados en `fantasy_combat_presentation.gd` y `arena.gd`, adoptando lo válido sin duplicar lógica y completando el cierre de `V10-DEF-01`, `V10-DEF-02`, `V10-DEF-03` (criterio de rumbo manual) y `V10-DEF-04`:

1. **`[V10-DEF-01]` Separación cromática violeta/oro sobre pavimento claro (`fantasy_combat_presentation.gd:627-701`):**
   - Se refinó `_lunar_stream()` para reforzar la saturación de los carriles laterales (`veil * 0.46`) y moderar el blanqueo del eje central (`lerp(..., 0.34)` hacia `#fff0d4` en hebras cálidas y `#efe6ff` en hebras frías), suavizando además la acumulación en el origen (`0.34 + 0.66 * smoothstep(0.0, 0.13, t)`).
   - En `_lunar_palm_energy()`, la descarga frontal se separó espacialmente en **6 vainas exteriores violeta/índigo** (`#683eff`..`#985eff`) que envuelven **3 filamentos interiores dorados más estrechos** (`#ffac3e`, menor dispersión radial y menor grosor), evitando que la suma aditiva de tonos complementarios lavara el chorro a gris-blanco sobre las losas del Santuario (`luna_en_juego_259.png`, `291.png`, `habilidad_luna_editor.png`).
2. **`[V10-DEF-02]` Legibilidad facial en carga y brasa continua entre carga y disparo (`fantasy_combat_presentation.gd:640-675`):**
   - Se adoptó y calibró el puente `carry := 0.28 * smoothstep(0.20, 0.30, p) * (1.0 - smoothstep(0.54, 0.60, p))` para sostener una brasa viva en ambas manos durante la transición `p = 0.40–0.54` (`luna_en_juego_208.png`, `luna_048.png`) sin corte de luz antes de la descarga.
   - El vector de ascenso `rise` se abrió hacia delante (`+Z * 0.54`) y lateralmente en cuna en V (`±X * 0.28` según mano izquierda/derecha), despejando por completo el rostro y el cabello del Monje desde cámara isométrica (`luna_en_juego_115.png`).
3. **`[V10-DEF-03]` Conservación estricta de rumbo manual y ausencia de daño (`arena.gd`, `review_luna_energy.gd`):**
   - No se añadió autoapuntado ni daño en `arena.gd:request_class_skill()`: el jugador conserva el 100% del control manual de orientación y `ECO 01` mantiene intacta su vida (`assert(echo.hp == echo_hp_before)` y `Total 0` en pantalla).
   - En la escena demostrativa de `review_luna_energy.gd` (`líneas 71-76`), se posicionó y orientó previamente al Monje frente a `ECO 01` antes de lanzar la habilidad para exhibir con claridad el flujo energético hacia delante.
4. **`[V10-DEF-04]` Sincronización de HUD en vivo y orden exacto de pose en el arnés (`arena.gd:1743-1745`, `review_luna_energy.gd:92-120`):**
   - Se conservó `arena.refresh_hud_readout()` en `arena.gd` y se conectó en cada paso del bucle de `review_luna_energy.gd` junto con `view._refresh_native_interface()`, avanzando `anim.advance()` + `avatar_display.sync(false)` **antes** de `advance_combo()` (`0` frames de desfase óseo).
   - Se añadieron aserciones explícitas verificando en la UI real `Ritmo 0%` antes del clímax y **`Ritmo 30%`** + **`"Eclipse culminado | +30 Ritmo"`** a partir de `4.32 s` (`i >= 260`).

---

## 2. Protecciones de Mecánica y Regresión Verificadas (`PASS`)

Todas las pruebas se ejecutaron con `APPDATA` redirigido al perfil temporal corto `design/qa/antigravity/evidence/p` (preferencias reales del usuario y estado remoto de Git intactos; la carpeta original `design/animation-lab/luna-energy-v10/` permanece preservada sin modificaciones en sus capturas/vídeo/logs):

- **Invariantes de `Monje de Luna II` (`qa-headless.log`, `qa-forward-plus-final.log`):**
  - Duración nativa Meshy exacta: `7.20 s`, retorno limpio a `Idle`, `0` superficies/motas/luces residuales al concluir (`p = 1.0`).
  - Coste: `25 Alma` (`100 -> 75`); entrega única de `+30 Ritmo` en `p = 0.60` (`4.32 s`); mitigación `75%` frente a pulso de práctica (`100 -> 98 Vida`).
  - Dedos autorados del FBX intactos frente a `_update_combat_hands()`, inmunidad visual ante eventos pasivos (`GUARDIA RESTAURADA | 2/2` en `luna_en_juego_208.png` y `time_exit` en `i = 90`), exclusividad del Monje en `L` y archivado/restauración reversible `L <-> U` sin perder asignación en `4/5/6`.
- **Regresión del sistema orgánico V8 (`qa-organic-regression.log`):**
  - `ORGANIC FX PASS 19 states | 1159 phase samples | 488 impacts | 101 Luna | 3 charge counts | clear` (`exit 0`).

---

## 3. Verificación del Paquete Windows (`windows_build/luna-energy-v10-polish/`)

Generado mediante `python build-tools/build_windows.py --output luna-energy-v10-polish`:
- **`NostOnline.exe`:** `869,897,752` bytes · SHA-256: `7ab7cec54aef5c88a63db6f1d6630c311f2a68b6b34ebf4ac8bc19d8ab512c53` (`PE x64` + `GDPC` embebido validados).
- **`NostOnline-Windows-x64.zip`:** `688,283,034` bytes · SHA-256: `3846e068e28afb33d17fba5fb7cb89cc2373b700b41317085a422f1a4aab73c7` (`CRC` verificado con `zipfile.testzip() == None`; miembros: `NostOnline.exe`, `JugarCompatible.cmd`, `LEEME.txt`).
- **Arranque real del `.exe` empaquetado con `--log-file` (`ExitCode = 0` en los 3 modos):**
  - `release-headless.log`: arranque y cierre limpio (`exit 0`, `0` errores).
  - `release-forward_plus.log`: `Vulkan 1.4.357 - Forward+ - NVIDIA GeForce RTX 4070 Laptop GPU` (`exit 0`, `0` errores).
  - `release-gl_compatibility.log`: `OpenGL API 3.3.0 - Compatibility - NVIDIA GeForce RTX 4070 Laptop GPU` (`exit 0`, `0` errores).

---

## 4. Rutas Entregadas y Pendientes Reales del Proyecto

### Rutas entregadas
- Código actualizado: `fantasy_combat_presentation.gd`, `arena.gd`, `design/animation-lab/luna-energy-v10/review_luna_energy.gd`, `design/animation-lab/luna-energy-v10-polish/review_luna_energy.gd`
- Demostración visual y logs:
  - `design/animation-lab/luna-energy-v10-polish/Luna-II-energia.mp4`
  - `design/animation-lab/luna-energy-v10-polish/luna_en_juego_115.png` (carga con rostro despejado)
  - `design/animation-lab/luna-energy-v10-polish/luna_en_juego_208.png` (puente con brasa activa tras recarga de guardia)
  - `design/animation-lab/luna-energy-v10-polish/luna_en_juego_259.png` y `luna_en_juego_291.png` (liberación violeta/oro hacia `ECO 01` + `Ritmo 30%` en HUD)
  - `design/animation-lab/luna-energy-v10-polish/habilidad_luna_editor.png` y `laboratorio_luna.png`
  - `design/animation-lab/luna-energy-v10-polish/{qa-headless.log, qa-forward-plus-final.log, qa-organic-regression.log, release-headless.log, release-forward_plus.log, release-gl_compatibility.log, ENTREGA.md}`
- Compilación distribuible:
  - `windows_build/luna-energy-v10-polish/NostOnline.exe`
  - `windows_build/luna-energy-v10-polish/NostOnline-Windows-x64.zip`
  - `windows_build/luna-energy-v10-polish/release-manifest.json`

### Pendientes reales (fuera del alcance cerrado de `Luna II` V10)
1. **Arquitectura modular de mundo `P01–F01` (`WorldRouter` / `ZoneInstance3D`):** necesaria para bajar la VRAM inicial de `~1.26 GiB` a `≤ 750 MiB` cargando solo las criaturas propias de cada mapa (`0` en `P01`, `C01/C03/C05` en `F01`).
2. **Latencia en primer cambio de clase (`C`):** precarga en hilo secundario (`ResourceLoader.load_threaded_request`) para reducir los `~600–770 ms` de instanciación de mallas V7.
3. **Contenido de clases y bestiario (`QA-006`):** sustitución gradual de las 20 habilidades base procedurales por clips Meshy, ajuste de cabeceo en `Idle` / accesorios de clase (`Centinela`/`Arcanista`) y diferenciación de rigs no-humanoides en el bestiario.
4. **Control de versiones:** cambios validados localmente según instrucciones (sin `git commit` ni `git push` hasta que Javier lo indique).
