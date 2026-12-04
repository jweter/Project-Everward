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

func mount(wreck: Node3D) -> bool:
	authored_shoulder=wreck.find_child("ShoulderPivot",true,false) as Node3D
	if authored_shoulder==null:
		return false
	frame_material=material(Color(0.48,0.50,0.52),0.65)
	joint_material=material(Color(0.23,0.26,0.28),0.35)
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
	mount_link=cylinder("ProvisionalMountAdapter",0.065,joint_material)
	tool=cylinder("ProcessingAttachment",0.075,frame_material)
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
	var z:=x.cross(y).normalized()
	link.global_transform=Transform3D(Basis(x,y*length,z),(a+b)*0.5)

func sync(sim: Object,online: bool) -> void:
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
	if state["tool_attached"]:
		var tip:=joints[3].global_position
		var wrist:=joints[2].global_position
		place_link(tool,wrist,tip)
	else:
		tool.hide()
