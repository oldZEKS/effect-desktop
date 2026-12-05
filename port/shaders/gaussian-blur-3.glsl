



// @gips_version=1 @coord=pixel @filter=off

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


uniform float opacity;    // label=opacity, value=1.0, min=0.0, max=1.0, step=0.01, desc=opacity of blurred layer
uniform int blendMode;    // ui=dropdown, label="Blend mode", options=[Normal:0|Multiply:1|Subtract:2|Divide:3|Lighten:4|Screen:5], value=0

vec4 pixelBlurred(in vec2 pos) {
    return textureLod(iChannel0, winBufUV(offset + pos * texScale), 0.0); 
}

vec4 pixelOriginal(in vec2 pos) {
    
    return textureLod(iChannel7, winBufUV(offset + pos * texScale), 0.0); 
}







float blendLuma(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }


vec3 blendRgb2hsl(vec3 c) {
    float mx = max(c.r, max(c.g, c.b));
    float mn = min(c.r, min(c.g, c.b));
    float l = (mx + mn) * 0.5;
    float d = mx - mn;
    float h = 0.0;
    float s = 0.0;
    if (d > 1e-6) {
        s = d / (l < 0.5 ? mx + mn : 2.0 - mx - mn);
        if (mx == c.r)      h = (c.g - c.b) / d + (c.g < c.b ? 6.0 : 0.0);
        else if (mx == c.g) h = (c.b - c.r) / d + 2.0;
        else                h = (c.r - c.g) / d + 4.0;
        h *= 60.0 / 360.0;
    }
    return vec3(h, s, l);
}

vec3 blendHsl2rgb(vec3 hsl) {
    float h = hsl.x * 6.0;   
    float s = hsl.y;
    float l = hsl.z;
    float c = (1.0 - abs(2.0 * l - 1.0)) * s;
    float x = c * (1.0 - abs(mod(h, 2.0) - 1.0));
    float m = l - c * 0.5;
    vec3 rgb;
    if      (h < 1.0) rgb = vec3(c, x, 0.0);
    else if (h < 2.0) rgb = vec3(x, c, 0.0);
    else if (h < 3.0) rgb = vec3(0.0, c, x);
    else if (h < 4.0) rgb = vec3(0.0, x, c);
    else if (h < 5.0) rgb = vec3(x, 0.0, c);
    else              rgb = vec3(c, 0.0, x);
    return rgb + m;
}

