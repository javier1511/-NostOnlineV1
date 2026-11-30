# Monje de Luna II

Fuente: ZIP Meshy del usuario (FBX sin skin, 60 fps). Retarget Blender a rig t?cnico de 54 huesos, 433 muestras, 7.2 segundos ?ntegros; animaci?n sin duplicar malla ni texturas. `monje_luna_2.json` conserva SHA256 del FBX y QA. Recursos runtime: `meshy_skill.res`, `meshy_skill_runtime.gd`; el efecto original usa `lunar_skill_floor.gdshader` y el m?dulo de presentaci?n. VFX por fase: carga, corona lunar, sello emisivo, part?culas, destello y expansi?n, oscurecimiento temporal de entorno, retorno limpio.

Se a?adi? como quinta habilidad del Monje (21 total); conserva las cuatro anteriores. Prototipo: consume 25 Alma, a?ade 30 Ritmo, recarga 18 s, no da?o nuevo a los objetivos. El usuario puede elegir o quitar de ranuras con U. L > Luna II > Asignar habilidad abre selecci?n directa. Eliminar movimiento oculta un clip de cat?logo L y V de forma persistente, conservando fallback t?cnico; Ver eliminados permite restaurarlo.

Pruebas: review_luna_skill.gd, review_playable_classes_skills.gd, review_meshy_catalogue.gd. Capturas nativas Forward+ en esta carpeta.
