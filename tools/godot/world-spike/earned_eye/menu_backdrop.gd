extends ColorRect
## Behind the onboard computer: what the eye sees, out of focus and far down in the
## dark, so the screens float in the place where the probe really is.
const Look = preload("res://earned_eye/interface_theme.gd")
var paint: ShaderMaterial

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Look.BASALT
	paint = ShaderMaterial.new()
	paint.shader = Shader.new()
	paint.shader.code = """shader_type canvas_item;
uniform sampler2D scene : filter_linear, repeat_disable;
uniform float light = 0.0;
uniform vec4 ground : source_color;
void fragment() {
	vec3 sum=vec3(0.0); float all=0.0;
	for (int i=0;i<20;i++) {
		float r=sqrt((float(i)+0.5)/20.0)*0.055; float a=float(i)*2.39996;
		sum+=texture(scene,clamp(UV+vec2(cos(a)*r*0.5625,sin(a)*r),vec2(0.002),vec2(0.998))).rgb; all+=1.0;
	}
	float y=dot(sum/all,vec3(0.2126,0.7152,0.0722));
	vec3 col=ground.rgb*0.80+vec3(0.55,0.72,0.86)*y*0.115*light;
	vec2 q=UV-vec2(0.5,0.42);
	col*=1.0-0.55*dot(q,q)*1.6;
	COLOR=vec4(col,1.0);
}"""
	paint.set_shader_parameter("ground", Look.BASALT)
	material = paint

func show_scene(picture: Texture2D, online: bool) -> void:
	paint.set_shader_parameter("scene", picture)
	paint.set_shader_parameter("light", 1.0 if online else 0.0)
