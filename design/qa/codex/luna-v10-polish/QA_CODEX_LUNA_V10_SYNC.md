# QA-010 — Revalidación independiente de Codex: Luna II V10 Sync

**Fecha:** 30/11/2026. **Veredicto: PASS del alcance Luna II V10 Sync. 0 P0, 0 P1 pendientes. Nota artística independiente: 8,8/10.** Se cierran los cinco hallazgos de la auditoría anterior; persistirían únicamente oportunidades opcionales de estilo, sin impedir el uso. Antigravity realizó la implementación; Codex únicamente elaboró pruebas y este informe, sin modificar código de producción o paquete.

## 1. Reproducción independiente de los hallazgos

Se volvió a ejecutar el mismo arnés `review_live_luna.gd` con etiquetas `codex_sync_fps60` y `codex_sync_fps30`. Se mantuvieron intactos los registros anteriores y los posteriores de Antigravity. Godot Forward+ se ejecutó con la escena real, física activa y animación automática, perfiles `APPDATA` temporales y paso fijo a 60/30 FPS (condiciones controladas, no medición del rendimiento de GPU). No se impuso manualmente el orden de actualización de pose/VFX.

| Métrica | Antes 60 FPS | Ahora 60 FPS | Antes 30 FPS | Ahora 30 FPS |
|---|---:|---:|---:|---:|
| Muestras por mano/fase | 606 | 606 | 304 | 304 |
| Error máximo respecto al punto palmar esperado | 40,70 cm | 0,000025 cm | 71,23 cm | 0,000025 cm |
| Muestras con error superior a 4 cm | 79 | 0 | 90 | 0 |
| Desplazamiento de luz al volver a fase 0,05 | 52,26 cm | 0 cm | 52,26 cm | 0 cm |
| Error tras cambiar de clase en vista previa pausada | 8,98 cm | 0 cm | 8,98 cm | 0 cm |

El error submicrométrico es únicamente precisión numérica de la medición, no una garantía física a todas las tasas de fotogramas. En las 910 mediciones de ambos ensayos, el centro de emisión coincidió con el punto previsto junto a la mano visible. Se conserva el desplazamiento intencional de 6,5 cm desde la muñeca hacia la palma. El reloj de la animación coincide con el del lanzamiento, el cambio de clase mueve el emisor al nuevo rig y la asignación de Luna continúa siendo exclusiva del Monje.

**[CODEX-LUNA-01] P1: CERRADO.** La evaluación lunar ahora ocurre después de `avatar_display.sync()`; la ruta manual y la limpieza cuando termina la habilidad conservan su comportamiento. No se manipuló el arnés de medición para obtener el resultado ni se apagó el efecto. La brasa se mantuvo en 43 muestras de puente a 60 FPS y 22 a 30 FPS.

**[CODEX-LUNA-02] y [CODEX-LUNA-03]: CERRADOS.** Luz y color reproducibles al volver a fase 0,05. El cambio de rig invalida el efecto previo aun con la fase pausada.

## 2. Calidad visual y mecánicas

**[CODEX-LUNA-04]: CERRADO en alcance.** Revisión de pares de capturas, vistas frontales y 24 instantes del vídeo nativo: mejor separación violeta/ámbar, brasa continua, origen claro y disipación. En el recorte de la descarga de estudio a fase 0,68, la saturación mediana de píxeles luminosos pasó de 0,259 a 0,371; en la vista U, de 0,259 a 0,340. Son regiones comparables, no una puntuación global objetiva. El HUD muestra 0% a 4,30 s y 30% a 4,35 s en el vídeo a 20 FPS. Este intervalo contiene el instante previsto de 4,32 s. En nuestras pruebas de la escena real, el primer muestreo fue en fase 0,60185 (4,333 s), consistente con un paso físico. Las muestras visuales no prueban todos los fotogramas de todas las poses.

Calificación artística: **8,8/10** frente a 8,5/10 en nuestra auditoría anterior. Quedan oportunidades opcionales: brasa intermedia algo tenue, ligera superposición de brillo frente al rostro durante la carga en ciertos ángulos; el entorno de suelo sigue ocupando parte del campo visual. No afectan el cierre del fallo de anclaje ni requieren otra ronda para esta entrega. Una posible actualización de geometría orientada a cámara al girar una vista pausada quedó como hipótesis de análisis estático, no como defecto reproducido de QA-010.

Coste inicial 25 Alma, retorno a reposo y +30 Ritmo único, mitigación de práctica, dedos del FBX, archivado y exclusividad del Monje: PASS del arnés de habilidad repetido. En las pruebas de escena real se verificaron dirección manual conservada, vida del objetivo sin cambio, transición de HUD, brasa, límite de iluminación y ausencia de residuos. No se incorporó daño ni autoapuntado.

## 3. Regresiones y paquete

- Regresión orgánica PASS: 19 estados, 1.159 muestras, 488 impactos y 101 muestras Luna (1.748 en total), tres valores de carga y limpieza.
- Catálogo de habilidades PASS: cinco clases, 21 habilidades, tres ranuras por clase; persistencia, cooldown y efectos.
- Paquete `windows_build/luna-energy-v10-sync/`: tamaños y SHA-256 correctos según manifiesto; ZIP CRC válido, su EXE tiene exactamente el mismo hash que el EXE externo; PE x64/PCK comprobados.
- **[CODEX-LUNA-05] CERRADO.** El LEEME dentro del ZIP coincide con el archivo externo, explica los controles V9 y Luna II V10.
- Arranque independiente del EXE en headless, Vulkan Forward+ y OpenGL Compatibility: salida 0 sin errores de carga de scripts/shaders. El lanzamiento completo de la habilidad se probó en la escena real del proyecto, no mediante interacción con el EXE empaquetado.

## 4. Evidencia

- [Datos y capturas 60 FPS](live_codex_sync_fps60.json) · [30 FPS](live_codex_sync_fps30.json) · [registro 60](codex-sync-fps60.log) · [registro 30](codex-sync-fps30.log).
- [Regresión orgánica](codex-sync-organic.log) · [Luna II](codex-sync-harness.log) · [21 habilidades](codex-sync-skills.log).
- [Verificación de integridad del paquete](codex-sync-package-validation.json) · [arranque headless](codex-sync-release-headless.log) · [Vulkan](codex-sync-release-forward_plus.log) · [OpenGL](codex-sync-release-gl_compatibility.log).
- Informe de implementación de Antigravity: `design/qa/antigravity/QA_LUNA_ENERGY_V10_SYNC.md`.

**Cierre:** aprobado para prueba y distribución local de Luna II V10 Sync. La auditoría no certifica el mundo completo, IA enemiga, rendimiento global ni las tareas pendientes de arquitectura. Sin cambios en preferencias del usuario ni push a GitHub.
