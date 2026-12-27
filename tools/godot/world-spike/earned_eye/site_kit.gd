extends RefCounted
## Parts for the buildings and workers of the crash site. A whole body is one mesh
## with one material: the colour of each corner says what it is made of (alpha = an
## entry of the palette), how worn an edge is (r), its tone (g) and how deep it
## lies in a gap (b). So a detailed machine still costs a single draw.
const PrimeHull := preload("res://earned_eye/prime_hull.gd")
const RockMaterial := preload("res://earned_eye/rock_material.gd")

enum {SHELL, ACCENT, FRAME, STEEL, RUBBER, FOIL, COPPER, PRINT, GLASS, LAMP, SIGNAL, CELL, HAZARD, HEAT, DARK_PRINT}

const CODE := """
shader_type spatial;
uniform vec3 accent : source_color = vec3(0.80,0.27,0.05);
uniform vec3 signal_colour : source_color = vec3(0.35,0.85,0.55);
uniform float heat = 0.0;
uniform float lamps = 1.0;
uniform float dust = 0.6;
uniform vec3 dust_colour : source_color = vec3(0.545,0.435,0.335);
uniform sampler2D grain_map : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 p;
varying vec3 n;
varying flat int kind;
varying vec3 up_h;
void vertex() {
	p=VERTEX; n=NORMAL; kind=int(COLOR.a*15.0+0.5);
	up_h=vec3((MODEL_NORMAL_MATRIX*NORMAL).y,(MODEL_MATRIX*vec4(VERTEX,1.0)).y,0.0);
}
float tri(vec3 q, vec3 w) { return texture(grain_map,q.zy).a*w.x+texture(grain_map,q.xz).a*w.y+texture(grain_map,q.xy).a*w.z; }
void fragment() {
	vec3 w=abs(normalize(n)); w=pow(w,vec3(6.0)); w/=w.x+w.y+w.z;
	float broad=tri(p*2.6,w); float mid=tri(p*13.0,w); float fine=tri(p*61.0,w);
	vec3 base=vec3(0.60,0.575,0.53); vec3 bare=vec3(0.36,0.34,0.32);
	float metal=0.0; float rough=0.46; float wear=0.85; float worn_metal=0.7; float rust=1.0;
	vec3 glow=vec3(0.0); vec3 bump=vec3(0.0);
	float px=length(fwidth(p));
	float close=1.0-smoothstep(0.0009,0.004,px);
	if (kind==1) { base=accent; }
	else if (kind==2) { base=vec3(0.060,0.061,0.066); metal=0.55; rough=0.50; bare=vec3(0.40,0.39,0.37); }
	else if (kind==3) { base=vec3(0.44,0.435,0.42); metal=0.96; rough=0.30; bare=vec3(0.68,0.66,0.63); }
	else if (kind==4) { base=vec3(0.030,0.029,0.028); rough=0.82; bare=vec3(0.09); worn_metal=0.0; }
	else if (kind==5) { base=vec3(0.86,0.56,0.20); metal=1.0; rough=0.24; wear=0.0; bump=vec3(mid-0.5,tri(p.yzx*13.0,w)-0.5,0.0)*1.5; }
	else if (kind==6) { base=vec3(0.66,0.33,0.17); metal=1.0; rough=0.33; bare=vec3(0.88,0.52,0.32); }
	else if (kind==7 || kind==14) {
		// Sintered from the floor's own dust, one bead at a time.
		base=kind==7 ? vec3(0.330,0.245,0.180) : vec3(0.115,0.112,0.122); rough=0.92; bare=base*1.45; worn_metal=0.0; wear=0.7;
		float bead=p.y/0.0085;
		float flank=1.0-smoothstep(0.55,0.9,abs(normalize(n).y));
		float seen=(1.0-smoothstep(0.0012,0.0042,px))*flank;
		base*=1.0-0.42*seen*smoothstep(0.55,1.0,abs(sin(bead*3.14159)*-1.0+1.0));
		base*=mix(1.0,0.80+0.40*texture(grain_map,vec2(floor(bead)*0.137,0.31)).a,flank);
		bump=(VIEW_MATRIX*vec4(0.0,cos(bead*6.28318),0.0,0.0)).xyz*0.34*seen;
	}
	else if (kind==8) { base=vec3(0.010,0.014,0.024); rough=0.06; wear=0.0; metal=0.35; }
	else if (kind==9) { base=vec3(0.9,0.86,0.78); wear=0.0; glow=vec3(1.0,0.86,0.66)*7.0*lamps; }
	else if (kind==10) { base=signal_colour*0.3; wear=0.0; rough=0.25; glow=signal_colour*3.2; }
	else if (kind==11) {
		vec2 g=fract(p.xz/0.0165); float line=step(0.93,max(g.x,g.y));
		base=mix(vec3(0.012,0.022,0.070),vec3(0.42,0.42,0.42),line*close); rough=0.16; metal=0.45; wear=0.0;
	}
	else if (kind==12) {
		float s=fract((p.x+p.y+p.z)/0.034); float aa=clamp(fwidth((p.x+p.y+p.z)/0.034),0.001,0.5);
		base=mix(vec3(0.030),vec3(0.82,0.47,0.04),smoothstep(0.5-aa,0.5+aa,s)*(1.0-smoothstep(1.0-aa,1.0,s))); rough=0.55;
	}
	else if (kind==13) {
		base=vec3(0.045); rough=0.7; wear=0.0;
		glow=mix(vec3(1.0,0.14,0.02),vec3(1.0,0.52,0.16),heat*0.7)*heat*heat*(5.0+3.0*mid);
	}
	float worn=COLOR.r*wear*smoothstep(0.34,0.60,mid*0.6+fine*0.4+0.10);
	worn=max(worn,wear*0.55*smoothstep(0.69,0.79,mid*0.55+fine*0.45));
	float shade=1.0-0.8*COLOR.b;
	vec3 tone=base*mix(0.80,1.16,COLOR.g)*mix(0.86,1.12,broad);
	vec3 c=mix(tone,bare,worn);
	metal=mix(metal,worn_metal,worn);
	rough=clamp(mix(rough*mix(0.75,1.28,mid*0.7+broad*0.3),0.36,worn*worn_metal),0.05,1.0);
	// Fine dust settles on what faces up, and is thrown over what stands low.
	float facing=normalize(vec3(up_h.x,1.0,0.0)).x;
	float lying=smoothstep(0.25,0.95,up_h.x)*0.72*smoothstep(0.30,0.62,broad*0.55+mid*0.45);
	float thrown=(1.0-smoothstep(0.0,0.085,up_h.y+3.75))*0.75*smoothstep(0.15,0.75,mid*0.6+fine*0.4+0.12);
	float d=clamp(max(lying,thrown)*dust,0.0,1.0);
	if (kind==9 || kind==10 || kind==13) { d*=0.15; }
	if (kind==8 || kind==11) { d*=0.45; }
	c=mix(c,dust_colour*mix(0.82,1.12,fine),d);
	ALBEDO=c*shade; METALLIC=metal*(1.0-d); ROUGHNESS=mix(max(rough,mix(0.0,0.45,smoothstep(0.004,0.02,px))),0.95,d);
	AO=shade; AO_LIGHT_AFFECT=0.6;
	EMISSION=glow*(1.0-d);
	NORMAL=normalize(NORMAL+bump*(1.0-d)*close-vec3(dFdx(fine),dFdy(fine),0.0)*close*0.16);
}
"""
static var _shader: Shader

