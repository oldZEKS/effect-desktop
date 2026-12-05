// @global-input



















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


const float RADIUS = 0.035;   
const int   TAPS   = 12;      

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 res = winSrcResolution();
    vec2 sp  = winSrcCoord(fragCoord);
    float r  = RADIUS * min(res.x, res.y);
    float stepPx = r / float(TAPS);
    float sigma  = r / 3.0;
    vec2 dir = vec2(0.0, 1.0);

    vec4 acc = textureLod(iChannel0, winBufUV(sp), 0.0);
    float wsum = 1.0;
    for (int i = 1; i <= TAPS; i++) {
        float d = float(i) * stepPx;
        float w = exp(-0.5 * d * d / (sigma * sigma));
        acc += w * (textureLod(iChannel0, winBufUV(sp + dir * d), 0.0)
                  + textureLod(iChannel0, winBufUV(sp - dir * d), 0.0));
        wsum += 2.0 * w;
    }
    fragColor = acc / wsum;
}
