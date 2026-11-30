extends SceneTree
const PATHS:=["res://assets/demo-almas/class_models/roster_v7/monje_eclipse.glb","res://assets/demo-almas/bestiary_models/roster_v7/01_litoptero_de_alba.glb"]
var records:Array=[]
func _initialize()->void:call_deferred("run")
func info(tex:Texture2D,normal:bool)->Dictionary:
 assert(tex!=null and tex.get_width()>1024 and tex.get_height()>1024)
 var im:=tex.get_image();assert(im!=null and not im.is_empty())
 var format_before:=(str(im.get_format()) + (" BPTC_RGBA" if im.get_format()==Image.FORMAT_BPTC_RGBA else (" RGTC_RG" if im.get_format()==Image.FORMAT_RGTC_RG else "")));var compressed:=im.is_compressed();var bytes:=im.get_data_size()
 if im.is_compressed():assert(im.decompress()==OK)
 var raw:=Image.load_from_file(ProjectSettings.globalize_path(tex.resource_path))
 assert(raw!=null and raw.get_size()==im.get_size())
 var diff:=0.0;var maxdiff:=0.0;var sample_count:=0
 for j in range(32):
  for i in range(32):
   var x:=mini(im.get_width()-1, int((float(i)+0.5)*im.get_width()/32.0));var y:=mini(im.get_height()-1,int((float(j)+0.5)*im.get_height()/32.0))
   var a:=raw.get_pixel(x,y);var b:=im.get_pixel(x,y)
   var err:float=(absf(a.r-b.r)+absf(a.g-b.g)+(0.0 if normal else absf(a.b-b.b)))/(2.0 if normal else 3.0)
   diff+=err;maxdiff=maxf(maxdiff,err);sample_count+=1
 return {"path":tex.resource_path,"width":tex.get_width(),"height":tex.get_height(),"compressed_readback":compressed,"format":format_before,"readback_bytes":bytes,"sample_mae":diff/float(sample_count),"sample_max":maxdiff}
func run()->void:
 root.size=Vector2i(96,96);root.borderless=true;root.set_flag(Window.FLAG_NO_FOCUS,true)
 root.position=DisplayServer.screen_get_usable_rect().end-Vector2i(112,112)
 var stage:=Node3D.new();root.add_child(stage)
 var vp:=SubViewport.new();vp.size=Vector2i(800,480);vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS;root.add_child(vp)
 root.remove_child(stage);vp.add_child(stage)
 var cam:=Camera3D.new();stage.add_child(cam);cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=3.40;cam.position=Vector3(0,1.8,5.8);cam.look_at(Vector3(0,0.9,0));cam.make_current()
 var light:=DirectionalLight3D.new();stage.add_child(light);light.rotation_degrees=Vector3(-38,-18,0);light.light_energy=1.9
 var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("273642");env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("b3ccde");env.environment.ambient_light_energy=0.8;stage.add_child(env)
 for i in range(PATHS.size()):
  var scene:=load(PATHS[i]) as PackedScene;assert(scene!=null)
  var model:=scene.instantiate() as Node3D;stage.add_child(model)
  var material:BaseMaterial3D;var bounds:=AABB();var first:=true
  for n in model.find_children("*","MeshInstance3D",true,false):
   var m:=n as MeshInstance3D
   if m.mesh==null:continue
   var box:=model.global_transform.affine_inverse()*m.global_transform*m.mesh.get_aabb()
   if m.skin!=null and box.size.y<.1 and m.mesh.get_aabb().size.y>.5:box=m.mesh.get_aabb()
   bounds=box if first else bounds.merge(box);first=false
   if m.get_active_material(0) is BaseMaterial3D:material=m.get_active_material(0)
  assert(material!=null and not first)
  var ratio:=1.80/bounds.size.y;model.scale*=ratio;model.position-=Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)*ratio;model.position.x+=(-0.84 if i==0 else 0.84)
  assert(material.normal_enabled and material.albedo_texture!=null and material.normal_texture!=null and material.metallic_texture!=null and material.roughness_texture!=null)
  records.append({"model":PATHS[i],"albedo":info(material.albedo_texture,false),"normal":info(material.normal_texture,true),"metallic_roughness":info(material.metallic_texture,false)})
 for i in range(3):await process_frame;await RenderingServer.frame_post_draw
 var method:=RenderingServer.get_current_rendering_method()
 var image:=vp.get_texture().get_image();assert(not image.is_empty())
 assert(image.save_png("res://test_"+method+".png")==OK)
 var f:=FileAccess.open("res://qa_"+method+".json",FileAccess.WRITE);f.store_string(JSON.stringify({"renderer":method,"gpu":RenderingServer.get_video_adapter_name(),"video_mem":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),"texture_mem":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED),"models":records},"  "));f.close()
 print("TEXTURE QA PASS ",method," ",records)
 quit(0)
