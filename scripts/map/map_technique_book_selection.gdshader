shader_type canvas_item;
render_mode unshaded;

uniform vec3 depth : source_color;
uniform vec3 dye : source_color;
uniform vec3 gleam : source_color;
uniform vec3 enamel : source_color;
uniform vec2 bounds;
uniform float phase;
uniform int school;

float line(float x, float w, float feather){
	return 1.0-smoothstep(w-feather,w+feather,abs(x));
}
float gem(vec2 p,vec2 dir,float aa){
	vec2 v=vec2(dot(p,dir),dot(p,vec2(-dir.y,dir.x)));
	return 1.0-smoothstep(1.0-aa,1.0+aa,length(v*vec2(.49,1.27)));
}
float wave(vec2 v,float k){
	return sin(v.x+0.87*sin(v.y+k))+0.52*sin(v.y*1.61+v.x*.4-k)
		+0.24*sin(v.y*2.2-v.x*1.71+2.0*k)+0.1*sin(v.y*5.7+v.x*2.6-k);
}
float glint(vec2 off){
	vec2 q=abs(off);
	float a=length(off);
	return .86*exp(-a*.23)+.95*exp(-q.x*.092-q.y*1.6)+.74*exp(-q.y*.26-q.x*1.9);
}
// Two paired glints move at constant speed around a rounded rectangle.
vec2 along(float t,vec2 b,float r){
	float corner=1.57079633*r;
	float half_len=2.0*(b.x+b.y+corner);
	float dist=fract(t)*2.0*half_len;
	float s=dist<half_len?1.0:-1.0;
	dist=mod(dist,half_len);
	if(dist<2.0*b.x){return s*vec2(dist-b.x,-b.y-r);}
	dist-=2.0*b.x;
	if(dist<corner){return s*(vec2(b.x,-b.y)+r*vec2(sin(dist/r),-cos(dist/r)));}
	dist-=corner;
	if(dist<2.0*b.y){return s*vec2(b.x+r,dist-b.y);}
	float a=(dist-2.0*b.y)/r;
	return s*(b+r*vec2(cos(a),sin(a)));
}
void fragment(){
	vec2 h=bounds*.5;
	vec2 p=(UV-.5)*bounds;
	vec2 c=h-abs(p);
	vec2 q=vec2(8.8)-c;
	float d=8.8-length(max(q,vec2(0)))-min(0.,max(q.x,q.y));
	float aa=clamp(fwidth(d)*.61,.28,1.2);
	float k=phase*6.2831853;
	vec2 pt=along(phase+.047,h-8.8,6.35);
	float dst=min(length(p-pt),length(p+pt));
	float band=exp(-d*.086);
	float corners=smoothstep(.24,1.,abs(2.0*UV.x-1.0));
	float breathe=.935+.065*cos(k*2.0);
	// Silk currents. Their brighter crests stay in the outer third.
	vec2 v=vec2((p.x+1.14*p.y)*.061,p.y*.067-p.x*.012);
	if(school==1){v.x+=.72*sin(v.y*1.27+k);}
	if(school==3){v.y=p.y*.04+.38*sin(k);v.x+=.54*sin(v.y*1.6+k);}
	if(school==5){v=vec2(.031*p.x+.088*p.y,p.y*.095-.006*p.x);}
	if(school==4){v=vec2(.068*p.x+.045*p.y,p.y*.064); }
	float f=wave(v,k);
	v+=vec2(.65*f,.30*sin(v.x-k)+.23*f);
	float b=wave(v*1.68+vec2(.0,2.2),-k);
	float caustic=abs(f+.35*b);
	float mist=.23+.14*f+.19*b;
	float thread=.50*exp(-6.0*caustic)+.18*exp(-abs(b+.23*f)*9.);
	if(school==6){thread+=.39*exp(-abs(f+.16*b+.026*sin(p.x*.8+p.y*.6))*16.);}
	float shroud=exp(-max(d-3.,0.)*.055)*(.47+.54*corners);
	float gather=exp(-dst*.037);
	vec3 color=depth+dye*(.072+.13*corners+.40*band);
	color+=dye*(max(.0,.53+mist)*.67+gather*.64)*shroud*breathe;
	color+=gleam*(thread+.24*max(0.,mist)+.06*gather)*shroud;
	// Inset filigree: an indented arch and three tiny pointed petals.
	vec2 l=c-vec2(3.8);
	float x=max(l.x,l.y), y=min(l.x,l.y);
	float arc=x<7.8?length(l-vec2(7.8))-7.8:length(vec2(x-15.6,y-7.8))-7.8;
	float arch=(1.-smoothstep(15.4,16.1,x))*line(arc,.42,aa);
	float petal=gem(l-vec2(3.15),vec2(.7071),aa)+gem(l-vec2(6.45,1.91),vec2(.9798,-.2),aa)+gem(l-vec2(1.91,6.45),vec2(-.2,.9798),aa);
	float trim=max(arch,petal)*smoothstep(1.9,3.8,d);
	color=mix(color,enamel,clamp(trim*.95,0.,1.));
	color+=dye*.26*exp(-abs(d-2.45)*.44);
	color=mix(color,depth*.72,(1.-smoothstep(.7,2.4,d))*.85);
	color+=dye*.42*line(d-.58,.49,aa);
	float rim=line(d-2.42,.68,aa);
	color=mix(color,enamel,rim*(.89+.095*cos(.07*p.x+.052*p.y-k)));
	color+=gleam*.46*exp(-abs(d-2.42)*.59)*(.22+gather);
	color+=mix(gleam,vec3(1.),.5)*(glint(p-pt)+glint(p+pt));
	COLOR=vec4(color,smoothstep(-aa,aa,d));
}
