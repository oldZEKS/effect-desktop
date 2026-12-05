


// @gips_version=1

uniform float show_edges;       // value=1.0, ui=switch, min=0.0, max=1.0, step=1.0, desc=show edge overlay
uniform float edge_range;       // value=0.5, min=0.15, max=2.0, step=0.01, desc=edge detection sensitivity

#define sat(x) clamp(x, 0.0, 1.0)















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


vec3 run(vec2 srcUV, vec2 srcPx) {
    
    vec4 center = texture(iChannel0, winBufUV(srcPx));

    
    if (show_edges < 0.5 || center.a < 0.01) {
        return center.rgb;
    }

    
    
    
    vec2 texelSrc = 1.0 / winSrcResolution();
    float k = 0.5; 

    vec3 p00 = texture(iChannel7, winBufUV(srcPx + vec2(-k, -k))).rgb;
    vec3 p10 = texture(iChannel7, winBufUV(srcPx + vec2( 0.0, -k))).rgb;
    vec3 p20 = texture(iChannel7, winBufUV(srcPx + vec2( k, -k))).rgb;
    vec3 p01 = texture(iChannel7, winBufUV(srcPx + vec2(-k,  0.0))).rgb;
    vec3 p21 = texture(iChannel7, winBufUV(srcPx + vec2( k,  0.0))).rgb;
    vec3 p02 = texture(iChannel7, winBufUV(srcPx + vec2(-k,  k))).rgb;
    vec3 p12 = texture(iChannel7, winBufUV(srcPx + vec2( 0.0,  k))).rgb;
    vec3 p22 = texture(iChannel7, winBufUV(srcPx + vec2( k,  k))).rgb;

    
    vec3 Gv = p00 - p02 + 2.0 * (p10 - p12) + p20 - p22;
    vec3 Gh = p00 - p20 + 2.0 * (p01 - p21) + p02 - p22;
    vec3 G = sqrt(Gv * Gv + Gh * Gh);

    
    float edgeStrength = max(G.r, max(G.g, G.b));
    float edge = sat(edgeStrength / edge_range);

    
    vec3 edgeColor = vec3(1.0, 1.0, 1.0);
    float edgeOpacity = 0.2;
    vec3 result = mix(center.rgb, edgeColor, edge * edgeOpacity);

    return result;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 srcPx = winSrcCoord(fragCoord);
    vec2 srcUV = winSrcUV(fragCoord);
    vec4 tex = texture(iChannel0, winBufUV(srcPx));

    vec3 rgb = run(srcUV, srcPx);
    fragColor = vec4(rgb, tex.a);
}
