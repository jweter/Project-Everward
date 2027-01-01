extends ColorRect
## The ground as a chart: shaded relief and height lines, straight from the baked
## landform the world itself is drawn from, with the wreck's spine and ramp laid
## over it. It fades to blank paper where the probe has not looked yet, so the
## chart never tells more than the eye has seen. Presentation only.
const Surfaces = preload("res://earned_eye/surfaces.gd")
const Ground = preload("res://earned_eye/crash_ground.gd")
const Rift = preload("res://earned_eye/rift.gd")
const Look = preload("res://earned_eye/interface_theme.gd")
const MOST := 48
var paint: ShaderMaterial

func _init(round_shape := false) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	paint = ShaderMaterial.new()
	paint.shader = Shader.new()
	paint.shader.code = CODE
	material = paint
	var land := Surfaces.land()
	paint.set_shader_parameter("land", land["texture"])
	paint.set_shader_parameter("land_center", land["center"])
	paint.set_shader_parameter("land_metres", float(land["cell"])*float(land["size"]))
	paint.set_shader_parameter("land_low", land["low"])
	paint.set_shader_parameter("land_span", land["span"])
	paint.set_shader_parameter("as_circle", round_shape)
	paint.set_shader_parameter("roam", _corners(Ground.ROAM))
	paint.set_shader_parameter("roam_far", _corners(Ground.ROAM_FAR))
	paint.set_shader_parameter("lips", Vector2(Rift.NEAR_LIP, Rift.FAR_LIP))
	paint.set_shader_parameter("ends", Rift.ENDS)
	paint.set_shader_parameter("spine", Vector4(Ground.SPINE_LEFT, Ground.SPINE_FRONT, Ground.SPINE_RIGHT, Ground.SPINE_BACK))
	paint.set_shader_parameter("ramp", Vector3(Ground.RAMP_TOP, Ground.RAMP_FOOT, Ground.RAMP_WIDTH))
	paint.set_shader_parameter("paper", Look.BASALT.darkened(0.12))

static func _corners(area: Rect2) -> Vector4:
	return Vector4(area.position.x, area.position.y, area.end.x, area.end.y)

## `centre` in native metres (ahead, right); `turned` in radians, the way that points up.
func show_ground(centre: Vector2, px_per_m: float, turned: float, seen: Array, rift: bool) -> void:
	paint.set_shader_parameter("centre", centre)
	paint.set_shader_parameter("px_per_m", px_per_m)
	paint.set_shader_parameter("turned", turned)
	paint.set_shader_parameter("size_px", size)
	paint.set_shader_parameter("with_rift", rift)
	var list := PackedVector3Array()
	list.resize(MOST)
	for i in mini(seen.size(), MOST):
		list[i] = seen[i]
	paint.set_shader_parameter("seen", list)
	paint.set_shader_parameter("seen_count", mini(seen.size(), MOST))

