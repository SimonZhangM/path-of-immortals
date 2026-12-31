shader_type canvas_item;
render_mode unshaded, blend_add;

// A very small local quad in map space. The advancing clock also drives the motes.
uniform float elapsed;
uniform float strength;
uniform float release;

float hash21(vec2 v) {
    vec3 p = fract(vec3(v.xyx)*vec3(0.1031, 0.1030, 0.0973));
    p += dot(p, p.yzx+33.33);
    return fract((p.x+p.y)*p.z);
}

float noise(vec2 p) {
    vec2 a = floor(p);
    vec2 u = fract(p);
    u = u*u*(3.0-2.0*u);
    return mix(mix(hash21(a),hash21(a+vec2(1.0,0.0)),u.x),
               mix(hash21(a+vec2(0.0,1.0)),hash21(a+vec2(1.0)),u.x),u.y);
}

float folds(vec2 p) {
    mat2 turn = mat2(vec2(1.61,1.21),vec2(-1.21,1.61));
    float f = 0.56*noise(p);
    p = turn*p+vec2(8.1,4.6);
    f += 0.28*noise(p);
    p = turn*p+vec2(7.5,3.7);
    return f+0.16*noise(p);
}

// q.x follows each outward current. The soft core and fine folds are advected
// together, with the outer edge lifting more slowly than the inner thread.
vec2 wisp(vec2 q,float seed,float rise,float span,float speed) {
    float dist = max(q.x,0.0);
    float u = dist/span;
    float t = elapsed*speed;
    float delay = dist*0.040;
    float breath = t-delay+seed;
    float arch = u*(rise*u + 18.0*sin(1.7*breath+u*3.0)+9.0*cos(breath*2.86));
    float spread = 5.4+u*23.0;
    float mid = q.y-arch;
    vec2 uv = vec2(dist*0.038-t*0.97, mid*0.041+seed);
    float drift = folds(uv*0.93+vec2(0.0,-0.37*t));
    float lift = mid + (drift-0.50)*spread*2.45;
    float crossflow = folds(uv*vec2(1.24,1.62)+vec2(0.21*t,1.4*drift));
    float h = lift/spread+(crossflow-0.50)*0.86;
    float fine = folds(uv*vec2(2.14,2.87) + vec2(crossflow,drift)*1.68);
    h += 0.30*(fine-0.5);
    float pulse = 0.57+0.43*sin(breath*2.24+drift*4.0);
    float plume = exp(-h*h*0.72);
    float threads = exp(-h*h*9.8)+0.64*exp(-abs(h-0.62-0.29*sin(seed+uv.x*3.1))*3.6);
    float fringe = smoothstep(-0.09,0.12,q.x/span)*(1.0-smoothstep(0.32,0.99,u+0.32*(crossflow-0.5)));
    float density = fringe*(0.52+0.55*pulse)*(0.26+0.78*crossflow+0.66*fine);
    return vec2(plume,threads)*density;
}

void fragment() {
    vec2 p = (UV-vec2(0.5,0.6))*vec2(320.0,260.0);
    float reach = 0.96+0.15*release+0.04*sin(elapsed*2.5);
    p /= reach;
    float d = length(p);
    float open = 1.0-smoothstep(0.0,55.0,d-elapsed*73.0+23.0);
    // A gentle horizontal exhale opening into higher curls, plus a falling
    // breath that brushes the steps. Neither side is a reflection of the other.
    float a = 0.16*sin(elapsed*1.36+0.25);
    float b = 0.14*cos(elapsed*1.79);
    vec2 v = wisp(vec2(p.x,p.y+(0.05+a)*p.x),0.36,-46.0,97.0,0.87);
    v += 0.88*wisp(vec2(-p.x,p.y-(0.36+b)*p.x),4.56,-18.0,87.0,0.74);
    v += 0.54*wisp(vec2(-p.x*0.82+p.y*0.57,p.x*0.57+p.y*0.82),2.41,-11.0,88.0,0.96);
    v += 0.51*wisp(vec2(p.x*0.72+p.y*0.69,p.y*0.72-p.x*0.69),6.52,-23.0,70.0,0.79);
    float haze = folds(p*0.038+vec2(1.6,elapsed*0.57));
    float face = 1.0-0.93*(1.0-smoothstep(0.45,1.0,length((p-vec2(0.0,-23.0))/vec2(17.5,17.0))));
    float bank = exp(-dot(p*vec2(0.021,0.031),p*vec2(0.021,0.031)))*(0.24+1.25*haze);
    vec3 light = vec3(0.085,0.94,0.39)*(v.x*0.30+bank*0.18)
               + vec3(0.49,1.0,0.61)*v.y*0.236;
    COLOR=vec4(light*open*face*(0.94+0.26*release),strength);
}
