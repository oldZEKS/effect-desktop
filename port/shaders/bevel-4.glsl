


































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


precision highp float;
precision highp sampler2D;

const int MAX_RANGE = 1024;     
const float RANGE_MARGIN = 8.0; 

const float PI = 3.14159265359;

const float ATLAS_SIZE_PX = 864.0;
const float TILE_SIZE_PX = 128.0;
const float TILE_PADDING_PX = 8.0;
const float TILE_INSET_PX = 2.0;
const float TILE_COLUMNS = 6.0; 
const int TILE_COUNT = 36;



const int SDF_SMOOTH_PX = 2;    
const int NORMAL_STENCIL_PX = 2; 



uniform float bevelWidth;    // label=size, value=40.0, min=1.0, max=1000.0, step=1.0, unit=px, hidden, desc=bevel width in pixels

uniform float bevelHeight;   // label=depth, value=4.0, min=0.0, max=4.0, step=0.05, desc=bevel slope multiplier

uniform int direction;       // label=direction, value=2, ui=switcher, options=[Inner:0|Outer:1|Both:2], desc=where the slope sits relative to the mask edge; use invert mask for dark subjects



uniform float profilePreset; // label=profile, value=0.0, ui=option-slider, options=[Round:0|Linear:1|Smooth:2|Cove:3|Ridge:4|Dome:5|Bulge:6|Scoop:7|Silk:8|Cone:9|Shelf:10|Bump:11|Rings:12|Steps:13|Ripple:14|Waves:15|Teeth:16|Scales:17|Flat:18], desc=preset bevel cross-section; fractional values morph between presets
uniform float processRes;   // label=resolution, value=4096.0, min=256.0, max=4096.0, step=32.0, hidden, random=0

//@group Surface
uniform int matcapIndex;     // label=material, value=2, min=0, max=35, step=1, desc=matcap atlas tile index
uniform vec2 lightDirection; // label=light direction, value=(0.0,0.0), min=-180.0,-90.0, max=180.0,90.0, step=1.0,1.0, unit=deg, desc=matcap rotation (yaw, pitch)

uniform int mode;            // label=blend mode, value=0, ui=option-slider, options=[Normal:0|Multiply:1|Screen:2|Overlay:3|Soft light:4|Hard light:5|Vivid light:6|Linear light:7|Color dodge:8|Color burn:9|Lighten:10|Darken:11|Emboss:12], desc=normal and blend modes composite the matcap surface; emboss adds highlights/shadows over the original, random=0
uniform float amount;        // label=opacity, value=1.0, min=0.0, max=1.0, step=0.01, desc=opacity of the bevel shading



uniform float interiorMix;   // label=inner fill, value=1.0, min=0.0, max=1.0, step=0.01, desc=fill the flat plateau past the bevel with the material (or the whole band when profile is Flat); 0 restores the original (non-emboss modes)

uniform float exteriorMix;   // label=outer fill, value=0.0, min=0.0, max=1.0, step=0.01, desc=fill the flat surface before the bevel with the material; 0 keeps the original (non-emboss modes), random=0



float pxStep() {
    return max(1.0, max(iResolution.x, iResolution.y) / processRes);
}

float activeRangePx() {
    return clamp(bevelWidth + RANGE_MARGIN, 1.0, float(MAX_RANGE) * pxStep());
}

ivec2 clampCoord(ivec2 p) {
    return clamp(p, ivec2(0), textureSize(iChannel0, 0) - 1);
}





float sdfAt(ivec2 p) {
    vec4 t = texelFetch(iChannel0, clampCoord(p), 0);
    return ((t.r + t.g / 255.0) * 2.0 - 1.0) * activeRangePx();
}


float smoothSdfAt(ivec2 p) {
    const int r = SDF_SMOOTH_PX;
    float d = sdfAt(p) * 0.25;
    d += sdfAt(p + ivec2(r, 0)) * 0.125;
    d += sdfAt(p - ivec2(r, 0)) * 0.125;
    d += sdfAt(p + ivec2(0, r)) * 0.125;
    d += sdfAt(p - ivec2(0, r)) * 0.125;
    d += sdfAt(p + ivec2(r, r)) * 0.0625;
    d += sdfAt(p + ivec2(-r, r)) * 0.0625;
    d += sdfAt(p + ivec2(r, -r)) * 0.0625;
    d += sdfAt(p - ivec2(r, r)) * 0.0625;
    return d;
}

