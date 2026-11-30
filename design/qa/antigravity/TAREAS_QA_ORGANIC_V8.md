# QA-008 — Revisión independiente de NostOnline, VFX orgánicos V8

**Propósito:** Antigravity QA independiente. Revisar la compilación local `windows_build/organic-vfx-v8/NostOnline.exe` (cuando exista) y el código fuente actual. No modificar el perfil real, no sustituir archivos del usuario, no publicar ni exportar referencias de terceros. Usar perfil temporal y dejar evidencias reproducibles en `design/qa/antigravity/evidence-qa008/` y un informe `QA_ORGANIC_V8.md`.

## Criterios de cierre QA-007-LUNA

1. Luna II: duración de Meshy nativa de 7,2 s; conservar dedos autorados, una única entrega de +30 Ritmo a 4,32 s, 25 Alma de coste, protección 75% contra pulsos de entrenamiento, regresión a reposo sin residuos. Los eventos pasivos de recarga y tiempo no deben apagar la presentación. F9 durante una canalización debe restaurar el nuevo perfil, no el anterior.
2. `L` archiva reversiblemente y `U` no ofrece el clip archivado; la ranura 4/5/6 queda desactivada sin perder asignación; restaurar el clip reanima la ranura. La asignación de Luna es exclusiva del Monje. Verificar por prueba y por interfaz real.
3. Revisar en pantalla la legibilidad de manos, cara y pose. El suelo lunar es una niebla turbulenta y el clímax tiene área reducida, sin corona de alambre y sin saturar torso. Revisar también la vista de U en fase 0,60.

## Criterios QA-006 relevantes para esta iteración

- H no solapa la barra de habilidades a 1280x720 ni 960x540; atajos L/V/F9/C compactos, ocultos al abrir selector/modal. El HUD debe ser legible frente a partículas.
- B visita las 18 criaturas sin daño involuntario mientras se inspecciona; mover o iniciar acción vuelve a entrenamiento. Comprobar que los hogares y los puntos de inspección no atraviesan props del Santuario V2. 1/2/3 son alias de 4/5/6, sin coste oculto ni VFX heredado.
- Verificar modelos originales intactos (Meshy), texturas BC7/BC5 de calidad alta, mipmaps, resolución sin reducir, memoria de texturas y VRAM en ambos renderers; medir carga inicial y primer cambio de clase en hardware real. No confundir estimaciones de datos comprimidos con mediciones GPU reales. El cache de suelas y el culling de animación de criaturas deben conservar contacto de pies y coherencia al reingresar en el encuadre.
- Criterio artístico: comparar con `design/animation-lab/organic-vfx-v8/`: Luna, ocho impactos, estados de energía, correr, sprint, planeo, sprint aéreo. No debe haber grandes polígonos decorativos rígidos, anillos sólidos o bloom blanco que oculte al personaje. Mantener variantes distinguibles y transición limpia a reposo. Las marcas fijas del propio escenario no cuentan como efectos de habilidad. La movilidad aérea rápida debe superar a planeo sin tapar la silueta.
- Documentar por separado las brechas que continúan (triángulos de modelos, carga por zonas y arquitectura de mundo, animaciones Meshy para las habilidades todavía procedurales, pose y vestimenta). No exigir bajar calidad de modelos sin comparar muestras.

## Entrega

Veredicto PASS / CONDITIONAL FAIL / FAIL, P0/P1/P2 con pasos verificables y evidencia visual/mediciones. Validar manifiesto del binario y ZIP contra hash y tamaños. Revisar también `gemini-review.md` en organic-vfx-v8; Gemini es evaluador visual y no certifica resultados funcionales. No usar videojuegos de referencia como assets del proyecto.
