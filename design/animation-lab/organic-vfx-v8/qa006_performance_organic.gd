extends SceneTree
const GAME:=preload("res://arcade_view.tscn")
const BESTIARY:=preload("res://isometric_bestiary.gd")
const OUT:="res://design/animation-lab/organic-vfx-v8/qa006_performance_headless.json"
var report:Dictionary={}
func _initialize()->void:
 call_deferred("run")
func legacy_floor(avatar)->float:
 var lowest:=INF
 for sample in avatar.outsole_samples:
  var point:=Vector3.ZERO
  for entry in sample:
   point+=avatar.target.to_global(avatar.target.get_bone_global_pose(entry.bone)*entry.local)*float(entry.weight)
  lowest=minf(lowest,point.y)
 return lowest
func snapshot(binding)->Array[Quaternion]:
 var pose:Array[Quaternion]=[]
 for i in range(binding.skeleton.get_bone_count()):pose.append(binding.skeleton.get_bone_pose_rotation(i))
 return pose
func run()->void:
 root.size=Vector2i(1280,720)
 var start:=Time.get_ticks_usec()
 var view:=GAME.instantiate();root.add_child(view)
 report["headless_instantiate_ms"]=float(Time.get_ticks_usec()-start)/1000.0
 view.set_process(false)
 var arena=view.arena
 arena.set_physics_process(false)
 arena.anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
 arena.combo_audio.enabled=false
 var avatar=arena.avatar_display
 var switches:Array=[]
 for pass_id in range(2):
  for index in [3,4,5,6,7]:
   var prior:Dictionary=avatar.debug_outsole_cache()
   start=Time.get_ticks_usec()
   assert(arena.switch_demo_class(index))
   var elapsed_ms:=float(Time.get_ticks_usec()-start)/1000.0
   assert(avatar.active and avatar.current_class==index)
   arena.anim.advance(0.0)
   avatar.sync(true,[],arena.ground_level)
   var new_y:float=avatar.visible_outsole_height()
   var old_y:float=legacy_floor(avatar)
   var err:=absf(new_y-old_y)
   assert(err<0.0001,"Cache transform differs from exact legacy sole formula")
   assert(absf(new_y-arena.ground_level-0.005)<0.016,"Sole clearance invalid")
   var after:Dictionary=avatar.debug_outsole_cache()
   if pass_id==1:assert(after.hits==prior.hits+1 and after.measurements==prior.measurements,"Class did not use cache")
   switches.append({"pass":pass_id,"class":index,"switch_ms":elapsed_ms,"cache":after,"sole_mm":(new_y-arena.ground_level)*1000.0,"formula_difference_mm":err*1000.0})
   print("SOLE CACHE ",index," pass ",pass_id," ",elapsed_ms,"ms ",after," clearance ",new_y-arena.ground_level)
   await process_frame
 assert(avatar.debug_outsole_cache().models==5 and avatar.debug_outsole_cache().measurements==5)
 report["class_switches"]=switches
 var rows:Array=view.bestiary_3d.get("beasts",[])
 assert(rows.size()==18)
 BESTIARY.set_active(arena,view.bestiary_3d,true)
 var camera:Camera3D=arena.camera
 camera.global_position=Vector3(-150,30,-150);camera.look_at(Vector3(-150,0,-150)+Vector3(0,0,10))
 var offscreen_count:=0
 var changes:=0
 for row in rows:
  assert(row.has("binding"))
  var b=row.binding
  assert(b.debug_state().notifier_active)
  assert(not b.intersects_camera(),"Far offscreen creature must not intersect camera")
  var before:int=b.pose_updates
  var before_skip:int=b.frustum_skips
  for i in range(15):assert(b.advance(2.0+float(i)/20.0))
  changes+=b.pose_updates-before
  assert(b.frustum_skips-before_skip==15)
  offscreen_count+=1
 assert(changes==0)
 var first=rows[0].binding
 var center:Vector3=first.home.global_position+Vector3.UP*first.height*0.5
 camera.global_position=center+Vector3(7.0,7.0,7.0);camera.look_at(center)
 assert(first.intersects_camera())
 var prior_updates:int=first.pose_updates
 assert(first.advance(5.0));assert(first.pose_updates==prior_updates+1);assert(first.last_tick==100)
 var reentry:=snapshot(first)
 assert(first.advance(5.20,"Idle",true));assert(first.advance(5.0,"Idle",true))
 var exact:=snapshot(first)
 var pose_error:=0.0
 for i in range(exact.size()):pose_error=maxf(pose_error,reentry[i].angle_to(exact[i]))
 # Quaternion angle_to can return roundoff up to ~0.001 rad for nearly
 # identical unit quaternions, so use a sub-degree tolerance.
 assert(pose_error<0.004,"Reentered pose does not match direct current-time sample")
 assert(absf(first.floor_y())<0.06)
 report["bestiary"]={"offscreen_models":offscreen_count,"offscreen_calls":offscreen_count*15,"offscreen_pose_updates":changes,"on_reentry_tick":first.last_tick,"reentry_pose_error_rad":pose_error,"reentry_floor_y":first.floor_y(),"active_notifiers":offscreen_count}
 var f=FileAccess.open(OUT,FileAccess.WRITE);f.store_string(JSON.stringify(report,"  "));f.close()
 print("QA006 PERFORMANCE PASS ",report.bestiary)
 view.queue_free();quit(0)
