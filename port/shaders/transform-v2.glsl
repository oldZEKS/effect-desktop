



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


uniform vec2 centerI;    // label=input center, min=-1, max=1, space=image, desc=input center
uniform vec2 centerO;    // label=output center, min=-1, max=1, space=image, desc=output center
uniform float scale;      // label=scale amount, value=0.39, min=-3, max=3, desc=scale (logarithmic)
uniform float rot;        // label=rotation, max=360, step=1, desc=output rotation
uniform float axes;       // label=symmetry axes, value=5, max=16, step=1, desc=mirror axes
uniform float angle;      // label=axis angle, max=360, step=1, desc=axis angle
uniform vec3 bg;         // label=background color, ui=color, desc=background color
uniform float bgOpacity;  // label=background opacity, desc=background color opacity

vec4 pixel(in vec2 pos) {
    vec2 uv = offset + winFromRel(pos) * texScale;
    return textureLod(iChannel0, winBufUV(uv * winSrcResolution()), 0.0);
}

vec2 mirror(vec2 p, float a) {
    float c = cos(a);
    float s = sin(a);
    p *= mat2(c, s, -s, c);
    p.x = abs(p.x);
    p *= mat2(c, -s, s, c);
    return p;
}

vec4 run(vec2 pos) {
    
    float s = exp2(-scale);
    float c = s * cos(radians(rot));
          s = s * sin(radians(rot));
    pos = (pos - winNormToRel(centerO)) * mat2(c, s, -s, c);
    for (float ax = 0.5;  ax < axes;  ax += 1.0) {
        pos = mirror(pos, radians(angle) + (ax - 0.5) * 3.14159 / axes);
    }
    vec2 srcPos = pos + winNormToRel(centerI);
    vec4 fg = pixel(srcPos);

    
    
    
    vec2 ext = winRelScale();
    float outside = max(abs(srcPos.x) - ext.x, abs(srcPos.y) - ext.y);
    
    fg.a *= 1.0 - smoothstep(0.0, max(fwidth(outside), 1e-6), outside);

    
    float bga = bgOpacity * (1.0 - fg.a);
    vec3 premul = fg.rgb * fg.a + bg * bga;
    float a = fg.a + bga;
    
    
    return a > 1e-6 ? vec4(premul / a, a) : vec4(0.0);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = winToRel(fragCoord);
    fragColor = run(uv);
}
