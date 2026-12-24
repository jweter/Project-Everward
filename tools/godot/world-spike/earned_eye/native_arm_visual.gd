extends Node3D
## Provisional port mechanism visual driven solely by native world-space joints.
## Imported wreck arm is a static pose, replaced only in the integrated scene.
const ArmDetail=preload("res://earned_eye/arm_detail.gd")
const TEXTURE := 512
var joints: Array[MeshInstance3D]=[]
var links: Array[MeshInstance3D]=[]
var tool: MeshInstance3D
var mount_link: MeshInstance3D
var authored_shoulder: Node3D
var frame_material: StandardMaterial3D
var joint_material: StandardMaterial3D
var grip_material: StandardMaterial3D
var bronze_material: StandardMaterial3D
var steel_material: StandardMaterial3D
var cable_material: StandardMaterial3D
var fingers: Array[MeshInstance3D]=[]
var collars: Array[MeshInstance3D]=[]
var gripped_id: String=""
var xrf_attachment: Node3D
var xrf_receipt: Dictionary={}
## Mine slice 2: drill head shown only while a native drill bit is fitted.
## Spin and dust follow the native cut/drill job and simulation time only.
var drill_head: Node3D
var drill_spin: Node3D
var drill_dust: CPUParticles3D
var drill_job: String=""
const DRILL_REV_PER_S := 6.0
const CUT_REV_PER_S := 1.5

func material(color: Color, metal: float) -> StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=color
	m.metallic=metal
	m.roughness=0.62
	return m

func cylinder(label: String, radius: float, mat: Material) -> MeshInstance3D:
	var mesh:=CylinderMesh.new()
	mesh.top_radius=radius
	mesh.bottom_radius=radius
	mesh.height=1.0
	mesh.radial_segments=32
	var instance:=MeshInstance3D.new()
	instance.name=label
	instance.mesh=mesh
	instance.material_override=mat
	add_child(instance)
	return instance

func detail_box(parent: Node3D,label: String,dimensions: Vector3,position: Vector3,mat: Material) -> MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.name=label
	var shape:=BoxMesh.new()
	shape.size=dimensions
	part.mesh=shape
	part.material_override=mat
	parent.add_child(part)
	part.position=position
	return part

func decorate_link(link: MeshInstance3D,index: int) -> void:
	# Rails intentionally protrude slightly outside the opaque link shell. Local Y
	# follows normalized native segment length; never change the endpoints.
	var radius: float=(link.mesh as CylinderMesh).top_radius
	for side in [-1.0,1.0]:
		detail_box(link,"StructuralRailLeft" if side<0.0 else "StructuralRailRight",Vector3(radius*0.34,0.80,radius*0.30),Vector3(side*radius*1.06,0,0),frame_material)
	for y in [-0.40,0.40]:
		# Wide end toward the hinge.
		var collar:=ArmDetail.part(link,"BearingCollar",ArmDetail.fitting(radius,0.10),joint_material,Vector3(0,y,0),Vector3(0.0 if y>0.0 else PI,0,0))
		collars.append(collar)
	if index>=2:
		return
	# Cosmetic ram, conduits and clamps on the load-bearing links only.
	ArmDetail.part(link,"ActuatorBarrel",ArmDetail.rod(radius*0.36,0.40,20),joint_material,Vector3(0,-0.16,radius*1.50))
	ArmDetail.part(link,"ActuatorGland",ArmDetail.rod(radius*0.42,0.025,20),bronze_material,Vector3(0,0.045,radius*1.50))
	ArmDetail.part(link,"ActuatorRod",ArmDetail.rod(radius*0.17,0.30,16),steel_material,Vector3(0,0.20,radius*1.50))
	for y in [-0.36,0.35]:
		detail_box(link,"ActuatorClevis",Vector3(radius*0.42,0.035,radius*1.1),Vector3(0,y,radius*1.15),joint_material)
	for k in range(2):
		var side:=-1.0 if k==0 else 1.0
		ArmDetail.part(link,"CableLoom",ArmDetail.conduit(radius,radius*0.24,radius*(0.16+0.12*k),radius*(0.15 if k==0 else 0.11)),cable_material,Vector3(side*radius*0.26,0,0))
	for y in [-0.24,0.02,0.27]:
		detail_box(link,"CableClamp",Vector3(radius*1.05,0.018,radius*0.75),Vector3(0,y,-radius*1.22),steel_material)
	for y in [-0.30,0.30]:
		ArmDetail.part(link,"TubeBand",ArmDetail.rod(radius*1.035,0.012,32),bronze_material,Vector3(0,y,0))

