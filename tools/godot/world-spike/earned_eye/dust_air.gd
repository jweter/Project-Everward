extends FogVolume
## Fine dust hanging low over the basin (graphics pass 3). It has no light of
## its own: it only shows where the sun already reaches, so the arch, the
## wreck and the ridges cut visible shafts and shadows through it. At night
## it is invisible. Artistic haze, never a reading of the atmosphere.
const CODE := """
shader_type fog;
uniform float amount = 0.05;
uniform float floor_y = -3.75;
uniform sampler3D swirl : repeat_enable, filter_linear;
void fog() {
	float height=max(WORLD_POSITION.y-floor_y,0.0);
	float n=texture(swirl,WORLD_POSITION*vec3(0.055,0.11,0.055)+vec3(TIME*0.004,0.0,TIME*0.002)).r;
	// Thickest at the ground, thinning by the height of the wreck's sail.
	float layer=exp(-height*0.34);
	vec3 edge=smoothstep(vec3(0.0),vec3(0.18),0.5-abs(UVW-0.5));
	DENSITY=amount*layer*mix(0.35,1.5,smoothstep(0.30,0.72,n))*edge.x*edge.z;
	ALBEDO=vec3(0.92,0.80,0.66);
}
"""

func mount(floor_y: float, amount: float) -> void:
	name = "BasinDust"
	size = Vector3(60, 12, 60)
	position = Vector3(0, floor_y + 5.5, 0)
	var noise := FastNoiseLite.new()
	noise.seed = 0x3D07
	noise.frequency = 0.06
	noise.fractal_octaves = 3
	var swirl := NoiseTexture3D.new()
	swirl.width = 48
	swirl.height = 24
	swirl.depth = 48
	swirl.seamless = true
	swirl.noise = noise
	var shader := Shader.new()
	shader.code = CODE
	var fog := ShaderMaterial.new()
	fog.shader = shader
	fog.set_shader_parameter("amount", amount)
	fog.set_shader_parameter("floor_y", floor_y)
	fog.set_shader_parameter("swirl", swirl)
	material = fog
