// @processor=text channel=2

uniform float text_content;   // ui=text, label=Text, random=0
uniform float font_family;    // ui=fontdropdown, label=Font, random=0
uniform float italic;         // ui=switch, label=Italic, value=0, random=0
uniform int align;            // ui=switcher, label=Align, options=[Left:0|Center:1|Right:2], value=1, random=0
// @handle text position=position size=fontSize rotation=rotation
uniform vec2 position;        // label=Position, value=(0.4,0.4), min=-1, max=2, step=0.001, value-flip-y=false, space=uv, random=0
uniform vec2 js_boxSize;      // hidden — unrotated text box size in output UV
uniform vec2 js_texSize;      // hidden — rotated AABB (texture) size in output UV
uniform float fontSize;       // label=Size, value=0.12, min=0.01, max=0.6, step=0.001
uniform float rotation;       // label=Rotation, value=0, min=-360, max=360, step=1, unit=deg
uniform float lineHeight;     // label=Line Height, value=1.2, min=0.5, max=3, step=0.05
uniform float letterSpacing;  // label=Letter Spacing, value=0, min=-0.1, max=0.6, step=0.005
uniform vec3 textColor;       // label=Text Color, value=(1.0,1.0,1.0), ui=color
uniform float opacity;        // label=Opacity, value=1.0, min=0.0, max=1.0, step=0.01
uniform float strokeWidth;    // label=Stroke Width, value=0.0, min=0.0, max=30.0, step=0.5
uniform vec3 strokeColor;     // label=Stroke Color, value=(0.0,0.0,0.0), ui=color
uniform int blendMode;        // ui=option-slider, label=Blend, options=[Normal:0|Darken:1|Multiply:2|Color burn:3|Linear burn:4|Lighten:5|Screen:6|Color dodge:7|Linear dodge (add):8|Overlay:9|Soft light:10|Hard light:11|Vivid light:12|Linear light:13|Pin light:14|Hard mix:15|Difference:16|Exclusion:17|Subtract:18|Divide:19|Hue:20|Saturation:21|Color:22|Luminosity:23], value=0, random=0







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


vec3 applyBlend(vec3 base, vec3 src, int mode) {
    if (mode == 1)  return blendDarken(base, src);
    if (mode == 2)  return blendMultiply(base, src);
    if (mode == 3)  return blendColorBurn(base, src);
    if (mode == 4)  return blendLinearBurn(base, src);
    if (mode == 5)  return blendLighten(base, src);
    if (mode == 6)  return blendScreen(base, src);
    if (mode == 7)  return blendColorDodge(base, src);
    if (mode == 8)  return blendLinearDodge(base, src);
    if (mode == 9)  return blendOverlay(base, src);
    if (mode == 10) return blendSoftLight(base, src);
    if (mode == 11) return blendHardLight(base, src);
    if (mode == 12) return blendVividLight(base, src);
    if (mode == 13) return blendLinearLight(base, src);
    if (mode == 14) return blendPinLight(base, src);
    if (mode == 15) return blendHardMix(base, src);
    if (mode == 16) return blendDifference(base, src);
    if (mode == 17) return blendExclusion(base, src);
    if (mode == 18) return blendSubtract(base, src);
    if (mode == 19) return blendDivide(base, src);
    if (mode == 20) return blendHueChannel(base, src);
    if (mode == 21) return blendSaturationChannel(base, src);
    if (mode == 22) return blendColorChannel(base, src);
    if (mode == 23) return blendLuminosityChannel(base, src);
    return src; 
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    
    
    
    
    
    vec2 uv = winSrcUV(fragCoord);

    vec4 src = texture(iChannel0, winBufUV(winSrcCoord(fragCoord)));

    
    if (js_texSize.x <= 0.0 || js_texSize.y <= 0.0) { fragColor = src; return; }

    
    
    
    
    vec2 boxCenter = position + js_boxSize * 0.5;
    vec2 texOrigin = boxCenter - js_texSize * 0.5;

    
    
    
    
    texOrigin = floor(texOrigin * winSrcResolution() + 0.5) / winSrcResolution();

    vec2 local = (uv - texOrigin) / js_texSize;
    vec2 inside = step(vec2(0.0), local) * step(local, vec2(1.0));
    vec4 mask = texture(iChannel2, local) * inside.x * inside.y;  

    
    
    float total = mask.a;
    float fillFrac = total > 0.0 ? clamp(mask.g / total, 0.0, 1.0) : 0.0;
    vec3 ink = mix(strokeColor, textColor, fillFrac);

    float a = clamp(total * opacity, 0.0, 1.0);
    vec3 blended = applyBlend(src.rgb, ink, blendMode);
    fragColor = vec4(mix(src.rgb, blended, a), max(src.a, a));
}