mat3 rotationMatrixY(float a) {
    float c = cos(a), s = sin(a);
    return mat3(c, 0.0, s, 0.0, 1.0, 0.0, -s, 0.0, c);
}

mat3 rotationMatrixX(float a) {
    float c = cos(a), s = sin(a);
    return mat3(1.0, 0.0, 0.0, 0.0, c, -s, 0.0, s, c);
}

mat3 lightRotation() {
    float yaw = radians(lightDirection.x);
    float pitch = -radians(lightDirection.y);
    return rotationMatrixY(yaw) * rotationMatrixX(pitch);
}



vec2 matcapUVFromNormal(vec3 n) {
    n.z = abs(n.z);
    n = normalize(n);
    return clamp(n.xy * 0.5 + 0.5, vec2(0.002), vec2(0.998));
}



vec3 sampleMatcapAtlas(vec2 uv) {
    const float stridePx = TILE_SIZE_PX + 2.0 * TILE_PADDING_PX;
    int idx = clamp(matcapIndex, 0, TILE_COUNT - 1);
    float col = mod(float(idx), TILE_COLUMNS);
    float row = floor(float(idx) / TILE_COLUMNS);

    vec2 tileOriginPx = TILE_PADDING_PX + vec2(col, row) * stridePx;
    vec2 tileStartUV = (tileOriginPx + TILE_INSET_PX) / ATLAS_SIZE_PX;
    vec2 tileSizeUV = vec2(TILE_SIZE_PX - 2.0 * TILE_INSET_PX) / ATLAS_SIZE_PX;

    return texture(iChannel5, tileStartUV + uv * tileSizeUV).rgb;
}

























const float SHAPE_CELL_PX = 40.0;

float cellCount() {
    return max(1.0, floor(bevelWidth / SHAPE_CELL_PX + 0.5));
}



float cellT(float t) {
    float cells = cellCount();
    return fract(min(t * cells, cells - 1e-4));
}























float presetSlopeAt(float idx, float t) {
    if (idx < 0.5)  return 2.0 * (1.0 - t);
    if (idx < 1.5)  return 1.0;
    if (idx < 2.5)  return 6.0 * t * (1.0 - t);
    if (idx < 3.5)  return 2.0 * t;
    if (idx < 4.5)  return PI * cos(PI * t);
    if (idx < 5.5)  return 0.5 * PI * cos(0.5 * PI * t);
    if (idx < 6.5)  return 3.0 * (1.0 - t) * (1.0 - t);
    if (idx < 7.5)  return 3.0 * t * t;
    if (idx < 8.5)  return 30.0 * t * t * (1.0 - t) * (1.0 - t);
    if (idx < 9.5)  return t < 0.5 ? 2.0 : -2.0;
    if (idx < 10.5) return t < 0.5 ? 4.0 * (1.0 - 2.0 * t) : 0.0;
    if (idx < 11.5) return PI * sin(2.0 * PI * t);
    if (idx < 12.5) return 2.0 * PI * sin(4.0 * PI * t);
    if (idx < 13.5) return 1.0 - cos(6.0 * PI * t);
    if (idx < 14.5) return 1.0 + 0.4 * PI * cos(4.0 * PI * t);
    if (idx < 15.5) { float u = cellT(t); return PI * cos(PI * u); }
    if (idx < 16.5) { float u = cellT(t); return u < 0.5 ? 2.0 : -2.0; }
    if (idx < 17.5) { float u = cellT(t); return 2.0 * (1.0 - u); }
    return 0.0; 
}





