static func look(accent := Color(0.80, 0.27, 0.05), dust := 0.6) -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODE
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("grain_map", RockMaterial.map("grain"))
	m.set_shader_parameter("dust_colour", RockMaterial.DUST)
	m.set_shader_parameter("accent", accent)
	m.set_shader_parameter("dust", dust)
	return m

class Kit extends PrimeHull.Kit:
	var paint := 0
	func _init() -> void:
		super()
		stride = 0.010
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, tint: Color, group: int = -1) -> void:
		super(a, b, c, d, out, Color(tint.r, tint.g, tint.b, paint/15.0), group)
	func use(kind: int) -> Kit:
		paint = kind
		return self
	## A plain block without cut edges, for the many small ones.
	func slab(at: Vector3, size: Vector3, turn := Basis.IDENTITY, tone := 0.5) -> void:
		var h := size*0.5
		for k in range(3):
			var u := Vector3.ZERO
			var v := Vector3.ZERO
			u[(k + 1) % 3] = h[(k + 1) % 3]
			v[(k + 2) % 3] = h[(k + 2) % 3]
			for s in [-1.0, 1.0]:
				var o := Vector3.ZERO
				o[k] = s*h[k]
				quad(at + turn*(o - u - v), at + turn*(o + u - v), at + turn*(o + u + v), at + turn*(o - u + v), turn*o, Color(0.35, tone, 0.0))
	## A convex outline in (z, y), drawn out along x, with every long edge cut.
	func extrude(outline: Array, x0: float, x1: float, tone := 0.5, cut := 0.003) -> void:
		var mid := Vector2.ZERO
		for q: Vector2 in outline:
			mid += q/outline.size()
		var count := outline.size()
		var inner: Array[Vector2] = []
		for q: Vector2 in outline:
			inner.append(q + (mid - q).normalized()*cut*1.4)
		for i in range(count):
			var a: Vector2 = outline[i]
			var b: Vector2 = outline[(i + 1) % count]
			var along := (b - a).normalized()*minf(cut, a.distance_to(b)*0.3)
			var p := a + along
			var q := b - along
			var side := Vector2(b.y - a.y, a.x - b.x)
			if side.dot((a + b)*0.5 - mid) < 0.0:
				side = -side
			var out := Vector3(0, side.y, side.x)
			quad(Vector3(x0 + cut, p.y, p.x), Vector3(x1 - cut, p.y, p.x), Vector3(x1 - cut, q.y, q.x), Vector3(x0 + cut, q.y, q.x), out, Color(0, tone, 0))
			var e: Vector2 = outline[(i + 1) % count]
			var r: Vector2 = e + (outline[(i + 2) % count] - e).normalized()*minf(cut, e.distance_to(outline[(i + 2) % count])*0.3)
			quad(Vector3(x0 + cut, q.y, q.x), Vector3(x1 - cut, q.y, q.x), Vector3(x1 - cut, r.y, r.x), Vector3(x0 + cut, r.y, r.x), Vector3(0, e.y - mid.y, e.x - mid.x), Color(1, tone, 0))
			for s in [-1.0, 1.0]:
				var x := x0 if s < 0.0 else x1
				var n0 := inner[i]
				var n1 := inner[(i + 1) % count]
				quad(Vector3(x - s*cut, a.y, a.x), Vector3(x - s*cut, b.y, b.x), Vector3(x, n1.y, n1.x), Vector3(x, n0.y, n0.x), Vector3(s, 0, 0)*0.02 + Vector3(0, side.y, side.x), Color(1, tone, 0))
				quad(Vector3(x, n0.y, n0.x), Vector3(x, n1.y, n1.x), Vector3(x, mid.y, mid.x), Vector3(x, mid.y, mid.x), Vector3(s, 0, 0), Color(0, tone, 0))
	## Turned about an upright axis through a point. profile: (radius, height, wear).
	func upright(at: Vector3, profile: Array, tone := 0.5, around := 24, depth := 0.0, a0 := 0.0, a1 := TAU) -> void:
		var was := frame
		frame = was*Transform3D(Basis(Vector3.RIGHT, -PI*0.5), at)
		turned(profile, tone, around, a0, a1, depth)
		frame = was
	## A straight round bar between two points, with closed ends.
	func rod(a: Vector3, b: Vector3, r: float, around := 10, tone := 0.5) -> void:
		var was := frame
		var way := (b - a).normalized()
		var side := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
		frame = was*Transform3D(Basis(side, way.cross(side), way), a)
		var tall := a.distance_to(b)
		var c := minf(r*0.25, tall*0.3)
		turned([Vector3(0, 0, 0), Vector3(r - c, 0, 1), Vector3(r, c, 1), Vector3(r, tall - c, 1), Vector3(r - c, tall, 1), Vector3(0, tall, 0)], tone, around)
		frame = was
	## A hydraulic cylinder: a dark barrel, a bright piston, an eye at each end.
	func piston(a: Vector3, b: Vector3, r: float) -> void:
		var m := a.lerp(b, 0.58)
		use(FRAME).rod(a, m, r, 12)
		use(COPPER).rod(m, m + (b - a).normalized()*r*0.7, r*1.2, 12)
		use(STEEL).rod(m, b, r*0.52, 10)
	## Worker numbers, built from seven bars.
	func digit(value: int, at: Vector3, tall: float, turn: Basis) -> void:
		var on: Array = [[0,1,2,4,5,6],[2,5],[0,2,3,4,6],[0,2,3,5,6],[1,2,3,5],[0,1,3,5,6],[0,1,3,4,5,6],[0,2,5],[0,1,2,3,4,5,6],[0,1,2,3,5,6]][value]
		var h := tall*0.5
		var t := tall*0.15
		var bars := [[0,h,1],[-h*0.5,h*0.5,0],[h*0.5,h*0.5,0],[0,0,1],[-h*0.5,-h*0.5,0],[h*0.5,-h*0.5,0],[0,-h,1]]
		for i in on:
			var b: Array = bars[i]
			slab(at + turn*Vector3(b[0], b[1], 0), Vector3(h + t if b[2] == 1 else t, t if b[2] == 1 else h + t, 0.0008), turn)
	func bolts_round(at: Vector3, r: float, count: int, size := 0.004) -> void:
		for i in range(count):
			var a := TAU*(i + 0.5)/count
			bolt(at + Vector3(cos(a)*r, 0, sin(a)*r), Vector3.UP, size, size*0.7)

