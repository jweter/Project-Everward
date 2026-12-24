extends RefCounted
## The visible sky above the crash site (graphics pass 3). Presentation only.
## It names no world, star or planet: a haze gradient whose horizon is exactly
## the depth-haze colour, the sun disc where the light already comes from, and
## faint unnamed stars once native illumination falls. Ambient light stays the
## environment's own colour, so the sky never adds light the native cycle
## does not provide.

const CODE := """
shader_type sky;
uniform vec3 haze = vec3(0.095,0.112,0.14);
uniform float daylight = 1.0;
float hash(vec3 p) { return fract(sin(dot(p,vec3(12.9898,78.233,37.719)))*43758.5453); }
float noise(vec3 p) {
	vec3 i=floor(p); vec3 f=fract(p); f=f*f*(3.0-2.0*f);
	float a=mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y);
	float b=mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y);
	return mix(a,b,f.z);
}
void sky() {
	float up=max(EYEDIR.y,0.0);
	// Dust brightens the low sky well above the far range before it deepens.
	vec3 zenith=haze*vec3(0.34,0.43,0.60);
	vec3 low=haze*vec3(1.22,1.18,1.12);
	vec3 c=mix(mix(haze,low,smoothstep(0.0,0.10,up)),zenith,smoothstep(0.06,0.85,up));
	if (LIGHT0_ENABLED) {
		float s=max(dot(EYEDIR,LIGHT0_DIRECTION),0.0);
		// Dust forward-scatter: a broad warm lobe, a tight halo, then the disc.
		c+=vec3(1.0,0.60,0.33)*daylight*(0.16*pow(s,5.0)*(1.0-0.55*up)+0.30*pow(s,48.0));
		c+=vec3(1.0,0.88,0.70)*daylight*5.0*smoothstep(0.99955,0.99978,s);
	}
	// Thin high dust, stretched along the horizon.
	float veil=noise(EYEDIR*vec3(3.0,16.0,3.0)+2.0)*0.6+noise(EYEDIR*vec3(7.0,38.0,7.0))*0.4;
	c+=haze*0.34*smoothstep(0.48,0.86,veil)*smoothstep(0.03,0.16,up)*(1.0-smoothstep(0.35,0.8,up));
	vec3 cell=floor(EYEDIR*150.0);
	float h=hash(cell);
	float point=1.0-smoothstep(0.08,0.42,length(fract(EYEDIR*150.0)-0.5));
	float night=1.0-smoothstep(0.05,0.55,daylight);
	c+=vec3(0.80,0.88,1.0)*step(0.9965,h)*point*night*smoothstep(0.04,0.30,up)*(0.25+1.1*hash(cell+3.0));
	COLOR=c;
}
"""

var material: ShaderMaterial
var shown := -1.0

## Backdrop only: ambient source, ambient colour and fog are left alone.
func mount(env: Environment) -> void:
	var shader := Shader.new()
	shader.code = CODE
	material = ShaderMaterial.new()
	material.shader = shader
	var sky := Sky.new()
	sky.sky_material = material
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# The sky already ends in the haze colour; fogging it again would hide it.
	env.fog_sky_affect = 0.0
	# Shafts must read against the sky, but not wash it out.
	env.volumetric_fog_sky_affect = 0.6

## Called on every sync; the sky is only redrawn when light really changed.
func sync(haze: Color, light_fraction: float) -> void:
	if material == null or absf(light_fraction - shown) < 0.004:
		return
	shown = light_fraction
	var linear := haze.srgb_to_linear()
	material.set_shader_parameter("haze", Vector3(linear.r, linear.g, linear.b))
	material.set_shader_parameter("daylight", light_fraction)
