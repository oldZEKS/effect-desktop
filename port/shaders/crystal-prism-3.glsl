// @animated
// @global-input — refraction through the stone can send a sample anywhere in






































uniform vec2  iSrcResolution;  // full source size, px
uniform vec2  iWindowOffset;   // visible region origin, source px
uniform vec2  iWindowSize;     // visible region size, source px

bool winActive() {
    return iWindowSize.x > 0.5 && iSrcResolution.x > 0.5;
}


vec2 winSrcResolution() {
    return winActive() ? iSrcResolution : iResolution.xy;
}


vec2 winSrcCoord(vec2 fragCoord) {
    if (!winActive()) return fragCoord;
    return iWindowOffset + (fragCoord / iResolution.xy) * iWindowSize;
}


vec2 winSrcUV(vec2 fragCoord) {
    return winSrcCoord(fragCoord) / winSrcResolution();
}


float winSrcAspect() {
    vec2 r = winSrcResolution();
    return r.x / max(r.y, 1e-6);
}



















vec2 winRelScale() {
    float aspect = winSrcAspect();
    return aspect > 1.0 ? vec2(aspect, 1.0) : vec2(1.0, 1.0 / aspect);
}


vec2 winToRel(vec2 fragCoord) {
    return (winSrcUV(fragCoord) * 2.0 - 1.0) * winRelScale();
}


vec2 winFromRel(vec2 rel) {
    return (rel / winRelScale() + 1.0) * 0.5;
}


vec2 winNormToRel(vec2 n) {
    return n * winRelScale();
}








vec2 winBufUV(vec2 srcPx) {
    if (!winActive()) return srcPx / iResolution.xy;
    return (srcPx - iWindowOffset) / iWindowSize;
}


uniform int   shape;        // ui=option-slider, label="Stone", options=[Crystal:0|Prism:1|Diamond:2|Drop:3|Quartz:4|Kaleidoscope:5|Strips:6|Wedge:7|Ball:8|Rod:9|Lens:10|Melted glass:11], value=0
uniform vec2  center;       // label=Position, value=(-0.41, 0.02), min=-2, max=2, space=image
uniform float size;         // label=Size, value=2.52, min=1.0, max=3.0, step=0.01

// @group Shape
uniform float facets;       // label=Facets, value=11.0, min=3.0, max=16.0, step=1.0, desc=crystal / kaleidoscope / strips
uniform float irregularity; // label=Irregularity, value=0.76, min=0.0, max=1.0, step=0.01, desc=crystal / melted glass
uniform float seed;         // label=Seed, value=22.0, min=0.0, max=100.0, step=1.0
uniform float roundness;    // label=Roundness, value=0.50, min=0.0, max=1.0, step=0.01, desc=rounded facet edges: the picture bends around them

// @group Angle
uniform float tiltX;        // label=Tilt X, value=-85.0, min=-180.0, max=180.0, step=1.0
uniform float tiltY;        // label=Tilt Y, value=-15.0, min=-180.0, max=180.0, step=1.0
uniform float spin;         // label=Spin, value=0.0, min=-180.0, max=180.0, step=1.0

// @group Glass
uniform float ior;          // label=Refraction, value=1.16, min=1.0, max=2.4, step=0.01, desc=index of refraction
uniform float clarity;      // label=Clarity, value=0.66, min=0.0, max=1.0, step=0.01, desc=sharpness of the image seen through the glass
uniform float chroma;       // label=Chroma, value=0.33, min=0.0, max=1.0, step=0.01
uniform float reflection;   // label=Reflection, value=0.0, min=0.0, max=1.0, step=0.01, desc=internal reflection ghosts

// @group Lens
uniform float proximity;    // label=Proximity, value=0.04, min=0.0, max=0.8, step=0.01, desc=how out of focus the stone is
uniform float samples;      // label=Quality, value=12.0, min=4.0, max=32.0, step=1.0, random=0, desc=aperture rays per pixel

