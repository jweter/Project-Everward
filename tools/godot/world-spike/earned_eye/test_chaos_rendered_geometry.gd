extends SceneTree
## Test the shared ray math with an actual Godot mesh (not gameplay).
const Geometry = preload("res://earned_eye/chaos_arm_visibility.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var fixture := Node3D.new()
	root.add_child(fixture)
	var blocker := MeshInstance3D.new()
	blocker.mesh=BoxMesh.new()
	fixture.add_child(blocker)
	var audit := Geometry.new()
	audit.cache_meshes(fixture)
	var tests := [
		audit.meshes.size()==1,
		not audit.blocking_mesh(Vector3(-2,0,0),Vector3(2,0,0)).is_empty(),
		audit.blocking_mesh(Vector3(-2,2,0),Vector3(2,2,0)).is_empty(),
		audit.coverage_pass(30,22,24,16),
		not audit.coverage_pass(60,22,24,16),
		not audit.coverage_pass(30,30,23,23)]
	blocker.hide()
	tests.append(audit.blocking_mesh(Vector3(-2,0,0),Vector3(2,0,0)).is_empty())
	var failures := tests.count(false)
	print("CHAOS_RENDERED_GEOMETRY checks=",tests.size()," failures=",failures)
	fixture.queue_free()
	quit(0 if failures==0 else 1)
