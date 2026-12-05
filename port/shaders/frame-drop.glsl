
// @feedback channel=3 kind=sample-hold














uniform float rate;         // label="FPS", value=8.0, min=1.0, max=30.0, step=1.0
uniform float irregularity; // label="Irregularity", value=0.35, min=0.0, max=1.0, step=0.01
uniform float liveMix;      // label="Opacity", value=0.0, min=0.0, max=1.0, step=0.01, desc=accumulates over the hold, ghost-trail style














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






float hash11(float p) {
    p = fract(p * 0.1031);
    p *= p + 33.33;
    p *= p + p;
    return fract(p);
}



float frameIndex(float t) {
    float u = t * rate;
    return floor(u + (hash11(floor(u)) - 0.5) * irregularity);
}



float encodeIndex(float k) {
    return (mod(k, 255.0) + 1.0) / 255.0;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;

    float k   = frameIndex(iTime);
    float enc = encodeIndex(k);

    float stored = texture(iChannel3, vec2(0.5) / iResolution.xy).a;
    bool capture = abs(stored - enc) > 0.5 / 255.0; 

    vec4 outColor;

    if (capture) {
        outColor = texture(iChannel0, uv);
    } else {
        
        
        outColor = texture(iChannel3, uv);

        
        
        if (liveMix > 0.0) {
            outColor.rgb = mix(outColor.rgb, texture(iChannel0, uv).rgb, liveMix);
        }
    }

    
    if (fragCoord.x < 1.0 && fragCoord.y < 1.0) {
        outColor.a = enc;
    }

    fragColor = outColor;
}
