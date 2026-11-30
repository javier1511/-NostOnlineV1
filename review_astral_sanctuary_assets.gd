extends SceneTree
## Runtime import QA of the original Blender sanctuary props, independently of
## the main scene and without modifying production or exported builds.
const ROOT_DIR := "res://assets/art/astral-sanctuary-v2/"
const ASSETS := {
	"altar_lucero.glb": Vector3(1.25648,1.28680,1.25648),
	"farol_aurora.glb": Vector3(0.50813,1.85500,0.50813),
	"pilar_eclipse.glb": Vector3(0.90540,2.83660,0.90540),
	"jardinera_loto.glb": Vector3(1.32669,0.92049,1.32669),
}
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	for file in ASSETS:
		var state := GLTFState.new()
		var doc := GLTFDocument.new()
		var err := doc.append_from_file(ProjectSettings.globalize_path(ROOT_DIR+file),state)
		assert(err==OK,file+" cannot be read as runtime GLTF")
		var scene: Node3D = doc.generate_scene(state)
		assert(is_instance_valid(scene))
		root.add_child(scene)
		await process_frame
		var visuals := scene.find_children("*","MeshInstance3D",true,false)
		assert(not visuals.is_empty())
		var total := AABB()
		var initialized := false
		var normals:=0
		var surfaces:=0
		for visual in visuals:
			var mesh: Mesh = visual.mesh
			assert(is_instance_valid(mesh))
			var aabb: AABB = visual.global_transform*mesh.get_aabb()
			total=aabb if not initialized else total.merge(aabb)
			initialized=true
			for i in range(mesh.get_surface_count()):
				var mat: Material=mesh.surface_get_material(i)
				assert(mat is BaseMaterial3D)
				surfaces+=1
				if mat.normal_enabled and is_instance_valid(mat.normal_texture):
					assert(is_instance_valid(mat.albedo_texture))
					normals+=1
		assert(normals>=3 and surfaces>=7)
		assert(total.position.y>=-0.015 and total.position.y<=0.015)
		assert((total.size-ASSETS[file]).length()<0.03,"GLTF size/coordinate mismatch: "+file)
		if file=="altar_lucero.glb":assert(is_instance_valid(scene.find_child("CrystalCore",true,false)))
		assert(scene.find_children("*","CollisionObject3D",true,false).is_empty())
		print("BLENDER GLTF QA | ",file," | ",total.size,"m | ",visuals.size()," mesh nodes | ",surfaces," surfaces | ",normals," material normal maps")
		scene.free()
	print("BLENDER SANCTUARY QA PASS | 4 native Godot imports, correct dimensions, embedded PBR, no collisions")
	quit(0)
