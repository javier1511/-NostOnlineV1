extends SceneTree
## Isolated QA of the real mobility particle pools. No profile/config writes.
const TRAIL := preload("res://mobility_trail.gd")

var fx: Node3D
var pos := Vector3.ZERO
var heading := Vector3(0.8,0.0,0.6)
var records: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("run")

func tick(mode: String, speed: float, air: bool, boost: bool, steps: int) -> Dictionary:
	for i in range(steps):
		pos += heading*speed/60.0
		pos.y = 2.7 if air else 0.0
		var local: Array = [pos+Vector3(-0.40,1.1,0),pos+Vector3(0.40,1.1,0),pos+Vector3(-0.21,0.14,0),pos+Vector3(0.21,0.14,0)]
		fx.update_trail(pos+Vector3.UP*0.66,mode in ["runfast","sprint","glide","air_boost"],air,1.0/60.0,boost,local,false,false,mode)
		fx.update_cinematic(pos,heading,speed,speed>0.35,air,boost,1.0/60.0,mode)
		if mode=="walk" and i%27==0:
			fx.emit_footfall(pos,heading,0.26)
	return fx.cinematic_fx.debug_state()

func check_mode(mode: String,speed: float,air: bool,boost: bool,tier: int,ribbons: int) -> Dictionary:
	var data := tick(mode,speed,air,boost,78)
	assert(data.motion_mode==mode,"Incorrect authored motion mode: "+str(data))
	assert(data.tier==tier,"Incorrect legacy tier: "+str(data))
	assert(data.active_ribbons==ribbons,"Incorrect ribbon coverage: "+str(data))
	assert(data.pool_nodes==91,"Unexpected draw-node pool: "+str(data))
	assert(data.active_dust<=30 and data.active_motes<=42 and data.active_waves<=16,"Pool overflow")
	for entry in fx.cinematic_fx.dust_pool:
		if entry.life>0.0:
			assert(entry.node.global_position.is_finite())
			assert(entry.node.global_basis.is_finite())
	records.append(data)
	print("RUNNING FX MODE ",mode," | ",JSON.stringify(data))
	return data

func run() -> void:
	fx=TRAIL.new()
	root.add_child(fx)
	await process_frame
	var walk := check_mode("walk",1.5,false,false,1,0)
	assert(walk.active_motes==0,"Walking must not obscure the feet")
	var jog := check_mode("run",3.2,false,false,1,1)
	var fast := check_mode("runfast",6.8,false,false,1,1)
	var sprint := check_mode("sprint",12.0,false,false,1,1)
	assert(int(sprint.active_motes)>int(jog.active_motes) and int(sprint.active_dust)>=int(fast.active_dust),"Sprint wake must escalate from ordinary running")
	var stop := tick("stop",0.0,false,false,12)
	assert(stop.motion_mode=="stop" and stop.active_dust>0,"Authored stop must leave an inertial plume")
	records.append(stop)
	tick("idle",0.0,false,false,100)
	var glide := check_mode("glide",5.2,true,false,2,1)
	var boost := check_mode("air_boost",15.0,true,true,3,2)
	assert(int(boost.active_waves)>int(glide.active_waves) and int(boost.active_motes)>int(glide.active_motes),"Air boost must intensify glide")
	var rest := tick("idle",0.0,false,false,130)
	for key in ["active_ribbons","active_waves","active_motes","active_dust"]:
		assert(rest[key]==0,"Failed pool cleanup: "+str(rest))
	assert(fx.trail.get_surface_count()==0 and fx.wind_mesh.get_surface_count()==0 and fx.sparks_mesh.get_surface_count()==0,"Detached trail didn't clear at rest")
	print("RUNNING PACK FX PASS | six distinct motion modes + braking | 91 bounded nodes | residual cleanup | native shaders are tested by the main game capture")
	quit(0)
