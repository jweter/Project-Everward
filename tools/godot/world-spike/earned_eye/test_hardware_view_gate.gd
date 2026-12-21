extends SceneTree

const View = preload("res://earned_eye/hardware_view.gd")

class Hardware extends Node3D:
	var core: Node3D
	var mounts: Dictionary = {}
	var installed: Dictionary = {}

class Eye extends Node3D:
	var installed_hardware: Node3D
	var native_arm: Node3D
	var eye_online := true

var failures := 0
var checks := 0

func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL " + reason)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var eye := Eye.new()
	root.add_child(eye)
	var hardware := Hardware.new()
	eye.add_child(hardware)
	eye.installed_hardware = hardware
	hardware.core = Node3D.new()
	hardware.add_child(hardware.core)
	var mount := Marker3D.new()
	hardware.core.add_child(mount)
	hardware.mounts["drive"] = mount
	hardware.installed["drive"] = {"lot":"test-lot","mass_kg":0.252,"force_n":182.0}
	var view := View.new()
	eye.add_child(view)
	view.mount(eye)
	check(not view.screen.visible and view.zoom_in_button.disabled, "initial gate")
	view.present(true,true)
	check(view.screen.visible and not view.zoom_in_button.disabled, "active drive view")
	view.adjust_zoom(0.8)
	var original_zoom: float = view.zoom_factor
	view.present(true,false)
	check(not view.screen.visible and view.zoom_in_button.disabled and view.zoom_out_button.disabled and view.reset_view_button.disabled, "power-loss gate and disabled controls")
	view.zoom_in_button.pressed.emit()
	view.zoom_out_button.pressed.emit()
	view.reset_view_button.pressed.emit()
	view.xrf_focus.toggled.emit(true)
	check(not view.screen.visible and view.feed.render_target_update_mode==SubViewport.UPDATE_DISABLED and is_equal_approx(view.zoom_factor,original_zoom), "no stale restore on loss")
	view.present(true,true)
	check(view.screen.visible and not view.zoom_in_button.disabled, "normal recovery")
	view.present(false,true)
	view.zoom_in_button.pressed.emit()
	view.xrf_focus.toggled.emit(true)
	check(not view.screen.visible and view.feed.render_target_update_mode==SubViewport.UPDATE_DISABLED, "no stale restore on tab change")
	view.present(true,true)
	view.reset_view_button.pressed.emit()
	check(view.screen.visible and is_equal_approx(view.zoom_factor,1.0), "reset works when available")
	eye.eye_online=false
	view.zoom_in_button.pressed.emit()
	check(not view.screen.visible and view.feed.render_target_update_mode==SubViewport.UPDATE_DISABLED, "live eye loss before next refresh")
	eye.queue_free()
	print("HARDWARE_GATE ", checks-failures, "/", checks)
	quit(0 if failures==0 else 1)