// @group Motion
uniform float spinSpeed;    // label=Spin speed, value=2.0, min=-90.0, max=90.0, step=0.5, desc=degrees per second
uniform float shake;        // label=Shake, value=0.01, min=0.0, max=1.0, step=0.01
uniform float shakeSpeed;   // label=Shake speed, value=1.0, min=0.0, max=4.0, step=0.01

uniform float iTimelineTime;

#define MAXS 32
#define PI 3.14159265359
#define TAU 6.28318530718


const float K = 0.5;

float R;        





int   NR, NT, TBL;
int   NP;         
int   NE;         
vec2  D0;         
vec2  RC;         
vec3  RG;         
bool  FACE_ON;    
bool  CURVED;     
vec3  ES;         
float WAVE;       
float EDGE;       



vec3 sceneRel(vec2 rel) {
    vec2 uv = winFromRel(rel);
    uv = abs(uv);
    uv = uv - 2.0 * floor(uv * 0.5);
    uv = vec2(uv.x > 1.0 ? 2.0 - uv.x : uv.x,
              uv.y > 1.0 ? 2.0 - uv.y : uv.y);
    uv = winBufUV(uv * winSrcResolution());
    vec3 soft = textureLod(iChannel0, uv, 0.0).rgb;
    if (clarity <= 0.0) return soft;
    return mix(soft, textureLod(iChannel7, uv, 0.0).rgb, clarity);
}








