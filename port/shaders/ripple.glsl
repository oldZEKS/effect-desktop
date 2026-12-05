// @animated




// @gips_version=1 @coord=rel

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


uniform float amplitude;     // value=0.035, max=0.2, step=0.001
uniform float frequency;     // value=21.4, value=50, max=200
uniform float phase;         // max=360, step=1
uniform vec2 center;        // min=-2, max=2
uniform float animateSpeed;  // label=animation speed, value=0.8, min=-10, max=10, desc=speed of animation



const float baseIOR = 1.2;
uniform float dispersion;    // label=dispersion, value=0.0, min=0.0, max=1.0, step=0.001

uniform float iTimelineTime;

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

vec2 warp(vec2 pos, float amp) {
    vec2 tp = pos - center;
    float d = length(tp);
    
    vec2 n = (d > 1e-6) ? (tp / d) : vec2(0.0, 0.0);
    d += amp * sin(frequency * d + radians(phase + iTimelineTime * animateSpeed * 100.0));
    return n * d + center;
}

vec4 run(vec2 pos) {
    
    float denom = (abs(baseIOR) > 1e-6) ? baseIOR : (baseIOR >= 0.0 ? 1e-6 : -1e-6);
    float iorG = baseIOR;
    float iorR = baseIOR - dispersion;
    float iorB = baseIOR + dispersion;

    float aG = amplitude * (iorG / denom);
    float aR = amplitude * (iorR / denom);
    float aB = amplitude * (iorB / denom);

    vec4 colR = pixel(warp(pos, aR));
    vec4 colG = pixel(warp(pos, aG));
    vec4 colB = pixel(warp(pos, aB));

    return vec4(colR.r, colG.g, colB.b, colG.a);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = toRelCoord(fragCoord);
    fragColor = run(uv);
}
