shader_type canvas_item;
render_mode unshaded;
uniform float hit=0.;
uniform float shade=0.;
uniform float menu=0.;
uniform float blind=0.;

void fragment() {
	vec2 uv=UV-vec2(.5);
	float d=length(uv*vec2(.97,1.17));
	float grain=fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))+floor(TIME*18.)*.021));
	float edge=smoothstep(.22,.8,d);
	float darkness=(.49+.24*shade)*edge+.03+grain*.066;
	float left=menu*(1.-smoothstep(.2,.63,UV.x))*.89;
	darkness=max(darkness,left);
	vec3 tint=mix(vec3(.003,.015,.026),vec3(.009,.043,.055),left);
	tint+=hit*vec3(.81,.075,.035)*edge;
	COLOR=vec4(tint,min(1.,darkness+hit*edge*.34+blind*.84));
}
