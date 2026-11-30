extends SceneTree
## Isolated native proof of fitted head ornaments on the shared rig.
const VIEW=preload("res://arcade_view.tscn")
var lab:Control
var out:=""
var capture:=false
func _initialize()->void:call_deferred("run")
func run()->void:
	root.size=Vector2i(1280,720)
	capture=OS.get_cmdline_user_args().has("--capture")
	out=ProjectSettings.globalize_path("res://design/animation-lab/wardrobe-v2/headwear")
	DirAccess.make_dir_recursive_absolute(out)
	var view=VIEW.instantiate();root.add_child(view)
	view.arena.set_physics_process(false)
	view._open_animation_lab();await process_frame
	lab=view.animation_lab;lab.playing=false;lab.set_render_style(true)
	lab.stage.size=Vector2i(640,640)
	var result:Dictionary={}
	for i in range(4):
		lab.select_class(i);lab.select_clip("Idle");lab._seek(0.20)
		var head:BoneAttachment3D=lab.rig.get_node_or_null("VestuarioB_TocadoV2")
		assert(is_instance_valid(head)==(i<3))
		if i<3:
			assert(head.bone_name=="Head" and head.is_visible_in_tree())
			var triangles:=0
			var bbox:=AABB();var initialized:=false
			for mesh in head.find_children("*","MeshInstance3D",true,false):
				assert(mesh.has_meta("wardrobe_v2") and mesh.global_transform.is_finite())
				var aabb:AABB=mesh.mesh.get_aabb()
				bbox=aabb if not initialized else bbox.merge(aabb);initialized=true
				triangles+=int(mesh.get_meta("wardrobe_triangles"))
			assert(initialized and bbox.position.y>=15.0 and bbox.end.y<=31.0 and bbox.size.x<29.0)
			assert(triangles>0 and triangles<1200)
			result[str(i)]={"attachment":"Head","triangles":triangles,"local_bounds":str(bbox)}
		for angle in [0.0,35.0]:
			lab.set_angle(angle);lab._seek(0.20)
			lab.rig.force_update_all_bone_transforms()
			var center:Vector3=lab.rig.to_global(lab.rig.get_bone_global_pose(lab.rig.find_bone("Head")).origin)
			lab.camera.look_at(center+Vector3.UP*0.11);lab.camera.size=0.58
			if capture:
				await process_frame;await RenderingServer.frame_post_draw
				assert(lab.stage.get_texture().get_image().save_png(out.path_join("%02d_%03d.png"%[i,roundi(angle)]))==OK)
		if i<3:
			for clip in ["style/normal","style/sprint","style/glide"]:
				lab.select_clip(clip);lab._seek(0.42);lab.rig.force_update_all_bone_transforms()
				await process_frame
				assert(head.global_transform.is_finite() and head.is_visible_in_tree())
				var bone:Transform3D=lab.rig.global_transform*lab.rig.get_bone_global_pose(lab.rig.find_bone("Head"))
				assert(head.global_position.distance_to(bone.origin)<0.005,"Head ornament does not follow sampled bone: "+str(head.global_position.distance_to(bone.origin)))
	var f:=FileAccess.open(out.path_join("qa.json"),FileAccess.WRITE);f.store_string(JSON.stringify(result,"  "));f.close()
	print("HEADWEAR QA PASS | 3 original fitted ornaments above eye zone, Monje uncovered, 9 motion checks")
	quit(0)
