extends SceneTree
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var menu = preload("res://earned_eye/pause_menu.gd").new()
	root.add_child(menu)
	menu.mount(menu)
	menu.shade.show()
	menu.show_page("controls")
	for frame in 5:
		await process_frame
	var scroll = menu.body.get_child(0)
	var ok := scroll is ScrollContainer
	if ok:
		var grid = scroll.get_child(0)
		ok = grid.get_child_count() == menu.KEYS.size() * 2 and grid.size.y > scroll.size.y
		ok = ok and grid.size.x <= scroll.size.x and menu.body.size.y < 400
		scroll.scroll_vertical = 10000
		await process_frame
		ok = ok and grid.get_child(-1).get_global_rect().end.y <= scroll.get_global_rect().end.y + 1
	print("controls fit: ", ok, " body=", menu.body.size)
	quit(0 if ok else 1)
