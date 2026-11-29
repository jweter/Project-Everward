extends SceneTree

# Smoke-parse the actual world-spike entrypoint. Solar preview tests can
# pass while main.gd has a missing preload or typed API mismatch; this
# catches that integration failure without launching the heavy voxel world.
func _initialize() -> void:
	var entry: Variant = load("res://main.gd")
	if not (entry is GDScript) or not (entry as GDScript).can_instantiate():
		printerr("SOLAR_MAIN_PARSE_FAIL")
		quit(1)
		return
	print("SOLAR_MAIN_PARSE_PASS optional_native_bridge=yes")
	quit(0)
