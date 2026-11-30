# Demo de las Almas — catálogo de aprobación

## Dirección artística

NostOnline conserva su cámara isométrica, estética pixelada nítida y objetivo Web/Chrome. Desde el nivel 1, todos los atuendos son reliquias épicas usadas: bordados gastados, metal patinado, costuras, telas remendadas y ornamentos antiguos. La progresión futura hará evolucionar el brillo y la identidad del alma, no partirá de prendas pobres. Las láminas son conceptos originales para modelado posterior, todavía no son modelos ni sprites del juego.

## Ocho clases: dos opciones de atuendo

| Clase | A | B |
|---|---|---|
| Coloso | Armadura de placas antiguas, capa roja | Armadura oscura, manto claro desgarrado |
| Quimera | Verde musgo, adornos de hueso | Manto borgoña y piel envejecida |
| Vendaval | Mantos de plumas en ocre | Capas grises y faja turquesa |
| Monje del Eclipse | Azul gastado, faja naranja y bordados | Azul nocturno, ornamentación solar dorada |
| Impulso | Cuero oscuro y manto rojo | Tejido gris azulado con correas |
| Espectro | Capucha y capas violetas | Vestidura marfil y malva etérea |
| Arcanista | Robas verdes y púrpuras, foco astral | Manto granate y círculos dorados |
| Centinela | Acero oscuro y capa azul, espadón | Armadura oscura y capa ceniza, espadón |

Láminas: [Clases 1–4](classes_a.png) y [Clases 5–8](classes_b.png). Recomendación inicial: A del Monje para respetar su identidad azul y naranja; A del Centinela para su silueta de caballero con espada grande a dos manos.

## Preparación de poderes del alma

El poder nace del alma, no del equipo. El atuendo identifica la clase pero no es su fuente de poder. La lámina [Posturas A–F](soul_poses.png) propone seis gestos de canalización, sin programar habilidades nuevas:

- A — Núcleo interior: manos próximas al pecho, brillo turquesa.
- B — Sello astral: gesto sereno y luz concentrada ante el torso.
- C — Apertura: brazos extendidos con partículas orbitales.
- D — Comunión: manos juntas dentro de un círculo luminoso.
- E — Llamado celeste: mano elevada hacia un glifo astral.
- F — Eco del alma: figura espiritual translúcida que emerge detrás.

El jugador debe elegir qué gestos y atuendos desarrollar antes de modelar nuevos personajes o crear sus habilidades diferenciadas.

## Bestiario visual

- [C01–C06](monsters.png): Litóptero de Alba, Zancudo de Brisa, Brote Caminante, Rescoldo Errante, Escarabajo de Coraza y Autómata de Relojería.
- [C07–C12](monsters_2.png): Silfo de Resina, Mastín de Ceniza, Espora Nocturna, Gólem de Mica, Mantis de Pantano y Centinela de Escarcha.
- [C13–C18](monsters_3.png): Salamandra de Escoria, Espectro de Marea, Avispón de Cumbre, Arbolario de Esporas, Titán de Obsidiana y Coloso de Forja.

Se respetan nombres y familias del bestiario del proyecto. Los seis jefes siguen definidos en el [bestiario textual](../gemini-world/03_bestiario_y_jefes/bestiario_y_jefes.md); aún no hay arte nuevo de los jefes.

## Demo funcional

- C abre/cierra el selector de las ocho clases; 1–8 o clic seleccionan. Se puede cambiar en reposo en tierra, sin reiniciar progreso, Alma ni tiempos de recarga.
- Cada clase tiene nombre, tipo de alma y tinte propio temporal; todas comparten el personaje y las animaciones actuales hasta que se apruebe el arte.
- Eco Eterno es un autómata de práctica que conserva su integridad y contabiliza el total recibido sin morir ni reaparecer. No reemplaza al Inmutable.
- La base de movilidad y combate se conserva, incluido bloqueo de dos usos y pausa temporal.
- Verificación: selección de ocho clases, 12 contactos consecutivos (total 276) contra Eco Eterno, regresión de cadenas, bloqueo, pausa temporal, movilidad y presentación. Exportación Web actualizada y archivo servido por HTTP 200; falta validación visual interactiva en Chrome.

## Selección aprobada — 28 de noviembre de 2026

- Las ocho clases usan B como concepto definitivo. En el demo se muestran sus retratos B y se aplican los colores de tela, ribetes, mantos, capas con costuras y adornos de identidad a la base animada existente. Centinela tiene además una silueta decorativa de espadón. Estos son adelantos de vestuario procedurales; aún requieren modelos animados individuales para igualar la ilustración.
- El Monje del Eclipse usa D (Comunión): anticipación animada de 0.92 s, manos próximas a la altura del pecho, círculo astral dorado, segundo aro turquesa, luz en el suelo y motas. Se activa con 1, 2 o 3 antes del efecto astral de prueba. No modifica los combos J/K ni la recarga de guardia.
- Los 18 monstruos del catálogo residen en la zona de pruebas como sprites pixelados 2.5D extraídos de las láminas aprobadas. Todos conservan 100 de integridad y un contador acumulado, responden visualmente a los contactos y no mueren ni se reconstruyen. B permite pasar al siguiente monstruo; se conservaron los autómatas históricos (incluido Eco Eterno) para no romper pruebas previas.
- La regla de inmortalidad de estas 18 criaturas es exclusiva del demo. El bestiario no tiene todavía animaciones esqueléticas propias, IA individual ni modelos multivista.
- Verificación: review_demo_b.gd (18 monstruos, 54 contactos confirmados, todas las texturas, pose D, selector B), revisión visual nativa y regresiones de cadenas, guardia, tiempo y HUD.

## Corrección de arte: archivos originales B

Los retratos del selector se extraen directamente de las láminas originales, sin reemplazarlos por reinterpretaciones. Los recursos de exploración rechazados en modelos-b quedan fuera de la importación y de la compilación; no se usan en juego. Pendiente de confirmar si el alcance de "clases B" es la lámina classes_b.png (Impulso, Espectro, Arcanista, Centinela) o la fila B de las ocho clases.
La última revisión visual externa real fue v2: 5.25/10. No se ha solicitado una nueva evaluación después de la corrección, dado el trabajo local.
Running Arc, del FBX del usuario, está disponible en F3 como alternativa de carrera normal; la carrera rápida original se mantiene para evitar regresiones. La postura D y los 18 monstruos inmortales se conservan.
