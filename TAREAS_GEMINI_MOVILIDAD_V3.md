# Gemini — Movilidad aérea v3 del Monje del Eclipse

Referencia: las dos grabaciones propias del 28 de noviembre de 2026. Diseñar movimientos originales, no calcar animaciones ni reutilizar recursos del juego de referencia. El Monje usa el rig Meshy existente, Godot 4.7.2, cámara isométrica y gráficos 3D con futura estética anime arcade.

1. Carrera astral: ciclo in-place dinámico, torso inclinado, brazos bajos y hacia atrás, apoyo breve de pies y continuidad de zancada.
2. Despegue desde carrera: impulso ascendente breve, transición fluida a planeo; no congelar ni reiniciar el personaje.
3. Planeo normal: torso casi vertical, brazos abiertos para equilibrarse, piernas extendidas y asimétricas, balanceo pequeño, sin pedaleo.
4. Propulsión aérea: clip original de aceleración, silueta más compacta e inclinada, distinto del planeo; diseñar transición de entrada y salida.
5. Aterrizaje: bajar los pies, amortiguar y enlazar inmediatamente con carrera o reposo.
6. VFX originales: estelas suaves de energía astral, partículas discretas, intensidad distinta para planeo y propulsión. Evitar efectos de terceros.

Entregar nombres, duración (Meshy mínimo 2 s), prompts en inglés de hasta 400 caracteres, variantes de loop, notas de retarget al rig existente y criterios de evaluación en vista frontal, lateral e isométrica. Proponer ajustes antes de consumir créditos. No repetir rigging. Mantener vuelo ilimitado, controles y velocidades existentes.

## Restricción corregida de altura (v5)
No existe ascenso continuo: un solo impulso de 1.35 m al salir de una superficie. El planeo y la propulsión mantienen la altura del despegue, sin límite temporal ni gasto de energía. Shift acelera solo horizontalmente; Ctrl reduce altura; F alterna planeo/descenso. No proponer mecánicas de acumulación vertical con Espacio.
