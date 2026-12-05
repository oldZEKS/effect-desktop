// @animated




// @gips_version=1 @coord=rel @filter=on
// @global-input — displacement is bounded by the cell size, which at low


const vec2 offset = vec2(0.0, 0.0);
const vec2 texScale = vec2(1.0, 1.0);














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


uniform float scale;         // label=cube size, value=1.1, max=8, desc=scale (logarithmic)
uniform float aspect;        // label=cube stretch, min=-1
uniform float strength;      // label=depth distortion, value=1.8, max=5
uniform float hard;          // label=hard edges, ui=switch, desc=hard pixels
uniform float angle;         // label=rotation angle, max=90, step=1
uniform vec2 phase;         // label=position offset, min=-1
uniform vec2 animateSpeed;  // label=animation speed, value=(0.1, 0.), min=-5, max=5, desc=speed of animation




uniform float iTimelineTime;



const float baseIOR = 1.2;
uniform float dispersion;    // label=dispersion, value=0.0, min=0.0, max=1.0, step=0.001

vec2 toRelCoord(vec2 coords) {
    float aspect = winSrcAspect();
    vec2 increaseLongSide = aspect > 1.0 ? vec2(aspect, 1.0) : vec2(1.0, 1.0 / aspect);
    return ((winSrcUV(coords)) * 2.0 - 1.0) * increaseLongSide;
}

vec2 fromRelCoord(vec2 coords) {
    float aspect = winSrcAspect();
    vec2 increaseLongSide = aspect > 1.0 ? vec2(aspect, 1.0) : vec2(1.0, 1.0 / aspect);
    return ((coords / increaseLongSide) + 1.0) / 2.0;
}

vec4 pixel(in vec2 pos) {
    vec2 uv = offset + fromRelCoord(pos) * texScale;
    return textureLod(iChannel0, winBufUV(uv * winSrcResolution()), 0.0);
}

vec2 distort(vec2 pos, float strengthVal) {
    
    float s = sin(radians(angle)), c = cos(radians(angle));
    pos *= mat2(c,s,-s,c);
    vec2 scxy = vec2(exp(scale + aspect), exp(scale - aspect));
    vec2 deltaPhase = animateSpeed * iTimelineTime;
    pos = (pos * scxy) + (phase + deltaPhase);
    vec2 base = floor(pos);
    pos -= base;

    
    if (hard > 0.5) {
        pos = step(0.5, pos);
    } else {
        float m = strengthVal;
        while (m > 1.0) {
            pos = smoothstep(0.0, 1.0, pos);
            m -= 1.0;
        }
        pos = mix(pos, smoothstep(0.0, 1.0, pos), m);
    }

    
    pos = (pos + base - (phase + deltaPhase)) / scxy;
    pos *= mat2(c,-s,s,c);
    return pos;
}

vec4 run(vec2 pos) {
    
    float denom = (abs(baseIOR) > 1e-6) ? baseIOR : (baseIOR >= 0.0 ? 1e-6 : -1e-6);
    float iorG = baseIOR;
    float iorR = baseIOR - dispersion;
    float iorB = baseIOR + dispersion;

    float sG = strength * (iorG / denom);
    float sR = strength * (iorR / denom);
    float sB = strength * (iorB / denom);

    vec4 colR = pixel(distort(pos, sR));
    vec4 colG = pixel(distort(pos, sG));
    vec4 colB = pixel(distort(pos, sB));

    return vec4(colR.r, colG.g, colB.b, colG.a);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = toRelCoord(fragCoord);
    fragColor = run(uv);
}
