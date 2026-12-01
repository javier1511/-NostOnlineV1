# Auditoría independiente de Codex — Luna II V10 pulida

Fecha: 30/11/2026. Rol: control de calidad exclusivamente. Implementación de Antigravity auditada sin editar código de producción ni regenerar el paquete.

**Veredicto de calidad: CONDITIONAL FAIL (0 P0, 1 P1, 4 P2). Funcionalidad y paquete: PASS. Nota artística independiente: 8,5/10.** El efecto cumple su intención visual general, pero no considero cerrado el anclaje en partida real hasta resolver el desfase transitorio descrito abajo. La nota 9,2/10 del informe de Antigravity corresponde a su propia evaluación de la entrega, no a esta auditoría.

## Pruebas independientes realizadas

| Prueba | Resultado |
|---|---|
| Repetición del arnés de Antigravity, headless, perfil aislado | PASS: 7,2 s, coste, brasa, dedos, archivado y HUD |
| Regresión orgánica headless | PASS: 19 estados, 1.159 muestras de estados, 488 impactos, 101 Luna (1.748 en total) y tres valores de guardia |
| Partida de la escena real, física activa y animación automática a paso fijo 60 FPS | PASS mecánico; fallo de anclaje transitorio (P1) |
| Misma prueba a paso fijo 30 FPS | PASS mecánico; mayor desfase transitorio (P1) |
| Manifiesto, SHA-256, PE x64/PCK, ZIP, CRC y hash del EXE dentro del ZIP | PASS, ambos tamaños y hashes exactos |
| Arranque del ejecutable distribuible | PASS headless, Vulkan Forward+ y OpenGL Compatibility; esto no equivale a lanzar la habilidad dentro del EXE empaquetado |

En las dos pruebas nativas de la escena se mantuvo `_physics_process` activo y el AnimationPlayer en modo automático; no se llamó manualmente a `advance_combo`, `anim.advance`, `avatar_display.sync` ni al refresco del HUD. Se activó una habilidad real asignada al Monje en un perfil temporal. El rumbo del personaje se eligió antes del lanzamiento en el arnés; no se introdujo autoapuntado en el juego. Se comprobó el coste inicial de 25 Alma, recompensa de 30 Ritmo en el clímax (primera muestra a fase 0,60185, equivalente a 4,333 s, dentro de un paso de física del evento previsto), continuidad de brasa, HUD real a 30%, salud del objetivo sin cambio y limpieza/retorno a reposo. Los FPS fijos son una condición de simulación controlada, no una medición de rendimiento de hardware.

## Hallazgos

### [CODEX-LUNA-01] P1 — Anclaje palmar atrasado con animación real

Se midió el centro de cada emisor respecto a su punto palmar esperado (hueso **visible** de mano más 6,5 cm en dirección del antebrazo a la mano), después del dibujo de cada frame. El arnés original de Antigravity adelantaba la pose manualmente antes de evaluar el VFX; la partida real no comparte ese orden. Los resultados son reproducibles en la escena nativa:

| Condición | Muestras mano/fase | Error medio | Error máximo | Muestras > 9 cm | Máximo con alfa > 0,45 |
|---|---:|---:|---:|---:|---:|
| 60 FPS fijo | 606 | 2,14 cm | 40,70 cm | 25 | 15,29 cm |
| 30 FPS fijo | 304 | 4,21 cm | 71,23 cm | 35 | 30,05 cm |

El pico de desfase ocurre alrededor de p=0,53 (3,82–3,83 s), durante el gesto rápido de preparación; el máximo con alfa mayor a 0,45 sucede sobre p=0,57 (4,08–4,10 s). Son picos breves, no una separación constante durante toda la habilidad. El reloj de animación y el del lanzamiento coinciden; el problema es el momento de muestreo de la pose. `arena.gd` llama `advance_combo()` desde `_physics_process`; la presentación se actualiza en ese camino, antes de que `AnimationPlayer.mixer_applied` sincronice el avatar visible. El arnés de Antigravity usa un orden diferente, por lo que su afirmación de cero fotogramas de desfase no se generaliza a partida real.

