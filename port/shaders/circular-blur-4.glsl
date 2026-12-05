



// @gips_version=1 @coord=pixel @filter=on

const vec2 offset = vec2(0.0, 0.0);
const vec2 texScale = vec2(1.0, 1.0);
// @global-input — radius up to 100 source px per pass, compounding across up to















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


uniform float radius;  // value=54, max=100
uniform float N;       // label=repetitions, value=8, min=3, max=23, step=1, desc=sample count
uniform float passes;  // value=1, min=1, max=4, step=1, desc=pass count
uniform float decay;   // value=.4, desc=pass decay


vec4 pixel(in vec2 pos) {
    return textureLod(iChannel0, winBufUV(offset + pos * texScale), 0.0);
}

vec4 run_main(vec2 xy, float r, float phase) {
    float alpha = pixel(xy).a;
    r *= max(1.0, alpha);
    vec3 accum = vec3(0.0);
    for (float i = phase;  i < N;  i += 1.0) {
        float a = i * (6.28318530717959 / N);
        accum += pixel(xy + r * vec2(cos(a), sin(a))).rgb;
    }
    return vec4(accum / N, alpha);
}

vec4 run(vec2 pos) {
    return (passes > 3.5) ? run_main(pos, radius * decay * decay * decay, 0.854) : pixel(pos);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    fragColor = run(winSrcCoord(fragCoord));
}