func mount(wreck: Node3D) -> bool:
	authored_shoulder=wreck.find_child("ShoulderPivot",true,false) as Node3D
	if authored_shoulder==null:
		return false
	frame_material=ArmDetail.finish(material(Color(0.255,0.252,0.248),0.72),"panel",0.9,TEXTURE)
	joint_material=ArmDetail.finish(material(Color(0.115,0.12,0.13),0.60),"worn",0.35,TEXTURE)
	grip_material=ArmDetail.finish(material(Color(0.50,0.50,0.48),0.75),"worn",0.25,TEXTURE)
	bronze_material=ArmDetail.finish(material(Color(0.46,0.31,0.16),0.85),"worn",0.30,TEXTURE)
	steel_material=material(Color(0.62,0.62,0.60),0.95)
	steel_material.roughness=0.24
	cable_material=material(Color(0.055,0.055,0.060),0.0)
	cable_material.roughness=0.82
	for i in range(4):
		var joint:=MeshInstance3D.new()
		joint.name=["NativeShoulder","NativeElbow","NativeWrist","NativeTip"][i]
		if i<3:
			ArmDetail.hinge(joint,[0.125,0.118,0.080][i],[0.27,0.25,0.17][i],joint_material,bronze_material,steel_material)
		else:
			var m:=SphereMesh.new()
			m.radius=0.045
			m.height=0.09
			joint.mesh=m
			joint.material_override=joint_material
		add_child(joint)
		joints.append(joint)
	for i in range(3):
		links.append(cylinder("NativeLink%d"%i,[0.072,0.062,0.036][i],frame_material))
		decorate_link(links[i],i)
	mount_link=cylinder("ProvisionalMountAdapter",0.065,joint_material)
	tool=cylinder("ProcessingAttachment",0.075,frame_material)
	# Cosmetic module beside the existing tool; no change to native reach or collision.
	xrf_attachment=Node3D.new()
	xrf_attachment.name="XRFPrototypeHousing"
	add_child(xrf_attachment)
	var housing:=material(Color(0.19,0.25,0.29),0.45)
	var trim:=material(Color(0.48,0.72,0.74),0.25)
	detail_box(xrf_attachment,"MountBracket",Vector3(0.15,0.09,0.10),Vector3(0.06,0,0),joint_material)
	detail_box(xrf_attachment,"InstrumentHousing",Vector3(0.10,0.20,0.13),Vector3(0.13,0,0),housing)
	detail_box(xrf_attachment,"IdentificationBand",Vector3(0.102,0.035,0.132),Vector3(0.13,0.06,0),trim)
	detail_box(xrf_attachment,"InstrumentFace",Vector3(0.08,0.025,0.09),Vector3(0.13,0.10,0),frame_material)
	xrf_attachment.hide()
	build_drill_head()
	for i in range(2):
		fingers.append(detail_box(self,"GripperFinger%d"%i,Vector3(0.035,0.14,0.045),Vector3.ZERO,grip_material))
		fingers[i].hide()
	hide()
	authored_shoulder.hide()
	return true

func build_drill_head() -> void:
	drill_head=Node3D.new()
	drill_head.name="DrillHead"
	add_child(drill_head)
	var steel:=material(Color(0.71,0.70,0.66),0.85)
	steel.roughness=0.32
	var motor:=MeshInstance3D.new()
	motor.name="DrillMotor"
	var housing:=CylinderMesh.new()
	housing.top_radius=0.080
	housing.bottom_radius=0.092
	housing.height=0.09
	housing.radial_segments=16
	motor.mesh=housing
	motor.material_override=joint_material
	drill_head.add_child(motor)
	motor.position=Vector3(0,-0.075,0)
	var band:=MeshInstance3D.new()
	band.name="DrillWarningBand"
	var ring:=CylinderMesh.new()
	ring.top_radius=0.094
	ring.bottom_radius=0.094
	ring.height=0.018
	ring.radial_segments=16
	band.mesh=ring
	band.material_override=material(Color(0.86,0.62,0.12),0.2)
	drill_head.add_child(band)
	band.position=Vector3(0,-0.05,0)
	drill_spin=Node3D.new()
	drill_spin.name="DrillSpin"
	drill_head.add_child(drill_spin)
	var bit:=MeshInstance3D.new()
	bit.name="DrillBit"
	var cone:=CylinderMesh.new()
	cone.top_radius=0.0
	cone.bottom_radius=0.050
	cone.height=0.11
	cone.radial_segments=12
	bit.mesh=cone
	bit.material_override=steel
	drill_spin.add_child(bit)
	bit.position=Vector3(0,0.0,0)
	for i in range(3):
		# Helical flutes: offset outward and tilted around the bit axis.
		var flute:=detail_box(drill_spin,"DrillFlute%d"%i,Vector3(0.010,0.09,0.022),Vector3.ZERO,steel)
		var around:=TAU*i/3.0
		flute.position=Vector3(cos(around)*0.026,-0.005,sin(around)*0.026)
		flute.rotation=Vector3(0,-around,0.42)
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
	drill_dust.material_override=material(Color(0.52,0.45,0.36),0.0)
	add_child(drill_dust)
	drill_head.hide()