float presetCoverAt(float idx, float t) {
    if (idx < 0.5)  return 1.0 - (1.0 - t) * (1.0 - t);
    if (idx < 1.5)  return t;
    if (idx < 2.5)  return t * t * (3.0 - 2.0 * t);
    if (idx < 3.5)  return t * t;
    if (idx < 4.5)  return t < 0.5 ? sin(PI * t) : 1.0;  
    if (idx < 5.5)  return sin(0.5 * PI * t);
    if (idx < 6.5)  { float s = 1.0 - t; return 1.0 - s * s * s; }
    if (idx < 7.5)  return t * t * t;
    if (idx < 8.5)  return t * t * t * (t * (6.0 * t - 15.0) + 10.0);
    if (idx < 9.5)  return min(2.0 * t, 1.0);            
    if (idx < 10.5) { float s = 1.0 - 2.0 * t; return t < 0.5 ? 1.0 - s * s : 1.0; }
    if (idx < 11.5) return t < 0.5 ? 0.5 * (1.0 - cos(2.0 * PI * t)) : 1.0;   
    if (idx < 12.5) return t < 0.25 ? 0.5 * (1.0 - cos(4.0 * PI * t)) : 1.0;  
    if (idx < 13.5) return t - sin(6.0 * PI * t) / (6.0 * PI);
    if (idx < 14.5) return clamp(t + 0.1 * sin(4.0 * PI * t), 0.0, 1.0);
    
    
    if (idx < 15.5) { float u = t * cellCount(); return u < 0.5 ? sin(PI * u) : 1.0; }
    if (idx < 16.5) { float u = t * cellCount(); return min(2.0 * u, 1.0); }
    if (idx < 17.5) { float u = min(t * cellCount(), 1.0); float s = 1.0 - u; return 1.0 - s * s; }
    return 0.0; 
}



float presetSlope(float t) {
    float x = clamp(profilePreset, 0.0, 18.0);
    float i = floor(x);
    float f = x - i;
    float s = presetSlopeAt(i, t);
    if (f < 1e-4) return s;
    return mix(s, presetSlopeAt(i + 1.0, t), f);
}

float presetCover(float t) {
    float x = clamp(profilePreset, 0.0, 18.0);
    float i = floor(x);
    float f = x - i;
    float h = presetCoverAt(i, t);
    if (f < 1e-4) return h;
    return mix(h, presetCoverAt(i + 1.0, t), f);
}



float profileSlope(float t) {
    return presetSlope(clamp(t, 0.0, 1.0));
}



float profileWidth() {
    return max(1.0, bevelWidth);
}



float profileShift() {
    float w = profileWidth();
    return direction == 1 ? w : (direction == 2 ? w * 0.5 : 0.0);
}




















float profileSlopeFiltered(float dS) {
    float w = profileWidth();
    float s = profileSlope((dS - 0.375) / w);
    s += profileSlope((dS - 0.125) / w);
    s += profileSlope((dS + 0.125) / w);
    s += profileSlope((dS + 0.375) / w);
    return s * 0.25;
}

vec3 applyBlend(vec3 base, vec3 src) {
    if (mode == 1)  return blendMultiply(base, src);
    if (mode == 2)  return blendScreen(base, src);
    if (mode == 3)  return blendOverlay(base, src);
    if (mode == 4)  return blendSoftLight(base, src);
    if (mode == 5)  return blendHardLight(base, src);
    if (mode == 6)  return blendVividLight(base, src);
    if (mode == 7)  return blendLinearLight(base, src);
    if (mode == 8)  return blendColorDodge(base, src);
    if (mode == 9)  return blendColorBurn(base, src);
    if (mode == 10) return blendLighten(base, src);
    if (mode == 11) return blendDarken(base, src);
    return blendNormal(base, src); 
}