**Corrección recomendada a implementación:** actualizar los puntos de emisión cuando la pose visible correspondiente al frame ya esté aplicada; mantener un único reloj de habilidad y evitar reconstrucción duplicada de mallas. Repetir este mismo arnés sin sincronización manual a 30/60 FPS. El objetivo de aceptación propuesto para QA es que las manos sigan al punto de emisión durante gestos rápidos, con una discrepancia máxima aproximada de 4–5 cm y sin saltos visibles; no ocultar el error reduciendo el alfa de las manos.

### [CODEX-LUNA-02] P2 — Luz de carga conserva fase previa al retroceder

La prueba `show_state(LUNA, 0.05) -> 0.60 -> 0.05` mostró una diferencia de **52,26 cm** en la posición de la luz y cambio de color para la misma fase inicial (con energía baja). `show_state` reinicia visibilidad y energía, pero `_lunar_palm_energy` retorna antes de restablecer posición/color cuando la energía palmar es insuficiente. Impacto principalmente al reproducir repetidamente y mover la línea de tiempo. Restablecer los valores base al iniciar cada evaluación lunar y sobrescribirlos solo en fases correspondientes.

### [CODEX-LUNA-03] P2 — Vista previa pausada conserva emisor previo al cambiar de clase

En el laboratorio se pausó Luna a p=0,60 y se cambió a Impulso. La fase se mantuvo, la asignación del Monje quedó correctamente deshabilitada, pero el brillo izquierdo no se movió (0 m); el nuevo punto palmar estaba a **8,98 cm** del emisor anterior. La caché de `show_state` no invalida el resultado al cambiar de rig si estado/fase/cargas permanecen iguales. Corregir la invalidación al cambiar de avatar o pose, sin habilitar Luna para otras clases.

### [CODEX-LUNA-04] P2 — Pulido artístico residual

La separación violeta/ámbar mejora sustancialmente en el editor y en el laboratorio: en una misma región recortada de la descarga a fase 0,68, la saturación mediana de los píxeles luminosos aumentó de 0,114 a 0,259. Es una métrica localizada, no un resultado global. En el suelo gris del Santuario parte de la descarga sigue tendiendo a gris lavanda y se mezcla visualmente con la niebla del piso. La brasa en fase intermedia existe y el rostro mejoró, pero ambos pueden seguir perdiendo legibilidad según orientación. La comparación de gameplay cambió posición y rumbo del Monje, por lo que no demuestra una mejora universal de la cara. No es fallo bloqueante. Nota artística 8,5/10, no 9,2/10 independiente.

### [CODEX-LUNA-05] P2 — LEEME del ZIP desactualizado

El ZIP está íntegro, pero su guía aún dice que Shift en el suelo es RunFast y que 1/2/3 son antiguas acciones de Alma. V9/V10 usa Ctrl+WASD para RunFast, Shift para sprint y 1/2/3 como alias de 4/5/6. Tampoco describe Luna II V10. Actualizar el LEEME antes de una redistribución; no es un error del ejecutable.

## Evidencia y alcance

- [Arnés de Antigravity repetido](independent-harness.log), [regresión orgánica](independent-organic.log).
- [Prueba de partida con física activa (fuente)](review_live_luna.gd); [datos 60 FPS](live_fps60.json) y [datos 30 FPS](live_fps30.json), con muestras por mano y fase. [Captura de preparación a 30 FPS](live_fps30_053.png), [descarga a 30 FPS](live_fps30_060.png).
- [Verificación de integridad](package-validation.json). [Arranque headless](independent-release-headless.log), [Forward+](independent-release-forward_plus.log), [Compatibility](independent-release-gl_compatibility.log).
- La demostración original de Antigravity tiene el HUD actualizado: el vídeo a 20 FPS muestra 0% a 4,30 s y 30% por primera vez a 4,35 s, lo que encierra el evento previsto de 4,32 s. El objetivo conserva la vida; la proyección sigue siendo visual.
- Las pruebas de archivado, dedos y protección se repitieron con el arnés original y no se han confundido con la prueba adicional de partida real. No se efectuó una auditoría de zonas, rendimiento total, todas las habilidades ni un pase interactivo completo del EXE. No se cambió producción, preferencias reales ni Git.
