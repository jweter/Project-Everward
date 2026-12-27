extends RefCounted
## The basin's open ground, from the grit at the wreck's feet to the far
## range: wind-rippled dust, broken gravel and bedded rock, placed by the
## baked landform (slope, where water ran, where sediment settled).
## Presentation only.
const Surfaces = preload("res://earned_eye/surfaces.gd")
const RockMaterial = preload("res://earned_eye/rock_material.gd")
const CODE := """
shader_type spatial;
uniform sampler2D land : repeat_disable, filter_linear;
uniform sampler2D land_mask : repeat_disable, filter_linear_mipmap;
uniform vec2 land_center;
uniform float land_metres;
uniform float land_span;
uniform float land_low;
uniform sampler2D sand_colour : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand_normal : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D gravel_colour : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D gravel_normal : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_colour : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_normal : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float streamers = 1.0;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	wn=NORMAL;
}
// The same beds as Surfaces.ledge.
float ledge(float h, float dip) {
	float k=smoothstep(9.0,24.0,h);
	float f=fract((h+dip)/17.0); float g=fract((h+dip)/6.5);
	return h+k*((smoothstep(0.5,1.0,f)-f)*0.50*17.0+(smoothstep(0.5,1.0,g)-g)*0.16*6.5);
}
struct Layer { vec4 c; vec4 n; };
""" + RockMaterial.STRATA + """
// Two turned copies, swapped in patches, so the eye never finds the repeat.
Layer patched(sampler2D colour, sampler2D relief, vec2 p, float scale, float pick) {
	vec2 a=p*scale;
	vec2 b=mat2(vec2(0.7986,0.6018),vec2(-0.6018,0.7986))*p*scale*0.87+vec2(0.31,0.77);
	vec2 ax=dFdx(a); vec2 ay=dFdy(a); vec2 bx=dFdx(b); vec2 by=dFdy(b);
	vec4 ca=textureGrad(colour,a,ax,ay); vec4 cb=textureGrad(colour,b,bx,by);
	float t=smoothstep(-0.12,0.12,pick+0.30*(cb.a-ca.a));
	vec4 na=textureGrad(relief,a,ax,ay); vec4 nb=textureGrad(relief,b,bx,by);
	nb.rg=(mat2(vec2(0.7986,-0.6018),vec2(0.6018,0.7986))*(nb.rg*2.0-1.0))*0.5+0.5;
	return Layer(mix(ca,cb,t),mix(na,nb,t));
}
Layer bedrock(vec3 p, vec3 n, float scale) {
	vec2 w=pow(abs(n.xz),vec2(4.0)); w/=(w.x+w.y+1e-5);
	vec2 a=vec2(p.z,-p.y)*scale; vec2 b=vec2(p.x+2.4,-p.y)*scale;
	vec4 na=texture(rock_normal,a); vec4 nb=texture(rock_normal,b);
	return Layer(texture(rock_colour,a)*w.x+texture(rock_colour,b)*w.y,na*w.x+nb*w.y);
}
void fragment() {
	float away=length(VERTEX);
	vec2 uv=(wp.xz-land_center)/land_metres+0.5;
	// Relief finer than the mesh. The mesh itself rules near the wreck.
	float e=1.0/float(textureSize(land,0).x);
	vec2 slope=vec2(texture(land,uv+vec2(e,0)).r-texture(land,uv-vec2(e,0)).r,texture(land,uv+vec2(0,e)).r-texture(land,uv-vec2(0,e)).r)*land_span/(2.0*e*land_metres);
	float high=land_low+texture(land,uv).r*land_span;
	// Fragment derivatives require uniform control flow across the pixel quad.
	float bed_width=max(0.35,fwidth(high)*1.5);
	// Fully filtered beds have unit gain; skip both ledge samples there.
	if (high>9.0 && bed_width<4.5) {
		float dip=3.0*sin(wp.x*0.043+1.7*sin(wp.z*0.031))+2.2*sin(wp.z*0.057+wp.x*0.019)+1.5*sin(wp.x*0.17+2.1*sin(wp.z*0.13))+1.1*sin(wp.z*0.23+1.9*sin(wp.x*0.19));
		// Too fine to resolve far off: fade before the beds shimmer.
		float wide=bed_width;
		float bed_gain=mix((ledge(high+wide,dip)-ledge(high-wide,dip))/(2.0*wide),1.0,smoothstep(1.2,4.5,wide));
		// Ease out of the basin floor without a hard normal seam.
		slope*=mix(1.0,bed_gain,smoothstep(9.0,11.0,high));
	}
	vec3 n=normalize(mix(normalize(vec3(-slope.x,1.0,-slope.y)),normalize(wn),COLOR.r));
	vec3 mask=texture(land_mask,uv).rgb;
	float broad=texture(grain_map,wp.xz*0.0061).a; float macro=texture(grain_map,wp.xz*0.031).a; float local=texture(grain_map,wp.xz*0.19).a;
	float far=smoothstep(9.0,46.0,away);
	Layer gravel=patched(gravel_colour,gravel_normal,wp.xz,0.3125,local-0.5+0.6*(macro-0.5));
	// Far off, the same broken ground at boulder size carries the detail.
	Layer coarse=patched(gravel_colour,gravel_normal,wp.xz,0.047,macro-0.5);
	gravel.c=mix(gravel.c,vec4(coarse.c.rgb*0.96,coarse.c.a),far*0.8);
	gravel.n=mix(gravel.n,coarse.n,far*0.8);
	// A stone painted on flat ground turns into a smear seen edge-on. Settle it into
	// the dust as the view grazes, and let the real pebbles (grit.gd) stand there.
	float flat_on=smoothstep(0.12,0.74,abs(dot(normalize((INV_VIEW_MATRIX*vec4(VIEW,0.0)).xyz),n)));
	vec4 plain=textureLod(gravel_colour,vec2(0.5),7.0);
	gravel.c=mix(vec4(plain.rgb,0.5),gravel.c,mix(0.30,1.0,flat_on));
	gravel.n=mix(vec4(0.5,0.5,gravel.n.b,1.0),gravel.n,mix(0.10,1.0,flat_on));
	Layer sand=patched(sand_colour,sand_normal,wp.xz,0.333,local-0.5);
	sand.n.rg=mix(sand.n.rg,vec2(0.5),0.8*smoothstep(14.0,60.0,away));
	// Sinuous metre-scale crests over the fine sand texture; fade before aliasing.
	float crest=dot(wp.xz,vec2(1.68,1.26))+4.0*macro+0.65*local;
	float resolved=1.0-smoothstep(0.65,2.5,fwidth(crest));
	sand.c.rgb*=1.0+0.085*resolved*(1.0-far)*sin(crest);
	float drift=smoothstep(0.40,0.64,macro*0.55+broad*0.35+0.22*mask.g+0.10*(local-0.5)-0.18*mask.r);
	drift=smoothstep(0.30,0.70,drift+0.45*(sand.c.a-gravel.c.a));
	// Two grounds, not one: rust-coloured dust that blew in, and the dark broken
	// lava it lies on, swept bare in long tongues.
	float swept=smoothstep(0.47,0.66,0.62*broad+0.38*macro+0.16*mask.r-0.10*mask.g+0.07*(local-0.5));
	drift*=1.0-0.85*swept;
	float grey=dot(gravel.c.rgb,vec3(0.33));
	gravel.c.rgb=mix(gravel.c.rgb*vec3(1.06,0.88,0.72),grey*vec3(0.68,0.62,0.60),0.25+0.70*swept);
	sand.c.rgb*=vec3(1.16,0.92,0.70);
	vec4 c=mix(gravel.c,sand.c,drift); vec4 m=mix(gravel.n,sand.n,drift);
	vec2 g2=m.rg*2.0-1.0; vec3 g=vec3(g2.x,0.0,g2.y);
	// Sediment is pale, old channels are swept dark.
	c.rgb*=mix(0.74,1.16,broad)*mix(vec3(0.95,0.98,1.03),vec3(1.09,1.0,0.90),macro)*(1.0+0.16*mask.g-0.24*mask.r*(1.0-mask.g));
	// The floor is level for the drive, but wind has worked it: low swells and hollows,
	// too shallow to climb, that only a low sun picks out.
	vec4 swell=texture(grain_map,wp.xz*0.0165+0.21); vec4 heave=texture(grain_map,wp.xz*0.061+0.47);
	vec2 roll=(swell.rg*2.0-1.0)*0.34+(heave.rg*2.0-1.0)*0.20*(1.0-smoothstep(60.0,160.0,away));
	g+=vec3(roll.x,0.0,roll.y)*(1.0-0.55*drift);
	c.rgb*=0.80+0.40*mix(swell.a,heave.a,0.4);
	// Crusted grains and crumbs, for the few metres where they can be told apart.
	float near=1.0-smoothstep(2.5,10.0,away);
	if (near>0.0) {
		vec4 crust=texture(grain_map,wp.xz*1.7); vec4 crumb=texture(grain_map,wp.xz*6.1+0.37);
		g.xz+=((crust.rg*2.0-1.0)*0.42+(crumb.rg*2.0-1.0)*0.40)*near;
		c.rgb*=mix(1.0,0.78+0.44*mix(crust.a,crumb.a,0.55),near);
	}
	// Dust on the move: thin streamers that run downwind over the flat, in gusts.
	vec2 along=vec2(0.8601,0.5101);
	vec2 q=vec2(dot(wp.xz,along),dot(wp.xz,vec2(-along.y,along.x)));
	q.y+=0.8*sin(q.x*0.21+TIME*0.35)+0.25*sin(q.x*0.9-TIME*0.9);
	float gust=texture(grain_map,q*vec2(0.007,0.012)-vec2(TIME*0.013,0.0)).a;
	float wisp=texture(grain_map,vec2(q.x*0.034-TIME*0.075,q.y*0.31)).a;
	float blown=smoothstep(0.56,0.82,wisp*0.62+gust*0.42)*(1.0-COLOR.g)*(1.0-smoothstep(0.05,0.14,1.0-n.y));
	blown*=streamers*mix(0.45,1.0,smoothstep(2.0,12.0,away));
	c.rgb=mix(c.rgb,vec3(0.50,0.375,0.265),0.36*blown); g*=1.0-0.75*blown;
	float steep=1.0-n.y;
	float bare=smoothstep(0.13,0.27,steep+0.10*(macro-0.5)+0.10*(local-0.5));
	if (bare>0.0) {
		Layer cliff=bedrock(wp,n,0.25);
		Layer face=bedrock(wp,n,0.034);
		cliff.c=mix(cliff.c,face.c,mix(0.35,0.92,far)); cliff.n=mix(cliff.n,face.n,mix(0.35,0.92,far));
		vec2 q=cliff.n.rg*2.0-1.0; vec2 w=pow(abs(n.xz),vec2(4.0)); w/=(w.x+w.y+1e-5);
		vec3 k=vec3(q.x*w.y,-q.y,q.x*w.x)*sign(vec3(1.0));
		// Rubble lodges on ledges first.
		bare=smoothstep(0.25,0.75,bare+0.5*(cliff.c.a-0.5));
		vec3 beds=strata(wp.y+2.2*(macro-0.5)+3.0*(broad-0.5),0.030)*(0.45+0.55*dot(cliff.c.rgb,vec3(0.33))/0.139);
		c.rgb=mix(c.rgb,beds*mix(0.80,1.10,broad),bare); m=mix(m,cliff.n,bare); g=mix(g,k*1.25,bare);
	}
	// Freshly broken rock down in a crack: dark, and darker the less sky it sees.
	float deep=COLOR.g;
	// The lips wear the dust of the floor, so a crack seen from afar is a dark line
	// with a stained edge, not a pale kerb.
	float crack=(1.0-COLOR.a)*max(bare,0.6);
	c.rgb=mix(c.rgb,dot(c.rgb,vec3(0.33))*vec3(1.18,0.86,0.64)*0.36,0.92*crack);
	c.rgb*=mix(1.0,0.16,smoothstep(0.0,0.45,deep));
	vec3 shaded=normalize(n+(g-dot(g,n)*n)*mix(1.0,0.75,far));
	NORMAL=normalize((VIEW_MATRIX*vec4(shaded,0.0)).xyz);
	/*FEATHER*/
	ALBEDO=c.rgb;
	ROUGHNESS=clamp(m.b,0.6,1.0);
	SPECULAR=0.25;
	AO=m.a*mix(1.0,smoothstep(0.1,0.95,mask.b),1.0-0.7*COLOR.r);
	AO*=1.0-0.92*deep;
	AO_LIGHT_AFFECT=mix(0.2,0.85,deep);
}
"""

