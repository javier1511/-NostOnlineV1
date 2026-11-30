# NostOnline — VFX orgánicos V8

**Fecha:** 30/11/2026. Entrega local de la implementación, no certificación global del proyecto.

## Qué cambió

- Sustitución de aros sólidos, torus y figuras opacas en movilidad y ecos de combate por mallas Blender de viento irregular, estelas espectrales, degradados, motas y niebla estratificada. Carrera normal, sprint terrestre, planeo y sprint aéreo tienen intensidades diferentes. Los modos de guardia, restauración, tiempo y las ocho familias de símbolos de energía se distinguen por silueta, color, profundidad y disipación.
- Luna II conserva su FBX de 7,2 s sin retime ni neutralización de dedos. El Ritmo se entrega una sola vez a 4,32 s; se protege contra interrupciones de VFX y reduce el daño de entrenamiento 75% durante la canalización. Eligibilidad y archivado se respetan en L/U/4–6, con restauración reversible. Se redujo la escala del efecto de suelo 17%, se limitó el halo y se preservó la silueta. La vista de U se captura al clímax.
- HUD de habilidades sin solapamiento a 1280×720 y 960×540; atajos compactos, F9 restaura el entorno adecuado; 1/2/3 son alias de 4/5/6. B permite inspección segura hasta moverse o atacar. Las 18 estaciones del bestiario se recolocaron y los medallones decorativos se alinearon.
- 69 mapas PBR originales de las cinco clases/18 criaturas conservados con resolución fuente y compresión de GPU de alta calidad BC7/BC5; cache de suelas y culling conservador de retarget de criaturas fuera de encuadre.

## Evidencia visual y revisión externa

- [Luna antes y después](luna_antes_despues.jpg), [captura en partida](luna/luna_en_juego.png), [previsualización U](luna/habilidad_luna_editor.png).
- [Movilidad antes/después](movilidad_compara_sprint.jpg), [movilidad en escena real](movilidad_contacto.jpg), [combos y estados en partida](combos-contact.jpg), [ocho familias de efectos](combate/ocho-impactos-organicos.jpg).
- Gemini 3.1 Flash Lite evaluó exclusivamente capturas de nuestro juego: 7,8/10 en primera revisión, 8,1/10 en segunda, 8,5 organicidad y 9/10 diversidad en la segunda. Ver [informe inicial](gemini-review-v1.md) y [segunda revisión](gemini-review.md); esta última precede al último pulido de opacidad temporal, HUD y guardia. No es una prueba funcional ni una calificación de la última modificación no reevaluada.
- Antigravity: se le encargó QA-008 en la conversación de revisión de calidad, después de atender sus QA-006/007. [Encargo](../../qa/antigravity/TAREAS_QA_ORGANIC_V8.md) y resultado independiente cuando esté disponible.

## Validación local

- [Luna II](qa-luna-headless.log) y [Forward+](qa-luna-forward-plus.log): archivado, reapertura, dedos, reloj, clímax, protección y limpieza PASS.
- [Prueba de ocho combinaciones J/K](qa-combos-headless.log): verdes los marcadores reales de los clips Meshy, guardia y estados temporales.
- [HUD y cambio de calidad F9](qa-hud-f9.log): solapamiento 0 px², selector oculta y restaura atajos, nuevo perfil intacto.
- [Bestiario](qa-bestiary-gallery.log): 18 estaciones, 90 obstáculos, cero conflictos, inspección segura, retorno a combate y alias de teclas.
- [Rendimiento y formatos](QA_RENDIMIENTO_VRAM_V8.md): 69/69 mapas válidos en Vulkan y Compatibility; en RTX 4070 Laptop, medición nativa Forward+ 1.259 MiB VRAM total, Compatibility 911 MiB. Referencia histórica V7 2.231 MiB, comparación no A/B exacta. Pendiente presupuesto objetivo 750 MiB y carga por zonas; no se redujo geometría ni resolución.

## Límites pendientes

No se afirma que las 21 habilidades usen todos clips Meshy: Luna II es la importada especial, otras permanecen en bibliotecas propias. No se reemplazan humanoides ni ropa que el usuario seleccionó. La auditoría completa de alto rendimiento, poses, vestimenta y arquitectura de mundo modular sigue siendo un trabajo independiente. No se han utilizado assets extraídos de otros juegos. No se realizó push ni se sustituyó la antigua compilación del usuario.

## Cierre de la entrega final

Antigravity entregó [QA-008: PASS del alcance VFX/Luna, 0 P0 y 0 P1 nuevos](../../qa/antigravity/QA_ORGANIC_V8.md). Su informe verificó el hash del paquete anterior al último pulido. Sus cuatro P2 fueron atendidos en el árbol final: bruma menos regular, flare elevado 0,12 m, aviso de B abreviado, y exclusión de `tmp/` mediante `.gdignore`. También se aplicó el último pulido Gemini: menos opacidad temporal, sombra y contraste de barra, variación de membrana, intensidad central lunar reducida. Se hicieron de nuevo las fases de efectos y la Luna en Forward+.

- [Prueba de 1.748 fases y 28 capturas](qa-organic-final.log).
- [Prueba de Luna tras el pulido](qa-luna-forward-plus.log).
- Ejecutable Windows x64 y ZIP generados en `windows_build/organic-vfx-v8/`, con manifiesto final y prueba ZIP/PE. Hashes finales comprobados localmente; no atribuirlos a la auditoría anterior de Antigravity.
- Arranque del binario final: [headless](release-smoke-headless.log), [Vulkan Forward+](release-smoke-forward-plus.log), [OpenGL Compatibility](release-smoke-compatibility.log) con código de salida 0 y sin errores de recursos o shaders detectados en esos registros.

El último pulido se verificó localmente, no se solicitó otra evaluación Gemini para evitar consumir más cuota. Se conserva la nota de 8,1/10 de la segunda revisión, sin atribuir una puntuación inventada a la compilación posterior.
