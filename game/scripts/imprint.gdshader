shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, fog_disabled, blend_add;
uniform float visibility=0.;
uniform vec3 tone:source_color=vec3(1.,.64,.36);
varying float h;
void vertex(){
	h=(MODEL_MATRIX*vec4(VERTEX,1.)).y;
}
void fragment(){
	float fres=pow(1.-abs(dot(normalize(NORMAL),normalize(VIEW))),1.32);
	float scan=pow(0.5+0.5*sin(h*86.-TIME*8.),4.);
	ALBEDO=tone*(.67+fres*.72);
	ALPHA=visibility*(.21+.7*fres+scan*.34);
}
