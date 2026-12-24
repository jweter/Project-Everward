extends Node3D
## Built detail over the wreck's plain core: corner extrusions, a crinkled
## foil blanket, a finned radiator, a top hatch with rails, a broken mast,
## and the ground drive's two tracks once that drive is fitted.
## Presentation only. Nothing here collides, and nothing passes the native
## hull's front or its underside except the tracks, which stand on the ground
## the native drive already rolls on.
const HullDust = preload("res://earned_eye/hull_dust.gd")
const PrimeHull = preload("res://earned_eye/prime_hull.gd")
const X0 := -0.77
const X1 := 0.875
const Y0 := -0.77
const Y1 := 0.77
const Z0 := -0.987
const Z1 := 0.987
const TRACK_X := [-0.50, 0.605]  # track centres, port and starboard
const TRACK_HALF := 0.80         # length between the end wheels, halved
const TRACK_RADIUS := 0.098
const TRACK_PLATES := 46
const GROUND := -1.0             # ground below the hull's centre

var hull: Node3D
var tracks: Node3D
var marks: Node3D       # prints behind the belts, once the eye hangs one here
var on_dust: Variant    # Callable(Vector3) -> bool: is the hull standing on printable ground
var plates: Array[MultiMesh] = []
var wheels: Array[Node3D] = []
var rolled := [0.0, 0.0]
var last_place := Transform3D.IDENTITY
var placed_once := false

func mount(wreck: Node3D) -> void:
	name = "HullDetail"
	wreck.add_child(self)
	# Built in scene axes about the hull's centre, whatever way the model was authored.
	transform = wreck.transform.affine_inverse()
	for old in ["CoreMesh", "PowerHarnessMesh", "BatteryMesh"]:
		# Still read for mounting points, no longer drawn.
		var mesh := wreck.find_child(old, true, false) as Node3D
		if mesh != null:
			mesh.visible = false
	hull = PrimeHull.new()
	add_child(hull)
	hull.build()
	_aperture()
	# The same settled dust and soot as the core they are bolted to.
	for part in get_children():
		if part is MeshInstance3D and part.name not in [&"Aperture", &"TornPanel", &"SternBay"]:
			(part as MeshInstance3D).material_overlay = HullDust.coat(Transform3D.IDENTITY, 0.65, 1.7, 0.6)
	_tracks()

