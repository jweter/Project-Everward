extends Node3D
## The port manipulator, driven solely by native world-space joints. Its parts
## are modelled in prime_arm.gd at the native lengths; this script places them.
## The imported wreck arm is a static pose, replaced in the integrated scene.
const PrimeArm=preload("res://earned_eye/prime_arm.gd")
## Where the mount meets the hull, in the wreck's frame.
const HULL_MOUNT := Vector3(-0.500,-0.455,-0.930)
var hull_mount := HULL_MOUNT   # the brace arm mirrors it
const SHOULDER := Vector3(-1.05,-0.92,-1.20)   # the native port shoulder, same frame
## Part frames: modelled along Z, held by nodes whose length runs along Y or X.
const ALONG_Y := Basis(Vector3.RIGHT,Vector3.FORWARD,Vector3.UP)
const ALONG_X := Basis(Vector3.UP,Vector3.BACK,Vector3.RIGHT)
const AXIS_Y := Basis(Vector3.BACK,Vector3.RIGHT,Vector3.UP)
const OPEN := 0.077
const CLOSED := 0.042
var joints: Array[MeshInstance3D]=[]
var links: Array[MeshInstance3D]=[]
var necks: Array[Node3D]=[]
var hoses: Array=[]
var tool: Node3D
var sample_head: Node3D
var palm: Node3D
var mount_base: Node3D
var authored_shoulder: Node3D
var body: Node3D
var fingers: Array[Node3D]=[]
var finger_tips: Array[Node3D]=[]
var grip := -1.0
var gripped_id: String=""
var xrf_attachment: Node3D
var xrf_receipt: Dictionary={}
## Mine slice 2: drill head shown only while a native drill bit is fitted.
## Spin and dust follow the native cut/drill job and simulation time only.
var drill_head: Node3D
var drill_spin: Node3D
var drill_dust: CPUParticles3D
var drill_job: String=""
## By hand the bit turns with how well it cuts, throws chips when it bites, sparks when it chokes.
var drill_chips: CPUParticles3D
var drill_sparks: CPUParticles3D
var spun := 0.0
var spun_at := 0.0
const DRILL_REV_PER_S := 6.0
const CUT_REV_PER_S := 1.5

func holder(parent: Node3D,label: String,parts,basis_in:=Basis.IDENTITY,at:=Vector3.ZERO) -> Node3D:
	var node:=Node3D.new()
	node.name=label
	parent.add_child(node)
	node.transform=Transform3D(basis_in,at)
	PrimeArm.add_parts(parts,node,label)
	return node

func mount(wreck: Node3D) -> bool:
	authored_shoulder=wreck.find_child("ShoulderPivot",true,false) as Node3D
	if authored_shoulder==null:
		return false
	body=wreck
	for i in range(4):
		var joint:=MeshInstance3D.new()
		joint.name=["NativeShoulder","NativeElbow","NativeWrist","NativeTip"][i]
		add_child(joint)
		joints.append(joint)
		if i==3:
			continue
		holder(joint,"Drum",PrimeArm.housing(i),AXIS_Y)
		holder(joint,"Fork",PrimeArm.neck(i,true,PrimeArm.NECK[i],PrimeArm.RADIUS[i]),ALONG_X)
		necks.append(holder(self,"Knuckle%d"%i,PrimeArm.neck(i,false,PrimeArm.NECK[i],PrimeArm.RADIUS[maxi(i-1,0)])))
		var set_of: Array=[]
		for k in range(3):
			var hose:=PrimeArm.hose([0.0095,0.0070,0.0070][k])
			hose.name="JointHose%d%d"%[i,k]
			add_child(hose)
			set_of.append(hose)
		hoses.append(set_of)
	for i in range(3):
		var link:=MeshInstance3D.new()
		link.name="NativeLink%d"%i
		add_child(link)
		links.append(link)
		# A link node is one unit long, stretched to its two joints. The body undoes that.
		var stretch:=ALONG_Y
		stretch.z/=PrimeArm.LENGTH[i]
		holder(link,"Segment",PrimeArm.wrist() if i==2 else PrimeArm.segment(i),stretch,Vector3(0,-0.5,0))
	var hand: Node3D=links[2].get_child(0)
	tool=Node3D.new()
	tool.name="ProcessingAttachment"
	hand.add_child(tool)
	sample_head=holder(tool,"SampleHead",PrimeArm.sampler())
	palm=holder(hand,"Grapple",PrimeArm.palm())
	for i in range(3):
		var a:=TAU*i/3.0+PI*0.5
		var finger:=holder(palm,"GripperFinger%d"%i,PrimeArm.finger(false),PrimeArm.lie(a),PrimeArm.dir(a,0.066,PrimeArm.KNUCKLE))
		finger.set_meta("rest",finger.basis)
		fingers.append(finger)
		finger_tips.append(holder(finger,"FingerTip",PrimeArm.finger(true),Basis.IDENTITY,Vector3(0,0,PrimeArm.FINGER[0])))
	# Cosmetic module beside the existing tool; no change to native reach or collision.
	xrf_attachment=Node3D.new()
	xrf_attachment.name="XRFPrototypeHousing"
	add_child(xrf_attachment)
	holder(xrf_attachment,"Instrument",PrimeArm.xrf(),ALONG_Y)
	xrf_attachment.hide()
	mount_base=holder(self,"ShoulderMount",PrimeArm.base(HULL_MOUNT.distance_to(SHOULDER)-PrimeArm.NECK[0]))
	build_drill_head()
	hide()
	authored_shoulder.hide()
	return true

