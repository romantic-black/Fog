shader_type spatial;
render_mode unshaded, fog_disabled;
uniform vec3 tint:source_color=vec3(.25,.65,.72);
uniform float strength=1.;
varying vec3 wp;
varying vec3 scale_w;
void vertex(){
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	scale_w=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
}
void fragment(){
	float d=distance(wp,CAMERA_POSITION_WORLD);
	vec2 edge=min(UV,1.-UV);
	vec2 px=edge/max(fwidth(UV),vec2(.00001));
	float rim=1.-smoothstep(.35,1.6,min(px.x,px.y));
	float pulse=.5+.5*cos(1.42*d-TIME*2.2);
	float horizontal=1.-smoothstep(.0,.026,abs(fract(wp.y*.7)-.5));
	float shade=.07+.08*abs(NORMAL.x)+.09*max(NORMAL.y,0.);
	float veil=exp(-.095*d);
	float floorgrid=1.-smoothstep(.0,.017,min(abs(fract(wp.x*.55)-.5),abs(fract(wp.z*.55)-.5)));
	float surface=shade+rim*.86+horizontal*.15+pow(pulse,8.)*.23;
	surface+=floorgrid*.19*step(wp.y,.02);
	ALBEDO=vec3(.008,.022,.041)+tint*strength*surface*veil;
}
