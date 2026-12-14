shader_type sky;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise2(vec2 p){
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
void sky(){
	float h=max(EYEDIR.y,0.0);
	vec3 base=mix(vec3(0.75,0.80,0.83),vec3(0.23,0.46,0.71),pow(h,0.45));
	vec2 p=EYEDIR.xz/max(h,0.12)*2.5;
	float n=noise2(p)*0.56+noise2(p*2.03)*0.28+noise2(p*4.1)*0.16;
	float cloud=smoothstep(0.53,0.76,n)*smoothstep(0.03,0.20,h);
	COLOR=mix(base,vec3(0.94,0.95,0.96),cloud*0.9);
}
