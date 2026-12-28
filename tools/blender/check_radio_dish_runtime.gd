extends SceneTree

# Copy into the isolated world-spike project and run after importing only the
# candidate radio_dish.glb; never stage against the active game checkout.
const ProbeMark1 = preload("res://probe_mark1.gd")
const ProbeParts = preload("res://probe_parts.gd")

func _initialize() -> void:
    _run.call_deferred()

func _run() -> void:
    var ship := Node3D.new()
    root.add_child(ship)
    var build_sockets: Dictionary = ProbeMark1.build(ship)
    var manifest: Dictionary = ProbeParts.manifest()
    var dish := ship.find_child("radio_dish", true, false) as Node3D
    var ok: bool = manifest["modelled"] == ["radio_dish"] and manifest["ignored"].is_empty()
    ok = ok and build_sockets.has("radio_dish") and dish != null
    if dish != null:
        var meshes := dish.find_children("*", "MeshInstance3D", true, false)
        var sockets: Dictionary = ProbeParts.sockets_of(dish)
        ok = ok and meshes.size() == 4 and sockets.has("mount") and sockets.has("boresight")
        if sockets.has("mount") and sockets.has("boresight"):
            ok = ok and sockets["mount"].is_equal_approx(Vector3.ZERO)
            ok = ok and sockets["boresight"].is_equal_approx(Vector3(0, 2.87, 0))
        print("PRIME_DISH_RUNTIME meshes=", meshes.size(), " sockets=", sockets)
    print("PRIME_DISH_MANIFEST ", manifest)
    print("PRIME_DISH_RUNTIME_PASS" if ok else "PRIME_DISH_RUNTIME_FAIL")
    ship.free()
    quit(0 if ok else 1)
