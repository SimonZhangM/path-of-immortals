shader_type canvas_item;
render_mode unshaded, blend_add;
uniform float progress;
uniform float clock;
uniform vec2 extent;
float sq(float x) {return x*x;}
float curve(float x, float phase) {
	return sin(x*0.044-phase*0.80)*1.45+sin(x*0.091-phase*1.10)*0.50;
}
void fragment() {
	vec2 p=UV*extent - 2.0;
	vec2 box=(extent-4.0)*vec2(progress,1.0);
	float r=min(box.x,box.y)*0.5;
	vec2 q=abs(p-box*0.5)-box*0.5+r;
	float d=length(max(q,vec2(0.0)))+min(max(q.x,q.y),0.0)-r;
	float edge=(1.0-smoothstep(-1.05,-0.1,d))*smoothstep(3.0,16.0,box.x);
	float y=p.y-box.y*0.5;
	float w=curve(p.x,clock);
	float uvx=p.x-clock*21.0;
	float pulse=0.5+0.5*cos(0.038*uvx + sin(uvx*0.016)*0.75);
	float sheen=(0.058+0.068*pulse)*exp(-sq((y-w)*0.55));
	sheen+=(0.09+0.36*pulse)*exp(-sq((y-w)*1.62));
	sheen+=0.14*(1.0-pulse)*exp(-sq((y+0.82*w)*1.25));
	// One tiny travelling fleck per cell, dissolving at the rim of the fill.
	float cell=floor((p.x-clock*14.0)/41.0);
	float seed=fract(sin(cell*31.147)*765.2);
	float x=(cell+0.25+seed*0.5)*41.0+clock*14.0;
	float a=pow(0.5+0.5*sin(2.4*clock+seed*20.0),2.0);
	float dy=y-curve(x,clock)*0.78-(seed-0.5)*3.0;
	float dust=a*(exp(-sq((p.x-x)*0.67)-sq(dy*1.2))*0.7+0.25*exp(-sq((p.x-x)*0.32)-sq(dy*0.54)));
	COLOR=vec4(vec3(1.0,0.81,0.37),edge*min(0.94,sheen+dust));
}
