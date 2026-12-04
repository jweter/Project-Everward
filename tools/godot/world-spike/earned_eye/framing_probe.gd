extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var eye=load("res://earned_eye/awakening.tscn").instantiate()
	eye.running=false
	root.add_child(eye)
	eye.route_optical_power(true)
	var r=eye.terminal.recovery
	r.action.pressed.emit()
	var samples:Array=[]
	for i in range(600):
		eye.step(0.25)
		samples.append({"tip":eye.native_arm.joints[3].global_position,"phase":r.state,"held":eye.sim.get_held_specimen(0)==r.TARGET})
		if r.state in ["complete","blocked"]:break
	var cam:Camera3D=eye.camera
	var origin:=cam.global_position
	var axis:Vector3=(eye.wreck_model.find_child("OpticsSocket",true,false).global_position-eye.wreck_model.find_child("CoreSocket",true,false).global_position).normalized()
	var results:Array=[]
	for fov in [70.0,82.0,90.0,100.0]:
		for yaw in [-40,-25,-10,0,10,25,40]:
			for down in [0.35,0.55,0.8,1.1,1.5]:
				cam.fov=fov
				cam.look_at(origin+axis.rotated(Vector3.UP,deg_to_rad(yaw))-Vector3.UP*down)
				var inside:=0
				var clear:=0
				var carry:=0
				var approach:=0
				for sample in samples:
					var tip:Vector3=sample.tip
					if cam.is_position_in_frustum(tip):
						inside+=1
						var px:=cam.unproject_position(tip)
						if px.y<eye.feed.size.y*0.70:
							clear+=1
							if sample.held:carry+=1
							if sample.phase=="approach":approach+=1
				results.append({"fov":fov,"yaw":yaw,"down":down,"inside":inside,"clear":clear,"carry":carry,"approach":approach,"score":clear+carry*2+approach})
	results.sort_custom(func(a,b):return a.score>b.score)
	print("FRAMING_TOP ",JSON.stringify(results.slice(0,16)))
	print("SAMPLES ",samples.size()," origin ",origin," axis ",axis)
	quit()