#define RING(a, el, h)  vec4(cos(a) * cos(el), sin(el), sin(a) * cos(el), h)
#define RINGF(a, el, h) vec4(cos(a) * cos(el), sin(a) * cos(el), -sin(el), h)
const vec4 T[66] = vec4[66](
    
    RING(PI * 0.5 + 0.0 * TAU / 3.0, 0.0, 0.55),
    RING(PI * 0.5 + 1.0 * TAU / 3.0, 0.0, 0.55),
    RING(PI * 0.5 + 2.0 * TAU / 3.0, 0.0, 0.55),
    vec4(0.0, 1.0, 0.0, 1.6), vec4(0.0, -1.0, 0.0, 1.6),
    
    
    
    vec4(0.0, 0.0, -1.0, 0.55),
    RINGF(0.0 + 0.0 * PI / 4.0, 0.60, 0.85),
    RINGF(0.0 + 1.0 * PI / 4.0, 0.60, 0.85),
    RINGF(0.0 + 2.0 * PI / 4.0, 0.60, 0.85),
    RINGF(0.0 + 3.0 * PI / 4.0, 0.60, 0.85),
    RINGF(0.0 + 4.0 * PI / 4.0, 0.60, 0.85),
    RINGF(0.0 + 5.0 * PI / 4.0, 0.60, 0.85),
    RINGF(0.0 + 6.0 * PI / 4.0, 0.60, 0.85),
    RINGF(0.0 + 7.0 * PI / 4.0, 0.60, 0.85),
    RINGF(PI / 8.0 + 0.0 * PI / 4.0, -1.05, 0.70),
    RINGF(PI / 8.0 + 1.0 * PI / 4.0, -1.05, 0.70),
    RINGF(PI / 8.0 + 2.0 * PI / 4.0, -1.05, 0.70),
    RINGF(PI / 8.0 + 3.0 * PI / 4.0, -1.05, 0.70),
    RINGF(PI / 8.0 + 4.0 * PI / 4.0, -1.05, 0.70),
    RINGF(PI / 8.0 + 5.0 * PI / 4.0, -1.05, 0.70),
    RINGF(PI / 8.0 + 6.0 * PI / 4.0, -1.05, 0.70),
    RINGF(PI / 8.0 + 7.0 * PI / 4.0, -1.05, 0.70),
    
    RING(0.0 + 0.0 * PI / 4.0, 0.45, 0.50),
    RING(0.0 + 1.0 * PI / 4.0, 0.45, 0.50),
    RING(0.0 + 2.0 * PI / 4.0, 0.45, 0.50),
    RING(0.0 + 3.0 * PI / 4.0, 0.45, 0.50),
    RING(0.0 + 4.0 * PI / 4.0, 0.45, 0.50),
    RING(0.0 + 5.0 * PI / 4.0, 0.45, 0.50),
    RING(0.0 + 6.0 * PI / 4.0, 0.45, 0.50),
    RING(0.0 + 7.0 * PI / 4.0, 0.45, 0.50),
    RING(PI / 8.0 + 0.0 * PI / 4.0, -0.90, 0.60),
    RING(PI / 8.0 + 1.0 * PI / 4.0, -0.90, 0.60),
    RING(PI / 8.0 + 2.0 * PI / 4.0, -0.90, 0.60),
    RING(PI / 8.0 + 3.0 * PI / 4.0, -0.90, 0.60),
    RING(PI / 8.0 + 4.0 * PI / 4.0, -0.90, 0.60),
    RING(PI / 8.0 + 5.0 * PI / 4.0, -0.90, 0.60),
    RING(PI / 8.0 + 6.0 * PI / 4.0, -0.90, 0.60),
    RING(PI / 8.0 + 7.0 * PI / 4.0, -0.90, 0.60),
    
    
    RING(0.0 + 0.0 * PI / 3.0, 0.12, 0.50),
    RING(0.0 + 1.0 * PI / 3.0, 0.12, 0.50),
    RING(0.0 + 2.0 * PI / 3.0, 0.12, 0.50),
    RING(0.0 + 3.0 * PI / 3.0, 0.12, 0.50),
    RING(0.0 + 4.0 * PI / 3.0, 0.12, 0.50),
    RING(0.0 + 5.0 * PI / 3.0, 0.12, 0.50),
    RING(0.0 + 0.0 * PI / 3.0, 0.75, 1.00),
    RING(0.0 + 1.0 * PI / 3.0, 0.75, 1.00),
    RING(0.0 + 2.0 * PI / 3.0, 0.75, 1.00),
    RING(0.0 + 3.0 * PI / 3.0, 0.75, 1.00),
    RING(0.0 + 4.0 * PI / 3.0, 0.75, 1.00),
    RING(0.0 + 5.0 * PI / 3.0, 0.75, 1.00),
    RING(0.0 + 0.0 * PI / 3.0, -0.75, 1.00),
    RING(0.0 + 1.0 * PI / 3.0, -0.75, 1.00),
    RING(0.0 + 2.0 * PI / 3.0, -0.75, 1.00),
    RING(0.0 + 3.0 * PI / 3.0, -0.75, 1.00),
    RING(0.0 + 4.0 * PI / 3.0, -0.75, 1.00),
    RING(0.0 + 5.0 * PI / 3.0, -0.75, 1.00),
    
    RING(-PI * 0.5, 0.2, 0.25), RING(PI * 0.5, 0.2, 0.25),
    vec4(1.0, 0.0, 0.0, 1.0), vec4(-1.0, 0.0, 0.0, 1.0), vec4(0.0, -1.0, 0.0, 0.6),
    
    vec4(0.0, 0.0, -1.0, 0.25), vec4(0.0, 0.0, 1.0, 0.03),
    
    vec4(0.0, 0.0, 1.0, -0.75), vec4(0.0, 1.0, 0.0, 1.2), vec4(0.0, -1.0, 0.0, 1.2)
);