## Shows the drill head on the tool while a native bit is fitted; spin angle
## comes from simulation time so a paused simulation holds still.
var tool_tip:=Vector3.ZERO

func sync_drill(sim: Object,wrist: Vector3,tip: Vector3,fitted: bool) -> void:
	drill_job=""
	var direction:=(tip-wrist)
	joints[3].show()
	if not fitted or direction.length_squared()<1e-8 or not sim.has_method("get_fitted_drill_bit") or String(sim.get_fitted_drill_bit()).is_empty():
		drill_head.hide()
		drill_dust.emitting=false
		return
	direction=direction.normalized()
	var reference:=Vector3.FORWARD if absf(direction.dot(Vector3.FORWARD))<0.95 else Vector3.RIGHT
	var x:=direction.cross(reference).normalized()
	# Bit point ends about 0.055 m past the tip joint, short of the native
	# working gap to the rock face; collision and reach are unchanged.
	drill_head.global_transform=Transform3D(Basis(x,direction,x.cross(direction).normalized()),tip)
	drill_head.show()
	joints[3].hide()
	var job: Dictionary=sim.get_outcrop_job() if sim.has_method("get_outcrop_job") else {}
	drill_job=String(job.get("kind",""))
	var rate:=DRILL_REV_PER_S if drill_job=="drill" else CUT_REV_PER_S if drill_job in ["cut","salvage"] else 0.0
	var seconds:=float(sim.get_tick())/1000000.0
	drill_spin.rotation=Vector3(0,fmod(seconds*rate,1.0)*TAU,0)
	drill_dust.global_position=tip
	tool_tip=tip
	drill_dust.emitting=drill_job in ["drill","cut"]

func place_link(link: MeshInstance3D,a: Vector3,b: Vector3) -> void:
	var delta:=b-a
	var length:=delta.length()
	link.visible=length>0.0001
	if not link.visible:
		return
	var y:=delta/length
	var reference:=Vector3.FORWARD if absf(y.dot(Vector3.FORWARD))<0.95 else Vector3.RIGHT
	var x:=y.cross(reference).normalized()
	if links.size() >= 3 and link == links[2] and link.has_meta("wrist_frame"):
		var prior: Basis = link.get_meta("wrist_frame")
		if prior.y.dot(y) > -0.99999:
			x = Quaternion(prior.y, y) * prior.x
		else:
			x = prior.x
		x = x.slide(y).normalized()
	var z:=x.cross(y).normalized()
	if links.size() >= 3 and link == links[2]:
		link.set_meta("wrist_frame", Basis(x, y, z))
	link.global_transform=Transform3D(Basis(x,y*length,z),(a+b)*0.5)

## Each hinge turns about the line square to the two parts it joins.
func turn_hinges() -> void:
	var at: Array=[authored_shoulder.global_position]+joints.map(func(j): return j.global_position)
	var axis:=Vector3.RIGHT
	for i in range(3):
		var before: Vector3=at[i+1]-at[i]
		var after: Vector3=at[i+2]-at[i+1]
		var across:=before.cross(after)
		if across.length()>0.02*before.length()*after.length() and across.length()>1e-6:
			across=across.normalized()
			axis=across if across.dot(axis)>=0.0 else -across
		if after.length()<1e-5:
			continue
		var along:=after.slide(axis).normalized()
		if along.length()<0.5:
			continue
		joints[i].global_basis=Basis(along,axis,along.cross(axis))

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
	turn_hinges()
	place_link(mount_link,authored_shoulder.global_position,joints[0].global_position)
	var state: Dictionary=sim.get_arm_state(0)
	var tip:=joints[3].global_position
	var wrist:=joints[2].global_position
	gripped_id=sim.get_held_specimen(0)
	if not links[2].visible:
		for jaw in fingers:
			jaw.hide()
		tool.hide()
		drill_head.hide()
		drill_dust.emitting=false
		return
	var direction: Vector3=(tip-wrist).normalized()
	var side:=links[2].global_basis.x.normalized()
	for i in range(2):
		var finger:=fingers[i]
		finger.visible=not state["tool_attached"] and direction.length_squared()>0.0
		if finger.visible:
			# Provisional visual jaw aperture only, not a native contact model.
			var sign_value: float=-1.0 if i==0 else 1.0
			var aperture:=0.042 if not gripped_id.is_empty() else 0.077
			var center:=tip-direction*0.055+side*sign_value*aperture
			finger.global_transform=Transform3D(Basis(side,direction,side.cross(direction).normalized()),center)
	if state["tool_attached"]:
		place_link(tool,wrist,tip)
	else:
		tool.hide()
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
