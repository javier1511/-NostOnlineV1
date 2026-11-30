# NostOnline Windows x64 — versión nativa

## Entrega

- [Ejecutable autónomo](../../../windows_build/NostOnline.exe): PE x86_64 con paquete Godot incorporado.
- [ZIP portátil](../../../windows_build/NostOnline-Windows-x64.zip): ejecutable, modo compatible y guía.
- [Manifiesto de versión, tamaños y SHA-256](../../../windows_build/release-manifest.json).

No se requiere editor de Godot ni privilegios de administrador para ejecutar el juego. Extraer el ZIP entero, no ejecutar desde dentro de él. No se han instalado accesos directos ni modificado configuraciones de seguridad de Windows. El ejecutable de desarrollo no está firmado.

El paquete se construyó con la plantilla de exportación oficial Godot 4.7.2. Se obtuvo únicamente el miembro Windows x64 verificando longitud, CRC de ZIP y SHA-256 local, mediante petición por rangos, evitando descargar el archivo completo de 1.28 GB.

## Calidad gráfica

| Perfil | Resolución | Antialiasing | Forward+ |
|---|---|---|---|
| Ligero | 82% de la vista, máximo 1600 px de ancho | Sin MSAA | AO y glow desactivados |
| Equilibrado (predeterminado) | Resolución de la vista hasta 1920×1080 | 2× MSAA | SSAO moderado, glow HDR, sombras suaves Ultra |
| Alto | Resolución de la vista hasta 2560×1440 | 4× MSAA | SSAO un poco más intenso, glow HDR, sombras suaves Ultra |

**F9** alterna y guarda calidad, **F8** muestra FPS y tamaño real, **F11** alterna pantalla completa. El modo compatible OpenGL conserva la geometría, el antialiasing y la escala, sin forzar efectos exclusivos de Forward+.

[Equilibrado Forward+](perfil-1-forward_plus.png) · [Alto Forward+](perfil-2-forward_plus.png) · [QA de los tres perfiles](qa-forward_plus.json) · [QA OpenGL](qa-gl_compatibility.json).

## Verificaciones

- Compilación autónoma probada desde el EXE con Vulkan Forward+ en NVIDIA RTX 4070 Laptop y con OpenGL Compatibility; ambos procesos terminaron 0 sin errores de scripts.
- 3 perfiles, persistencia temporal, teclas F9/F8 y apertura del laboratorio y selector validados nativamente.
- 142 clips y ocho clases intactos; pruebas de asignación, catálogo y locomoción conservadas.
- [Registros de arranque](../../../windows_build/runtime-smoke.json).
- [Pruebas detalladas de render](../isometric-pilot/native-render-probe/README.md).

No se ha medido todavía una sesión extensa de FPS; no se afirma un rendimiento mínimo. El modo Alto tiene coste de GPU mayor. Los perfiles y movimientos se guardan en el perfil local de Windows. Los datos de la aplicación web anterior no se sincronizan automáticamente.

## Construcción y mantenimiento

`BuildWindows.cmd` ejecuta el export reproducible mediante Python y verifica el EXE, paquete integrado, ZIP y hashes. Existe también `BuildWindows.ps1` para entornos con ejecución de scripts permitida; la compilación final no requirió cambiar la política de seguridad de PowerShell.

**Windows es el único destino activo.** Se archivó el antiguo lanzador, compilación y preset web; se detuvo el servidor local. Ver `design/archive/web-retired-2026-11-29/` si alguna vez se necesita recuperar un respaldo histórico.

**Control de calidad independiente:** [tareas de Antigravity](../../qa/antigravity/TAREAS_QA.md).
