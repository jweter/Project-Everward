extends RefCounted
## The visible sky above the crash site. Presentation only.
## The crash world is a moon ninety kilometres in radius (crash_world_radius_m): far
## too small to hold air. What glows by day is dust hanging low over the basin, so the
## horizon is bright and warm and the sky overhead is almost space. The world it
## circles hangs in that sky, always in the same place because the moon keeps one
## face to it, and is lit from wherever the sun really stands. It is never named, and
## says nothing the instruments have not. At the horizon the sky is exactly the
## depth-haze colour, so far ground fades into it without a seam.
## At night the giant's light is what falls on the basin (visual_quality.gd star_light).

const CODE := """
shader_type sky;
uniform vec3 haze = vec3(0.095,0.112,0.14);
uniform float daylight = 1.0;
// 0 on the ground, 1 above the last of the dust (departure_view.gd).
uniform float space = 0.0;
uniform float drop = 0.0;   // how far the edge of the world has sunk below eye level, as a sine
// Light the dust still scatters round sunset, and where the sun went.
uniform vec3 afterglow = vec3(0.0);
uniform vec3 sun = vec3(0.0,1.0,0.0);
// Whole numbers only. A sine blown up forty thousand times comes out differently on either
// side of a cell on some graphics chips, and then the cells show as squares in the sky.
float hash(vec3 p) {
	uvec3 q=uvec3(ivec3(floor(p*16.0+0.5)))*uvec3(1597334673u,3812015801u,2798796415u);
	uint n=q.x^q.y^q.z; n=(n^(n>>15u))*2246822519u; n=(n^(n>>13u))*3266489917u; n^=n>>16u;
	return float(n>>8u)/16777216.0;
}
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
// The giant this moon goes round: banded cloud, a ring, each throwing its shadow on
// the other. rgb is its light, a is how much of the sky behind it is hidden.
const vec3 GIANT=vec3(0.2602,0.3256,-0.9090);
const float GIANT_R=0.200;
const vec3 POLE=vec3(0.3716,0.8480,0.3782);
float flow(float lat, float lon, float t) {
	// Jets drag the cloud tops into streaks; where two meet they roll up.
	vec3 q=vec3(cos(lon),lat*3.4,sin(lon));
	float roll=fbm(vec3(q.x*2.2,q.y*3.2,q.z*2.2)+t);
	return fbm(vec3(q.x*1.6+roll*0.9,lat*17.0+roll*1.25,q.z*1.6));
}
float ring_at(float r) {
	// r in planet radii. Gaps where moons have swept them clean.
	if (r<1.30 || r>2.32) return 0.0;
	float body=smoothstep(1.30,1.42,r)*(1.0-smoothstep(2.22,2.32,r));
	float grain=0.62+0.38*noise(vec3(r*46.0,3.0,1.0))-0.22*noise(vec3(r*130.0,1.0,7.0));
	float gap=1.0-0.94*smoothstep(0.030,0.014,abs(r-1.94))-0.60*smoothstep(0.020,0.006,abs(r-1.62));
	return clamp(body*grain*gap*mix(0.55,1.0,smoothstep(1.40,1.72,r)),0.0,1.0);
}
vec4 giant(vec3 d, vec3 sunward) {
	float c=dot(d,GIANT);
	if (c<0.84) return vec4(0.0);
	// The eye is 1/sin(GIANT_R) radii from its middle.
	float away=1.0/sin(GIANT_R);
	vec3 o=-GIANT*away;
	vec4 seen=vec4(0.0);
	float b=dot(o,d); float disc=b*b-dot(o,o)+1.0;
	float edge=length(o-b*d);
	float soft=fwidth(edge)*1.2+0.0006;
	float hit=1.0-smoothstep(1.0-soft,1.0,edge);
	float t=-b-sqrt(max(disc,0.0));
	if (hit>0.0) {
		vec3 n=normalize(o+d*t);
		float lat=dot(n,POLE);
		vec3 e=normalize(cross(POLE,vec3(0.0,0.0,1.0))); vec3 f=cross(POLE,e);
		float lon=atan(dot(n,f),dot(n,e));
		float cloud=flow(lat,lon,0.0);
		float bands=0.5+0.5*sin(lat*21.0+3.2*(cloud-0.48)+1.4*sin(lat*8.0));
		float fine=0.5+0.5*sin(lat*63.0+7.0*(cloud-0.5));
		vec3 cream=vec3(0.86,0.74,0.58); vec3 rust=vec3(0.50,0.27,0.16); vec3 slate=vec3(0.30,0.38,0.48);
		vec3 tone=mix(rust,cream,smoothstep(0.15,0.85,bands*0.75+0.35*(cloud-0.3)));
		tone=mix(tone,slate,smoothstep(0.45,0.95,abs(lat))*0.75);
		tone*=0.80+0.26*fine*(1.0-abs(lat))+0.35*(cloud-0.5);
		// One great storm, as old as anyone's records would be.
		vec2 s=vec2((lon+1.95)*1.0,(lat+0.34)*2.9); float eye_of=length(s*vec2(1.0,1.55));
		tone=mix(tone,vec3(0.72,0.36,0.20)*(0.80+0.5*fbm(vec3(eye_of*9.0,atan(s.y,s.x)*0.6,2.0))),smoothstep(0.30,0.20,eye_of)*0.85);
		float lit=dot(n,sunward);
		// The ring's shadow falls across the cloud tops.
		float up_ray=-dot(n,POLE)/(dot(sunward,POLE)+1e-5);
		float shade=up_ray>0.0?1.0-0.80*ring_at(length(n+sunward*up_ray)):1.0;
		float day=smoothstep(-0.10,0.22,lit)*max(lit*0.92+0.08,0.0);
		float limb=max(dot(n,-d),0.0);
		vec3 look=tone*day*shade*(0.42+0.58*sqrt(limb));
		// The edge of its air scatters blue beyond the terminator, and the night side keeps a trace.
		look+=vec3(0.16,0.28,0.46)*pow(1.0-limb,3.2)*smoothstep(-0.28,0.35,lit)*0.75;
		look+=tone*vec3(0.010,0.013,0.020);
		seen=vec4(look,hit);
	}
	float down=-dot(o,POLE)/(dot(d,POLE)+1e-6);
	if (down>0.0) {
		vec3 at=o+d*down; float r=length(at);
		float thick=ring_at(r);
		if (thick>0.0 && (hit<=0.0 || down<t)) {
			// The planet's own shadow lies across the far side of the ring.
			float along=dot(at,sunward); float off=length(at-sunward*along);
			float clear=along<0.0?smoothstep(0.97,1.03,off):1.0;
			bool front=dot(sunward,POLE)*dot(-d,POLE)>0.0;
			float bright=front?0.85:0.42*(1.25-0.6*thick);
			vec3 ice=mix(vec3(0.74,0.62,0.48),vec3(0.86,0.83,0.80),smoothstep(1.45,2.1,r));
			seen=mix(seen,vec4(ice*bright*(clear*0.97+0.03),1.0),thick*0.92);
		}
	}
	return seen;
}
// How much dust lies along a line of sight: thick at the horizon, next to none overhead.
float dust_along(float up) { return (1.0-exp(-0.062/(up+0.030)))/0.8734; }
float lobe(float c, float g) { return (1.0-g*g)/pow(1.0+g*g-2.0*g*c,1.5); }
void sky() {
	float up=max(EYEDIR.y+drop,0.0);
	// Seen from higher and higher up, the dust is a thinner and thinner line on the ground.
	float dust=(1.0-space)*dust_along(up*(1.0+9.0*space));
	// Dust lofted in sheets: the haze is never perfectly even.
	float veil=noise(EYEDIR*vec3(2.4,15.0,2.4)+2.0)*0.6+noise(EYEDIR*vec3(6.0,41.0,6.0))*0.4;
	dust*=1.0+0.42*(veil-0.5)*smoothstep(0.02,0.12,up)*(1.0-smoothstep(0.4,0.8,up));
	dust=clamp(dust,0.0,1.0);
	float open=1.0-dust;
	vec3 deep=vec3(0.0100,0.0215,0.0520)*daylight*(1.0-space);
	vec3 c=haze*mix(vec3(0.60,0.72,0.95),vec3(1.0),smoothstep(0.0,0.75,dust))*dust+deep*open;
	if (LIGHT0_ENABLED) {
		float s=dot(EYEDIR,LIGHT0_DIRECTION);
		// Dust throws light forward: a broad warm lobe, a tight aureole, then the disc.
		float veil_on=(1.0-space)*(0.25+0.75*dust)*daylight;
		c+=veil_on*(vec3(1.0,0.66,0.40)*0.020*lobe(s,0.62)+vec3(1.0,0.80,0.60)*0.0022*lobe(s,0.93));
		c+=mix(vec3(1.0,0.90,0.74)*16.0,vec3(1.0,0.97,0.92)*20.0,space)*sqrt(daylight)*smoothstep(0.99955,0.99978,s);
		float s2=max(s,0.0);
		c+=space*daylight*vec3(1.0,0.92,0.80)*(0.35*pow(s2,2600.0)+0.030*pow(s2,160.0));
	}
	// The band above a sun that has just set, warm at its foot and cool on top.
	float toward=0.5+0.5*dot(normalize(vec3(EYEDIR.x,0.001,EYEDIR.z)),normalize(vec3(sun.x,0.001,sun.z)));
	c+=(1.0-space)*afterglow*exp(-up*mix(9.0,3.6,toward))*(0.30+0.70*toward*toward);
	c+=(1.0-space)*dot(afterglow,vec3(0.33))*vec3(0.30,0.36,0.52)*exp(-up*1.3);
	float night=1.0-smoothstep(0.02,0.32,daylight);
	night*=1.0-0.6*smoothstep(0.0,0.03,afterglow.r)*exp(-up*2.5);
	night=max(night,space);
	if (!AT_CUBEMAP_PASS) {
		vec4 world=giant(EYEDIR,sun);
		// By day the eye is stopped down, so only the brightest stars are left.
		float seen=max(night,0.16*(1.0-night));
		vec3 far_light=vec3(0.0);
		if (world.a<0.99) {
			// Many faint, few bright, thicker along one dusty band. Low ones drown in haze.
			vec3 pole=normalize(vec3(0.42,0.55,-0.72));
			float off=dot(EYEDIR,pole);
			float cloud=noise(EYEDIR*5.0+9.0)*0.55+noise(EYEDIR*13.0)*0.30+noise(EYEDIR*31.0)*0.15;
			float band=exp(-off*off*22.0)*smoothstep(0.28,0.72,cloud);
			float clear=seen*mix(smoothstep(0.03,0.34,up)*open,1.0,space);
			vec3 field=stars(EYEDIR,30.0,0.00105,0.55,16.0);
			vec4 gas=vec4(0.0);
			if (night>0.0) {
				field+=stars(EYEDIR.yzx,105.0,0.00075,0.10+0.55*band,7.0)*0.10*night;
				gas=nebula(EYEDIR)*night;
			}
			field+=beacon(EYEDIR,normalize(vec3(-0.46,0.66,-0.70)),vec3(0.62,0.78,1.0),0.75);
			field+=beacon(EYEDIR,normalize(vec3(-0.08,0.56,-0.86)),vec3(1.0,0.74,0.60),0.40);
			field+=beacon(EYEDIR,normalize(vec3(0.62,0.60,-0.32)),vec3(0.80,0.88,1.0),0.45);
			far_light=clear*mix(1.0,7.0,space)*(field+vec3(0.72,0.78,1.0)*band*night*0.0030)*(1.0-gas.a);
			far_light+=night*mix(smoothstep(0.01,0.20,up)*open,1.0,space)*gas.rgb*mix(0.030,0.26,space);
		}
		// Its sunlit side is as bright as any lit ground, day or night; the exposure of the eye is not.
		float shown=mix(0.62,0.105,night*(1.0-space));
		c=mix(c+far_light*(1.0-world.a),deep*open+haze*dust+world.rgb*shown*open,world.a*mix(open,1.0,space));
	}
	// Air that glows faintly all night, so the range still has an outline.
	c+=(1.0-space)*night*vec3(0.0085,0.0105,0.0160)*exp(-up*2.4);
	if (AT_CUBEMAP_PASS && space>0.0) {
		// What metal mirrors up there: half its sky is lit ground (a model, not sky).
		c+=space*daylight*vec3(0.80,0.54,0.38)*smoothstep(0.02,-0.16,EYEDIR.y);
	}
	COLOR=c;
}
"""

## Where the giant hangs, seen from the moon that keeps one face to it.
const GIANT := Vector3(0.2602, 0.3256, -0.9090)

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
func rise(space: float, dip: float = 0.0) -> void:
	if material == null or absf(space - lifted) < 0.002 and not (space == 0.0 and lifted != 0.0):
		return
	lifted = space
	material.set_shader_parameter("space", space)
	material.set_shader_parameter("drop", sin(dip))
