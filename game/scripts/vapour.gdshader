shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_never,cull_disabled,fog_disabled;
uniform vec3 tint:source_color=vec3(.35,.5,.53);
uniform float density=.62;
varying float seed;
float hash(vec2 p){
	vec3 t=fract(vec3(p.xyx)*vec3(.1031,.103,.0973));
	t+=dot(t,t.yzx+33.33);
	return fract((t.x+t.y)*t.z);
}
float noise(vec2 p){
	vec2 f=fract(p); f=f*f*(3.-2.*f);
	vec2 i=floor(p);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
void vertex(){
	seed=dot(MODEL_MATRIX[3].xz,vec2(.07,.12));
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0]*length(MODEL_MATRIX[0].xyz),INV_VIEW_MATRIX[1]*length(MODEL_MATRIX[1].xyz),INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}
void fragment(){
	vec2 p=UV*vec2(3.,2.)+vec2(TIME*.24+seed,TIME*.07-seed);
	float n=noise(p)+.56*noise(p*2.33+TIME*.17)+.26*noise(p*5.3-TIME*.23);
	float soft=1.-smoothstep(.04,.52,distance(UV,vec2(.5)));
	float d=length(VERTEX);
	ALBEDO=tint*(.46+n*.62);
	ALPHA=clamp(soft*density*smoothstep(.46,1.41,n)*smoothstep(.2,1.54,d)*(1.-smoothstep(6.,16.,d)),0.,.87);
}
