extends SceneTree
func _initialize():
	var e:=Environment.new()
	for p in e.get_property_list():
		if String(p.name).begins_with("ssao_") or String(p.name).begins_with("glow_"):print(p.name,"=",e.get(p.name))
	var v:=SubViewport.new()
	print("RS method=",RenderingServer.has_method("get_current_rendering_method")," atlas=",RenderingServer.has_method("directional_shadow_atlas_set_size"))
	print("rad"," ",v.scaling_3d_scale," ",v.msaa_3d);v.free();quit()
