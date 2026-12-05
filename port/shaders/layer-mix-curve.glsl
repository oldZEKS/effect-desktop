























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


uniform int d_texture;          // ui=texture, label="Texture", channel=2, default=paint-chips-texture-tile.jpg
uniform int fit; // ui=switcher, label=Fit type, options=[Fill:0|Stretch:1|Tile:2], value=0
uniform int blendMode;           // ui=dropdown, label="Blend mode", options=[Normal:0|Multiply:1|Screen:2|Overlay:3|Soft light:4|Hard light:5|Color dodge:6|Hard mix:7], value=1
uniform float opacity;           // value=1.0, min=0.0, max=1.0, step=0.01, desc=layer opacity

// @group Edit
uniform float textureScale;   // label=scale, value=1.0, min=0.1, max=5.0, step=0.01, desc=zoom (Fill) or tile repetitions (Tile)
uniform float textureRotation;   // label=rotation, value=0, min=-180, max=180, step=1, unit=deg, random=0
uniform float d_texture_curve;   // ui=curve, channel=3, label="RGB curve"

// @group Blend
uniform int blendChannel;        // ui=dropdown, label="Channel", options=[Gray:0|Red:1|Green:2|Blue:3], value=0
uniform float d_current_curve;   // ui=ramp-curve, channel=5, label="This layer"
uniform float d_underlying_curve; // ui=ramp-curve, channel=6, label="Underlying layer"

// @group Key
uniform int keyEnabled;          // ui=switch, label=Key, value=0, off=0, on=1, random=0, desc=cut the key color out of the texture so the image shows through
uniform vec3 keyColor;           // ui=color, label=key color, value=(0.0, 0.78, 0.27), random=0
uniform float keyTolerance;      // label=tolerance, value=0.05, min=0.0, max=1.0, step=0.01, random=0
uniform float keySoftness;       // label=softness, value=0.1, min=0.0, max=0.5, step=0.01, random=0
uniform float keyDespill;        // label=despill, value=1.0, min=0.0, max=1.0, step=0.01, random=0, desc=removes the key color's tint from the remaining texture

// @group Matte
uniform int matteSource;         // ui=dropdown, label="Matte", options=[None:0|Alpha:1|Luma:2], value=0, random=0, desc=multiplies the image alpha by the texture; outside the texture is transparent
uniform int invertMatte;         // ui=switch, label=Invert matte, value=0, off=0, on=1, random=0



vec2 transformCanvasUV(vec2 uv) {
    float aspect = winSrcAspect();
    float a = radians(textureRotation);
    vec2 p = (uv - 0.5) * vec2(aspect, 1.0);
    p = mat2(cos(a), sin(a), -sin(a), cos(a)) * p;
    return p / vec2(aspect, 1.0) + 0.5;
}

vec2 calculateTextureUV(vec2 uv, int mode, float scale) {
    if (mode == 0) {
        float canvasAspect = winSrcAspect();
        vec2 texSize = vec2(textureSize(iChannel2, 0));
        float textureAspect = texSize.x / texSize.y;

        vec2 adjustedUV = uv;
        if (canvasAspect > textureAspect) {
            float heightScale = canvasAspect / textureAspect;
            adjustedUV.y = (uv.y - 0.5) / heightScale + 0.5;
        } else {
            float widthScale = textureAspect / canvasAspect;
            adjustedUV.x = (uv.x - 0.5) / widthScale + 0.5;
        }

        vec2 scaledUV = (adjustedUV - 0.5) / scale + 0.5;
        return scaledUV;
    } else if (mode == 1) {
        return uv;
    } else {
        float canvasAspect = winSrcAspect();
        vec2 texSize = vec2(textureSize(iChannel2, 0));
        float textureAspect = texSize.x / texSize.y;

        vec2 adjustedUV = uv;
        if (canvasAspect > textureAspect) {
            adjustedUV.x = uv.x * (canvasAspect / textureAspect);
        } else {
            adjustedUV.y = uv.y * (textureAspect / canvasAspect);
        }

        vec2 tiledUV = adjustedUV * scale;
        return tiledUV;
    }
}

ivec2 wrapTexelCoord(vec2 coord, vec2 size) {
    return ivec2(mod(coord, size));
}

vec4 sampleTiledTexture(sampler2D tex, vec2 uv) {
    vec2 texSize = vec2(textureSize(tex, 0));
    vec2 texelPos = fract(uv) * texSize - 0.5;

    vec2 base = floor(texelPos);
    vec2 f = fract(texelPos);

    ivec2 p00 = wrapTexelCoord(base, texSize);
    ivec2 p10 = wrapTexelCoord(base + vec2(1.0, 0.0), texSize);
    ivec2 p01 = wrapTexelCoord(base + vec2(0.0, 1.0), texSize);
    ivec2 p11 = wrapTexelCoord(base + vec2(1.0, 1.0), texSize);

    vec4 c00 = texelFetch(tex, p00, 0);
    vec4 c10 = texelFetch(tex, p10, 0);
    vec4 c01 = texelFetch(tex, p01, 0);
    vec4 c11 = texelFetch(tex, p11, 0);

    vec4 cx0 = mix(c00, c10, f.x);
    vec4 cx1 = mix(c01, c11, f.x);
    return mix(cx0, cx1, f.y);
}