static var _shared: ShaderMaterial
static var _feathered: ShaderMaterial

## The same ground where it thins out over bare rock: grain by grain, not along an edge.
static func feathered() -> ShaderMaterial:
	if _feathered == null:
		_feathered = shared().duplicate() as ShaderMaterial
		_feathered.shader = Shader.new()
		_feathered.shader.code = CODE.replace("/*FEATHER*/", "if (COLOR.b > 0.02 && COLOR.b > 0.25 + 1.1*(0.55*local + 0.45*c.a)) discard;")
	return _feathered

static func shared() -> ShaderMaterial:
	if _shared == null:
		var shader := Shader.new()
		shader.code = CODE
		_shared = ShaderMaterial.new()
		_shared.shader = shader
		var land := Surfaces.land()
		_shared.set_shader_parameter("land", land["texture"])
		_shared.set_shader_parameter("land_center", land["center"])
		_shared.set_shader_parameter("land_metres", land["size"]*land["cell"])
		_shared.set_shader_parameter("land_span", land["span"])
		_shared.set_shader_parameter("land_low", land["low"])
		for name in ["land_mask", "sand_colour", "sand_normal", "gravel_colour", "gravel_normal", "rock_colour", "rock_normal"]:
			_shared.set_shader_parameter(name, Surfaces.texture(name))
		_shared.set_shader_parameter("grain_map", RockMaterial.map("grain"))
	return _shared