static func _metal(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m

## Belts roll through dust, so their plates are dull. Polished, each one would
## flash like a mirror as it swings round the end wheel.
static func belt_steel() -> StandardMaterial3D:
	return _metal(Color(0.21, 0.19, 0.17), 0.15, 0.95)

# One mesh from many boxes: [centre, size, optional basis].
func _boxes(label: String, parts: Array, mat: Material, bevel: float = 0.006) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for part in parts:
		_box(st, part[0], part[1], part[2] if part.size() > 2 else Basis.IDENTITY, bevel)
	st.generate_normals()
	return _add(label, st.commit(), mat)

func _add(label: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.material_override = mat
	add_child(node)
	return node

# A box with its twelve edges cut, so each one catches a line of light.
static func _box(st: SurfaceTool, at: Vector3, size: Vector3, turn: Basis, bevel: float) -> void:
	var h := size*0.5
	var b := minf(bevel, minf(h.x, minf(h.y, h.z))*0.6)
	var points := PackedVector3Array()
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				points.append_array([Vector3(sx*h.x, sy*(h.y - b), sz*(h.z - b)), Vector3(sx*(h.x - b), sy*h.y, sz*(h.z - b)), Vector3(sx*(h.x - b), sy*(h.y - b), sz*h.z)])
	var face := func(ids: Array) -> void:
		var mid := Vector3.ZERO
		for i in ids:
			mid += points[i]/ids.size()
		for k in range(1, ids.size() - 1):
			var a: Vector3 = points[ids[0]]
			var c: Vector3 = points[ids[k]]
			var d: Vector3 = points[ids[k + 1]]
			if (c - a).cross(d - a).dot(mid) > 0.0:
				var swap := c
				c = d
				d = swap
			for v in [a, c, d]:
				st.add_vertex(at + turn*v)
	var id := func(sx: int, sy: int, sz: int, k: int) -> int:
		return (sx*4 + sy*2 + sz)*3 + k
	for s in [0, 1]:
		face.call([id.call(s, 0, 0, 0), id.call(s, 1, 0, 0), id.call(s, 1, 1, 0), id.call(s, 0, 1, 0)])
		face.call([id.call(0, s, 0, 1), id.call(1, s, 0, 1), id.call(1, s, 1, 1), id.call(0, s, 1, 1)])
		face.call([id.call(0, 0, s, 2), id.call(1, 0, s, 2), id.call(1, 1, s, 2), id.call(0, 1, s, 2)])
		for t in [0, 1]:
			face.call([id.call(s, t, 0, 0), id.call(s, t, 1, 0), id.call(s, t, 1, 1), id.call(s, t, 0, 1)])
			face.call([id.call(s, 0, t, 0), id.call(s, 1, t, 0), id.call(s, 1, t, 2), id.call(s, 0, t, 2)])
			face.call([id.call(0, s, t, 1), id.call(1, s, t, 1), id.call(1, s, t, 2), id.call(0, s, t, 2)])
			for u in [0, 1]:
				face.call([id.call(s, t, u, 0), id.call(s, t, u, 1), id.call(s, t, u, 2)])

func _frame() -> void:
	var rails: Array = []
	var fittings: Array = []
	var bolts: Array = []
	var mid := Vector3((X0 + X1)*0.5, 0.0, 0.0)
	var span := Vector3(X1 - X0, Y1 - Y0, Z1 - Z0)
	var w := 0.052
	for a in [-1.0, 1.0]:
		for b in [-1.0, 1.0]:
			rails.append([mid + Vector3(0, a*(span.y - w)*0.5, b*(span.z - w)*0.5) + Vector3(0, a, b)*0.009, Vector3(span.x - 0.14, w, w)])
			rails.append([mid + Vector3(a*(span.x - w)*0.5, 0, b*(span.z - w)*0.5) + Vector3(a, 0, b)*0.009, Vector3(w, span.y - 0.14, w)])
			rails.append([mid + Vector3(a*(span.x - w)*0.5, b*(span.y - w)*0.5, 0) + Vector3(a, b, 0)*0.009, Vector3(w, w, span.z - 0.14)])
			for c in [-1.0, 1.0]:
				var corner := mid + Vector3(a*(span.x - 0.10)*0.5, b*(span.y - 0.10)*0.5, c*(span.z - 0.10)*0.5) + Vector3(a, b, c)*0.014
				fittings.append([corner, Vector3.ONE*0.10])
				bolts.append([corner + Vector3(a*0.052, 0, 0), Vector3(0.010, 0.034, 0.034)])
				bolts.append([corner + Vector3(0, 0, c*0.052), Vector3(0.034, 0.034, 0.010)])
	_boxes("HullRails", rails, _metal(Color(0.33, 0.335, 0.34), 0.85, 0.42), 0.010)
	_boxes("HullFittings", fittings, _metal(Color(0.20, 0.205, 0.215), 0.8, 0.5), 0.016)
	_boxes("HullBolts", bolts, _metal(Color(0.52, 0.44, 0.33), 0.9, 0.35), 0.004)

# Foil insulation quilted over the lower starboard side, torn at one corner.
func _blanket() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 0xB1A7
	noise.frequency = 3.6
	noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	noise.fractal_octaves = 3
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Soft normals over an uneven net: crinkles, not square facets.
	st.set_smooth_group(0)
	var columns := 240
	var rows := 90
	var at := func(i: int, j: int) -> Vector3:
		var inner := 0.38 if i > 0 and i < columns and j > 0 and j < rows else 0.0
		var z := lerpf(Z0 + 0.07, Z1 - 0.07, (i + inner*sin(i*12.9898 + j*78.233))/columns)
		var y := lerpf(Y0 + 0.07, -0.08, (j + inner*sin(i*39.346 + j*11.135))/rows)
		var quilt := pow(absf(sin(z*PI/0.31))*absf(sin((y - Y0)*PI/0.31)), 0.4)
		var edge := minf(minf(i, columns - i), minf(j, rows - j))/8.0
		return Vector3(X1 + 0.004 + minf(edge, 1.0)*(0.012 + 0.030*quilt*(0.45 + 0.75*noise.get_noise_2d(z, y)) + 0.0045*noise.get_noise_2d(z*4.1 + 7.0, y*4.1)), y, z)
	var net: Array = []
	for j in range(rows + 1):
		for i in range(columns + 1):
			net.append(at.call(i, j))
	for i in range(columns):
		for j in range(rows):
			var a: Vector3 = net[j*(columns + 1) + i]
			var b: Vector3 = net[j*(columns + 1) + i + 1]
			var c: Vector3 = net[(j + 1)*(columns + 1) + i + 1]
			var d: Vector3 = net[(j + 1)*(columns + 1) + i]
			for tri in [[a, c, d], [a, b, c]]:
				var mid: Vector3 = (tri[0] + tri[1] + tri[2])/3.0
				var gone := Vector2((mid.z - Z0 - 0.07)/(Z1 - Z0 - 0.14) - 1.0, (mid.y - Y0 - 0.07)/(-0.15 - Y0) - 1.0)
				if gone.length() + 0.10*noise.get_noise_2d(mid.z*1.9, mid.y*3.1 + 4.0) < 0.27:
					continue
				for v in tri:
					st.add_vertex(v)
	st.generate_normals()
	var foil := _metal(Color(0.60, 0.50, 0.36), 0.80, 0.34)
	foil.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add("HullBlanket", st.commit(), foil)

func _radiator() -> void:
	var fins: Array = []
	for i in range(23):
		var z := lerpf(-0.70, 0.42, i/22.0)
		# Three fins took a knock in the landing.
		var bent := 0.45 if i in [15, 16] else 0.22 if i == 17 else 0.0
		fins.append([Vector3(X1 + 0.030, 0.33, z), Vector3(0.050, 0.56, 0.007), Basis(Vector3.UP, bent)])
	_boxes("HullRadiatorFins", fins, _metal(Color(0.62, 0.63, 0.64), 0.8, 0.36), 0.002)
	_boxes("HullRadiatorFrame", [
		[Vector3(X1 + 0.028, 0.63, -0.14), Vector3(0.062, 0.034, 1.22)], [Vector3(X1 + 0.028, 0.03, -0.14), Vector3(0.062, 0.034, 1.22)],
		[Vector3(X1 + 0.028, 0.33, -0.74), Vector3(0.062, 0.62, 0.030)], [Vector3(X1 + 0.028, 0.33, 0.46), Vector3(0.062, 0.62, 0.030)],
		[Vector3(X1 + 0.004, 0.33, -0.14), Vector3(0.010, 0.60, 1.18)]], _metal(Color(0.16, 0.165, 0.175), 0.7, 0.5))
	# Coolant lines from the radiator over the rear edge.
	var pipes: Array = []
	for k in [0.0, 0.055]:
		pipes.append([Vector3(X1 + 0.026, 0.56 - k*2.0, 0.70), Vector3(0.026, 0.026, 0.46)])
		pipes.append([Vector3(X1 + 0.026, 0.37 - k*1.0, 0.92 - k), Vector3(0.026, 0.40 - k*2.0, 0.026)])
	_boxes("HullCoolantLines", pipes, _metal(Color(0.58, 0.36, 0.22), 0.9, 0.35), 0.010)

func _roof() -> void:
	_boxes("HullHatch", [[Vector3(0.50, Y1 + 0.016, 0.50), Vector3(0.50, 0.032, 0.62)], [Vector3(0.50, Y1 + 0.040, 0.50), Vector3(0.40, 0.020, 0.52)],
		[Vector3(0.50, Y1 + 0.030, -0.62), Vector3(0.44, 0.060, 0.40)], [Vector3(-0.42, Y1 + 0.022, 0.62), Vector3(0.40, 0.044, 0.34)]], _metal(Color(0.27, 0.275, 0.285), 0.75, 0.48), 0.012)
	var rails: Array = []
	for x in [0.20, 0.80]:
		rails.append([Vector3(x, Y1 + 0.085, 0.50), Vector3(0.022, 0.022, 0.62)])
		for z in [0.22, 0.50, 0.78]:
			rails.append([Vector3(x, Y1 + 0.045, z), Vector3(0.018, 0.085, 0.018)])
	for k in range(5):
		rails.append([Vector3(0.36 + 0.07*k, Y1 + 0.066, -0.62), Vector3(0.012, 0.022, 0.34)])
	# The mast that sheared in the crash: a stub and a leaning, bent remnant.
	rails.append([Vector3(-0.42, Y1 + 0.11, 0.62), Vector3(0.046, 0.16, 0.046)])
	rails.append([Vector3(-0.47, Y1 + 0.28, 0.67), Vector3(0.022, 0.26, 0.022), Basis(Vector3(1, 0, 1).normalized(), 0.42)])
	_boxes("HullRoofRails", rails, _metal(Color(0.50, 0.44, 0.35), 0.85, 0.4), 0.005)

# ---- looking into the hull --------------------------------------------------

## Depth without geometry: each pixel follows its line of sight into a recess
## behind the plate. The recess runs along local -Z; local XY is the opening.
const INSIDE := """
shader_type spatial;
render_mode cull_disabled;
varying vec3 at;
varying vec3 eye;
void vertex() {
	at=VERTEX;
	eye=(inverse(MODEL_MATRIX)*INV_VIEW_MATRIX*vec4(0.0,0.0,0.0,1.0)).xyz;
}
"""
const APERTURE := """
void fragment() {
	vec3 d=normalize(at-eye); d.z=min(d.z,-0.02);
	// Tube wall: |at.xy + d.xy*t| = R
	const float R=0.515; const float DEEP=0.46;
	float a=dot(d.xy,d.xy)+1e-6; float b=dot(at.xy,d.xy); float c=dot(at.xy,at.xy)-R*R;
	float wall=(-b+sqrt(max(b*b-a*c,0.0)))/a; float back=DEEP/-d.z;
	vec3 h=at+d*min(wall,back); float deep=clamp(-h.z/DEEP,0.0,1.0);
	vec3 col;
	if (wall<back) {
		// Blackened tube with knife-edge baffles, each lit along its rim.
		float k=fract(-h.z/0.076);
		col=mix(vec3(0.030,0.029,0.032),vec3(0.17,0.16,0.155),smoothstep(0.86,0.97,k)*(1.0-smoothstep(0.98,1.0,k)));
	} else {
		float r=length(h.xy);
		float ring=smoothstep(0.012,0.0,abs(r-0.33))+smoothstep(0.012,0.0,abs(r-0.47));
		col=mix(vec3(0.050,0.056,0.075),vec3(0.012,0.013,0.020),smoothstep(0.0,0.33,r))+ring*vec3(0.13,0.12,0.11);
	}
	// The secondary mirror and its three vanes hang part way down.
	vec3 s=at+d*(0.16/-d.z); float rs=length(s.xy);
	float vane=1.0;
	for (int i=0;i<3;i++) { float q=2.0944*float(i)+0.4; vec2 v=vec2(cos(q),sin(q)); if (dot(s.xy,v)>0.0) vane=min(vane,abs(dot(s.xy,vec2(-v.y,v.x)))); }
	if (rs<R && (rs<0.135 || vane<0.009)) { col=vec3(0.10,0.097,0.093)*(rs<0.135?0.75+0.5*smoothstep(0.10,0.135,rs):0.8); deep=0.35; }
	ALBEDO=col*mix(1.0,0.35,deep);
	METALLIC=0.0; ROUGHNESS=0.06; SPECULAR=0.55;
	AO=mix(0.9,0.25,deep); AO_LIGHT_AFFECT=0.7;
}
"""
const TORN := """
uniform vec2 half_size;
float h2(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
void fragment() {
	vec3 d=normalize(at-eye); d.z=min(d.z,-0.02);
	const float DEEP=0.26;
	vec2 side=(half_size-at.xy*sign(d.xy))/(abs(d.xy)+1e-5);
	float t=min(min(side.x,side.y),DEEP/-d.z);
	vec3 h=at+d*t; float deep=clamp(-h.z/DEEP,0.0,1.0);
	// Crumpled lining on the back wall.
	vec2 q=(t>=DEEP/-d.z?h.xy:side.x<side.y?h.zy:h.xz)*17.0; float n=h2(floor(q+0.6*sin(q.yx)));
	vec3 col=mix(vec3(0.035),vec3(0.13,0.105,0.07),n*n);
	// Ribs and a run of cable stand in front of it.
	vec3 r=at+d*(0.10/-d.z);
	float rib=abs(fract(r.x/0.17+0.25)-0.5)*0.17;
	if (abs(r.x)<half_size.x && abs(r.y)<half_size.y && rib<0.016) { col=vec3(0.17,0.165,0.16)*(0.6+0.4*smoothstep(0.016,0.006,rib)); deep=0.3; }
	vec3 w=at+d*(0.06/-d.z);
	float sag=abs(w.y+0.05-0.045*cos(w.x*9.0));
	float sag2=abs(w.y-0.06+0.03*sin(w.x*13.0));
	if (sag<0.010 || sag2<0.007) { col=sag<0.010?vec3(0.20,0.085,0.035):vec3(0.05); deep=0.12; }
	ALBEDO=col*mix(1.0,0.3,deep);
	ROUGHNESS=0.65; SPECULAR=0.3;
	AO=mix(0.85,0.15,deep); AO_LIGHT_AFFECT=0.8;
}
"""

func _inside(label: String, outline: PackedVector2Array, place: Transform3D, body: String) -> ShaderMaterial:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.BACK)
	for i in range(outline.size()):
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		for v in [Vector2.ZERO, b, a]:
			st.add_vertex(Vector3(v.x, v.y, 0))
	var shader := Shader.new()
	shader.code = INSIDE + body
	var mat := ShaderMaterial.new()
	mat.shader = shader
	_add(label, st.commit(), mat).transform = place
	return mat

func _aperture() -> void:
	var rim := PackedVector2Array()
	for i in range(72):
		rim.append(Vector2.from_angle(TAU*i/72.0)*0.519)
	# A hair in front of the plain lens disc it replaces.
	_inside("Aperture", rim, Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -1.172)), APERTURE)
	# A turned bezel over the joint, and the array's bearing housing on the roof.
	var steel := PrimeHull.alloy()
	_lathe("LensBezel", PackedVector2Array([Vector2(0.512, 1.166), Vector2(0.522, 1.186), Vector2(0.560, 1.190), Vector2(0.585, 1.176), Vector2(0.640, 1.150), Vector2(0.668, 1.110), Vector2(0.672, 0.985)]), Basis(Vector3.RIGHT, -PI*0.5), steel)
	_lathe("ArrayBearing", PackedVector2Array([Vector2(0.115, 1.150), Vector2(0.150, 1.142), Vector2(0.158, 1.105), Vector2(0.215, 1.075), Vector2(0.262, 1.010), Vector2(0.285, 0.930), Vector2(0.290, 0.850), Vector2(0.330, 0.842), Vector2(0.336, 0.780)]), Basis.IDENTITY, steel)

