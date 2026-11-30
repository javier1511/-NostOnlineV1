# Incorporaci?n NostOnline V7

Godot 4.7.2 estable, Windows x64, Git LFS, Python 3.11+ y PowerShell. Instalar Godot y su plantilla oficial; abrir project.godot tras git lfs pull. Para exportar: `BuildWindows.ps1 -GodotPath <ruta de Godot console> -ReleaseName onboarding` (o BuildWindows.cmd con la ruta fijada por el proyecto).

Primera tarea propuesta: P01 Alba de Caliza a F01 Lindes de Alba, usando world/catalog.json y world_rules.gd. Preservar 5 clases, 18 monstruos, 20 habilidades, 22 clips, 13 acciones, guardados y arena. Trabajar en rama propia y PR. No compartir credenciales ni subir compilaciones o grabaciones hist?ricas. Los originales de Meshy y otros archivos de producci?n hist?rica se conservan localmente; esta entrega contiene la base runtime, no todo el archivo de arte. Revisar derechos de distribuci?n antes de una publicaci?n p?blica.

QA: review_meshy_roster_v7.gd, review_playable_classes_skills.gd, review_meshy_catalogue.gd y build-tools/review_meshy_bestiary_v7.gd; utilizar APPDATA temporal para no modificar preferencias. El manifiesto de release V7 est? en windows_build/release-manifest.json.
