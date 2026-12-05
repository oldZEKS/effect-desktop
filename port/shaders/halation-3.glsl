
// @global-input — blur radius is a fraction of the image (globalDiffusion up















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


uniform float localDiffusion;   // value=0.04, hidden
uniform float globalDiffusion;  // value=0.12, hidden

float sampleChannel(vec4 color, float channel) {
    if (channel < 0.5) return color.r;
    return color.g;
}

float blurVertical(vec2 uv, float radiusN, float channel, float disabledValue) {
    if (radiusN <= 0.0) return disabledValue;

    float srcResY = winSrcResolution().y;
    float blurPixels = radiusN * srcResY;
    float center = sampleChannel(texture(iChannel0, winBufUV(uv * winSrcResolution())), channel);
    if (blurPixels < 1.0) return center;

    float stepPx = max(1.0, blurPixels / 80.0);
    float sum = center;
    float wsum = 1.0;

    for (float dist = stepPx; dist < blurPixels; dist += stepPx) {
        float t = dist / blurPixels;
        float w = 1.0 - t;
        w = 1.0 - w * w;
        w = 1.0 - w * w;
        vec2 offset = vec2(0.0, dist / srcResY);

        sum += w * (
            sampleChannel(texture(iChannel0, winBufUV((uv + offset) * winSrcResolution())), channel) +
            sampleChannel(texture(iChannel0, winBufUV((uv - offset) * winSrcResolution())), channel)
        );
        wsum += w * 2.0;
    }

    return sum / wsum;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = winSrcUV(fragCoord);
    float local = blurVertical(uv, localDiffusion, 0.0, texture(iChannel0, winBufUV(uv * winSrcResolution())).r);
    float global = blurVertical(uv, globalDiffusion, 1.0, 0.0);

    fragColor = vec4(local, global, 0.0, 1.0);
}
