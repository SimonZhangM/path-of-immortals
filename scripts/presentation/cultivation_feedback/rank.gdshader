shader_type canvas_item;
render_mode unshaded;
uniform float u;
uniform float shine;
uniform float axis;
uniform float boundary;
uniform float span;
uniform bool before;
uniform bool whole;
float noise(vec2 p){
    vec3 f=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
    f+=dot(f,f.yzx+33.33);
    return fract((f.x+f.y)*f.z);
}
// Share the map's 1920-wide drawing coordinates at any window stretch.
uniform float unit_scale = 1.0;
varying vec2 design_pos;
void vertex(){
    design_pos=(MODEL_MATRIX * vec4(VERTEX,0.,1.)).xy / unit_scale;
}
void fragment(){
    float x=design_pos.x;
    if(!whole && x<boundary){
        if(!before){COLOR.a=0.;}
    }else{
        float dist=(x-axis)/span;
        float grain=noise(floor(design_pos.xy/2.));
        if(before){
            float k=clamp(.46+.25*dist+.28*(grain-.5)-.018*(design_pos.y-53.),.03,.90);
            COLOR.a*=1.-smoothstep(k-.08,k+.095,u);
            COLOR.rgb=mix(COLOR.rgb,vec3(1.,.71,.24),smoothstep(.015,.33,u));
        }else{
            float f=1.41*u-.18-abs(dist)+.13*(grain-.5);
            COLOR.a*=smoothstep(-.13,.14,f);
            COLOR.rgb=mix(COLOR.rgb,vec3(1.0,.80,.30),shine*.87);
            COLOR.rgb+=vec3(.41,.22,.19)*exp(-abs(f)*8.)+shine*vec3(.22,.16,.11);
        }
    }
}
