extends SceneTree

func _initialize() -> void:
    call_deferred("run")

func run() -> void:
    var packed = load("res://material_intake_preview.glb") as PackedScene
    if packed == null:
        printerr("INTAKE_IMPORT_FAIL: asset missing")
        quit(1)
        return
    var module = packed.instantiate()
    root.add_child(module)
    var expected = {
        "socket_capture": Vector3.ZERO,
        "socket_mount": Vector3(0, 0.48, 0),
        "socket_transport": Vector3(0, 0.42, 0),
    }
    for name in expected:
        var socket = module.find_child(name, true, false) as Node3D
        if socket == null or socket.global_position.distance_to(expected[name]) > 0.0001:
            printerr("INTAKE_IMPORT_FAIL: socket ", name)
            quit(1)
            return
    var meshes = module.find_children("*", "MeshInstance3D", true, false)
    if meshes.size() != 1 or meshes[0].mesh == null:
        printerr("INTAKE_IMPORT_FAIL: static batch")
        quit(1)
        return
    print("INTAKE_IMPORT_PASS sockets=3 mesh_batches=1")
    module.queue_free()
    quit(0)