void setupShape() {
    NR = 0; NT = 0; TBL = 0;
    RG = vec3(1.0, 0.0, 1.0);
    FACE_ON = false;
    CURVED = shape >= 8;
    ES = vec3(1.0);
    WAVE = 0.0;
    float nf = floor(facets);
    float a0 = 0.0, st = 0.0;

    if (shape == 0) {
        
        NR = int(clamp(nf, 6.0, 16.0));
        a0 = seed; st = 2.39996323;
    }
    else if (shape == 1) { TBL = 0;  NT = 5; }
    else if (shape == 2) { TBL = 5;  NT = 17; }
    else if (shape == 3) { TBL = 22; NT = 16; }
    else if (shape == 4) { TBL = 38; NT = 18; }
    else if (shape == 5) {
        
        
        float n = clamp(nf, 3.0, 16.0);
        NR = int(n); st = TAU / n;
        RG = vec3(sin(0.4), cos(0.4), 0.405);
        FACE_ON = true;
        TBL = 61; NT = 2;
    } else if (shape == 6) {
        
        
        float n = clamp(nf, 2.0, 16.0);
        NR = int(n); st = 1.44 / n;
        a0 = -PI * 0.5 - st * (n - 1.0) * 0.5;
        TBL = 63; NT = 3;
    }
    else if (shape == 7) { TBL = 56; NT = 5; }
    else if (shape == 9)  ES = vec3(2.0, 0.0, 2.0);   
    else if (shape == 10) ES = vec3(1.0, 1.0, 3.0);   
    else if (shape == 11) {                           
        ES = vec3(1.0, 0.8, 2.2);
        WAVE = irregularity;
    }
    D0 = vec2(cos(a0), sin(a0));
    RC = vec2(cos(st), sin(st));
    NP = NR + NT;
}










vec4 nextPlane(int i, inout vec2 d) {
    vec4 pl;
    if (i >= NR) {
        pl = T[TBL + i - NR];
        pl.w *= R;
    } else if (shape == 0) {
        float fi = float(i);
        float y  = 1.0 - (fi + 0.5) * 2.0 / float(NR);
        float r  = sqrt(max(0.0, 1.0 - y * y));
        vec3 nn  = vec3(d.x * r, y, d.y * r);
        
        
        
        vec4 j   = fract((fi + 1.0 + seed * 17.0) * vec4(0.8566749, 0.7338919, 0.6287067, 0.5385973)) - 0.5;
        nn += j.xyz * irregularity * 0.9;
        pl = vec4(nn, (1.0 + j.w * irregularity * 0.6) * R);
    } else {
        vec3 n = vec3(d.x * RG.x, RG.y, d.y * RG.x);
        pl = vec4(FACE_ON ? vec3(n.x, n.z, -n.y) : n, RG.z * R);
    }
    d = vec2(RC.x * d.x - RC.y * d.y, RC.y * d.x + RC.x * d.y);
    return pl;
}



bool apertureMayHit(vec3 ro, vec3 rd, vec3 extent) {
    float tn = -1e9, tf = 1e9;
    vec2 d = D0;
    for (int i = 0; i < NP; i++) {
        vec4 pl = nextPlane(i, d);
        float dn = dot(pl.xyz, rd);
        float dist = pl.w - dot(pl.xyz, ro) + dot(abs(pl.xyz), extent);
        if (abs(dn) < 1e-6) { if (dist < 0.0) return false; }
        else if (dn < 0.0) tn = max(tn, dist / dn);
        else tf = min(tf, dist / dn);
        if (tf <= max(tn, 0.0)) return false;
    }
    return true;
}





void hitStone(vec3 ro, vec3 rd, bool entering, out float tn, out float tf, out vec3 nn, out vec3 nf) {
    nn = vec3(0.0); nf = vec3(0.0);
    if (CURVED) {
        vec3 o = ro * ES, d = rd * ES;
        float a = max(dot(d, d), 1e-8);
        float b = dot(o, d);
        float disc = b * b - a * (dot(o, o) - R * R);
        float sq = sqrt(max(disc, 0.0));
        tn = disc < 0.0 ?  1e9 : (-b - sq) / a;
        tf = disc < 0.0 ? -1e9 : (-b + sq) / a;
        return;
    }
    tn = -1e9; tf = 1e9;
    vec2 d = D0;
    for (int i = 0; i < NP; i++) {
        vec4 pl = nextPlane(i, d);
        float dn = dot(pl.xyz, rd);
        float dist = pl.w - dot(pl.xyz, ro);
        if (abs(dn) < 1e-6) { if (dist < 0.0) tn = 1e9; }   
        else if (dn < 0.0) { float ti = dist / dn; if (ti > tn) { tn = ti; nn = pl.xyz; } }
        else               { float ti = dist / dn; if (ti < tf) { tf = ti; nf = pl.xyz; } }
        
        
        if (entering && tf <= max(tn, 0.0)) return;
    }
    nn = normalize(nn + 1e-9); nf = normalize(nf + 1e-9);
}








