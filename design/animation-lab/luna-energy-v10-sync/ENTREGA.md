# Entrega de evidencia — Luna II V10 Sync (`QA-010`)

Evidencia generada en vivo (física `_physics_process` activa y `AnimationPlayer` automático en Vulkan Forward+) para verificar la corrección de sincronización post-pose y los 4 `P2` reportados por Codex en `QA_CODEX_LUNA_V10_POLISH.md`.

## Archivos principales
- `Luna-II-energia.mp4`: vídeo H.264 (`960x540`, `20 fps`, `145` fotogramas / `7.25 s`, `1,249,776` bytes) grabado en escena real con física y animación automáticas.
- `santuario_frontal_026.png`, `048.png`, `060.png`: comprobación multiángulo en orientación frontal por defecto (`rotation.y = 0 rad`).
- `luna_en_juego_115.png`, `155.png`, `208.png`, `259.png`, `291.png`, `320.png`: secuencia en vivo orientada manualmente hacia `ECO 01` sobre el medallón del Santuario.
- `laboratorio_luna.png`, `luna_026..085.png` y `habilidad_luna_editor.png`: vistas en Laboratorio (`L`) y Editor de habilidades (`U`).
- `qa-headless.log`, `qa-forward-plus-final.log`, `qa-video-record.log`, `qa-organic-regression.log`: registros de pruebas automatizadas (`ExitCode = 0`).
- `release-headless-check.log`, `release-vulkan-check.log`, `release-opengl3-check.log`: arranque aislado del ejecutable `windows_build/luna-energy-v10-sync/NostOnline.exe`.
