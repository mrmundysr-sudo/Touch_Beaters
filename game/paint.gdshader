shader_type canvas_item;
render_mode unshaded;
uniform vec4 accent : source_color;
uniform int stripe;
uniform bool card;
uniform vec4 coat : source_color;
uniform vec4 key : source_color;
uniform vec4 clean_roof;
uniform float gain;
uniform bool isolate_trim;

float hue(vec3 c) {
	vec4 K = vec4(0.0,-1.0/3.0,2.0/3.0,-1.0);
	vec4 p = mix(vec4(c.bg,K.wz),vec4(c.gb,K.xy),step(c.b,c.g));
	vec4 q = mix(vec4(p.xyw,c.r),vec4(c.r,p.yzx),step(p.x,c.r));
	return abs(q.z+(q.w-q.y)/(6.0*(q.x-min(q.w,q.y))+0.0001));
}
float value_of(vec3 c) { return max(c.r,max(c.g,c.b)); }
float chroma(vec3 c) { return value_of(c)-min(c.r,min(c.g,c.b)); }

void fragment() {
	vec4 pixel = texture(TEXTURE,UV);
	// Continue the surrounding roof panel across the factory number.
	if (UV.x>clean_roof.x && UV.x<clean_roof.z && UV.y>clean_roof.y && UV.y<clean_roof.w) {
		float t = (UV.x-clean_roof.x)/(clean_roof.z-clean_roof.x);
		vec3 l = texture(TEXTURE,vec2(clean_roof.x,UV.y)).rgb;
		vec3 r = texture(TEXTURE,vec2(clean_roof.z,UV.y)).rgb;
		pixel.rgb = mix(l,r,t);
	}
	float v = value_of(pixel.rgb);
	float s = chroma(pixel.rgb)/(v+0.001);
	float h = abs(hue(pixel.rgb)-hue(key.rgb));
	float gate = 1.0-smoothstep(0.048,0.11,min(h,1.0-h));
	gate *= smoothstep(0.16,0.42,s);
	if (chroma(key.rgb)<0.11) {
		gate = (1.0-smoothstep(0.07,0.27,s))*(1.0-smoothstep(0.1,0.38,abs(v-value_of(key.rgb))));
	}
	gate *= smoothstep(0.06,0.2,v);
	if (isolate_trim && UV.y>0.88 && pixel.r>pixel.g*1.6 && pixel.b<pixel.r*0.45) {
		gate *= 1.0-smoothstep(0.89,0.945,UV.y);
	}
	// The same paint mask keeps pinstripes out of glass, trim and scenery.
	vec2 uv = card ? vec2(UV.y*1.7 + UV.x*0.18 - 0.59, UV.x) : UV;
	float dx = abs(uv.x-0.5);
	bool twin = dx>0.032 && dx<0.114;
	bool checks = dx<0.125 && mod(floor(uv.x*16.0)+floor(uv.y*32.0),2.0)<1.0;
	float slash = fract((uv.x+uv.y*1.65)*5.0);
	bool bars = slash<0.39 && dx<0.24 && (card || uv.y<0.31 || uv.y>0.72);
	bool marked = (stripe==1 && twin) || (stripe==2 && checks) || (stripe==3 && bars);
	vec3 paint = (marked ? accent.rgb : coat.rgb)*min(1.0,gain*v);
	float gloss = (1.0-s)*v;
	paint = mix(paint,vec3(1.0),gloss*gloss*0.70);
	COLOR = vec4(mix(pixel.rgb,paint,gate),pixel.a);
}
