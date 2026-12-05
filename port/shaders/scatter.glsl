












vec3 sRGBToLinear(vec3 c) {
    vec3 lo = c / 12.92;
    vec3 hi = pow((c + 0.055) / 1.055, vec3(2.4));
    return mix(lo, hi, step(0.04045, c));
}

vec3 linearTosRGB(vec3 c) {
    c = max(c, vec3(0.0));
    vec3 lo = c * 12.92;
    vec3 hi = 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055;
    return mix(lo, hi, step(0.0031308, c));
}


float luminance(vec3 col) { return dot(col, vec3(0.2126729, 0.7151522, 0.0721750)); }
float luma709(vec3 color) { return dot(color, vec3(0.2126, 0.7152, 0.0722)); }



vec3 linearToOklab(vec3 c) {
    vec3 l = vec3(
        0.4122214708 * c.r + 0.5363325363 * c.g + 0.0514459929 * c.b,
        0.2119034982 * c.r + 0.6806995451 * c.g + 0.1073969566 * c.b,
        0.0883024619 * c.r + 0.2817188376 * c.g + 0.6299787005 * c.b
    );
    vec3 lc = sign(l) * pow(abs(l), vec3(1.0 / 3.0));
    return vec3(
        0.2104542553 * lc.x + 0.7936177850 * lc.y - 0.0040720468 * lc.z,
        1.9779984951 * lc.x - 2.4285922050 * lc.y + 0.4505937099 * lc.z,
        0.0259040371 * lc.x + 0.7827717662 * lc.y - 0.8086757660 * lc.z
    );
}

vec3 oklabToLinear(vec3 lab) {
    vec3 lc = vec3(
        lab.x + 0.3963377774 * lab.y + 0.2158037573 * lab.z,
        lab.x - 0.1055613458 * lab.y - 0.0638541728 * lab.z,
        lab.x - 0.0894841775 * lab.y - 1.2914855480 * lab.z
    );
    vec3 l = lc * lc * lc;
    return vec3(
         4.0767416621 * l.x - 3.3077115913 * l.y + 0.2309699292 * l.z,
        -1.2684380046 * l.x + 2.6097574011 * l.y - 0.3413193965 * l.z,
        -0.0041960863 * l.x - 0.7034186147 * l.y + 1.7076147010 * l.z
    );
}




float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

float hash13(vec3 p3) {
    p3 = fract(p3 * 0.1031);
    p3 += dot(p3, p3.zyx + 31.32);
    return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
}