vec3 stoneNormal(vec3 x, vec3 face) {
    if (CURVED) {
        vec3 n = normalize(ES * ES * x + 1e-9);
        if (WAVE > 0.0) {
            vec3 q = x / R * 3.1 + seed * vec3(1.7, 2.3, 3.1);
            vec3 w = sin(q.yzx) + 0.5 * sin(q.zxy * 2.3 + 1.3);
            n = normalize(n + w * WAVE * 0.45);
        }
        return n;
    }
    
    
    vec3 n = NE > 0 ? vec3(0.0) : face;
    vec2 d = D0;
    for (int i = 0; i < NE; i++) {
        vec4 pl = nextPlane(i, d);
        float il = inversesqrt(dot(pl.xyz, pl.xyz));
        vec3  u  = pl.xyz * il;
        
        float c = dot(u, face);
        float l = max(pl.w - dot(pl.xyz, x), 0.0) * il * inversesqrt(max(1.0 - c * c, 1e-6));
        n += u * exp(-l * EDGE);
    }
    return normalize(n + 1e-9);
}












bool walkStone(vec3 ro, vec3 rd, int events, out vec3 dout, out vec3 dg) {
    dout = vec3(0.0); dg = vec3(0.0);
    vec3 x0 = ro, din = rd;      
    int path = 0;                
    int b = -1;                  
    for (int e = 0; e < events; e++) {
        float tn, tf; vec3 nn, nf;
        bool entering = b < 0;
        hitStone(ro, rd, entering, tn, tf, nn, nf);
        if (entering && tf <= max(tn, 0.0)) return false;
        float t = entering ? max(tn, 0.0) : tf;
        bool lost = t > 1e8;
        vec3 h = ro + rd * t;
        vec3 n = stoneNormal(h, entering ? nn : nf);
        if (entering) {
            
            
            din = (tn < 0.0 || dot(rd, n) >= 0.0) ? rd : refract(rd, n, 1.0 / ior);
            x0 = h + din * 1e-4;
            ro = x0; rd = din; b = 0;
            continue;
        }
        bool forced = path == 1 && b == 0;
        vec3 o = refract(rd, -n, ior);
        bool leaves = !lost && !forced && dot(o, o) > 0.0;
        if (leaves) { if (path == 0) dout = o; else dg = o; }
        if (leaves || lost || b == 2 + path) {
            
            
            if (path == 1 || events <= 4) break;
            path = 1; b = 0;                 
            ro = x0; rd = din;
            continue;
        }
        rd = reflect(rd, n);
        ro = h + rd * 1e-4;
        b++;
    }
    return true;
}





float wobble(float t, float s) {
    return (sin(t * 1.31 + s * 3.7) * 0.5
          + sin(t * 2.17 + s * 1.9) * 0.3
          + sin(t * 4.53 + s * 5.3) * 0.2);
}

mat3 rotX(float a) { float c = cos(a), s = sin(a); return mat3(1, 0, 0, 0, c, s, 0, -s, c); }
mat3 rotY(float a) { float c = cos(a), s = sin(a); return mat3(c, 0, -s, 0, 1, 0, s, 0, c); }
mat3 rotZ(float a) { float c = cos(a), s = sin(a); return mat3(c, s, 0, -s, c, 0, 0, 0, 1); }