func build_drill_head() -> void:
	drill_head=Node3D.new()
	drill_head.name="DrillHead"
	add_child(drill_head)
	holder(drill_head,"Shroud",PrimeArm.drill(),ALONG_Y,Vector3(0,-PrimeArm.TIP,0))
	drill_spin=Node3D.new()
	drill_spin.name="DrillSpin"
	drill_head.add_child(drill_spin)
	holder(drill_spin,"BitArray",PrimeArm.bits(),ALONG_Y)
	drill_dust=CPUParticles3D.new()
	drill_dust.name="DrillDust"
	drill_dust.amount=48
	drill_dust.lifetime=1.2
	drill_dust.emitting=false
	drill_dust.direction=Vector3(0,-1,0)
	drill_dust.spread=70.0
	drill_dust.initial_velocity_min=0.15
	drill_dust.initial_velocity_max=0.45
	drill_dust.gravity=Vector3(0,-1.2,0)
	drill_dust.scale_amount_min=0.6
	drill_dust.scale_amount_max=1.4
	var grain:=SphereMesh.new()
	grain.radius=0.008
	grain.height=0.016
	grain.radial_segments=4
	grain.rings=2
	drill_dust.mesh=grain
	var dirt:=StandardMaterial3D.new()
	dirt.albedo_color=Color(0.52,0.45,0.36)
	dirt.roughness=0.62
	drill_dust.material_override=dirt
	add_child(drill_dust)
	drill_chips=spray_of("DrillChips",28,1.1,Color(0.60,0.52,0.42),0.034,Vector2(0.5,1.1),0.0)
	drill_sparks=spray_of("DrillSparks",36,0.45,Color(1.0,0.62,0.22),0.006,Vector2(0.9,2.0),5.0)
	drill_head.hide()

func spray_of(label: String,amount: int,life: float,colour: Color,size_m: float,speed: Vector2,glow: float) -> CPUParticles3D:
	var spray:=CPUParticles3D.new()
	spray.name=label
	spray.amount=amount
	spray.lifetime=life
	spray.emitting=false
	spray.direction=Vector3(0,0.4,1)
	spray.spread=60.0
	spray.initial_velocity_min=speed.x
	spray.initial_velocity_max=speed.y
	spray.gravity=Vector3(0,-1.2,0)
	spray.angular_velocity_max=400.0
	spray.scale_amount_min=0.4
	spray.scale_amount_max=1.3
	var bit:=BoxMesh.new()
	bit.size=Vector3(size_m,size_m*0.5,size_m*0.8)
	spray.mesh=bit
	var skin:=StandardMaterial3D.new()
	skin.albedo_color=colour
	skin.roughness=0.8
	if glow>0.0:
		skin.emission_enabled=true
		skin.emission=colour
		skin.emission_energy_multiplier=glow
	spray.material_override=skin
	add_child(spray)
	return spray

## Shows the drill head on the tool while a native bit is fitted; spin angle
## comes from simulation time so a paused simulation holds still.
var tool_tip:=Vector3.ZERO

func sync_drill(sim: Object,wrist: Vector3,tip: Vector3,fitted: bool) -> void:
	drill_job=""
	var direction:=(tip-wrist)
	sample_head.show()
	if not fitted or direction.length_squared()<1e-8:
		rest_drill()
		return
	var job: Dictionary=sim.get_outcrop_job() if sim.has_method("get_outcrop_job") else {}
	drill_job=String(job.get("kind",""))
	tool_tip=tip
	throw_rock(sim,tip)
	if not sim.has_method("get_fitted_drill_bit") or String(sim.get_fitted_drill_bit()).is_empty():
		drill_head.hide()
		return
	direction=direction.normalized()
	var x:=links[2].global_basis.x.slide(direction).normalized()
	# Bit point ends about 0.055 m past the tip joint, short of the native
	# working gap to the rock face; collision and reach are unchanged.
	drill_head.global_transform=Transform3D(Basis(x,direction,x.cross(direction).normalized()),tip)
	drill_head.show()
	sample_head.hide()
	drill_spin.rotation=Vector3(0,spun*TAU,0)

