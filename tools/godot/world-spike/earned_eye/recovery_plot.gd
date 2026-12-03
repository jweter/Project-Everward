extends Control
## Read-only authored source reconstruction, not a second optical camera.
var points: Array[Dictionary]=[]
var probe := Vector2.ZERO
var online := false

func _ready() -> void:
	custom_minimum_size=Vector2(0,130)
	mouse_filter=Control.MOUSE_FILTER_IGNORE

func set_readout(available: bool, position: PackedFloat64Array, samples: Array[Dictionary]) -> void:
	online=available
	points.clear()
	if online:
		points.assign(samples)
	probe=Vector2(position[0],position[2]) if online and position.size()==3 else Vector2.ZERO
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.035,0.065,0.075))
	var font:=ThemeDB.fallback_font
	draw_string(font,Vector2(8,15),"NATIVE X/Z RECONSTRUCTION // not camera imagery",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color(0.65,0.82,0.82))
	if not online:
		draw_string(font,Vector2(8,38),"Optical feed offline",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color(0.65,0.65,0.65))
		return
	var scale_factor:=minf((size.x-80.0)/5.5,(size.y-40.0)/8.0)
	if scale_factor<=0.0:
		return
	var origin:=Vector2(30,24+4.0*scale_factor)
	draw_line(origin+Vector2(0,-4*scale_factor),origin+Vector2(0,4*scale_factor),Color(0.25,0.42,0.44))
	draw_line(origin,origin+Vector2(5.5*scale_factor,0),Color(0.25,0.42,0.44))
	var probe_pixel:=origin+Vector2(probe.x,-probe.y)*scale_factor
	draw_circle(probe_pixel,4,Color(0.45,0.9,0.85))
	for item in points:
		var coord: Vector2=item["point"]
		var pixel:=origin+Vector2(coord.x,-coord.y)*scale_factor
		var ink:=Color(1.0,0.8,0.36) if item["selected"] else Color(0.73,0.76,0.74)
		draw_circle(pixel,3,ink)
		if item["selected"]:
			draw_arc(pixel,7,0,TAU,24,ink,1.0)
	draw_string(font,Vector2(maxf(8,size.x-182),size.y-9),"Probe / source / selected",HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color(0.65,0.82,0.82))
