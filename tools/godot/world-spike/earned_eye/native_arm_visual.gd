extends Node3D
## Provisional port mechanism visual driven solely by native world-space joints.
## Imported wreck arm is a static pose, replaced only in the integrated scene.
var joints: Array[MeshInstance3D]=[]
var links: Array[MeshInstance3D]=[]
var tool: MeshInstance3D
var mount_link: MeshInstance3D
var authored_shoulder: Node3D
var frame_material: StandardMaterial3D
var joint_material: StandardMaterial3D
var grip_material: StandardMaterial3D
var fingers: Array[MeshInstance3D]=[]
var collars: Array[MeshInstance3D]=[]
var gripped_id: String=""
var xrf_attachment: Node3D
var xrf_receipt: Dictionary={}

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
	mesh.radial_segments=12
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
	var radius:=0.085 if index<2 else 0.038
	for side in [-1.0,1.0]:
		detail_box(link,"StructuralRailLeft" if side<0.0 else "StructuralRailRight",Vector3(radius*0.42,0.70,radius*0.64),Vector3(side*radius*1.04,0,0),grip_material)
	for y in [-0.40,0.40]:
		var collar:=cylinder("BearingCollar",radius*1.10,joint_material)
		remove_child(collar)
		link.add_child(collar)
		collar.position=Vector3(0,y,0)
		collar.scale=Vector3(1,0.12,1)
		collars.append(collar)

func mount(wreck: Node3D) -> bool:
	authored_shoulder=wreck.find_child("ShoulderPivot",true,false) as Node3D
	if authored_shoulder==null:
		return false
	frame_material=material(Color(0.63,0.65,0.66),0.25)
	joint_material=material(Color(0.16,0.18,0.20),0.15)
	grip_material=material(Color(0.79,0.80,0.79),0.12)
	for i in range(4):
		var m:=SphereMesh.new()
		m.radius=0.12 if i<3 else 0.055
		m.height=2*m.radius
		m.radial_segments=12
		m.rings=6
		var joint:=MeshInstance3D.new()
		joint.name=["NativeShoulder","NativeElbow","NativeWrist","NativeTip"][i]
		joint.mesh=m
		joint.material_override=joint_material
		add_child(joint)
		joints.append(joint)
	for i in range(3):
		links.append(cylinder("NativeLink%d"%i,0.085 if i<2 else 0.038,frame_material))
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
	for i in range(2):
		fingers.append(detail_box(self,"GripperFinger%d"%i,Vector3(0.035,0.14,0.045),Vector3.ZERO,grip_material))
		fingers[i].hide()
	hide()
	authored_shoulder.hide()
	return true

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
	place_link(mount_link,authored_shoulder.global_position,joints[0].global_position)
	var state: Dictionary=sim.get_arm_state(0)
	var tip:=joints[3].global_position
	var wrist:=joints[2].global_position
	gripped_id=sim.get_held_specimen(0)
	if not links[2].visible:
		for jaw in fingers:
			jaw.hide()
		tool.hide()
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
