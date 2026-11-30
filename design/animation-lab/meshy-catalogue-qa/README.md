# Catálogo activo de Meshy

El laboratorio y el taller de asignaciones muestran **22 animaciones de procedencia Meshy comprobada**, agrupadas en reposo y giros, tierra, vuelo y combos. Se conservan 13 acciones compatibles para las cinco clases jugables.

| Fuentes | Cantidad | Procedencia local |
|---|---:|---|
| Reposo, giros, paso atrás, transición y sprint | 6 | `assets/characters/eclipse-monk/locomotion/animation_glb.glb` y `meta.json` (tarea Meshy `animate` completada) |
| Travesía y movilidad de primera generación | 7 | `assets/characters/eclipse-monk/mobility/download-manifest.json`, con archivos originales |
| Travesía y movilidad V4 | 6 | `assets/characters/eclipse-monk/mobility_v4/download-manifest.json`, con archivos originales |
| RunFast | 1 | FBX de Meshy de 60 fps entregado por el usuario, retarget en Blender, recurso `meshy_runfast.res` |
| Combo 1-2 y combo de patadas | 2 | Dos FBX de Meshy de 60 fps entregados por el usuario, retarget en Blender y recurso `meshy_combat.res` |

`meshy_animation_catalog.gd` es la lista explícita de recursos admitidos. Además de esta procedencia documentada, cada entrada debe existir en el `AnimationPlayer` real para aparecer en las opciones. El laboratorio copia únicamente esos recursos y no genera candidatos procedurales. Modificar los filtros, buscar o activar Avanzado no puede volver a mostrar las antiguas animaciones de prueba.

## Uso

- **L:** elige personaje, abre un clip Meshy, revisa la animación y selecciona su acción compatible. Los botones rápidos abren carrera, sprint, planeo y los dos combos.
- **V:** selecciona una acción, uno de los clips compatibles y **Aplicar y guardar**. Los giros en reposo y el paso atrás se pueden revisar, pero no se ofrecen para una acción incompatible.
- **WASD:** carrera Meshy natural. **Shift:** RunFast; ambos son opciones reasignables.
- **J/K:** Combo 1-2 y combo de patadas. Cada uno se puede asignar a cualquier clase, o al cierre de cadena.

Las poses internas de protección, habilidades, cierre de transición y otras mecánicas sin toma Meshy equivalente no aparecen como clips seleccionables. Los recursos históricos permanecen disponibles para desarrollo, pero no son parte de este catálogo. Las animaciones de movimiento continuas conservan sus tiempos de fuente; las transiciones adaptan únicamente un tramo del clip original al reloj físico del juego. Los combos se reproducen completos.

## Preferencias

Los valores antiguos que aún son compatibles se conservan. En perfiles v1 solamente, la elección anterior de `style/normal` o `style/runfast` para WASD pasa a la carrera Meshy natural, corrigiendo el defecto visual de V5; RunFast sigue disponible en Shift o para una reasignación explícita posterior. Los valores activos sin una fuente Meshy admitida se dejan de aplicar. El archivo original no se modifica al cargar: antes del próximo guardado se escribe un respaldo byte por byte con sufijo `.pre-meshy-*.bak` en el mismo directorio. Los datos de las clases retiradas permanecen archivados. La prueba utiliza su propio perfil temporal, sin tocar las preferencias del usuario.

## Comprobación

En Godot 4.7.2 se verifica el catálogo real, las 13 acciones, las cinco clases, la procedencia de los clips, el rechazo de fuentes incompatibles, las asignaciones, el respaldo exacto de los perfiles y los paneles L/V. Se revisó también la interfaz con renderizado nativo Forward+.

- [Informe Forward+](qa-forward_plus.json)
- [Laboratorio de Combo 1-2](01-laboratorio-combo.png)
- [Vista avanzada del combo de patadas](02-laboratorio-avanzado.png)
- [Asignación de combos por clase](03-asignaciones-combos.png)

```powershell
$godot = "$env:LOCALAPPDATA\NostOnlineTools\Godot\Godot_v4.7.2-stable_win64_console.exe"
& $godot --headless --path . --script res://review_meshy_catalogue.gd
& $godot --path . --resolution 96x96 --rendering-method forward_plus --script res://review_meshy_catalogue.gd -- --capture
```

Las pruebas históricas de los bancos procedurales (Windstride, estilos y golpes de clase) conservan sus evidencias de esas entregas. La prueba de catálogo de esta entrega las sustituye para validar la interfaz pública vigente.