const CODE := """
shader_type canvas_item;
uniform sampler2D land : repeat_disable, filter_linear;
uniform vec2 land_center;
uniform float land_metres;
uniform float land_low;
uniform float land_span;
uniform vec4 roam;
uniform vec4 roam_far;
uniform vec4 spine;
uniform vec3 ramp;
uniform vec2 lips;
uniform vec2 ends;
uniform vec2 centre;
uniform float px_per_m = 20.0;
uniform float turned = 0.0;
uniform vec2 size_px = vec2(200.0);
uniform bool as_circle = false;
uniform bool with_rift = false;
uniform vec4 paper : source_color;
uniform vec3 seen[48];
uniform int seen_count = 0;

// Whole numbers only. A sine blown up forty thousand times comes out differently on either
// side of a cell on some graphics chips, and then the cells show as squares on the map.
float hash(vec2 p) {
	uvec2 q=uvec2(ivec2(floor(p*16.0+0.5)))*uvec2(1597334673u,3812015801u);
	uint n=q.x^q.y; n=(n^(n>>15u))*2246822519u; n=(n^(n>>13u))*3266489917u; n^=n>>16u;
	return float(n>>8u)/16777216.0;
}
float noise(vec2 p) {
	vec2 i=floor(p); vec2 f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
float outside(vec2 p, vec4 r) { return length(max(max(r.xy-p,p-r.zw),vec2(0.0))); }
float bend(float z) { return 0.8*sin(-0.23*z)+0.6*sin(-0.091*z+1.3); }
// Height over the basin floor at scene x, z, as the world is built.
float high(vec2 p) {
	vec2 uv=(p-land_center)/land_metres+0.5;
	float open=smoothstep(0.0,3.5,min(outside(p,roam),outside(p,roam_far)));
	open=min(open,smoothstep(0.0,3.5,outside(p,vec4(spine.x-0.6,spine.y-1.5,5.3,spine.w+3.4))));
	float h=(land_low+texture(land,uv).r*land_span)*open;
	// Small swells, so that level ground still reads as ground.
	h+=0.10*noise(p*0.55)+0.05*noise(p*1.7+7.0);
	// The rock spine the wreck lies on, and the packed ramp down from it.
	float along=1.0-smoothstep(0.0,2.4,max(spine.y-p.y,p.y-spine.w));
	float rough=0.35*(noise(p*1.3)-0.5);
	float crest=2.75*along*smoothstep(spine.x-0.35,spine.x+0.05,p.x+rough*0.4)*(1.0-smoothstep(spine.z,5.1,p.x+rough*2.0));
	h=max(h,crest+rough*step(0.05,crest));
	float down=clamp((p.x-ramp.x)/(ramp.y-ramp.x),0.0,1.0);
	float track=2.75*(1.0-smoothstep(0.04,0.96,down))*step(0.0,p.x);
	float side=1.0-smoothstep(ramp.z*0.86,ramp.z+3.0*(1.0-down)+0.5,abs(p.y)+rough);
	return max(h,track*side);
}
void fragment() {
	vec2 at=(UV-0.5)*size_px;
	float px=1.0/px_per_m;
	// Up on the chart is ahead, native x; scene x is native y, scene z is minus native x.
	float c=cos(turned); float s=sin(turned);
	vec2 off=vec2(-at.y*c-at.x*s,-at.y*s+at.x*c)*px;
	vec2 spot=centre+off;
	vec2 p=vec2(spot.y,-spot.x);
	float e=max(px*1.2,0.12);
	float h=high(p);
	vec2 slope=vec2(high(p+vec2(e,0))-high(p-vec2(e,0)),high(p+vec2(0,e))-high(p-vec2(0,e)))/(2.0*e);
	// Light from the upper left of the chart, whichever way it is turned.
	vec2 from=vec2(-0.70*c+0.70*s,-0.70*s-0.70*c);
	vec2 lamp=vec2(-0.70*c-0.70*s,0.70*s-0.70*c);
	float lit=0.5+0.5*dot(normalize(vec3(-slope.x*1.6,1.0,-slope.y*1.6)),normalize(vec3(lamp.x,0.85,lamp.y)));
	float steep=clamp(length(slope)*1.1,0.0,1.0);
	vec3 low_ink=vec3(0.200,0.245,0.275);
	vec3 top_ink=vec3(0.60,0.59,0.53);
	vec3 col=mix(low_ink,top_ink,clamp(h/14.0,0.0,1.0)*0.75+0.10);
	col*=mix(0.30,1.75,pow(lit,1.6));
	col+=vec3(0.028,0.022,0.010)*(noise(p*3.1)-0.5);
	// Height lines: every half metre close by, every two farther out.
	float gap=px<0.045?0.5:px<0.16?1.0:4.0;
	float k=abs(fract(h/gap+0.5)-0.5)*gap;
	float w=max(length(slope)*px,0.004);
	float line=(1.0-smoothstep(0.55*w,1.35*w,k))*smoothstep(0.03,0.12,steep);
	col=mix(col,vec3(0.62,0.70,0.70),line*0.30);
	if (with_rift) {
		float x=p.x-bend(p.y);
		float gape=smoothstep(0.0,15.0,min(p.y-ends.x,ends.y-p.y));
		float mid=(lips.x+lips.y)*0.5;
		float half_w=(lips.y-lips.x)*0.5*gape+0.12*(noise(p*2.3)-0.5);
		float in_rift=1.0-smoothstep(half_w-px,half_w+px,abs(x-mid));
		col=mix(col,vec3(0.012,0.016,0.022),in_rift*step(0.01,gape));
		float lip=1.0-smoothstep(px*0.6,px*2.0,abs(abs(x-mid)-half_w));
		col=mix(col,vec3(0.60,0.62,0.58),lip*0.45*step(0.01,gape));
	}
	// Only where the eye has looked.
	float known=0.0;
	for (int i=0;i<seen_count;i++) {
		float d=distance(spot,seen[i].xy);
		known=max(known,1.0-smoothstep(seen[i].z*0.72,seen[i].z,d+1.6*(noise(p*0.6)-0.5)));
	}
	vec3 blank=paper.rgb;
	vec2 grid=abs(fract((at+vec2(0.5))/11.0)-0.5);
	blank+=0.020*step(max(grid.x,grid.y),0.055);
	col=mix(blank,col,known);
	float a=1.0;
	if (as_circle) {
		float r=length(at)/(min(size_px.x,size_px.y)*0.5);
		a=1.0-smoothstep(1.0-2.0/size_px.x,1.0,r);
		col*=1.0-0.45*smoothstep(0.72,1.0,r);
	}
	COLOR=vec4(col,a);
}
"""