float textureCoverage(vec2 uv) {
    vec2 aa = max(fwidth(uv), vec2(1e-6));
    vec2 inside = clamp(min(uv, 1.0 - uv) / aa + 0.5, 0.0, 1.0);
    return inside.x * inside.y;
}

float getChannelValue(vec4 color, int channel) {
    if (channel == 0) return dot(color.rgb, vec3(0.299, 0.587, 0.114));
    if (channel == 1) return color.r;
    if (channel == 2) return color.g;
    return color.b;
}



float sampleRampLut(sampler2D lut, float v) {
    float w = float(textureSize(lut, 0).x);
    float u = (clamp(v, 0.0, 1.0) * (w - 1.0) + 0.5) / w;
    return texture(lut, vec2(u, 0.5)).a;
}

float calculateBlendMask(vec4 currentColor, vec4 underlyingColor, int channel) {
    float currentMask = sampleRampLut(iChannel5, getChannelValue(currentColor, channel));
    float underlyingMask = sampleRampLut(iChannel6, getChannelValue(underlyingColor, channel));
    return currentMask * underlyingMask;
}





float calculateMatte(vec4 layerColor, float coverage, int source, bool invert) {
    if (source == 0) return 1.0;
    float v = (source == 1) ? layerColor.a : getChannelValue(layerColor, 0) * layerColor.a;
    v *= step(0.5, coverage);
    return invert ? 1.0 - v : v;
}

vec3 rgbToYCbCr(vec3 c) {
    float y = dot(c, vec3(0.299, 0.587, 0.114));
    return vec3(y, (c.b - y) * 0.564, (c.r - y) * 0.713);
}

vec3 yCbCrToRgb(vec3 c) {
    float r = c.x + c.z / 0.713;
    float b = c.x + c.y / 0.564;
    return vec3(r, (c.x - 0.299 * r - 0.114 * b) / 0.587, b);
}

struct KeyResult {
    vec3 rgb;     
    float matte;  
};




KeyResult applyKey(vec3 rgb) {
    vec3 k = rgbToYCbCr(keyColor);
    vec3 c = rgbToYCbCr(rgb);
    float keyChroma = length(k.yz);
    float lumaWeight = mix(1.0, 0.15, clamp(keyChroma / 0.1, 0.0, 1.0));

    float d = length(vec3((c.x - k.x) * lumaWeight, c.yz - k.yz));
    float matte = smoothstep(keyTolerance, keyTolerance + max(keySoftness, 1e-3), d);

    if (keyChroma > 1e-3) {
        vec2 dir = k.yz / keyChroma;
        c.yz -= dir * max(dot(c.yz, dir), 0.0) * keyDespill;
    }
    return KeyResult(clamp(yCbCrToRgb(c), 0.0, 1.0), matte);
}

float sampleTextureCurve(float v) {
    return texture(iChannel3, vec2(clamp(v, 0.0, 1.0), 0.5)).a;
}


vec3 applyTextureCurve(vec3 c) {
    if (d_texture_curve > 0.5) return c;
    return vec3(sampleTextureCurve(c.r), sampleTextureCurve(c.g), sampleTextureCurve(c.b));
}

vec4 unpremultiply(vec4 c) {
    return c.a > 1e-6 ? vec4(c.rgb / c.a, c.a) : vec4(0.0);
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
    if (mode == 2) return blendScreen(base, blend);
    if (mode == 3) return blendOverlay(base, blend);
    if (mode == 4) return blendSoftLight(base, blend);
    if (mode == 5) return blendHardLight(base, blend);
    if (mode == 6) return blendColorDodge(base, blend);
    if (mode == 7) return blendHardMix(base, blend);
    return blendNormal(base, blend);
}



vec4 compositeBlend(vec4 base, vec4 tex, float coverage) {
    vec3 texRgb = tex.rgb;
    float keyMatte = 1.0;
    if (keyEnabled == 1) {
        KeyResult key = applyKey(tex.rgb);
        texRgb = key.rgb;
        keyMatte = key.matte;
    }
    texRgb = applyTextureCurve(texRgb);
    vec4 layerColor = vec4(texRgb, tex.a);

    float blendMask = calculateBlendMask(layerColor, base, blendChannel);
    
    
    
    float layerA = (matteSource == 0) ? tex.a : 1.0;
    float layerCoverage = (matteSource == 0) ? coverage : step(0.5, coverage);
    float srcA = opacity * layerA * keyMatte * blendMask * layerCoverage;

    vec3 blended = applyBlendMode(base.rgb, texRgb, blendMode);
    vec3 srcColor = mix(texRgb, blended, base.a);

    vec4 outPremul = vec4(srcA * srcColor + (1.0 - srcA) * base.a * base.rgb,
                          srcA + base.a * (1.0 - srcA));
    outPremul *= calculateMatte(layerColor, coverage, matteSource, invertMatte == 1);
    return unpremultiply(outPremul);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = winSrcUV(fragCoord);
    vec4 baseColor = texture(iChannel0, winBufUV(uv * winSrcResolution()));

    vec2 textureUV = calculateTextureUV(transformCanvasUV(uv), fit, textureScale);
    float coverage = (fit == 2) ? 1.0 : textureCoverage(textureUV);
    vec4 layerColor = (fit == 2)
        ? sampleTiledTexture(iChannel2, textureUV)
        : texture(iChannel2, clamp(textureUV, 0.0, 1.0));

    fragColor = compositeBlend(baseColor, layerColor, coverage);
}