func rest_drill() -> void:
	drill_head.hide()
	for spray in [drill_dust,drill_chips,drill_sparks]:
		spray.emitting=false

## What flies off the rock, and how fast the bit turns: both follow the native job and its time.
func throw_rock(sim: Object,tip: Vector3) -> void:
	var rate:=DRILL_REV_PER_S if drill_job=="drill" else CUT_REV_PER_S if drill_job in ["cut","salvage"] else 0.0
	var seconds:=float(sim.get_tick())/1000000.0
	var hand: Dictionary=sim.get_hand() if sim.has_method("get_hand") else {}
	var by_hand: bool=bool(hand.get("fits",false)) and (float(hand["force"])>0.0 or bool(hand["bound"]))
	if by_hand:
		rate*=0.0 if hand["bound"] else clampf(1.0+0.06*float(hand["speed"]),1.0,2.4)
	spun=fmod(spun+maxf(0.0,seconds-spun_at)*rate,1.0)
	spun_at=seconds
	var good: bool=by_hand and float(hand["force"])>=0.75*float(hand["founder"]) and float(hand["force"])<=float(hand["founder"])
	for spray in [drill_dust,drill_chips,drill_sparks]:
		spray.global_position=tip
	drill_dust.emitting=drill_job in ["drill","cut"]
	drill_chips.emitting=good and drill_job!="salvage"
	drill_sparks.emitting=by_hand and (float(hand["heat"])>0.15 or drill_job=="salvage" and good)

func place_link(link: MeshInstance3D,a: Vector3,b: Vector3) -> void:
	var delta:=b-a
	var length:=delta.length()
	link.visible=length>0.0001
	if not link.visible:
		return
	var y:=delta/length
	var reference:=Vector3.FORWARD if absf(y.dot(Vector3.FORWARD))<0.95 else Vector3.RIGHT
	var x:=y.cross(reference).normalized()
	if link in links and link.has_meta("wrist_frame"):
		var prior: Basis = link.get_meta("wrist_frame")
		if prior.y.dot(y) > -0.99999:
			x = Quaternion(prior.y, y) * prior.x
		else:
			x = prior.x
		x = x.slide(y).normalized()
	var z:=x.cross(y).normalized()
	if link in links:
		link.set_meta("wrist_frame", Basis(x, y, z))
	link.global_transform=Transform3D(Basis(x,y*length,z),(a+b)*0.5)

## Each hinge turns about the line square to the two parts it joins. The mount
## and the upper arm are never in line, so the shoulder's is always known. A
## straight elbow or wrist gives no line, so the native roll of the arm's plane
## stands in, and also settles which way round the hinge faces.
const ROLL_STOWED := 8.0     # ManipulatorArmLayoutMeters
const ROLL_DEPLOYED := 24.0
func turn_hinges(deployment: float) -> void:
	var probe:=body.global_transform
	var at: Array=[probe*hull_mount]+joints.map(func(j): return j.global_position)
	var plane:=Vector3.ZERO
	for i in range(3):
		var before: Vector3=(at[i+1]-at[i]).normalized()
		var after: Vector3=(at[i+2]-at[i+1]).normalized()
		if after.length()<0.5 or before.length()<0.5:
			continue
		if i==1:
			plane=probe.basis.x.normalized().rotated(before,deg_to_rad(lerpf(ROLL_STOWED,ROLL_DEPLOYED,deployment)))
		var axis:=before.cross(after)
		if i>0:
			if axis.length()<0.02:
				axis=plane
			elif axis.dot(plane)<0.0:
				axis=-axis
		axis=axis.slide(after).normalized()
		joints[i].global_basis=Basis(after,axis,after.cross(axis))
		var flat:=axis.slide(before).normalized()
		necks[i].global_transform=Transform3D(Basis(flat,(-before).cross(flat),-before),at[i+1])
		bend_hoses(i,before,after,axis)
	place_mount(at[0],at[1])