vec2 hash23(vec3 p3) {
    p3 = fract(p3 * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
}

vec3 hash33(vec3 p3) {
    p3 = fract(p3 * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yxz + 33.33);
    return fract((p3.xxy + p3.yxx) * p3.zyx);
}


float saturate(float x) { return clamp(x, 0.0, 1.0); }
vec2 saturate(vec2 x) { return clamp(x, vec2(0.0), vec2(1.0)); }
vec3 saturate(vec3 x) { return clamp(x, vec3(0.0), vec3(1.0)); }

float sqr(float x) { return x * x; }
vec2 sqr(vec2 x) { return x * x; }
vec3 sqr(vec3 x) { return x * x; }

float deg2rad(float d) { return d * (3.14159265359 / 180.0); }

mat2 rot2(float a) {
    float c = cos(a), s = sin(a);
    return mat2(c, -s, s, c);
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


uniform int shape;             // ui=option-slider, label="Shape", options=[Circle:0|Quad:1|Star:2|Crescent:3|Mix:4|Custom:5], value=0, desc=Mix picks a random built-in shape per sprite; Custom uses the sprite texture below
uniform int d_spriteTex;       // ui=texture, label="Sprite Texture", channel=2, default=folder-icon-macos.png, desc=PNG with alpha used when Shape is Custom
uniform float spriteSize;      // label="Size", value=0.52, min=0.05, max=10.0, step=0.01, desc=base sprite radius as % of the image, independent of density
uniform float minSize;         // label="Min Size", value=3.0, min=0.0, max=3.0, step=0.01, desc=size multiplier on the darkest source pixels
uniform float maxSize;         // label="Max Size", value=3.0, min=0.0, max=3.0, step=0.01, desc=size multiplier on the brightest source pixels
uniform float widthVariance;   // label="Width Variance", value=0.0, min=0.0, max=0.5, step=0.01
uniform float rotVariance;     // label="Rotation Variance", value=1.0, min=0.0, max=1.0, step=0.01

// @group Color
uniform int colorMode;         // ui=option-slider, label="Color", options=[Single:0|Original:1|Texture:2], value=2
uniform vec3 spriteColor;      // label="Sprite Color", ui=color, value=(1.0, 1.0, 1.0), desc=fill in Single mode; tints the custom sprite texture
uniform float shift;           // label="Color variation", value=1.0, min=0.0, max=1.0, step=0.01, desc=per-sprite sample offset (Original/Texture) or tone variation (Single)
uniform int blendMode;         // ui=option-slider, label="Mode", options=[Original:0|Multiply:1|Screen:2|Overlay:3|Soft light:4|Hidden:5], value=0, desc=Original composites over the image; Hidden replaces it with the background color
uniform vec3 bgColor;          // label="Background Color", ui=color, value=(0.0, 0.0, 0.0)

// @group Selection
uniform float coverage;        // label="Threshold", value=0.7, min=0.0, max=1.0, step=0.01, desc=threshold on the key-color match; closest hue/lightness fills first, 1 covers the whole grid
uniform vec3 keyColor;         // label="Key Color", ui=color, value=(1.0, 1.0, 1.0), desc=color key for the selection mask — matched on hue (X) and lightness (Y)

// @group Grid
uniform float density;         // label="Density", value=60.0, min=2.0, max=300.0, step=1.0, desc=square grid cells across the shorter image side
uniform float gridAngle;       // label="Grid Angle", value=0.0, min=-90.0, max=90.0, step=1.0
uniform float spread;          // label="Spread", value=1.0, min=0.0, max=1.0, step=0.01, desc=random position jitter within the cell
uniform float seed;            // label="Seed", value=0.0, min=0.0, max=100.0, step=1.0

// @group Mask
uniform float maskEnabled;     // label="Enable", value=0.0, min=0.0, max=1.0, step=1.0, ui=switch
uniform float invertMask;      // label="Invert", value=0.0, min=0.0, max=1.0, step=1.0, ui=switch
uniform vec2 maskXY;           // label="Center", value=(0.5, 0.5), min=0.0, max=1.0, step=0.01, pickable
uniform float maskSize;        // label="Size", value=0.5, min=0.0, max=2.0, step=0.01, desc=radius of the circular mask
uniform float maskSoftness;    // label="Softness", value=0.5, min=0.0, max=1.0, step=0.01, desc=sprites shrink toward the mask edge

// @group Drop Shadow
uniform float shadowOpacity;   // label="Opacity", value=0.0, min=0.0, max=1.0, step=0.01, desc=0 disables the shadow
uniform vec3 shadowColor;      // label="Shadow Color", ui=color, value=(0.0, 0.0, 0.0)
uniform float shadowAngle;     // label="Angle", value=-45.0, min=-180.0, max=180.0, step=1.0, desc=direction the shadow is cast (0 = right, 90 = down)
uniform float shadowDistance;  // label="Distance", value=0.15, min=0.0, max=1.0, step=0.01, desc=offset as % of the image
uniform float shadowSpread;    // label="Spread", value=0.0, min=0.0, max=1.0, step=0.01, desc=grows the shadow shape before blurring
uniform float shadowBlur;      // label="Blur", value=0.3, min=0.0, max=4.0, step=0.01, desc=softness as % of the image
uniform int shadowMode;        // ui=switcher, label="Draw per", options=[Element:0|Layer:1], value=0, desc=Per Sprite casts each shadow onto sprites below; Layer casts one shadow for the whole sprite layer

#define PI  3.14159265359
#define PI2 6.28318530718
#define SHAPE_COUNT 4.0
#define SHAPE_CUSTOM 5

float cellRnd(vec2 cellId, float salt) {
    return hash13(vec3(cellId, seed * 7.31 + salt));
}



float sdCircle(vec2 p) {
    return length(p) - 1.0;
}

float sdQuad(vec2 p) {
    vec2 d = abs(p) - 1.0;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}


float sdStar5(vec2 p) {
    const float rf = 0.5;
    const vec2 k1 = vec2(0.809016994, -0.587785252);
    const vec2 k2 = vec2(-k1.x, k1.y);
    p.x = abs(p.x);
    p -= 2.0 * max(dot(k1, p), 0.0) * k1;
    p -= 2.0 * max(dot(k2, p), 0.0) * k2;
    p.x = abs(p.x);
    p.y -= 1.0;
    vec2 ba = rf * vec2(-k1.y, k1.x) - vec2(0.0, 1.0);
    float h = clamp(dot(p, ba) / dot(ba, ba), 0.0, 1.0);
    return length(p - ba * h) * sign(p.y * ba.x - p.x * ba.y);
}


float sdCrescent(vec2 p) {
    const float d = 0.5, ra = 1.0, rb = 0.85;
    p.y = abs(p.y);
    float a = (ra * ra - rb * rb + d * d) / (2.0 * d);
    float b = sqrt(max(ra * ra - a * a, 0.0));
    if (d * (p.x * b - p.y * a) > d * d * max(b - p.y, 0.0))
        return length(p - vec2(a, b));
    return max(length(p) - ra, -(length(p - vec2(d, 0.0)) - rb));
}

float shapeDist(int s, vec2 p) {
    if (s == 1) return sdQuad(p);
    if (s == 2) return sdStar5(p);
    if (s == 3) return sdCrescent(p);
    return sdCircle(p);
}







float spriteDist(int s, vec2 local, vec2 rr) {
    vec2 q = local / rr;
    float d = shapeDist(s, q);
    const float e = 1e-3;
    vec2 g = vec2(shapeDist(s, q + vec2(e, 0.0)) - d,
                  shapeDist(s, q + vec2(0.0, e)) - d) / e;
    return d / max(length(g / rr), 1e-6);
}






float customSpriteLod(vec2 rr, float footprintPx, float texSize) {
    float srcPxPerTexel = 2.0 * rr.x / max(texSize, 1.0);
    return log2(max(footprintPx / max(srcPxPerTexel, 1e-4), 1.0));
}


vec4 sampleCustomSprite(vec2 local, vec2 rr, float lod) {
    vec2 uv = local / rr * 0.5 + 0.5;
    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) return vec4(0.0);
    return textureLod(iChannel2, uv, lod);
}






float customShadowAlpha(vec2 shLocal, vec2 rr, float blurPx, float lod) {
    float a = 2.0 * sampleCustomSprite(shLocal, rr, lod).a;
    if (blurPx > 0.25) {
        for (int i = 0; i < 8; i++) {
            float th = float(i) * (PI2 / 8.0);
            vec2 o = vec2(cos(th), sin(th)) * blurPx * 0.7;
            a += sampleCustomSprite(shLocal + o, rr, lod).a;
        }
        a /= 10.0;
    } else {
        a *= 0.5;
    }
    return saturate(a / max(1.0 - shadowSpread, 0.05));
}





float spatialMask(vec2 srcPx, vec2 srcRes, float minDim) {
    if (maskEnabled < 0.5) return 1.0;
    vec2 center = maskXY * srcRes;
    float d = distance(srcPx, center) / minDim;
    float soft = max(maskSoftness * maskSize, 1e-4);
    float mask = 1.0 - smoothstep(maskSize - soft, maskSize, d);
    return mix(mask, 1.0 - mask, invertMask);
}






float selectionMetric(vec3 lab, vec3 keyLab, float keyChroma, float keyHue) {
    float chroma = length(lab.yz);
    float hue = atan(lab.z, lab.y);
    float dHue = abs(mod(hue - keyHue + PI, PI2) - PI) / PI;
    float hueWeight = smoothstep(0.02, 0.12, min(chroma, keyChroma));
    return length(vec2(lab.x - keyLab.x, dHue * hueWeight * 0.5));
}

vec3 applyBlendMode(vec3 base, vec3 src, int mode) {
    if (mode == 1) return blendMultiply(base, src);
    if (mode == 2) return blendScreen(base, src);
    if (mode == 3) return blendOverlay(base, src);
    if (mode == 4) return blendSoftLight(base, src);
    return blendNormal(base, src);
}



vec3 sampleSrc(vec2 srcPx) {
    return texture(iChannel0, clamp(winBufUV(srcPx), vec2(0.0), vec2(1.0))).rgb;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec4 src = texture(iChannel0, fragCoord / iResolution.xy);

    
    
    vec2 srcRes = winSrcResolution();
    vec2 fragS = winSrcCoord(fragCoord);
    float minDim = min(srcRes.x, srcRes.y);

    
    
    float cellPx = minDim / max(density, 1.0);
    vec2 cellSize = vec2(cellPx);

    
    float basePx = spriteSize * 0.01 * minDim;

    
    float ga = deg2rad(gridAngle);
    mat2 toGrid = rot2(-ga);
    mat2 toImg = rot2(ga);
    vec2 c0 = 0.5 * srcRes;
    vec2 fragG = toGrid * (fragS - c0);

    
    
    float srcPerBuf = max(fwidth(fragG.x), fwidth(fragG.y));
    float aa = max(0.75 * srcPerBuf, 1e-4);

    bool shadowOn = shadowOpacity > 0.001;

    
    float shadowDistPx = shadowDistance * 0.01 * minDim;
    float shadowBlurPx = shadowBlur * 0.01 * minDim;
    float shadowSpreadPx = shadowSpread * basePx * 0.5;

    
    
    
    
    
    
    
    const float MAX_EXT = 8.0;
    float shadowReachPx = shadowOn ? shadowDistPx + shadowBlurPx + shadowSpreadPx : 0.0;
    float maxRadiusPx = basePx * max(maxSize, minSize);
    float capPx = (MAX_EXT + 0.5 - spread * 0.5) * cellPx;
    float fit = min(1.0, capPx / max(maxRadiusPx + shadowReachPx, 1e-4));
    basePx *= fit;
    shadowDistPx *= fit;
    shadowBlurPx *= fit;
    shadowSpreadPx *= fit;
    shadowReachPx *= fit;
    maxRadiusPx *= fit;

    
    
    float sa = deg2rad(shadowAngle);
    vec2 shOffG = shadowOn
        ? toGrid * (shadowDistPx * vec2(cos(sa), -sin(sa)))
        : vec2(0.0);
    vec3 shadowLin = sRGBToLinear(shadowColor);

    float reachCellsF = (maxRadiusPx + shadowReachPx) / cellPx + spread * 0.5;
    int ext = int(min(ceil(reachCellsF), MAX_EXT));

    
    
    vec2 customFit = vec2(1.0);
    float customTexSize = 1.0;
    if (shape == SHAPE_CUSTOM) {
        vec2 ts = vec2(textureSize(iChannel2, 0));
        float ta = ts.x / max(ts.y, 1.0);
        customFit = (ta >= 1.0) ? vec2(1.0, 1.0 / ta) : vec2(ta, 1.0);
        customTexSize = ts.x;
    }

    
    
    float covTh = mix(-0.001, 1.2, coverage);
    vec3 keyLab = linearToOklab(sRGBToLinear(keyColor));
    float keyChroma = length(keyLab.yz);
    float keyHue = atan(keyLab.z, keyLab.y);

    
    
    
    
    
    
    
    
    
    
    
    
    
    
    const float SQRT2 = 1.41421356;
    float shRing = shadowBlurPx > 0.25 ? 0.7 * shadowBlurPx : 0.0;
    float shadowT = shadowBlurPx + aa + shadowSpreadPx;
    float shOffLen = length(shOffG);
    float wLo = 1.0 - max(widthVariance, 0.0);
    float wHi = 1.0 - min(widthVariance, 0.0);
    float rrMaxPx = maxRadiusPx * wHi;
    float maxAspect = wLo > 1e-6 ? wHi / wLo : 1e30;
    float cellReach;
    if (shape == SHAPE_CUSTOM) {
        float boxR = rrMaxPx * length(customFit);
        cellReach = shadowOn ? max(boxR, boxR + SQRT2 * shadowSpreadPx + shRing + shOffLen) : boxR;
    } else {
        float shapeR = (shape == 1 || shape == 4) ? SQRT2 : 1.0;
        float spriteR = shapeR * rrMaxPx + SQRT2 * aa * maxAspect;
        cellReach = shadowOn ? max(spriteR, shapeR * rrMaxPx + SQRT2 * shadowT * maxAspect + shOffLen) : spriteR;
    }
    cellReach = cellReach * 1.001 + 1.0;
    float cellReach2 = cellReach * cellReach;

    
    
    
    
    
    
    vec3 acc = vec3(0.0);
    float accA = 0.0;
    float layerShadowA = 0.0;

    const int MAX_HIT = 8;
    vec3 hitRgb[8];
    float hitA[8];
    float hitSm[8];
    float hitDepth[8];
    int hitCount = 0;

    vec2 baseCell = floor(fragG / cellSize);

    for (int oy = -ext; oy <= ext; oy++) {
        for (int ox = -ext; ox <= ext; ox++) {
            vec2 cellId = baseCell + vec2(float(ox), float(oy));

            vec2 jitter = (hash23(vec3(cellId, seed + 91.7)) - 0.5) * spread;
            vec2 homeCenterG = (cellId + 0.5) * cellSize;
            vec2 centerG = homeCenterG + jitter * cellSize;
            vec2 toFragG = fragG - centerG;
            if (dot(toFragG, toFragG) > cellReach2) continue;
            vec2 centerPx = toImg * centerG + c0;
            vec2 centerUV = centerPx / srcRes;

            if (centerUV.x < 0.0 || centerUV.x > 1.0 || centerUV.y < 0.0 || centerUV.y > 1.0) continue;

            vec3 sampleSrgb = sampleSrc(centerPx);
            vec3 sampleLin = sRGBToLinear(sampleSrgb);
            vec3 lab = linearToOklab(sampleLin);
            float metric = selectionMetric(lab, keyLab, keyChroma, keyHue);

            
            
            if (metric > covTh) continue;

            
            
            float maskV = spatialMask(centerPx, srcRes, minDim);
            if (maskV <= 0.001) continue;

            int cellShape = (shape == 4)
                ? int(min(floor(cellRnd(cellId, 5.3) * SHAPE_COUNT), SHAPE_COUNT - 1.0))
                : shape;

            
            
            
            float sizeMul = mix(minSize, maxSize, saturate(lab.x));
            float r = basePx * sizeMul * maskV;
            if (r <= 1e-4) continue;
            float widthRand = 1.0 - widthVariance * cellRnd(cellId, 7.7);
            vec2 rr = vec2(max(r * widthRand, 1e-4), r);
            if (cellShape == SHAPE_CUSTOM) rr *= customFit;

            
            float spriteReach, shadowReach;
            if (cellShape == SHAPE_CUSTOM) {
                spriteReach = length(rr);
                shadowReach = length(rr + shadowSpreadPx) + shRing;
            } else {
                float rrMax = max(rr.x, rr.y);
                float aspect = rrMax / min(rr.x, rr.y);
                float shapeR = cellShape == 1 ? SQRT2 : 1.0;
                spriteReach = shapeR * rrMax + SQRT2 * aa * aspect;
                shadowReach = shapeR * rrMax + SQRT2 * shadowT * aspect;
            }
            spriteReach = spriteReach * 1.001 + 1.0;
            shadowReach = shadowReach * 1.001 + 1.0;
            bool spriteNear = dot(toFragG, toFragG) <= spriteReach * spriteReach;
            vec2 toShadowG = toFragG - shOffG;
            bool shadowNear = shadowOn && dot(toShadowG, toShadowG) <= shadowReach * shadowReach;
            if (!spriteNear && !shadowNear) continue;

            float ang = (cellRnd(cellId, 12.9) - 0.5) * PI2 * rotVariance;
            mat2 spriteRot = rot2(ang);
            vec2 local = spriteRot * (fragG - centerG);

            float m = 0.0;
            vec3 customRgb = vec3(1.0);
            if (!spriteNear) {
                
            } else if (cellShape == SHAPE_CUSTOM) {
                vec4 tex = sampleCustomSprite(local, rr, customSpriteLod(rr, srcPerBuf, customTexSize));
                m = tex.a;
                customRgb = tex.rgb;
            } else {
                m = 1.0 - smoothstep(-aa, aa, spriteDist(cellShape, local, rr));
            }

            float sm = 0.0;
            if (shadowNear) {
                
                
                vec2 shLocal = spriteRot * (fragG - centerG - shOffG);
                if (cellShape == SHAPE_CUSTOM) {
                    
                    
                    vec2 rrSh = rr + shadowSpreadPx;
                    float shLod = customSpriteLod(rrSh, srcPerBuf + shadowBlurPx * 0.35, customTexSize);
                    float a = customShadowAlpha(shLocal, rrSh, shadowBlurPx, shLod);
                    sm = a * shadowOpacity;
                } else {
                    float sd = spriteDist(cellShape, shLocal, rr) - shadowSpreadPx;
                    sm = (1.0 - smoothstep(-shadowBlurPx - aa, shadowBlurPx + aa, sd)) * shadowOpacity;
                }
            }

            if (m <= 0.001 && sm <= 0.001) continue;

            
            
            if (sm > 0.001 && shadowMode == 1) {
                layerShadowA += (1.0 - layerShadowA) * sm;
            }
            if (m <= 0.001 && shadowMode == 1) continue;

            
            vec2 shiftPx = (hash23(vec3(cellId, seed + 31.3)) - 0.5) * 4.0 * shift * cellSize;

            vec3 fillLin = vec3(0.0);
            if (m > 0.001) {
                if (colorMode == 0) {
                    
                    vec3 lab = linearToOklab(sRGBToLinear(spriteColor));
                    lab.x = clamp(lab.x + (cellRnd(cellId, 47.1) - 0.5) * shift * 0.5, 0.0, 1.0);
                    lab.yz = rot2((cellRnd(cellId, 63.7) - 0.5) * shift * 2.0) * lab.yz;
                    fillLin = max(oklabToLinear(lab), 0.0);
                    
                    
                    if (cellShape == SHAPE_CUSTOM) fillLin *= sRGBToLinear(customRgb);
                } else if (colorMode == 2) {
                    
                    
                    vec2 homeCenterPx = toImg * homeCenterG + c0;
                    fillLin = sRGBToLinear(sampleSrc(homeCenterPx + toImg * local + shiftPx));
                } else {
                    fillLin = sRGBToLinear(sampleSrc(centerPx + shiftPx));
                }
            }

            
            
            float depth = cellRnd(cellId, 19.3);
            float smStore = (shadowMode == 0) ? sm : 0.0;

            if (hitCount < MAX_HIT) {
                hitRgb[hitCount] = fillLin;
                hitA[hitCount] = m;
                hitSm[hitCount] = smStore;
                hitDepth[hitCount] = depth;
                for (int i = MAX_HIT - 1; i > 0; i--) {
                    if (i > hitCount) continue;
                    if (hitDepth[i] <= hitDepth[i - 1]) break;
                    vec3 tRgb = hitRgb[i]; hitRgb[i] = hitRgb[i - 1]; hitRgb[i - 1] = tRgb;
                    float tA = hitA[i]; hitA[i] = hitA[i - 1]; hitA[i - 1] = tA;
                    float tS = hitSm[i]; hitSm[i] = hitSm[i - 1]; hitSm[i - 1] = tS;
                    float tD = hitDepth[i]; hitDepth[i] = hitDepth[i - 1]; hitDepth[i - 1] = tD;
                }
                hitCount++;
            } else if (depth > hitDepth[MAX_HIT - 1]) {
                hitRgb[MAX_HIT - 1] = fillLin;
                hitA[MAX_HIT - 1] = m;
                hitSm[MAX_HIT - 1] = smStore;
                hitDepth[MAX_HIT - 1] = depth;
                for (int i = MAX_HIT - 1; i > 0; i--) {
                    if (hitDepth[i] <= hitDepth[i - 1]) break;
                    vec3 tRgb = hitRgb[i]; hitRgb[i] = hitRgb[i - 1]; hitRgb[i - 1] = tRgb;
                    float tA = hitA[i]; hitA[i] = hitA[i - 1]; hitA[i - 1] = tA;
                    float tS = hitSm[i]; hitSm[i] = hitSm[i - 1]; hitSm[i - 1] = tS;
                    float tD = hitDepth[i]; hitDepth[i] = hitDepth[i - 1]; hitDepth[i - 1] = tD;
                }
            }
        }
    }

    for (int i = 0; i < MAX_HIT; i++) {
        if (i >= hitCount) break;
        float m = hitA[i];
        float sm = hitSm[i];
        acc += (1.0 - accA) * m * hitRgb[i];
        accA += (1.0 - accA) * m;
        if (sm > 0.001) {
            acc += (1.0 - accA) * sm * shadowLin;
            accA += (1.0 - accA) * sm;
        }
    }

    if (shadowOn && shadowMode == 1) {
        acc += (1.0 - accA) * layerShadowA * shadowLin;
        accA += (1.0 - accA) * layerShadowA;
    }

    if (blendMode == 5) {
        
        vec3 outLin = acc + (1.0 - accA) * sRGBToLinear(bgColor);
        fragColor = vec4(linearTosRGB(outLin), src.a);
        return;
    }

    
    
    vec3 spriteSrgb = linearTosRGB(acc / max(accA, 1e-4));
    vec3 blended = applyBlendMode(src.rgb, spriteSrgb, blendMode);
    fragColor = vec4(mix(src.rgb, blended, accA), src.a);
}
