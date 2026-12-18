shader_type spatial;
render_mode cull_back;
varying vec3 wp;

float hash(vec2 v) {
	vec3 p=fract(v.xyx * vec3(0.1031,0.1030,0.0973));
	p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}
float noise(vec2 p) {
	vec2 f=fract(p);
	f=f*f*(3.0-2.0*f);
	vec2 i=floor(p);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),
		mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);
}
void vertex() {
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment() {
	vec2 p=wp.xz;
	vec2 a=abs(p);
	bool roof=min(a.x,a.y)>5.0 && max(a.x,a.y)<19.0;
	vec2 tile=p*(roof?vec2(.5,4.):vec2(.88,1.78));
	tile.x+=.5*mod(floor(tile.y),2.);
	float n=hash(floor(tile));
	vec2 edge=abs(fract(tile)-.5);
	float groove=smoothstep(.462,.496,max(edge.x,edge.y));
	float patina=noise(p*.52)+.3*noise(p*5.)+.18*noise(p*17.);
	float puddle=roof?0.:smoothstep(.51,.82,patina);
	vec3 base=roof?vec3(.31,.245,.193):vec3(.18,.225,.246);
	base*=.68+n*.43+patina*.21-groove*.35;
	if (!roof && (abs(min(a.x,a.y)-4.46)<.046 || (abs(min(a.x,a.y)-4.23)<.024 && fract(max(a.x,a.y)*.6)>.21))) {
		base=mix(base,vec3(.77,.57,.245),smoothstep(.28,.65,patina)*.85);
	}
	vec2 cell=p*2.;
	float t=fract(hash(floor(cell))+TIME*1.25);
	float drop=(1.-smoothstep(.0,.04,abs(length(fract(cell)-.5)-t*.46)))*(1.-t)*puddle;
	float jitter=noise(p*vec2(32.,82.)+vec2(0.,TIME*2.));
	vec2 bump=(fract(tile)-.5)*groove*.33+(vec2(jitter,noise(p*37.))-.5)*.12;
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(bump.x,0.,bump.y));
	ALBEDO=base;
	ROUGHNESS=mix(.61,.13,puddle);
	METALLIC=.2+puddle*.18;
	SPECULAR=.82;
	vec3 reflection=vec3(.036,.085,.125)*puddle*(.54+jitter);
	// Broken warm reflections under the clock and the side street lanterns.
	float streak=max(0.,1.-abs(a.x-3.5+(jitter-.5)*.52)*1.5);
	float copper=max(0.,1.-abs(p.x+(jitter-.5)*.59)*1.6)*smoothstep(.0,3.,p.y);
	EMISSION=reflection+vec3(.28,.117,.026)*(streak*.44+copper*.55)*puddle*(.25+jitter)+vec3(.12,.19,.2)*drop;
}
