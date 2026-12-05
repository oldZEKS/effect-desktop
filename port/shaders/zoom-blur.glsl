



// @gips_version=1 @coord=rel @filter=on
// @window-safe — rel-coord space rebased on the source image (via window.glsl)





// @global-input — samples scale around the zoom center: offsets grow with the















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


const vec2 offset = vec2(0.0, 0.0);
const vec2 texScale = vec2(1.0, 1.0);

uniform vec2 center;     // min=-2, max=2, pickable
uniform float strength;  // value=0.2, desc=strength (exponential)
uniform float samples;   // value=45, min=1, max=100, step=1, desc=sample count (quality)
uniform float box;       // value=0, ui=switch, desc=box blur (instead of Gaussian)




vec2 toRelCoord(vec2 fragCoord) {
    float aspect = winSrcAspect();
    vec2 increaseLongSide = aspect > 1.0 ? vec2(aspect, 1.0) : vec2(1.0, 1.0 / aspect);
    return ((winSrcCoord(fragCoord) / winSrcResolution()) * 2.0 - 1.0) * increaseLongSide;
}

vec4 pixel(in vec2 pos) {
    float aspect = winSrcAspect();
    vec2 increaseLongSide = aspect > 1.0 ? vec2(aspect, 1.0) : vec2(1.0, 1.0 / aspect);
    vec2 srcUV = ((pos / increaseLongSide) + 1.0) / 2.0;
    srcUV = offset + srcUV * texScale;
    
    
    return textureLod(iChannel0, winBufUV(srcUV * winSrcResolution()), 0.0);
}

vec4 run(vec2 pos) {
    vec4 color = vec4(0.0);
    float wsum = 0.0;
    pos -= center;
    for (float i = -samples;  i <= samples;  i += 1.0) {
        float dist = i / samples;
        float w = 1.0 - dist;
        w = 1.0 - w * w;
        w = 1.0 - w * w;
        w = max(w, box);

        color += w * pixel(pos * exp(strength * dist) + center);
        wsum += w;
    }
    return color / wsum;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = toRelCoord(fragCoord);
    fragColor = run(uv);
}
