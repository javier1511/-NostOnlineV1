extends SceneTree
const GAME:=preload("res://arcade_view.tscn")
const EXPECTED:="res://design/animation-lab/organic-vfx-v8/qa-texturas-configuracion-vram.json"
const OUT:="res://design/animation-lab/organic-vfx-v8"
var expected:Dictionary={}
var records:Dictionary={}
func _initialize()->void:call_deferred("run")
func stats()->Dictionary:
 return {"video_mem_mb":float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))/1048576.0,"texture_mem_mb":float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED))/1048576.0,"buffer_mem_mb":float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED))/1048576.0,"primitives":int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)),"draw_calls":int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))}
func check_texture(tex:Texture2D,role:String)->void:
 assert(tex!=null and tex.resource_path.begins_with("res://"))
 var path:=tex.resource_path.trim_prefix("res://")
 assert(expected.has(path),"Unexpected material map "+path)
 assert(expected[path].role==role)
 var size:=Vector2i(int(expected[path].source_dimensions[0]),int(expected[path].source_dimensions[1]))
 assert(tex.get_size()==Vector2(size),"Imported dimensions changed "+path)
 if records.has(path):return
 var image:=tex.get_image();assert(image!=null and not image.is_empty() and image.is_compressed(),"GPU readback not compressed "+path)
 var fmt:=image.get_format()
 assert((role=="normal" and fmt==Image.FORMAT_RGTC_RG) or (role!="normal" and fmt==Image.FORMAT_BPTC_RGBA),"Unexpected format "+path+" "+str(fmt))
 assert(image.get_size()==size and image.has_mipmaps())
 records[path]={"role":role,"dimensions":[size.x,size.y],"format":"BC5_RGTC" if role=="normal" else "BC7_BPTC","gpu_readback_bytes":image.get_data_size(),"mipmaps":image.has_mipmaps(),"compressed":image.is_compressed()}
func check_model(model:Node3D)->void:
 var count:=0
 for n in model.find_children("*","MeshInstance3D",true,false):
  var mesh:=n as MeshInstance3D
  if mesh.mesh==null or mesh.skin==null:continue
  for s in range(mesh.mesh.get_surface_count()):
   var m:=mesh.get_active_material(s) as BaseMaterial3D
   assert(m!=null and m.normal_enabled and m.albedo_texture!=null and m.normal_texture!=null and m.metallic_texture!=null and m.roughness_texture!=null)
   assert(m.metallic_texture.resource_path==m.roughness_texture.resource_path)
   check_texture(m.albedo_texture,"albedo");check_texture(m.normal_texture,"normal");check_texture(m.metallic_texture,"metallic_roughness")
   count+=1
 assert(count>0,"No real PBR surfaces")
func wait_render(n:int)->void:
 for i in range(n):await process_frame;await RenderingServer.frame_post_draw
func run()->void:
 root.size=Vector2i(96,96);root.borderless=true;root.set_flag(Window.FLAG_NO_FOCUS,true);root.position=DisplayServer.screen_get_usable_rect().end-Vector2i(112,112)
 var spec:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(EXPECTED))
 for row in spec.settings:expected[row.texture]=row
 assert(expected.size()==69)
 var started:=Time.get_ticks_usec()
 var view:=GAME.instantiate();root.add_child(view)
 var ready_ms:=float(Time.get_ticks_usec()-started)/1000.0
 var arena=view.arena
 arena.combo_audio.enabled=false
 await wait_render(3)
 arena.set_physics_process(false);view.set_process(false)
 assert(view.desktop_graphics!=null);view.desktop_graphics.choose(2,false);view._apply_desktop_graphics()
 view.buffer.size=Vector2i(1280,720);view.buffer.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 if not arena.avatar_display.active:assert(arena.switch_demo_class(3))
 await wait_render(8)
 var initial:=stats();var viewport_px:Vector2i=view.buffer.size
 var renderer:=RenderingServer.get_current_rendering_method()
 assert(viewport_px==Vector2i(1280,720) and view.desktop_graphics.label()=="Alto")
 assert(view.buffer.get_texture().get_image().save_png(OUT+"/texturas-runtime-"+renderer+".png")==OK)
 var rows:Array=view.bestiary_3d.get("beasts",[]);assert(rows.size()==18)
 for row in rows:
  assert(row.has("binding"));check_model(row.binding.model)
  print("TEXTURE runtime creature ",row.target.monster_index)
 for id in [3,4,5,6,7]:
  assert(arena.switch_demo_class(id));assert(arena.avatar_display.active)
  check_model(arena.avatar_display.model)
  await wait_render(2)
  print("TEXTURE runtime class ",id)
 assert(records.size()==69,"Missing material maps")
 var bytes:=0
 for row in records.values():bytes+=int(row.gpu_readback_bytes)
 var f:=FileAccess.open(OUT+"/qa-texturas-runtime-"+renderer+".json",FileAccess.WRITE)
 f.store_string(JSON.stringify({"renderer":renderer,"gpu":RenderingServer.get_video_adapter_name(),"ready_ms":ready_ms,"profile":"Alto","viewport":[viewport_px.x,viewport_px.y],"initial_render":initial,"material_map_count":records.size(),"sum_gpu_readback_mb_all_23_models":float(bytes)/1048576.0,"maps":records},"  "));f.close()
 print("TEXTURES RUNTIME PASS ",renderer," ",records.size()," maps ",initial," ",ready_ms," ms")
 view.queue_free();quit(0)
