extends Node3D
## The ice seam (docs/DEPARTURE_MK1.md): a vein of dirty ice that breaks the floor
## in a line. Until an eye with all three filters has told it from the ground it is
## a low swell under the same dust as everything else.
const Surfaces := preload("res://earned_eye/surfaces.gd")
const ICE := """shader_type spatial;
uniform float bare = 0.0;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 at;
varying vec3 up;
vec3 three(vec3 p, vec3 w) { return texture(grain, p.zy).rgb*w.x + texture(grain, p.xz).rgb*w.y + texture(grain, p.xy).rgb*w.z; }
void vertex() {
	at = (MODEL_MATRIX*vec4(VERTEX, 1.0)).xyz;
	up = normalize(mat3(MODEL_MATRIX)*NORMAL);
}
void fragment() {
	vec3 n = normalize(up);
	vec3 w = pow(abs(n), vec3(4.0)); w /= w.x + w.y + w.z;
	float big = three(at*0.55, w).r;
	float mid = three(at*1.9 + 0.37, w).r;
	float fine = three(at*7.0, w).r;
	// Fractures: thin white sheets where the ice has parted, deep and blue between them.
	float crack = 1.0 - smoothstep(0.0, 0.030, abs(mid - 0.5));
	float hair = (1.0 - smoothstep(0.0, 0.035, abs(fine - 0.5)))*0.45;
	vec3 deep = mix(vec3(0.33, 0.45, 0.53), vec3(0.60, 0.70, 0.75), smoothstep(0.32, 0.68, big));
	vec3 ice = mix(deep, vec3(0.88, 0.92, 0.94), clamp(crack*0.8 + hair, 0.0, 1.0));
	// Dust lies on what faces up, and bands of grit are frozen in.
	float band = smoothstep(0.56, 0.66, three(vec3(at.x*0.3, at.y*2.6, at.z*0.3), w).r)*0.55;
	float lying = smoothstep(0.55, 0.98, n.y)*smoothstep(0.40, 0.62, big*0.6 + mid*0.4);
	float dirt = clamp(max(band, lying*0.85), 0.0, 1.0);
	dirt = mix(1.0, dirt, bare);
	vec3 sand = vec3(0.42, 0.32, 0.235)*(0.75 + 0.5*fine);
	ALBEDO = mix(ice*0.43, sand*0.36, dirt);
	ROUGHNESS = mix(0.16 + 0.35*crack, 0.95, dirt);
	SPECULAR = 0.5;
	BACKLIGHT = vec3(0.04, 0.07, 0.09)*(1.0 - dirt);
}
"""
var skin: ShaderMaterial

func build(radius: float) -> void:
	name = "IceSeam"
	skin = ShaderMaterial.new()
	skin.shader = Shader.new()
	skin.shader.code = ICE
	var noise := FastNoiseLite.new()
	noise.seed = 0x1CE
	noise.frequency = 0.011
	noise.fractal_octaves = 4
	var tex := NoiseTexture2D.new()
	tex.seamless = true
	tex.noise = noise
	skin.set_shader_parameter("grain", tex)
	# The working face: its furthest point touches the native sphere, never past it.
	_block(0, Vector3.ZERO, Vector3.ONE*radius, 0.7)
	_block(2, Vector3(0, -0.17, 0), Vector3(0.95, 0.75, 0.95)*radius, 1.9)
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x5EA3
	# The vein runs out both ways, lower and more buried the farther it goes.
	for i in range(34):
		var side := 1.0 if i % 2 else -1.0
		var u := (i + 1)/34.0
		var along := side*(0.42 + 2.9*u) + rng.randf_range(-0.1, 0.1)
		var size := lerpf(0.36, 0.14, u)*rng.randf_range(0.75, 1.25)
		var place := Vector3(along, -size*rng.randf_range(0.18, 0.40), 0.22*sin(along*1.7) + rng.randf_range(-0.30, 0.30)*(0.6 + u))
		_block(i, place, Vector3(size*1.7, size*rng.randf_range(0.45, 0.70), size*0.95), rng.randf_range(-0.45, 0.45))

func _block(kind: int, place: Vector3, size: Vector3, turn: float) -> void:
	var node := MeshInstance3D.new()
	node.mesh = Surfaces.rock(kind % Surfaces.KINDS, 3 if kind < 6 else 2)
	node.material_override = skin
	node.transform = Transform3D(Basis(Vector3(0.25, 1.0, 0.15).normalized(), turn).scaled(size), place)
	add_child(node)

func sync(found: bool) -> void:
	skin.set_shader_parameter("bare", 1.0 if found else 0.0)
