# QA técnico V8 — rendimiento y texturas

Implementación local, 30/11/2026. El resultado no sustituye la auditoría global independiente de Antigravity.

## Importación VRAM del roster Meshy

**69/69 mapas PBR** de las 5 clases y 18 criaturas pasaron importación y lectura real en Vulkan Forward+ y OpenGL Compatibility (RTX 4070 Laptop). Se comprobó qué textura usa cada material de cada GLB: albedo y metálico/rugosidad usan BC7/BPTC, las normales BC5/RGTC. Son 46 + 23 recursos con mipmaps y resolución original, sin cambiar PNG/JPG/GLB ni retratos. Los SHA-256 de las 69 fuentes permanecieron intactos. No se redujo geometría ni resolución.

| Indicador medido | Forward+ | Compatibility |
|---|---:|---:|
| Mapas comprimidos leídos desde materiales | 69/69 | 69/69 |
| Suma de mapas de 23 modelos (no residentes simultáneamente) | 528,00 MiB | 528,00 MiB |
| VRAM escena real inicial, 1280 × 720 / Alto | 1.258,81 MiB | 911,12 MiB |
| Texturas, escena inicial | 975,18 MiB | 781,35 MiB |
| Instanciación escena (`add_child` hasta retorno) | 2.234,51 ms | 1.650,60 ms |

Referencia histórica QA006 V7: 2.230,8 MiB de VRAM inicial total, 1.949,0 MiB de texturas iniciales y 12.252,2 ms de instanciación. V8 indica aproximadamente **44% menos VRAM total y 50% menos memoria de texturas**, pero no es una prueba A/B controlada de la misma revisión. La VRAM total supera la meta de 750 MiB; faltan carga por zona y otras mejoras. No se probó hardware integrado ni tarjetas sin soporte BC7. Los recursos se importaron con Forward+ y se verificaron en ambos renderizadores.

En Monje y Litóptero, prueba aislada contra las fuentes: 1024 muestras por mapa, error absoluto medio de canales de aproximadamente 0,12–0,50% (normales R/G) y visualización efectiva en ambos renderizadores. Muestreo localizado, no garantía de fidelidad píxel a píxel de los 69 mapas.

- [Configuración, rutas, hashes y metadatos](qa-texturas-configuracion-vram.json).
- [Sonda Forward+](qa-texturas-runtime-forward_plus.json) · [captura](texturas-runtime-forward_plus.png).
- [Sonda Compatibility](qa-texturas-runtime-gl_compatibility.json) · [captura](texturas-runtime-gl_compatibility.png).
- [Muestra aislada Forward+](qa-texturas-aislado-forward_plus.json) · [Compatibility](qa-texturas-aislado-gl_compatibility.json).
- [Documentación de Godot: importación de imágenes](https://docs.godotengine.org/en/4.7/tutorials/assets_pipeline/importing_images.html).

## Retargeting, caché de suelas y visibilidad de criaturas

**5/5 clases verificadas** en `arcade_view.tscn` headless: cinco selecciones iniciales miden suelas y cinco cambios subsiguientes usan caché sin retener GLB ni textura. Altura de suela en reposo 5,000–5,001 mm; error de composición inferior a 0,0001 mm, seis transformadas de huesos compartidas por hasta 64 muestras.

- Las 18 criaturas mantienen modelo y pose. Un `VisibleOnScreenNotifier3D` y evaluación conservadora de límites evitan actualizar animación fuera del frustum. En 270 llamadas fuera de cámara, **0 retargets**. Reentrada en tiempo actual (tick 100, t=5 s), diferencia máxima 0,00069 rad y suelo a 0 m.
- Medición headless previa a compresión: cambio de clase completo 659–777 ms en frío y 602–695 ms en repetición; no se alcanzó la meta real de 180 ms. La carga GLB y materiales sigue siendo relevante.
- [Datos de prueba](qa006_performance_headless.json) y [script reproducible](qa006_performance_organic.gd).

## Limitaciones

No se cambiaron fuentes de modelos/texturas, animaciones, resolución, calidad geométrica, persistencia ni física. Estas pruebas no implican estabilidad de 30 minutos, 120 FPS sostenidos, carga asíncrona por zona ni aprobación global de QA006.