# A turned part: (radius, height) pairs from the top down, round the local Y axis.
func _lathe(label: String, profile: PackedVector2Array, turn: Basis, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const AROUND := 72
	for ring in range(profile.size() - 1):
		st.set_smooth_group(ring)
		for i in range(AROUND):
			var a := Basis(Vector3.UP, TAU*i/AROUND)
			var b := Basis(Vector3.UP, TAU*(i + 1)/AROUND)
			var hi := Vector3(profile[ring].x, profile[ring].y, 0)
			var lo := Vector3(profile[ring + 1].x, profile[ring + 1].y, 0)
			for v in [a*hi, b*lo, a*lo, a*hi, b*hi, b*lo]:
				st.add_vertex(turn*v)
	st.generate_normals()
	_add(label, st.commit(), mat)

## The low port corner took the first blow: the skin is ripped open over the frame.
func _tear() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x7EA2
	var half := Vector2(0.33, 0.21)
	var rim := PackedVector2Array()
	for i in range(26):
		var a := TAU*i/26.0
		rim.append(Vector2(cos(a), sin(a))*half*rng.randf_range(0.66, 1.0))
	var place := Transform3D(Basis(Vector3.UP, -PI*0.5), Vector3(X0 - 0.006, -0.34, -0.50))
	_inside("TornPanel", rim, place, TORN).set_shader_parameter("half_size", half)
	# Skin curled back round the hole.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in range(rim.size()):
		var a := rim[i]
		var b := rim[(i + 1) % rim.size()]
		var out := (a + b).normalized()
		var reach := rng.randf_range(0.02, 0.085)
		var lift := rng.randf_range(0.008, 0.026)
		var tip := (a + b)*0.5 + out*reach + out.orthogonal()*rng.randf_range(-0.03, 0.03)
		var fold := [Vector3(a.x, a.y, 0.001), Vector3(b.x, b.y, 0.001), Vector3(lerpf(b.x, tip.x, 0.6), lerpf(b.y, tip.y, 0.6), lift), Vector3(lerpf(a.x, tip.x, 0.6), lerpf(a.y, tip.y, 0.6), lift), Vector3(tip.x, tip.y, lift*0.55)]
		for v in [fold[0], fold[2], fold[1], fold[0], fold[3], fold[2], fold[3], fold[4], fold[2]]:
			st.add_vertex(v)
	st.generate_normals()
	var skin := _metal(Color(0.40, 0.39, 0.38), 0.85, 0.4)
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add("TornSkin", st.commit(), skin).transform = place

## The stern is where she was serviced: stiffeners, a dogged hatch, an umbilical
## plate, cable trays, and one bay whose cover never came down with the rest.
func _stern() -> void:
	var ribs: Array = []
	for x in [-0.36, 0.09, 0.52]:
		ribs.append([Vector3(x, 0.0, Z1 + 0.014), Vector3(0.034, 1.42, 0.030)])
		ribs.append([Vector3(x, 0.0, Z1 + 0.030), Vector3(0.070, 1.42, 0.008)])
	for y in [-0.20, 0.36]:
		ribs.append([Vector3(0.055, y, Z1 + 0.009), Vector3(1.52, 0.026, 0.018)])
	_boxes("HullSternRibs", ribs, _metal(Color(0.31, 0.315, 0.325), 0.85, 0.42), 0.005)
	# The hatch, its hinges and the dogs that hold it shut.
	var plate := Vector3(0.305, 0.08, Z1)
	_boxes("HullSternHatch", [[plate + Vector3(0, 0, 0.012), Vector3(0.37, 0.48, 0.024)], [plate + Vector3(0, 0, 0.030), Vector3(0.29, 0.40, 0.016)],
		[Vector3(0.70, 0.08, Z1 + 0.030), Vector3(0.22, 0.42, 0.060)], [Vector3(0.70, 0.56, Z1 + 0.018), Vector3(0.24, 0.26, 0.036)],
		[Vector3(-0.13, 0.56, Z1 + 0.024), Vector3(0.30, 0.22, 0.048)]], _metal(Color(0.25, 0.255, 0.27), 0.75, 0.46), 0.010)
	var dogs: Array = []
	for sx in [-1.0, 1.0]:
		for y in [-0.17, 0.0, 0.17]:
			dogs.append([plate + Vector3(sx*0.166, y, 0.034), Vector3(0.052, 0.026, 0.020), Basis(Vector3.BACK, 0.35*sx*(1.0 if y != 0.0 else -1.0))])
	dogs.append([plate + Vector3(0.0, -0.12, 0.066), Vector3(0.17, 0.020, 0.020)])
	for sx in [-1.0, 1.0]:
		dogs.append([plate + Vector3(sx*0.075, -0.12, 0.050), Vector3(0.018, 0.018, 0.034)])
	# Louvres on the box beside it.
	for k in range(9):
		dogs.append([Vector3(0.70, -0.08 + 0.040*k, Z1 + 0.062), Vector3(0.17, 0.007, 0.022), Basis(Vector3.RIGHT, 0.6)])
	_boxes("HullSternFittings", dogs, _metal(Color(0.50, 0.44, 0.35), 0.85, 0.40), 0.004)
	var turn := Basis(Vector3.RIGHT, PI*0.5)
	for port in [Vector3(-0.20, 0.56, 0.050), Vector3(-0.07, 0.56, 0.038)]:
		var ring := PackedVector2Array([Vector2(0.020, port.z), Vector2(0.026, port.z + 0.030), Vector2(0.040, port.z + 0.034), Vector2(0.052, port.z + 0.028), Vector2(0.054, 0.0)])
		_lathe("HullUmbilical", ring, turn, _metal(Color(0.42, 0.36, 0.27), 0.85, 0.38))
		get_child(get_child_count() - 1).position = Vector3(port.x, port.y, Z1)
	# Two harnesses in clips, one torn loose and hanging.
	var cable := StandardMaterial3D.new()
	cable.albedo_color = Color(0.055, 0.053, 0.050)
	cable.roughness = 0.62
	var runs: Array = []
	runs.append([Vector3(-0.13, 0.45, 0.03), Vector3(-0.15, 0.40, 0.045), Vector3(-0.29, 0.33, 0.028), Vector3(-0.31, 0.10, 0.024), Vector3(-0.31, -0.40, 0.024), Vector3(-0.31, -0.70, 0.024)])
	runs.append([Vector3(-0.09, 0.45, 0.03), Vector3(-0.10, 0.38, 0.050), Vector3(-0.26, 0.29, 0.032), Vector3(-0.275, 0.08, 0.024), Vector3(-0.275, -0.40, 0.024), Vector3(-0.275, -0.70, 0.024)])
	runs.append([Vector3(-0.55, -0.06, 0.02), Vector3(-0.54, -0.16, 0.07), Vector3(-0.58, -0.36, 0.10), Vector3(-0.55, -0.52, 0.12), Vector3(-0.50, -0.55, 0.15)])
	runs.append([Vector3(-0.64, -0.04, 0.02), Vector3(-0.65, -0.18, 0.06), Vector3(-0.63, -0.34, 0.07), Vector3(-0.67, -0.42, 0.10)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for run in runs:
		_cable(st, run, 0.0125)
	st.generate_normals()
	_add("HullSternCables", st.commit(), cable)
	var clips: Array = []
	for y in [-0.62, -0.36, -0.08, 0.16]:
		clips.append([Vector3(-0.293, y, Z1 + 0.022), Vector3(0.080, 0.022, 0.044)])
	_boxes("HullSternClips", clips, _metal(Color(0.45, 0.45, 0.46), 0.85, 0.4), 0.004)
	# The open bay.
	var half := Vector2(0.165, 0.235)
	var rim := PackedVector2Array([Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y)])
	var at := Vector3(-0.565, 0.075, Z1 + 0.004)
	_inside("SternBay", rim, Transform3D(Basis.IDENTITY, at), TORN).set_shader_parameter("half_size", half)
	var lip: Array = []
	for sx in [-1.0, 1.0]:
		lip.append([at + Vector3(sx*(half.x + 0.010), 0, 0.008), Vector3(0.024, half.y*2.0 + 0.044, 0.022)])
		lip.append([at + Vector3(0, sx*(half.y + 0.010), 0.008), Vector3(half.x*2.0 + 0.044, 0.024, 0.022)])
	_boxes("HullSternBayLip", lip, _metal(Color(0.40, 0.395, 0.385), 0.85, 0.42), 0.003)
	# What is left of its cover, folded down on the lower edge.
	_boxes("HullSternBayCover", [[at + Vector3(-0.03, -half.y - 0.065, 0.045), Vector3(0.25, 0.15, 0.008), Basis(Vector3.RIGHT, -0.50)*Basis(Vector3.BACK, 0.05)]], _metal(Color(0.34, 0.335, 0.325), 0.45, 0.68), 0.003)

# A round cable through points given on the stern face (x, y, height off it).
func _cable(st: SurfaceTool, points: Array, radius: float) -> void:
	var curve := Curve3D.new()
	for i in range(points.size()):
		var q := Vector3(points[i].x, points[i].y, Z1 + points[i].z)
		var ease: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)])*0.17
		curve.add_point(q, -ease, ease)
	var length := curve.get_baked_length()
	var steps := maxi(6, int(length/0.02))
	const AROUND := 10
	var last := PackedVector3Array()
	for s in range(steps + 1):
		var here := curve.sample_baked(length*s/steps, true)
		var along := (curve.sample_baked(minf(length*s/steps + 0.004, length), true) - curve.sample_baked(maxf(length*s/steps - 0.004, 0.0), true)).normalized()
		var side := along.cross(Vector3.BACK if absf(along.z) < 0.9 else Vector3.RIGHT).normalized()
		var up := side.cross(along)
		var ring := PackedVector3Array()
		for k in range(AROUND):
			ring.append(here + (side*cos(TAU*k/AROUND) + up*sin(TAU*k/AROUND))*radius)
		if s > 0:
			for k in range(AROUND):
				var n := (k + 1) % AROUND
				for v in [last[k], ring[n], ring[k], last[k], last[n], ring[n]]:
					st.add_vertex(v)
		last = ring

