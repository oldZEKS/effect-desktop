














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

uniform float mapBlur;   // label=map blur, value=0.0, min=0.0, max=50.0, step=0.1, desc=blur the displacement map

vec4 pixel(in vec2 pos) {
    return textureLod(iChannel0, winBufUV(offset + pos * texScale), 0.0);
}

vec4 run_main(vec2 pos, vec2 dir, float radius) {
    vec4 color = pixel(pos);
    float wsum = 0.5;
    for (float dist = 1.0; dist < radius; dist += 1.0) {
        float w = 1.0 - dist / radius;
        w = 1.0 - w * w;
        w = 1.0 - w * w;
        color.rgb += w * (pixel(pos - dist * dir).rgb + pixel(pos + dist * dir).rgb);
        wsum += w;
    }
    return vec4(color.rgb / (wsum * 2.0), color.a);
}

vec4 run(vec2 pos) {
    return run_main(pos, vec2(1.0, 0.0), mapBlur * 2.6412);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    fragColor = run(winSrcCoord(fragCoord));
}
