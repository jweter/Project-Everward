extends SceneTree

# Verify replacement sockets nested beneath a solar motor are returned in
# part-local space, not the local frame of the moving rotor.
const Parts = preload("res://probe_parts.gd")

func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    var part := Node3D.new()
    part.name = "replaceable_prime_part"
    root.add_child(part)
    part.position = Vector3(5.0, 2.0, -3.0)
    part.rotation_degrees = Vector3(0, 0, 35)

    var rotor := Node3D.new()
    rotor.name = "solar_tracker_roll"
    part.add_child(rotor)
    rotor.rotation_degrees = Vector3(0, 0, 90)

    var slot := Node3D.new()
    slot.name = "socket_component_test"
    rotor.add_child(slot)
    slot.position = Vector3(1.0, 0, 0)

    var mount := Node3D.new()
    mount.name = "socket_mount"
    part.add_child(mount)
    mount.position = Vector3(0, 0, 1.5)

    var found: Dictionary = Parts.sockets_of(part)
    if not found.has("component_test") or not found.has("mount"):
        printerr("SOCKET_TEST_FAIL missing nested or parent-level socket: ", found)
        quit(1)
        return

    if not (found["component_test"] as Vector3).is_equal_approx(Vector3(0, 1, 0)):
        printerr("SOCKET_TEST_FAIL moving rotor coordinate: ", found["component_test"])
        quit(2)
        return
    if not (found["mount"] as Vector3).is_equal_approx(Vector3(0, 0, 1.5)):
        printerr("SOCKET_TEST_FAIL parent coordinate: ", found["mount"])
        quit(3)
        return

    # The hull does NOT turn merely because a solar-array rotor does.
    var hull_before: Transform3D = part.global_transform
    rotor.rotation_degrees.z += 45
    var changed: Dictionary = Parts.sockets_of(part)
    if (changed["component_test"] as Vector3).is_equal_approx(found["component_test"]):
        printerr("SOCKET_TEST_FAIL panel motor did not move its replaceable slot")
        quit(4)
        return
    if not part.global_transform.is_equal_approx(hull_before):
        printerr("SOCKET_TEST_FAIL rotating fan changed spacecraft pose")
        quit(5)
        return

    print("NESTED_COMPONENT_SOCKET_PASS; SOLAR_ROTOR_INDEPENDENT_OF_HULL_PASS")
    quit(0)