# ---- tracks ----------------------------------------------------------------

## Road wheels cast from the wreck's own metal: bright discs in place of the dark ones.
func fit_wheels(cast: bool) -> void:
	if wheels.is_empty() or wheels[0].get_child(1).get_meta("cast", false) == cast:
		return
	var alloy := _metal(Color(0.56, 0.54, 0.51), 0.8, 0.44)
	var dark := _metal(Color(0.10, 0.10, 0.105), 0.6, 0.6)
	for axle in wheels:
		for i in range(2):
			var node := axle.get_child(i) as MeshInstance3D
			if not node.has_meta("first"):
				node.set_meta("first", node.material_override)
			node.material_override = (dark if i == 1 else alloy) if cast else node.get_meta("first")
			node.scale = Vector3.ONE*(1.12 if cast and i == 1 else 1.0)
			node.set_meta("cast", cast)

func _tracks() -> void:
	tracks = Node3D.new()
	tracks.name = "DriveTracks"
	add_child(tracks)
	var dark := _metal(Color(0.12, 0.125, 0.13), 0.75, 0.55)
	var steel := _metal(Color(0.34, 0.33, 0.32), 0.85, 0.45)
	var beams: Array = []
	for x in TRACK_X:
		beams.append([Vector3(x, Y0 - 0.055, 0.0), Vector3(0.10, 0.11, 1.30)])
		beams.append([Vector3(x, Y0 - 0.015, 0.0), Vector3(0.30, 0.03, 1.10)])
	var frame := _boxes("DriveBeams", beams, dark, 0.012)
	remove_child(frame)
	tracks.add_child(frame)
	var plate := SurfaceTool.new()
	plate.begin(Mesh.PRIMITIVE_TRIANGLES)
	plate.set_smooth_group(-1)
	var pitch := _loop_length()/TRACK_PLATES
	_box(plate, Vector3.ZERO, Vector3(0.25, 0.012, pitch*0.88), Basis.IDENTITY, 0.004)
	_box(plate, Vector3(0, 0.010, 0), Vector3(0.23, 0.014, 0.014), Basis.IDENTITY, 0.004)
	plate.generate_normals()
	var plate_mesh := plate.commit()
	var wheel := CylinderMesh.new()
	wheel.top_radius = TRACK_RADIUS - 0.022
	wheel.bottom_radius = wheel.top_radius
	wheel.height = 0.16
	wheel.radial_segments = 20
	var hub := SurfaceTool.new()
	hub.begin(Mesh.PRIMITIVE_TRIANGLES)
	hub.set_smooth_group(-1)
	for k in range(5):
		_box(hub, Basis(Vector3.RIGHT, TAU*k/5.0)*Vector3(0, 0.044, 0), Vector3(0.175, 0.016, 0.016), Basis.IDENTITY, 0.003)
	hub.generate_normals()
	var hub_mesh := hub.commit()
	for x in TRACK_X:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = plate_mesh
		many.instance_count = TRACK_PLATES
		plates.append(many)
		var belt := MultiMeshInstance3D.new()
		belt.name = "TrackBelt"
		belt.multimesh = many
		belt.material_override = belt_steel()
		tracks.add_child(belt)
		for i in range(6):
			var axle := Node3D.new()
			axle.position = Vector3(x, GROUND + TRACK_RADIUS + 0.004, lerpf(-TRACK_HALF, TRACK_HALF, i/5.0))
			tracks.add_child(axle)
			wheels.append(axle)
			for part in [[wheel, Basis(Vector3.BACK, PI/2.0), dark], [hub_mesh, Basis.IDENTITY, steel]]:
				var node := MeshInstance3D.new()
				node.mesh = part[0]
				node.basis = part[1]
				node.material_override = part[2]
				axle.add_child(node)
	_turn_tracks()
	tracks.hide()

