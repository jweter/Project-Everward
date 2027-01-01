extends RefCounted
## Shared test-only mesh ray audit, excluding arm/specimen by caller selection.
var meshes: Array[Dictionary]=[]
func cache_meshes(parent: Node) -> void:
	for n in parent.find_children("*","MeshInstance3D",true,false):
		if n.is_visible_in_tree() and n.mesh!=null:
			var faces: PackedVector3Array=n.mesh.get_faces()
			if not faces.is_empty():
				meshes.append({"node":n,"faces":faces,"bounds":n.mesh.get_aabb()})
func blocking_mesh(origin: Vector3,tip: Vector3) -> String:
	var nearest:=1.0
	var label:=""
	for entry in meshes:
		var node: MeshInstance3D=entry.node
		if not node.is_visible_in_tree():
			continue
		var inv:=node.global_transform.affine_inverse()
		var a: Vector3=inv*origin
		var b: Vector3=inv*tip
		var bounds: AABB=entry.bounds
		if bounds.intersects_segment(a,b)==null and not bounds.has_point(a):
			continue
		var faces: PackedVector3Array=entry.faces
		for i in range(0,faces.size(),3):
			var hit=Geometry3D.segment_intersects_triangle(a,b,faces[i],faces[i+1],faces[i+2])
			if hit!=null:
				var ratio: float=a.distance_to(hit)/maxf(a.distance_to(b),0.000001)
				if ratio>0.001 and ratio<nearest and ratio<0.98:
					nearest=ratio
					label=str(node.get_path())
	return label
func coverage_pass(count: int, clear: int, held_count: int, held_clear: int) -> bool:
	# Absolute minima prevent a short route from passing; fractions prevent a longer,
	# more obstructed route from passing merely by accumulating enough clear poses.
	return count>=30 and clear>=22 and held_count>=24 and held_clear>=16 and clear*30>=count*22 and held_clear*24>=held_count*16