vec3 blendNormal(vec3 base, vec3 src)    { return src; }
vec3 blendMultiply(vec3 base, vec3 src)  { return base * src; }
vec3 blendScreen(vec3 base, vec3 src)    { return 1.0 - (1.0 - base) * (1.0 - src); }
vec3 blendLighten(vec3 base, vec3 src)   { return max(base, src); }
vec3 blendSubtract(vec3 base, vec3 src)  { return max(base - src, 0.0); }
vec3 blendDivide(vec3 base, vec3 src) {
    return vec3(
        src.r <= 0.0 ? 1.0 : min(base.r / src.r, 1.0),
        src.g <= 0.0 ? 1.0 : min(base.g / src.g, 1.0),
        src.b <= 0.0 ? 1.0 : min(base.b / src.b, 1.0)
    );
}
vec3 blendOverlay(vec3 base, vec3 src) {
    return vec3(
        base.r < 0.5 ? 2.0*base.r*src.r : 1.0-2.0*(1.0-base.r)*(1.0-src.r),
        base.g < 0.5 ? 2.0*base.g*src.g : 1.0-2.0*(1.0-base.g)*(1.0-src.g),
        base.b < 0.5 ? 2.0*base.b*src.b : 1.0-2.0*(1.0-base.b)*(1.0-src.b)
    );
}
vec3 blendSoftLight(vec3 base, vec3 src) {
    return vec3(
        src.r < 0.5 ? 2.0*base.r*src.r + base.r*base.r*(1.0-2.0*src.r) : sqrt(base.r)*(2.0*src.r-1.0)+2.0*base.r*(1.0-src.r),
        src.g < 0.5 ? 2.0*base.g*src.g + base.g*base.g*(1.0-2.0*src.g) : sqrt(base.g)*(2.0*src.g-1.0)+2.0*base.g*(1.0-src.g),
        src.b < 0.5 ? 2.0*base.b*src.b + base.b*base.b*(1.0-2.0*src.b) : sqrt(base.b)*(2.0*src.b-1.0)+2.0*base.b*(1.0-src.b)
    );
}
vec3 blendHardLight(vec3 base, vec3 src) {
    return vec3(
        src.r < 0.5 ? 2.0*base.r*src.r : 1.0-2.0*(1.0-base.r)*(1.0-src.r),
        src.g < 0.5 ? 2.0*base.g*src.g : 1.0-2.0*(1.0-base.g)*(1.0-src.g),
        src.b < 0.5 ? 2.0*base.b*src.b : 1.0-2.0*(1.0-base.b)*(1.0-src.b)
    );
}
vec3 blendColorDodge(vec3 base, vec3 src) {
    return vec3(
        src.r >= 1.0 ? 1.0 : min(base.r / (1.0 - src.r), 1.0),
        src.g >= 1.0 ? 1.0 : min(base.g / (1.0 - src.g), 1.0),
        src.b >= 1.0 ? 1.0 : min(base.b / (1.0 - src.b), 1.0)
    );
}
vec3 blendColorBurn(vec3 base, vec3 src) {
    return vec3(
        src.r <= 0.0 ? 0.0 : max(1.0 - (1.0 - base.r) / src.r, 0.0),
        src.g <= 0.0 ? 0.0 : max(1.0 - (1.0 - base.g) / src.g, 0.0),
        src.b <= 0.0 ? 0.0 : max(1.0 - (1.0 - base.b) / src.b, 0.0)
    );
}
vec3 blendVividLight(vec3 base, vec3 src) {
    return vec3(
        src.r < 0.5 ? blendColorBurn(vec3(base.r), vec3(2.0*src.r)).r : blendColorDodge(vec3(base.r), vec3(2.0*(src.r-0.5))).r,
        src.g < 0.5 ? blendColorBurn(vec3(base.g), vec3(2.0*src.g)).g : blendColorDodge(vec3(base.g), vec3(2.0*(src.g-0.5))).g,
        src.b < 0.5 ? blendColorBurn(vec3(base.b), vec3(2.0*src.b)).b : blendColorDodge(vec3(base.b), vec3(2.0*(src.b-0.5))).b
    );
}
vec3 blendHardMix(vec3 base, vec3 src)  { return step(vec3(0.5), blendVividLight(base, src)); }
vec3 blendDarken(vec3 base, vec3 src)   { return min(base, src); }
vec3 blendDifference(vec3 base, vec3 src) { return abs(base - src); }
vec3 blendExclusion(vec3 base, vec3 src)  { return base + src - 2.0 * base * src; }
vec3 blendLinearBurn(vec3 base, vec3 src) { return max(base + src - 1.0, 0.0); }
vec3 blendLinearDodge(vec3 base, vec3 src) { return min(base + src, 1.0); }  
vec3 blendLinearLight(vec3 base, vec3 src) {
    return vec3(
        src.r < 0.5 ? blendLinearBurn(vec3(base.r), vec3(2.0*src.r)).r : blendLinearDodge(vec3(base.r), vec3(2.0*(src.r-0.5))).r,
        src.g < 0.5 ? blendLinearBurn(vec3(base.g), vec3(2.0*src.g)).g : blendLinearDodge(vec3(base.g), vec3(2.0*(src.g-0.5))).g,
        src.b < 0.5 ? blendLinearBurn(vec3(base.b), vec3(2.0*src.b)).b : blendLinearDodge(vec3(base.b), vec3(2.0*(src.b-0.5))).b
    );
}
vec3 blendPinLight(vec3 base, vec3 src) {
    return vec3(
        src.r < 0.5 ? min(base.r, 2.0*src.r) : max(base.r, 2.0*(src.r-0.5)),
        src.g < 0.5 ? min(base.g, 2.0*src.g) : max(base.g, 2.0*(src.g-0.5)),
        src.b < 0.5 ? min(base.b, 2.0*src.b) : max(base.b, 2.0*(src.b-0.5))
    );
}
vec3 blendHardMixPS(vec3 base, vec3 src) { return step(1.0 - src, base); }  




vec3 blendHueChannel(vec3 base, vec3 src) {
    vec3 bHSL = blendRgb2hsl(base);
    vec3 sHSL = blendRgb2hsl(src);
    return blendHsl2rgb(vec3(sHSL.x, bHSL.y, bHSL.z));
}
vec3 blendSaturationChannel(vec3 base, vec3 src) {
    vec3 bHSL = blendRgb2hsl(base);
    vec3 sHSL = blendRgb2hsl(src);
    return blendHsl2rgb(vec3(bHSL.x, sHSL.y, bHSL.z));
}
vec3 blendColorChannel(vec3 base, vec3 src) {
    vec3 bHSL = blendRgb2hsl(base);
    vec3 sHSL = blendRgb2hsl(src);
    return blendHsl2rgb(vec3(sHSL.x, sHSL.y, bHSL.z));
}



vec3 blendClipColor(vec3 c) {
    float l = blendLuma(c);
    float lo = min(c.r, min(c.g, c.b));
    float hi = max(c.r, max(c.g, c.b));
    if (lo < 0.0) c = l + (c - l) * l / max(l - lo, 1e-6);
    if (hi > 1.0) c = l + (c - l) * (1.0 - l) / max(hi - l, 1e-6);
    return c;
}


vec3 blendLuminosityChannel(vec3 base, vec3 src) {
    return blendClipColor(base + (blendLuma(src) - blendLuma(base)));
}


vec3 applyBlendMode(vec3 base, vec3 blend, int mode) {
    if (mode == 0) return blendNormal(base, blend);
    if (mode == 1) return blendMultiply(base, blend);
    if (mode == 2) return blendSubtract(base, blend);
    if (mode == 3) return blendDivide(base, blend);
    if (mode == 4) return blendLighten(base, blend);
    if (mode == 5) return blendScreen(base, blend);
    return blend; 
}

vec4 run(vec2 pos) {
    vec4 blurred = pixelBlurred(pos);
    vec4 original = pixelOriginal(pos);

    
    vec3 blendedColor = applyBlendMode(original.rgb, blurred.rgb, blendMode);

    
    vec3 finalColor = mix(original.rgb, blendedColor, opacity);

    
    return vec4(finalColor, original.a);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    fragColor = run(winSrcCoord(fragCoord));
}
