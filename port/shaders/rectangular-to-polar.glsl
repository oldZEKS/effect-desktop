



// @global-input — samples the input at arbitrary reprojected positions; forces chain-level full-frame preview
// @gips_version=1 @coord=rel @filter=on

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


uniform vec2 center;      // min=-2, max=2
uniform float angle;       // max=360, step=1, desc=rotation
uniform float radius;      // value=1.5, value=1, max=3
uniform float distortion;  // value=0.2, min=-1
uniform float overlap;     // max=0.5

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

vec4 run(vec2 pos) {
    
    pos -= center;
    float d = 1.0 - pow(length(pos) / radius, exp(distortion));
    float a = fract(0.5 + (((abs(pos.x) > abs(pos.y)) ? (1.5707963267949 - atan(pos.x, pos.y)) : atan(pos.y, pos.x)) + 4.71238898038469 - radians(angle)) / 6.28318530717959);

    
    a = a * (1.0 - overlap) + 0.5 * overlap;
    vec4 color = textureLod(iChannel0, winBufUV(vec2(a, d) * winSrcResolution()), 0.0);
    if (a < overlap) {
        color = mix(color, textureLod(iChannel0, winBufUV(vec2(a + 1.0 - overlap, d) * winSrcResolution()), 0.0), smoothstep(0.0, 1.0, 1.0 - a / overlap));
    } else if (a > (1.0 - overlap)) {
        color = mix(color, textureLod(iChannel0, winBufUV(vec2(a - 1.0 + overlap, d) * winSrcResolution()), 0.0), smoothstep(0.0, 1.0, 1.0 - (1.0 - a) / overlap));
    }

    return color;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = toRelCoord(fragCoord);
    fragColor = run(uv);
}
