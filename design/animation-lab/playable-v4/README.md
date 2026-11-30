# NostOnline — cinco personajes jugables y taller sencillo

## Uso

- **C / Cambiar personaje**: cinco tarjetas. Monje del Eclipse, Impulso, Espectro, Arcanista y Centinela. Los IDs internos 3–7 permanecen estables; Coloso, Quimera y Vendaval ya no son seleccionables. No se borraron sus modelos ni las preferencias históricas.
- **U / Editar habilidades**: elegir personaje, seleccionar una de sus cuatro habilidades originales, pulsar «Probar efecto», asignar a 4/5/6 y pulsar «Jugar con esta clase». Las ranuras, recargas y efectos corresponden a cada personaje. Las tres tarjetas de la barra inferior son clicables y muestran el estado de Alma y recarga.
- **L / Laboratorio**: selector de personaje + vista previa, botones rápidos Correr/Sprint/Planear, ranura compatible y «Usar este movimiento». «Jugar con este personaje» selecciona la clase real. Las herramientas de revisión técnica siguen disponibles con «Avanzado». **V** mantiene el editor completo de movimientos.

El Monje inicia con una adaptación riggeada del GLB entregado por el usuario. El archivo original y sus texturas se conservaron; la copia ejecutable reduce la geometría a 179.999 triángulos, conserva las tres imágenes de textura byte a byte, y se adaptó a 54 huesos. No lleva la armadura ni los accesorios anteriores. El modelo aparece en el juego, en C, en la vista de habilidades y en L.

## Habilidades

20 habilidades originales (cuatro por clase), tres equipables; las cuatro alternativas permiten curación, restauración de Alma, protección, medidor temporal y velocidad de viaje. Los combos y las acciones de Alma previas siguen disponibles. El panel prueba animaciones y efectos libres de coste, y las ejecuciones reales aplican efectos y recargas. No se implementó todavía un editor para inventar libremente una habilidad nueva desde cero; el jugador asigna las del catálogo existente.

## Verificación

`review_playable_classes_skills.gd` verifica las 20 ejecuciones por teclas reales, efectos numéricos, velocidad de viaje, menú U y asignación, clic de barra, selector C, cambios de clase, laboratorio y 145 clips. Las pruebas usan perfiles desechables; no modifican preferencias reales. `regressions.log` contiene las pruebas adicionales de catálogo, asignaciones, selector y presentación. El nuevo modelo fue comprobado visualmente en seis poses y una ruta real de locomoción, no en cada uno de los 145 clips.

Capturas reales: `01-juego-monje.png`, `02-selector-personajes.png`, `02-habilidades-monje.png`, `03-editor-habilidades-960.png`, `05-laboratorio-simple.png`.
