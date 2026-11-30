extends SceneTree
## Source audit: reads the existing imported surfaces, never mutates them.
const PATHS=[
	"res://assets/characters/eclipse-monk/locomotion/monk_mobility_digits_v2.glb",
	"res://assets/demo-almas/class_models/impulso.glb",
	"res://assets/demo-almas/class_models/espectro.glb",
	"res://assets/demo-almas/class_models/arcanista.glb",
	"res://assets/demo-almas/class_models/centinela.glb"
]
func _initialize()->void:call_deferred("run")
func run()->void:
	for p in PATHS:
		var model:Node=(load(p) as PackedScene).instantiate()
		root.add_child(model)
		for child in model.find_children("*","MeshInstance3D",true,false):
			if not child.mesh:continue
			for s in range(child.mesh.get_surface_count()):
				var mat:Material=child.get_active_material(s)
				if not mat is BaseMaterial3D:continue
				var data:Dictionary={}
				for property in mat.get_property_list():
					var name:String=property.name
					if name in ["albedo_texture","normal_texture","normal_enabled","normal_scale","roughness_texture","roughness_texture_channel","metallic_texture","metallic_texture_channel","orm_texture","roughness","metallic","ao_enabled","ao_texture","ao_texture_channel"]:
						var value:Variant=mat.get(name)
						data[name]=value.resource_path if value is Resource else value
				print(p.get_file()," ",mat.get_class()," ",JSON.stringify(data))
		model.free()
	quit(0)