void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 p = winToRel(fragCoord);
    vec4 src = textureLod(iChannel7, fragCoord / iResolution.xy, 0.0);

    float t  = iTimelineTime * shakeSpeed;
    vec2 jit = shake * 0.12 * vec2(wobble(t, seed), wobble(t, seed + 11.0));
    vec3 rj  = shake * 0.35 * vec3(wobble(t, seed + 3.0), wobble(t, seed + 5.0), wobble(t, seed + 7.0));

    R = size * K;
    EDGE = 1.0 / (max(roundness, 1e-3) * 0.06 * R);
    setupShape();
    NE = roundness > 0.0 ? NP : 0;

    vec2 c = winNormToRel(center) + jit;
    vec3 C = vec3(c * K, 1.0);
    mat3 rot = rotZ(radians(spin + spinSpeed * iTimelineTime) + rj.z)
             * rotY(radians(tiltY) + rj.y)
             * rotX(radians(tiltX) + rj.x);
    mat3 inv = transpose(rot);

    float apR = proximity * R;

    
    
    
    
    
    
    
    
    vec3 rdS = inv * normalize(vec3(p * K, 1.0));
    bool cOK = false; vec3 cDout = vec3(0.0), cDg = vec3(0.0);

    
    int ns = proximity > 0.0 ? clamp(int(samples), 1, MAXS) : 1;
    vec3 apertureExtent = apR * (abs(inv[0]) + abs(inv[1]))
                        + vec3(1e-4 * (1.0 + length(C)));
    if (!CURVED && !apertureMayHit(inv * (-C), rdS, apertureExtent)) {
        
        vec3 outside = vec3(0.0);
        for (int i = 0; i < ns; i++) outside += src.rgb;
        fragColor = vec4(outside / float(ns), src.a);
        return;
    }
    
    
    
    
    
    vec2 sp  = floor(winSrcCoord(fragCoord));
    float g1 = fract(52.9829189 * fract(dot(sp, vec2(0.06711056, 0.00583715))));
    float g2 = fract(52.9829189 * fract(dot(sp + vec2(47.0, 17.0), vec2(0.06711056, 0.00583715))));
    float g3 = fract(52.9829189 * fract(dot(sp + vec2(11.0, 71.0), vec2(0.06711056, 0.00583715))));
    vec3 acc = vec3(0.0);
    
    
    
    
    vec3 ghost = vec3(0.0);
    float ghosts = 0.0;
    int gphase = int(g3 * 4.0);
    float gw = reflection * 0.6;

    
    
    
    
    
    
    int first = CURVED ? -1 : 0;
    for (int i = first; i < ns; i++) {
        float fi = float(i);
        
        float r  = sqrt(max(fi + g2, 0.0) / float(ns));
        float a  = fi * 2.39996323 + g1 * 6.2831853;
        vec3 roS = inv * ((i < 0 ? vec3(0.0) : vec3(vec2(cos(a), sin(a)) * r * apR, 0.0)) - C);

        
        
        bool gray = gw > 0.0 && (ns < 4 || ((i + gphase) & 3) == 0 || i < 0);
        if (gray && i >= 0) ghosts += 1.0;      
        vec3 dout, dg;
        bool hit = walkStone(roS, rdS, (i >= 0 && cOK) ? 1 : (gray ? 8 : 4), dout, dg);
        if (i < 0) { cOK = hit; cDout = dout; cDg = dg; continue; }
        if (!hit) { acc += src.rgb; continue; }     
        if (cOK) { dout = cDout; dg = cDg; }

        
        vec3 col = src.rgb * 0.2;
        for (int k = 0; k < 2; k++) {
            vec3 dS = (k == 0) ? dout : dg;
            vec3 dw = rot * dS;
            if ((k == 1 && !gray) || dot(dS, dS) == 0.0 || dw.z <= 1e-3) continue;
            vec2 q = dw.xy / dw.z / K;
            vec3 s = sceneRel(q);
            if (chroma > 0.0) {
                
                vec2 dev = q - p;
                s.r = sceneRel(p + dev * (1.0 - chroma * 0.12)).r;
                s.b = sceneRel(p + dev * (1.0 + chroma * 0.12)).b;
            }
            
            
            if (k == 0) col = s; else ghost += (s - col) * gw / (1.0 + gw);
        }
        acc += col;
    }

    fragColor = vec4(acc / float(ns) + ghost / max(ghosts, 1.0), src.a);
}