float hashDither(ivec2 p) {
    return fract(sin(dot(vec2(p), vec2(127.1, 311.7))) * 43758.5453123) - 0.5;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    ivec2 p = ivec2(fragCoord);

    float activeRange = activeRangePx();
    float width = profileWidth();

    
    
    float shift = profileShift();

    vec4 src = texture(iChannel7, uv);

    
    
    
    
    
    float dC = clamp(smoothSdfAt(p), -activeRange, activeRange);
    float dS = dC + shift;
    float flatMargin = float(SDF_SMOOTH_PX + NORMAL_STENCIL_PX) + pxStep();
    bool flatBase = dS < -flatMargin;
    bool flatPlateau = dS > width + flatMargin;
    bool isFlat = flatBase || flatPlateau;

    
    
    
    if (isFlat && (mode == 12 || (flatBase && exteriorMix <= 0.0))) {
        fragColor = src;
        return;
    }

    mat3 rot = lightRotation();
    vec3 flatNormal = rot * vec3(0.0, 0.0, 1.0);

    float t = clamp(dS / width, 0.0, 1.0);
    vec2 heightGrad = vec2(0.0); 

    if (!isFlat) {
        
        
        const int g = NORMAL_STENCIL_PX;
        float dXp = clamp(smoothSdfAt(p + ivec2(g, 0)), -activeRange, activeRange);
        float dXm = clamp(smoothSdfAt(p - ivec2(g, 0)), -activeRange, activeRange);
        float dYp = clamp(smoothSdfAt(p + ivec2(0, g)), -activeRange, activeRange);
        float dYm = clamp(smoothSdfAt(p - ivec2(0, g)), -activeRange, activeRange);
        float dPP = clamp(smoothSdfAt(p + ivec2(g, g)), -activeRange, activeRange);
        float dMP = clamp(smoothSdfAt(p + ivec2(-g, g)), -activeRange, activeRange);
        float dPM = clamp(smoothSdfAt(p + ivec2(g, -g)), -activeRange, activeRange);
        float dMM = clamp(smoothSdfAt(p - ivec2(g, g)), -activeRange, activeRange);

        
        
        
        
        vec2 sdfGrad = vec2(
            (dPM + 2.0 * dXp + dPP) - (dMM + 2.0 * dXm + dMP),
            (dMP + 2.0 * dYp + dPP) - (dMM + 2.0 * dYm + dPM)
        ) / (8.0 * float(NORMAL_STENCIL_PX));

        
        
        float slope = profileSlopeFiltered(dS);
        slope *= smoothstep(-1.5, 1.5, dS);           
        slope *= 1.0 - smoothstep(0.92, 1.0, t);      

        heightGrad = slope * sdfGrad; 
    }

    
    vec2 relief = heightGrad * bevelHeight;
    vec3 normal = normalize(rot * normalize(vec3(-relief, 1.0)));

    vec2 matcapUV = matcapUVFromNormal(normal);
    
    float band = smoothstep(-1.5, 1.5, dS);
    
    float outsideShape = 1.0 - smoothstep(-1.5, 1.5, dC);
    vec3 col;
    float alpha = src.a;

    if (mode == 12) {
        vec3 m = sampleMatcapAtlas(matcapUV);
        vec3 m0 = sampleMatcapAtlas(matcapUVFromNormal(flatNormal));

        
        
        
        
        
        
        
        vec3 shadow = clamp((m0 - m) * amount, 0.0, 1.0);
        vec3 highlight = clamp((m - m0) * amount, 0.0, 1.0);

        col = src.rgb * (1.0 - shadow);
        col += (1.0 - col) * highlight;

        
        
        
        
        
        if (direction != 0) {
            alpha = max(alpha, band * outsideShape * clamp(amount, 0.0, 1.0));
        }
    } else {
        vec3 surface = applyBlend(src.rgb, sampleMatcapAtlas(matcapUV));
        
        
        
        
        
        
        
        
        
        
        
        
        
        float interior = smoothstep(width - 1.5, width + 1.5, dS);
        float bevelCover = band * (1.0 - interior);
        
        
        
        
        
        
        
        
        
        
        float lift = clamp(presetCover(t), 0.0, 1.0);
        float liftEdge = clamp(lift * width / (3.0 * max(abs(profileSlope(t)), 1e-3)), 0.0, 1.0);
        float bandCover = bevelCover * mix(1.0, liftEdge, outsideShape);
        
        
        float flatFill = clamp(1.0 - abs(profilePreset - 18.0), 0.0, 1.0);
        
        
        float exteriorCover = (1.0 - band) + bevelCover * (1.0 - liftEdge) * outsideShape;
        
        
        float cover = clamp(mix(bandCover, 0.0, flatFill)
            + interiorMix * (interior + flatFill * bevelCover)
            + exteriorMix * exteriorCover, 0.0, 1.0);
        col = mix(src.rgb, surface, cover * clamp(amount, 0.0, 1.0));

        
        
        
        
        alpha = max(alpha, cover * outsideShape * clamp(amount, 0.0, 1.0));
    }

    col += hashDither(p) / 255.0;
    fragColor = vec4(clamp(col, 0.0, 1.0), alpha);
}
