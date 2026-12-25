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
// 0 on the ground, 1 above the last of the dust (departure_view.gd).
uniform float space = 0.0;
// Light the dust still scatters round sunset, and where the sun went.
uniform vec3 afterglow = vec3(0.0);
uniform vec3 sun = vec3(0.0,1.0,0.0);
float hash(vec3 p) { return fract(sin(dot(p,vec3(12.9898,78.233,37.719)))*43758.5453); }
float noise(vec3 p) {
	vec3 i=floor(p); vec3 f=fract(p); f=f*f*(3.0-2.0*f);
	float a=mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y);
	float b=mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y);
	return mix(a,b,f.z);
}
// One star at most in each cell of a grid laid over the cube round the eye.
vec3 stars(vec3 d, float cells, float size, float share, float rarity) {
	vec3 a=abs(d); vec2 p; float side;
	if (a.x>=a.y && a.x>=a.z) { p=d.yz/a.x; side=d.x>0.0?1.0:2.0; }
	else if (a.y>=a.z) { p=d.xz/a.y; side=d.y>0.0?3.0:4.0; }
	else { p=d.xy/a.z; side=d.z>0.0?5.0:6.0; }
	vec2 cell=floor(p*cells);
	vec3 key=vec3(cell,side*7.0+cells);
	if (hash(key+0.7)>share) return vec3(0.0);
	vec2 at=(cell+0.15+0.7*vec2(hash(key+3.1),hash(key+5.3)))/cells;
	float r=length(p-at)/size;
	float glow=0.012+pow(hash(key+8.9),rarity);
	float warm=hash(key+12.7);
	return mix(vec3(1.0,0.80,0.62),vec3(0.74,0.85,1.0),smoothstep(0.1,0.5,warm))*exp(-r*r)*glow*0.55;
}
float fbm(vec3 p) {
	float a=0.5; float s=0.0;
	for (int i=0;i<5;i++) { s+=a*noise(p); p=p*2.13+vec3(1.7,9.2,3.1); a*=0.5; }
	return s;
}
// A cloud of gas with a wall of dust across it, lit along the wall's edge by
// young stars out of frame. rgb is its light, a is how much it hides.
vec4 nebula(vec3 d) {
	vec3 mid=normalize(vec3(-0.300,0.400,-0.866));
	vec3 across=normalize(cross(mid,vec3(0.0,1.0,0.0))); vec3 over=cross(across,mid);
	float ahead=dot(d,mid);
	if (ahead<0.55) return vec4(0.0);
	vec2 q=vec2(dot(d,across),dot(d,over))/ahead;
	q=mat2(vec2(0.906,0.423),vec2(-0.423,0.906))*q;
	vec3 at=vec3(q*3.1,4.0);
	float slow=fbm(at);
	vec3 bent=at+vec3(slow*1.5,fbm(at+7.3)*1.5,0.0);
	float lump=fbm(bent*1.9);
	float fine=fbm(bent*6.3+3.0);
	// The wall climbs from one side, with pillars standing up out of it.
	float wall=q.y+0.10-0.62*(slow-0.48)-0.42*(lump-0.48)-0.10*(fine-0.5);
	float inside=smoothstep(0.015,-0.035,wall);
	float rim=exp(-abs(wall+0.004)*42.0)*(0.35+1.3*smoothstep(0.38,0.66,lump));
	float glow=exp(-max(wall,0.0)*7.5)*(1.0-inside);
	float reach=exp(-dot(q*vec2(0.85,1.25),q*vec2(0.85,1.25))*2.6);
	float wisps=smoothstep(0.34,0.74,0.5*lump+0.5*fine);
	vec3 ember=mix(vec3(1.0,0.16,0.10),vec3(1.0,0.52,0.22),smoothstep(0.40,0.62,slow+0.10*fine));
	vec3 teal=vec3(0.10,0.42,0.62);
	vec3 light=ember*rim*1.15;
	light+=mix(ember,vec3(0.80,0.30,0.42),0.4)*glow*(0.10+0.55*wisps)*0.55;
	light+=teal*(1.0-inside)*(0.05+0.42*wisps)*smoothstep(0.02,0.34,wall);
	// Its own dust: lit a little from the edge inward, folded by the finest noise.
	light+=vec3(0.42,0.20,0.12)*inside*exp(wall*9.0)*(0.08+0.75*pow(fine,2.2));
	return vec4(light*reach,clamp(inside*0.94+0.35*wisps,0.0,0.96)*smoothstep(0.02,0.30,reach));
}
// One of the few near stars, with the faint cross an aperture's vanes give it.
vec3 beacon(vec3 d, vec3 toward, vec3 tint, float power) {
	float c=dot(d,toward);
	if (c<0.985) return vec3(0.0);
	vec3 across=normalize(cross(toward,vec3(0.0,1.0,0.0))); vec2 q=vec2(dot(d,across),dot(d,cross(across,toward)));
	float r=length(q);
	float spike=exp(-abs(q.x)*2600.0)*exp(-abs(q.y)*95.0)+exp(-abs(q.y)*2600.0)*exp(-abs(q.x)*95.0);
	return tint*power*(exp(-r*r*1.0e6)*1.0+0.030*exp(-r*170.0)+0.16*spike);
}
void sky() {
	float up=max(EYEDIR.y,0.0);
	// Dust brightens the low sky well above the far range before it deepens.
	vec3 zenith=haze*vec3(0.34,0.43,0.60);
	vec3 low=haze*vec3(1.22,1.18,1.12);
	vec3 c=mix(mix(haze,low,smoothstep(0.0,0.10,up)),zenith,smoothstep(0.06,0.85,up));
	c*=1.0-space;
	if (LIGHT0_ENABLED) {
		float s=max(dot(EYEDIR,LIGHT0_DIRECTION),0.0);
		// Dust forward-scatter: a broad warm lobe, a tight halo, then the disc.
		c+=(1.0-space)*vec3(1.0,0.60,0.33)*daylight*(0.16*pow(s,5.0)*(1.0-0.55*up)+0.30*pow(s,48.0));
		c+=mix(vec3(1.0,0.88,0.70)*5.0,vec3(1.0,0.97,0.92)*9.0,space)*daylight*smoothstep(0.99955,0.99978,s);
		c+=space*daylight*vec3(1.0,0.92,0.80)*(0.35*pow(s,2600.0)+0.030*pow(s,160.0));
	}
	// The band above a sun that has just set, warm at its foot and cool on top.
	float toward=0.5+0.5*dot(normalize(vec3(EYEDIR.x,0.001,EYEDIR.z)),normalize(vec3(sun.x,0.001,sun.z)));
	c+=(1.0-space)*afterglow*exp(-up*mix(9.0,3.6,toward))*(0.30+0.70*toward*toward);
	c+=(1.0-space)*dot(afterglow,vec3(0.33))*vec3(0.30,0.36,0.52)*exp(-up*1.3);
	// Thin high dust, stretched along the horizon.
	float veil=noise(EYEDIR*vec3(3.0,16.0,3.0)+2.0)*0.6+noise(EYEDIR*vec3(7.0,38.0,7.0))*0.4;
	c+=(1.0-space)*haze*0.34*smoothstep(0.48,0.86,veil)*smoothstep(0.03,0.16,up)*(1.0-smoothstep(0.35,0.8,up));
	float night=1.0-smoothstep(0.02,0.32,daylight);
	night*=1.0-0.6*smoothstep(0.0,0.03,afterglow.r)*exp(-up*2.5);
	night=max(night,space);
	if (night>0.0) {
		// Many faint, few bright, thicker along one dusty band. Low ones drown in haze.
		vec3 pole=normalize(vec3(0.42,0.55,-0.72));
		float off=dot(EYEDIR,pole);
		float cloud=noise(EYEDIR*5.0+9.0)*0.55+noise(EYEDIR*13.0)*0.30+noise(EYEDIR*31.0)*0.15;
		float band=exp(-off*off*22.0)*smoothstep(0.28,0.72,cloud);
		float clear=night*mix(smoothstep(0.03,0.34,up),1.0,space);
		vec3 field=stars(EYEDIR,30.0,0.00105,0.55,16.0)+stars(EYEDIR.yzx,105.0,0.00075,0.10+0.55*band,7.0)*0.10;
		// Air that glows faintly all night, so the range still has an outline.
		c+=(1.0-space)*night*vec3(0.0085,0.0105,0.0160)*exp(-up*2.4);
		vec4 gas=nebula(EYEDIR);
		field+=beacon(EYEDIR,normalize(vec3(-0.46,0.66,-0.70)),vec3(0.62,0.78,1.0),0.75);
		field+=beacon(EYEDIR,normalize(vec3(-0.08,0.56,-0.86)),vec3(1.0,0.74,0.60),0.40);
		field+=beacon(EYEDIR,normalize(vec3(0.62,0.60,-0.32)),vec3(0.80,0.88,1.0),0.45);
		c+=clear*mix(1.0,7.0,space)*(field+vec3(0.72,0.78,1.0)*band*0.0030)*(1.0-gas.a);
		c+=night*mix(smoothstep(0.01,0.20,up),1.0,space)*gas.rgb*mix(0.030,0.26,space);
	}
	if (AT_CUBEMAP_PASS && space>0.0) {
		// What metal mirrors up there: half its sky is lit ground (a model, not sky).
		c+=space*daylight*vec3(0.80,0.54,0.38)*smoothstep(0.02,-0.16,EYEDIR.y);
	}
	COLOR=c;
}
"""

var material: ShaderMaterial
var shown := -1.0
var lifted := 0.0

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
func sync(haze: Color, light_fraction: float, sun: Vector3 = Vector3.UP, afterglow: Color = Color.BLACK) -> void:
	var now := light_fraction + afterglow.r*20.0
	if material == null or absf(now - shown) < 0.004:
		return
	shown = now
	material.set_shader_parameter("sun", sun)
	material.set_shader_parameter("afterglow", Vector3(afterglow.r, afterglow.g, afterglow.b))
	var linear := haze.srgb_to_linear()
	material.set_shader_parameter("haze", Vector3(linear.r, linear.g, linear.b))
	material.set_shader_parameter("daylight", light_fraction)

## 0 on the ground, 1 above the dust: a black sky with every star in it.
func rise(space: float) -> void:
	if material == null or absf(space - lifted) < 0.002 and not (space == 0.0 and lifted != 0.0):
		return
	lifted = space
	material.set_shader_parameter("space", space)