static func node(parent: Node3D, label: String, kit: Kit, mat: Material) -> MeshInstance3D:
	var made := MeshInstance3D.new()
	made.name = label
	made.mesh = kit.done()
	made.material_override = mat
	parent.add_child(made)
	return made

## Broken rock heaped in a bin: one unit tall and centred, so that it can be raised by scaling.
static func heap(half: Vector2, count: int, round_bin: bool, seed_value := 7) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var kit := Kit.new()
	kit.use(PRINT)
	for i in range(count):
		var a := TAU*0.381966*i
		var d := sqrt((i + 0.5)/count)
		var at := Vector2(cos(a), sin(a))*d*0.92 if round_bin else Vector2(rng.randf_range(-0.85, 0.85), rng.randf_range(-0.85, 0.85))
		var crown := 0.5 - 0.42*at.length_squared() + rng.randf_range(-0.12, 0.10)
		var wide := half.x*rng.randf_range(0.18, 0.34)
		var bottom := -0.5
		var ring: Array[Vector3] = []
		var sides := rng.randi_range(5, 7)
		for k in range(sides):
			var t := TAU*k/sides + rng.randf_range(-0.3, 0.3)
			ring.append(Vector3(cos(t), 0, sin(t))*wide*rng.randf_range(0.75, 1.1) + Vector3(at.x*half.x, crown - rng.randf_range(0.12, 0.34), at.y*half.y))
		var peak := Vector3(at.x*half.x + rng.randf_range(-0.3, 0.3)*wide, crown, at.y*half.y + rng.randf_range(-0.3, 0.3)*wide)
		var tone := rng.randf_range(0.25, 0.95)
		var mid := Vector3(at.x*half.x, 0, at.y*half.y)
		for k in range(sides):
			var p := ring[k]
			var q := ring[(k + 1) % sides]
			kit.quad(p, q, p.lerp(peak, 0.55), p.lerp(peak, 0.55), Vector3.UP, Color(0.0, tone, 0))
			kit.quad(q, q.lerp(peak, 0.55), p.lerp(peak, 0.55), p.lerp(peak, 0.55), Vector3.UP, Color(0.0, tone, 0))
			kit.quad(p.lerp(peak, 0.55), q.lerp(peak, 0.55), peak, peak, Vector3.UP, Color(0.0, tone, 0))
			var out := (p + q)*0.5 - mid
			out.y = 0
			kit.quad(p, q, Vector3(q.x, bottom, q.z), Vector3(p.x, bottom, p.z), out, Color(0, tone*0.7, 0.35))
	return kit.done()
