



// @gips_version=1 @coords=rel @filter=on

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


uniform float logScale;     // label=pixel size, value=2.82, max=10, desc=scale (logarithmic)
uniform float gap;          // value=0., max=.2, desc=gap size
uniform float blur;         // label=pixel blur, value=.6, max=5, desc=gap blur
uniform float ledMode;      // label=RGB mode, value=1, ui=switch, desc=RGB subpixel mode
uniform float transparent;  // ui=switch

vec2 toRelCoord(vec2 coords) {
    float aspect = winSrcAspect();
    vec2 increaseLongSide = aspect > 1.0 ? vec2(aspect, 1.0) : vec2(1.0, 1.0 / aspect);
    return (winSrcUV(coords) * 2.0 - 1.0) * increaseLongSide;
}

vec2 fromRelCoord(vec2 coords) {
    float aspect = winSrcAspect();
    vec2 increaseLongSide = aspect > 1.0 ? vec2(aspect, 1.0) : vec2(1.0, 1.0 / aspect);
    return ((coords / increaseLongSide) + 1.0) / 2.0;
}

vec4 pixel(in vec2 pos) {
    vec2 uv = fromRelCoord(pos);
    uv = offset + uv * texScale;
    return textureLod(iChannel0, winBufUV(uv * winSrcResolution()), 0.0);
}

float genMask(vec2 pos, vec2 dscale) {
    float r = fwidth(pos.x * dscale.x) * blur;
    pos = fract(pos) * dscale;
    pos = min(pos, vec2(1.0) - pos) / dscale;
    return smoothstep(-r, r, min(pos.x, pos.y) - gap);
}

vec4 run(vec2 pos) {
    float scale = exp(logScale);
    pos *= scale;

    vec4 color = pixel((floor(pos) + vec2(0.5)) / scale);

    vec4 mask;
    if (ledMode < 0.5) {
        mask.rgb = vec3(genMask(pos, vec2(1.0)));
    } else {
        mask.rgb = vec3(genMask(pos + vec2(0.0/3.0, 0.0), vec2(3.0, 1.0)),
                        genMask(pos + vec2(1.0/3.0, 0.0), vec2(3.0, 1.0)),
                        genMask(pos + vec2(2.0/3.0, 0.0), vec2(3.0, 1.0)));
    }
    mask.a = max(max(mask.r, mask.g), mask.b);

    if (transparent < 0.5) {
        return vec4(color.rgb * mask.rgb, mix(1.0, color.a, mask.a));
    } else {
        return vec4(color.rgb * (mask.rgb / mask.a), color.a * mask.a);
    }
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = toRelCoord(fragCoord);
    fragColor = run(uv);
}