## Three hoses pass beside the drum, so they clear it at any angle.
func bend_hoses(i: int,before: Vector3,after: Vector3,axis: Vector3) -> void:
	var c:=joints[i].global_position
	var reach: float=PrimeArm.NECK[i]
	var wide: float=PrimeArm.JOINT_W[i]*0.5+0.046
	var r0: float=PrimeArm.RADIUS[maxi(i-1,0)]*0.80
	var r1: float=PrimeArm.RADIUS[i]*0.80
	for k in range(3):
		var side: float=(k-1)*0.034
		var n0:=before.cross(axis)*side
		var n1:=after.cross(axis)*side
		var mat: ShaderMaterial=hoses[i][k].material_override
		mat.set_shader_parameter("a",to_local(c-before*(reach+0.075)+axis*r0+n0))
		mat.set_shader_parameter("b",to_local(c-before*reach*0.55+axis*wide+n0*1.6))
		mat.set_shader_parameter("c",to_local(c+after*reach*0.55+axis*wide+n1*1.6))
		mat.set_shader_parameter("d",to_local(c+after*(reach+0.075)+axis*r1+n1))
		mat.set_shader_parameter("across",global_basis.inverse()*axis)
		hoses[i][k].custom_aabb=AABB(to_local(c)-Vector3.ONE*0.4,Vector3.ONE*0.8)

func place_mount(from: Vector3,to: Vector3) -> void:
	var z:=(to-from).normalized()
	var x:=Vector3.UP.cross(z).normalized()
	mount_base.global_transform=Transform3D(Basis(x,z.cross(x),z),from)

## The fingers close on what the native gripper holds. Aperture is presentation
## only, not a contact model.
func pose_fingers() -> void:
	var target:=CLOSED if not gripped_id.is_empty() else OPEN
	grip=target if grip<0.0 else move_toward(grip,target,get_process_delta_time()*0.10)
	var pose:=PrimeArm.finger_pose(grip)
	for i in range(3):
		fingers[i].basis=fingers[i].get_meta("rest")*Basis(Vector3.RIGHT,-pose.x)
		finger_tips[i].basis=Basis(Vector3.RIGHT,pose.x-pose.y)

func sync(sim: Object,online: bool) -> void:
	xrf_attachment.hide()
	xrf_receipt.clear()
	if xrf_attachment.has_meta("installed_lot"):
		xrf_attachment.remove_meta("installed_lot")
	visible=online and sim!=null
	if not visible:
		return
	var points: Array=sim.get_arm_points(0)
	if points.size()!=4:
		hide()
		return
	for i in range(4):
		var p: PackedFloat64Array=points[i]
		joints[i].global_position=Vector3(p[1],p[2],-p[0])
	for i in range(3):
		place_link(links[i],joints[i].global_position,joints[i+1].global_position)
	var state: Dictionary=sim.get_arm_state(0)
	turn_hinges(float(state.get("deployment_fraction",1.0)))
	var tip:=joints[3].global_position
	var wrist:=joints[2].global_position
	gripped_id=sim.get_held_specimen(0)
	if not links[2].visible:
		rest_drill()
		return
	var direction: Vector3=(tip-wrist).normalized()
	var side:=links[2].global_basis.x.normalized()
	tool.visible=state["tool_attached"]
	palm.visible=not tool.visible
	for finger in fingers:
		finger.visible=palm.visible
	pose_fingers()
	sync_drill(sim,wrist,tip,bool(state["tool_attached"]) and tool.visible)
	if not state.get("tool_attached",false) or not state.get("deployed",false) or state.get("deploying",false) or state.get("stowing",false) or direction.length_squared()<0.9 or not sim.has_method("get_research_knowledge") or sim.is_research_bench():
		return
	for record in sim.get_research_knowledge():
		var tick: Variant=record.get("xrf_install_tick")
		var mass: Variant=record.get("electrical_mass_kg")
		var lot: String=String(record.get("lot",""))
		if record.get("provenance")!="physical intake receipt" or not tick is int or tick<=0 or lot.is_empty() or record.get("electrical_lot")!="campaign-electrical:"+lot or not (mass is int or mass is float) or not is_finite(float(mass)) or mass<=0:
			continue
		# Fail closed on ambiguous receipts; native validation normally forbids duplicates.
		if not xrf_receipt.is_empty():
			xrf_receipt.clear()
			return
		xrf_receipt={"lot":record["electrical_lot"],"mass_kg":mass,"reference_checked":record.has("xrf_calibration_tick")}
	if not xrf_receipt.is_empty():
		xrf_attachment.global_transform=Transform3D(Basis(side,direction,side.cross(direction).normalized()),(wrist+tip)*0.5)
		xrf_attachment.set_meta("installed_lot",xrf_receipt["lot"])
		xrf_attachment.show()
