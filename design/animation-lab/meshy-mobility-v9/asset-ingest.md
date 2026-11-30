# Importaci?n de animaciones Meshy ? Running.zip

Se verificaron los siete ZIP internos del archivo entregado por el usuario. Solo se extrajeron los FBX a una carpeta temporal; no se duplicaron mallas ni texturas dentro del juego. Los movimientos RunFast y Luna II tienen el mismo SHA-256 de fuente que los ya integrados, conserv?ndose su versi?n validada. Los otros cinco movimientos se muestrearon a 60 fps con Blender y se retargetearon al rig can?nico de 54 huesos, conservando longitudes, escalas y contactos.

| Movimiento | Toma completa | Intervalo ?til (frames) | Duraci?n jugable | Bucle | Suela (rig fuente del juego) |
|---|---:|---|---:|---|---|
| runfast | 0.467 s | Existente, hash id?ntico | 0.867 s | ? | ? |
| run | 2.233 s | 65?117 | 0.867 s | S? | 0.40?4.27 cm |
| walk | 6.667 s | 65?138 | 1.217 s | S? | 0.40?0.97 cm |
| sprint | 17.400 s | 772?826 | 0.900 s | S? | 0.40?5.93 cm |
| luna | 7.200 s | Existente, hash id?ntico | 7.200 s | ? | ? |
| stop | 3.400 s | 120?205 | 1.417 s | No | 0.40?11.30 cm |
| glide | 7.300 s | 208?395 | 3.117 s | S? | No aplica (a?reo) |

## Decisiones de edici?n y calidad

- Stage Walk contiene entrada, caminata, parada y pose; se extrajo un ciclo de dos pasos de la caminata.
- Run contiene varias zancadas y desplazamiento; se escogi? un ciclo equilibrado y se elimin? el desplazamiento horizontal del esqueleto.
- Sprint contiene 17.4 s de carrera, giros, saltos y movimientos no c?clicos. Se eligi? una secci?n de zancadas alternas; se rechaz? un segmento m?s veloz con ambos pies persistentemente detr?s del cuerpo. La velocidad de juego y la posici?n horizontal dependen del controlador, no de las traslaciones FBX. El tempo base estimado de cada clip est? en el manifiesto.
- Detenerse contiene una carrera previa; se conserva el tramo final de frenada y recuperaci?n, como animaci?n de una sola reproducci?n.
- Planear contiene entrada terrestre y fase sostenida. Se conserv? la fase a?rea, en bucle, sin anclar las botas al suelo.
- En la revisi?n de Gemini se solicit? acentuar inclinaci?n en Run, contrapeso al frenar y asimetr?a al planear. Se corrigieron las poses de torso y brazos sin alterar la articulaci?n ni trayectoria de las piernas. Run gana 10? de inclinaci?n de pecho, Sprint 8?, freno contrapeso de hasta 21? hacia atr?s, y planeo banca suave y desplazamientos asim?tricos de brazos. El contacto de caminata se ajust? a menos de un cent?metro.
- Datos: 456 muestras de los cinco movimientos nuevos; 162 pistas por clip; ra?z X/Z constante; inicio y final id?nticos en los cuatro bucles; suela m?nima 4 mm en las poses terrestres. Las mediciones de suela corresponden al rig can?nico y no sustituyen las pruebas del modelo visible durante la partida.

## Reproducibilidad

- `build-tools/import_meshy_mobility_blender.py`: selecci?n, muestreo y retarget de las siete fuentes.
- `source-manifest.json`: SHA-256 de cada FBX, ventanas seleccionadas, motivos y m?tricas.
- `build-tools/pack_meshy_mobility.gd`: empaquetado nativo, 60 fps, recursos de animaci?n solamente.
- `assets/characters/eclipse-monk/locomotion/meshy_mobility.res` (736,349 bytes), biblioteca `meshy_mobility`.
- SHA-256 del recurso: `4762a62034e6d41384aa44292a8d812502de0e9ea84310a4af904d28c5135bff`.
