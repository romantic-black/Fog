shader_type spatial;
varying vec3 wp;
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
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	vec2 p=vec2(wp.x+wp.z,wp.y);
	float stain=noise(p*2.)*.5+noise(p*vec2(8.,1.))*.35+.15*noise(p*45.);
	float cracks=smoothstep(.43,.65,stain);
	float edge=step(.986,fract(p.x*.47));
	vec3 top=vec3(.405,.403,.358);
	vec3 low=vec3(.106,.225,.213);
	ALBEDO=mix(low,top,smoothstep(1.21,1.24,wp.y+stain*.05))*(.53+.44*cracks+.34*stain-edge*.22);
	ROUGHNESS=.68+.2*stain;
}