static func _loop_length() -> float:
	return 4.0*TRACK_HALF + TAU*TRACK_RADIUS

## Position and pitch of a point `s` metres round the belt, from the bottom
## front, running backwards along the ground.
static func belt_point(s: float) -> Transform3D:
	s = fposmod(s, _loop_length())
	var flat := 2.0*TRACK_HALF
	var bend := PI*TRACK_RADIUS
	var middle := GROUND + TRACK_RADIUS + 0.004
	if s < flat:
		return Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, middle - TRACK_RADIUS, -TRACK_HALF + s))
	s -= flat
	if s < bend:
		var a := s/TRACK_RADIUS
		return Transform3D(Basis(Vector3.RIGHT, PI - a), Vector3(0, middle - TRACK_RADIUS*cos(a), TRACK_HALF + TRACK_RADIUS*sin(a)))
	s -= bend
	if s < flat:
		return Transform3D(Basis.IDENTITY, Vector3(0, middle + TRACK_RADIUS, TRACK_HALF - s))
	var a := (s - flat)/TRACK_RADIUS
	return Transform3D(Basis(Vector3.RIGHT, -a), Vector3(0, middle + TRACK_RADIUS*cos(a), -TRACK_HALF - TRACK_RADIUS*sin(a)))

func _turn_tracks() -> void:
	for t in range(plates.size()):
		for i in range(TRACK_PLATES):
			var at := belt_point(float(i)/TRACK_PLATES*_loop_length() + rolled[t])
			at.origin.x = TRACK_X[t]
			plates[t].set_instance_transform(i, at)
		for i in range(6):
			wheels[t*6 + i].basis = Basis(Vector3.RIGHT, -rolled[t]/TRACK_RADIUS)

## Fits or removes the tracks with the native drive's own receipt.
func fit_drive(fitted: bool) -> void:
	tracks.visible = fitted

## Rolls each belt by the ground its own side covered, so a turn on the spot
## runs them in opposite directions. A jump (hop, restore) rolls nothing.
func follow(place: Transform3D) -> void:
	if placed_once and tracks.visible:
		var moved := false
		for t in range(2):
			var side := Vector3(TRACK_X[t], 0, 0)
			var step := (place*side - last_place*side).dot(-place.basis.z.normalized())
			if absf(step) > 0.00001 and absf(step) < 1.0:
				rolled[t] = fposmod(rolled[t] + step, _loop_length()*TAU)
				moved = true
		if moved:
			_turn_tracks()
	if marks != null and on_dust != null:
		marks.follow(place*Transform3D(Basis.IDENTITY, Vector3(0, GROUND, 0)), tracks.visible and bool(on_dust.call(place.origin)))
	last_place = place
	placed_once = true
