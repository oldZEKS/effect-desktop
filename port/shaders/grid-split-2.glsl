// @global-input — tile transforms can sample anywhere in the preceding layer.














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


float sdBox2D(vec2 p, vec2 b) {
    vec2 q = abs(p) - b;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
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



precision highp int;

uniform float gridDensity;   // label=Grid density, value=8, min=1, max=64, step=1, desc=Tiles along the shorter canvas side
uniform float gridAspect;    // label=Grid aspect, value=0, min=-1, max=1, step=0.01, random=0, desc=-1 only rows; 0 balanced grid; 1 only columns
uniform float seed;          // label=Seed, value=1, min=0, max=1000, step=1, desc=Stable layout and tile variation and noise origin for every group

uniform float iTimelineTime;

// @group Irregularity
uniform vec2 irregularity;   // label=Strength, value=(0,0), min=0, max=1, step=0.01, desc=Independent width and height irregularity; 0 keeps an axis evenly spaced and 1 applies its full irregularity
uniform int driver;          // label=Source, ui=option-slider, options=[Lightness:0|Saturation:2|Edges:3], value=0, random=0
uniform int irregularityInvert; // label=Invert, ui=switch, value=0, off=0, on=1, random=0, desc=Off moves boundaries where the source is above the activation level; on moves them where it is below
uniform float threshold;     // label=Activation level, value=0.3, min=0, max=1, step=0.01, desc=Only source values past this level react; Invert picks which side reacts
uniform float softness;      // label=Softness, value=0.5, min=0, max=1, step=0.01
uniform float irregularityNoise; // label=Noise, value=1, min=0, max=1, step=0.01, desc=Blends animated noise into this Source; 0 uses the image alone and 1 replaces it
uniform float irregularityNoiseSize;  // label=Noise size, value=0.25, min=0.02, max=2, step=0.01, random=0, desc=Feature size as a fraction of the shorter canvas side
uniform float irregularityNoiseSpeed; // label=Noise speed, value=0.5, min=0, max=4, step=0.01, desc=Features crossed per second; 0 freezes the field

// @group Adaptive layout

uniform float gridLayout;    // label=Merge cutoff, value=0, min=0, max=1, step=0.01, random=0, desc=Cutoff for the sampled mean of a candidate region after irregularity; 0 merges nothing and 1 merges every candidate
uniform int adaptivityDriver; // label=Source, ui=option-slider, options=[Lightness:0|Saturation:2|Edges:3], value=0, random=0
uniform int mergeDirection;  // label=Invert, ui=switch, value=0, off=0, on=1, random=0, desc=Off merges the lowest scoring regions first; on merges the highest scoring first; requires Merge depth above 0
uniform int mergePasses;     // label=Merge depth, value=5, min=0, max=8, step=1, random=0, desc=0 preserves base tiles; each level doubles the maximum base-cell count in a candidate region

// @group Tile transforms
uniform vec2 uvShift;        // label=UV shift, value=(0.47,0.0), min=-2, max=2, step=0.01, desc=Per tile image translation in tile widths and heights
uniform vec2 uvStretch;      // label=UV stretch, value=(1.49,0.76), min=-3, max=3, step=0.01, desc=Per tile logarithmic image scale; 0 unchanged and 1 double size
uniform float tileRotation;  // label=Tile rotation, value=0, min=-360, max=360, step=1, unit=deg, desc=Rotate the image around each tile center
uniform float variation;     // label=Tile variation, value=1, min=0, max=1, step=0.01, desc=0 transforms every tile alike; 1 gives each tile a signed transform from the selected source
uniform int variationDriver; // label=Source, ui=option-slider, options=[Lightness:0|Saturation:2|Edges:3], value=0, random=0, desc=Image sources map the tile average from negative through zero to positive transforms
uniform float variationNoise; // label=Noise, value=1, min=0, max=1, step=0.01, desc=Blends animated noise into this Source; every transform component gets its own independent draw
uniform float variationNoiseSize;  // label=Noise size, value=0.25, min=0.02, max=2, step=0.01, random=0, desc=Feature size as a fraction of the shorter canvas side
uniform float variationNoiseSpeed; // label=Noise speed, value=0.5, min=0, max=4, step=0.01, desc=Features crossed per second; 0 freezes the field

// @group Grid guides
uniform float strokeWidth;   // label=Grid strokes, value=1.5, min=0, max=20, step=0.1, unit=px, random=0, desc=Grid line width in source pixels; 0 hides lines
uniform int strokeMode;      // label=Stroke mode, ui=option-slider, options=[Lattice:0|Frames:1], value=0, random=0, desc=Lattice shares each boundary between neighbours; Frames gives every tile a complete outline of its own separated by a gutter
uniform float strokeGap;     // label=Tile gap, value=6, min=0, max=40, step=0.5, unit=px, random=0, desc=Gutter around each tile in source pixels; Frames mode only
uniform vec3 strokeColor;    // label=Grid stroke color, ui=color, value=(0.06,0.06,0.07), random=0
uniform float centerMarker;  // label=Tile center marker, value=5.1, min=0, max=20, step=0.1, unit=px, random=0, desc=Marker radius in source pixels; 0 hides markers
uniform int markerShape;     // label=Marker shape, ui=option-slider, options=[Dot:0|Ring:1|Plus:2|Cross:3|Square:4|Diamond:5], value=2, random=0
uniform float markerStroke;  // label=Marker stroke, value=1.5, min=0.5, max=6, step=0.1, unit=px, random=0, desc=Line width for rings and plus and cross markers
uniform vec3 markerColor;    // label=Center marker color, ui=color, value=(0.46,1,0.22), random=0
uniform int guideHidden;     // label=Guides on hidden tiles, ui=switch, value=1, off=0, on=1, random=0, desc=Draw outlines and markers for hidden tiles; neighbouring outlines may extend across their edges either way
uniform int guideRevealed;   // label=Guides on revealed tiles, ui=switch, value=0, off=0, on=1, random=0, desc=Draw outlines and markers for revealed tiles; neighbouring outlines may extend across their edges either way

// @group Hide tiles
uniform float hideTiles;     // label=Hide tiles, value=0, min=0, max=1, step=0.01, random=0, desc=0 shows all tiles and 1 hides all unfiltered tiles; Background cutoff preserves the clean image in matching tiles
uniform int hideDriver;      // label=Source, ui=option-slider, options=[Lightness:0|Saturation:2|Edges:3|Tile size:5], value=0, random=0, desc=Image sources use the tile average before transforms; Tile size is the square root of the canvas fraction the tile covers
uniform int hideInvert;      // label=Invert, ui=switch, value=0, off=0, on=1, random=0, desc=Off hides the lowest scoring tiles first; on hides the highest scoring tiles first
uniform float hideNoise;     // label=Noise, value=1, min=0, max=1, step=0.01, desc=Blends animated noise into this Source; 0 uses the image alone and 1 replaces it
uniform float hideNoiseSize;  // label=Noise size, value=0.25, min=0.02, max=2, step=0.01, random=0, desc=Feature size as a fraction of the shorter canvas side
uniform float hideNoiseSpeed; // label=Noise speed, value=0.5, min=0, max=4, step=0.01, desc=Features crossed per second; 0 freezes the field
uniform vec3 bgColor;        // label=Background color, ui=color, value=(0.035,0.035,0.045), random=0

// @group Background
uniform float backgroundCutoff; // label=Background cutoff, value=0, min=0, max=1, step=0.01, desc=Reveal the clean image in tiles selected by this threshold; 0 reveals nothing and 1 reveals every tile; overrides tile hiding and transforms and guides
uniform int backgroundDriver; // label=Source, ui=option-slider, options=[Color:8|Lightness:0|Saturation:2|Edges:3], value=8, random=0
uniform int backgroundInvert; // label=Invert, ui=switch, value=0, off=0, on=1, random=0, desc=Off reveals the lowest scoring tiles first; on reveals the highest scoring first; Color scores distance from the key color
uniform int backgroundBlendMode; // label=Blend, ui=option-slider, options=[Normal:0|Darken:1|Multiply:2|Color burn:3|Linear burn:4|Lighten:5|Screen:6|Color dodge:7|Linear dodge (add):8|Overlay:9|Soft light:10|Hard light:11|Vivid light:12|Linear light:13|Pin light:14|Hard mix:15|Difference:16|Exclusion:17|Subtract:18|Divide:19|Hue:20|Saturation:21|Color:22|Luminosity:23], value=0, random=0, desc=Blends image tiles and hidden tile colors over the original image; revealed tiles stay unchanged
uniform float backgroundNoise; // label=Noise, value=0, min=0, max=1, step=0.01, random=0, desc=Blends animated noise into this Source; the cutoff is calibrated against the key color so raise this only for random reveals
uniform float backgroundNoiseSize;  // label=Noise size, value=0.25, min=0.02, max=2, step=0.01, random=0, desc=Feature size as a fraction of the shorter canvas side
uniform float backgroundNoiseSpeed; // label=Noise speed, value=0.5, min=0, max=4, step=0.01, desc=Features crossed per second; 0 freezes the field
uniform vec3 backgroundKey;  // label=Background key color, ui=color, value=(1,1,1), random=0, desc=Key used by the Color driver

vec4 gridInput(vec2 uv) {
    
    
    return textureLod(iChannel7, winBufUV(clamp(uv, 0.0, 1.0) * winSrcResolution()), 0.0);
}



vec2 gridAspectUV(vec2 uv) {
    vec2 resolution = winSrcResolution();
    return uv * resolution / min(resolution.x, resolution.y);
}

vec2 gridCells() {
    vec2 base = gridAspectUV(vec2(1.0)) * gridDensity;
    float aspect = clamp(gridAspect, -1.0, 1.0);
    vec2 taper = vec2(max(-aspect, 0.0), max(aspect, 0.0));
    vec2 cells = max(floor(base * (1.0 - taper) + taper + 0.5), vec2(1.0));
    float total = cells.x * cells.y;
    if (total > 32768.0) {
        cells = max(floor(cells * sqrt(32768.0 / total)), vec2(1.0));
        cells.x = min(cells.x, 32768.0);
        cells.y = min(cells.y, floor(32768.0 / cells.x));
    }
    return cells;
}



float gridRandom(uint id, uint salt) {
    uint h = id ^ (uint(floor(seed * 1000.0 + 0.5)) * 0x9e3779b1u) ^ salt;
    h = (h ^ (h >> 16u)) * 0x7feb352du;
    h = (h ^ (h >> 15u)) * 0x846ca68bu;
    return float((h ^ (h >> 16u)) >> 8u) / 16777216.0;
}







float gridNoise(vec2 uv, float lane, float size, float speed) {
    vec3 p = vec3(gridAspectUV(uv) / max(size, 0.001), iTimelineTime * speed);
    p.xy += hash22(vec2(seed, 17.0)) * 64.0 + lane * vec2(7.3, 11.9);
    vec3 cell = floor(p);
    vec3 f = p - cell;
    f = f * f * (3.0 - 2.0 * f);
    vec2 o = vec2(0.0, 1.0);
    float a = mix(hash13(cell + o.xxx), hash13(cell + o.yxx), f.x);
    float b = mix(hash13(cell + o.xyx), hash13(cell + o.yyx), f.x);
    float c = mix(hash13(cell + o.xxy), hash13(cell + o.yxy), f.x);
    float d = mix(hash13(cell + o.xyy), hash13(cell + o.yyy), f.x);
    float value = mix(mix(a, b, f.y), mix(c, d, f.y), f.z) - 0.5;
    
    
    
    
    value *= inversesqrt(2.0 * f.z * f.z - 2.0 * f.z + 1.0);
    
    
    
    
    return 0.5 + 0.5 * tanh(3.6 * value + 2.5 * value * value * value);
}



float gridMixNoise(float value, vec2 uv, float lane, vec3 noise) {
    float weight = clamp(noise.x, 0.0, 1.0);
    return weight > 0.0 ? mix(value, gridNoise(uv, lane, noise.y, noise.z), weight) : value;
}

float gridDriverValue(vec2 uv, int kind) {
    if (kind == 8) {
        vec4 color = gridInput(uv);
        vec3 difference = abs(color.rgb - backgroundKey);
        return max(max(difference.r, difference.g), difference.b) * color.a;
    }
    vec3 signals = textureLod(iChannel0, winBufUV(clamp(uv, 0.0, 1.0) * winSrcResolution()), 0.0).rgb;
    return kind == 2 ? signals.g : kind == 3 ? signals.b : signals.r;
}



float gridRegionMean(vec2 lo, vec2 hi, int kind) {
    float value = 0.0;
    for (int y = 0; y < 4; y++) {
        for (int x = 0; x < 4; x++) {
            float sampled = gridDriverValue(mix(lo, hi, (vec2(x, y) + 0.5) * 0.25), kind);
            value = kind == 8 ? max(value, sampled) : value + sampled * 0.0625;
        }
    }
    return value;
}



float gridRegionSignal(vec2 lo, vec2 hi, int kind, float lane, vec3 noise) {
    float value = noise.x >= 1.0 ? 0.0 : gridRegionMean(lo, hi, kind);
    return gridMixNoise(value, (lo + hi) * 0.5, lane, noise);
}

float gridPointSignal(vec2 uv, int kind, float lane, vec3 noise) {
    float value = noise.x >= 1.0 ? 0.0 : gridDriverValue(uv, kind);
    return gridMixNoise(value, uv, lane, noise);
}




void gridTransformVariation(vec2 lo, vec2 hi, out vec4 linear, out float rotation) {
    
    if (variation <= 0.0) {
        linear = vec4(1.0);
        rotation = 1.0;
        return;
    }
    vec2 center = (lo + hi) * 0.5;
    vec3 noise = vec3(variationNoise, variationNoiseSize, variationNoiseSpeed);
    float mean = noise.x >= 1.0 ? 0.0 : gridRegionMean(lo, hi, variationDriver);
    linear = vec4(gridMixNoise(mean, center, 3.0, noise), gridMixNoise(mean, center, 4.0, noise),
                  gridMixNoise(mean, center, 5.0, noise), gridMixNoise(mean, center, 6.0, noise));
    rotation = gridMixNoise(mean, center, 7.0, noise);
    linear = mix(vec4(1.0), linear * 2.0 - 1.0, variation);
    rotation = mix(1.0, rotation * 2.0 - 1.0, variation);
}



int gridSplit(vec2 lo, vec2 hi, vec2 logicalLo, vec2 logicalHi, vec2 cells,
              uint node, out float halfCount, out float boundary) {
    
    float maxCells = exp2(float(clamp(mergePasses, 0, 15)));
    vec2 resolution = winSrcResolution();
    
    float cellAspect = (resolution.x * cells.y) / (resolution.y * cells.x);
    vec2 span = logicalHi - logicalLo;
    float area = span.x * span.y;
    if (area <= 1.0) return -1;
    
    
    
    if (gridLayout > 0.0 && area <= maxCells) {
        float value = gridRegionMean(lo, hi, adaptivityDriver);
        
        if (mergeDirection != 0) value = 1.0 - value;
        if (gridLayout >= 1.0 || value < gridLayout) return -1;
    }
    float aspect = cellAspect * span.x / span.y;
    int axis = span.x > 1.0 && (span.y == 1.0 || aspect > 1.5 || (aspect >= 2.0 / 3.0 && gridRandom(node, 13u) < 0.5)) ? 0 : 1;
    halfCount = ceil(span[axis] * 0.5);
    float strength = clamp(irregularity[axis], 0.0, 1.0);
    boundary = (logicalLo[axis] + halfCount) / cells[axis];
    if (strength > 0.0 && threshold < 1.0) {
        float value = gridPointSignal((lo + hi) * 0.5, driver, 0.0, vec3(irregularityNoise, irregularityNoiseSize, irregularityNoiseSpeed));
        
        if (irregularityInvert != 0) value = 1.0 - value;
        float activation = clamp((value - threshold) / max(softness, 0.00001), 0.0, 1.0);
        activation = activation * activation * (3.0 - 2.0 * activation);
        float offset = (gridRandom(node, 23u) * 2.0 - 1.0) * 0.9 * min(halfCount, span[axis] - halfCount) * strength * activation;
        
        
        
        float minimum = 0.15 / cells[axis];
        boundary = clamp(mix(lo[axis], hi[axis], (halfCount + offset) / span[axis]),
            lo[axis] + halfCount * minimum, hi[axis] - (span[axis] - halfCount) * minimum);
    }
    return axis;
}



vec4 gridStrokeRects[17];
vec4 gridStrokeLogical[17];
uint gridStrokeNodes[17];
int gridStrokeCount;

void gridBounds(vec2 uv, vec2 cells, out vec2 lo, out vec2 hi, float aa) {
    gridStrokeCount = 0;
    vec2 reach = vec2((strokeWidth + aa) * 0.5) / winSrcResolution();
    lo = vec2(0.0);
    hi = vec2(1.0);
    vec2 logicalLo = vec2(0.0), logicalHi = cells;
    uint node = 1u;
    for (int depth = 0; depth < 16; depth++) {
        float halfCount, boundary;
        int axis = gridSplit(lo, hi, logicalLo, logicalHi, cells, node, halfCount, boundary);
        if (axis < 0) break;
        bool right = uv[axis] >= boundary;
        if (strokeWidth > 0.0 && abs(uv[axis] - boundary) <= reach[axis]) {
            vec4 sibling = vec4(lo, hi);
            vec4 logical = vec4(logicalLo, logicalHi);
            if (right) {
                sibling[axis + 2] = boundary;
                logical[axis + 2] = logicalLo[axis] + halfCount;
            } else {
                sibling[axis] = boundary;
                logical[axis] = logicalLo[axis] + halfCount;
            }
            gridStrokeRects[gridStrokeCount] = sibling;
            gridStrokeLogical[gridStrokeCount] = logical;
            gridStrokeNodes[gridStrokeCount++] = node * 2u + (right ? 0u : 1u);
        }
        if (right) {
            lo[axis] = boundary;
            logicalLo[axis] += halfCount;
        } else {
            hi[axis] = boundary;
            logicalHi[axis] = logicalLo[axis] + halfCount;
        }
        node = node * 2u + (right ? 1u : 0u);
    }
}

float gridHideScore(vec2 lo, vec2 hi) {
    vec3 noise = vec3(hideNoise, hideNoiseSize, hideNoiseSpeed);
    float score = hideDriver == 5
        ? gridMixNoise(sqrt((hi.x - lo.x) * (hi.y - lo.y)), (lo + hi) * 0.5, 1.0, noise)
        : gridRegionSignal(lo, hi, hideDriver, 1.0, noise);
    
    return hideInvert != 0 ? 1.0 - score : score;
}

float gridMarker(vec2 p, float aa) {
    if (centerMarker <= 0.0) return 0.0;
    float radius = centerMarker;
    float halfStroke = min(markerStroke * 0.5, radius);
    float distance = length(p) - radius;
    if (markerShape == 1) distance = abs(length(p) - max(radius - halfStroke, 0.0)) - halfStroke;
    else if (markerShape == 2 || markerShape == 3) {
        if (markerShape == 3) p = vec2(p.x + p.y, p.y - p.x) * 0.70710678118;
        distance = min(sdBox2D(p, vec2(radius, halfStroke)), sdBox2D(p, vec2(halfStroke, radius)));
    } else if (markerShape == 4) distance = sdBox2D(p, vec2(radius));
    else if (markerShape == 5) distance = (abs(p.x) + abs(p.y) - radius) * 0.70710678118;
    return 1.0 - smoothstep(-aa * 0.5, aa * 0.5, distance);
}



float gridFrame(vec2 uv, vec2 lo, vec2 hi, vec2 resolution, float aa, out float stroke) {
    float gap = strokeMode != 0 ? strokeGap : 0.0;
    vec2 halfSize = max((hi - lo) * 0.5 * resolution - gap, vec2(0.0));
    vec2 q = abs((uv - (lo + hi) * 0.5) * resolution) - halfSize;
    float d = max(q.x, q.y);
    stroke = 0.0;
    if (strokeWidth > 0.0) {
        float halfStroke = strokeWidth * 0.5;
        stroke = 1.0 - smoothstep(halfStroke - aa * 0.5, halfStroke + aa * 0.5, abs(d));
    }
    return strokeMode != 0 ? 1.0 - smoothstep(-aa * 0.5, aa * 0.5, d) : 1.0;
}


int gridTileState(vec2 lo, vec2 hi) {
    if (backgroundCutoff > 0.0) {
        float value = gridRegionSignal(lo, hi, backgroundDriver, 2.0,
            vec3(backgroundNoise, backgroundNoiseSize, backgroundNoiseSpeed));
        if (backgroundInvert != 0) value = 1.0 - value;
        if (backgroundCutoff >= 1.0 || value < backgroundCutoff) return 1;
    }
    if (hideTiles >= 1.0 || (hideTiles > 0.0 && gridHideScore(lo, hi) < hideTiles)) return 2;
    return 0;
}

bool gridHasGuides(int state) {
    return state == 0 || (state == 1 ? guideRevealed != 0 : guideHidden != 0);
}




bool gridRegionBelow(vec2 lo, vec2 hi, int kind, float lane, vec3 noise,
                     float cutoff, int invert) {
    float weight = clamp(noise.x, 0.0, 1.0);
    float noiseValue = weight > 0.0 ? gridNoise((lo + hi) * 0.5, lane, noise.y, noise.z) : 0.0;
    if (weight >= 1.0) return (invert != 0 ? 1.0 - noiseValue : noiseValue) < cutoff;
    float value = 0.0;
    for (int y = 0; y < 4; y++) {
        for (int x = 0; x < 4; x++) {
            float sampled = gridDriverValue(mix(lo, hi, (vec2(x, y) + 0.5) * 0.25), kind);
            value = kind == 8 ? max(value, sampled) : value + sampled * 0.0625;
            
            
            float lower = mix(value, noiseValue, weight);
            float upper = kind == 8 ? 1e20 : mix(value + float(15 - (y * 4 + x)) * 0.0625, noiseValue, weight);
            if (invert != 0) {
                float previousLower = lower;
                lower = 1.0 - upper;
                upper = 1.0 - previousLower;
            }
            if (upper < cutoff - 0.000001) return true;
            if (lower > cutoff + 0.000001) return false;
        }
    }
    value = mix(value, noiseValue, weight);
    return (invert != 0 ? 1.0 - value : value) < cutoff;
}

bool gridNeighbourHasGuides(vec2 lo, vec2 hi) {
    if (guideRevealed != 0 && guideHidden != 0) return true;
    if (backgroundCutoff >= 1.0) return guideRevealed != 0;
    if (backgroundCutoff > 0.0 && gridRegionBelow(lo, hi, backgroundDriver, 2.0,
        vec3(backgroundNoise, backgroundNoiseSize, backgroundNoiseSpeed), backgroundCutoff, backgroundInvert)) {
        return guideRevealed != 0;
    }
    if (guideHidden != 0 || hideTiles <= 0.0) return true;
    if (hideTiles >= 1.0) return false;
    if (hideDriver == 5) return gridHideScore(lo, hi) >= hideTiles;
    return !gridRegionBelow(lo, hi, hideDriver, 1.0,
        vec3(hideNoise, hideNoiseSize, hideNoiseSpeed), hideTiles, hideInvert);
}





float gridStrokeUnion(vec2 uv, vec2 cells, vec2 resolution, float aa,
                      vec2 ownerLo, vec2 ownerHi, float stroke) {
    if (strokeWidth <= 0.0 || stroke >= 1.0) return stroke;
    vec2 reach = vec2((strokeWidth + aa) * 0.5) / resolution;
    
    if (all(greaterThan(uv - reach, ownerLo)) && all(lessThan(uv + reach, ownerHi))) return stroke;
    int count = gridStrokeCount;
    
    for (int visit = 0; visit < 65535; visit++) {
        if (count == 0 || stroke >= 1.0) break;
        count--;
        vec4 rect = gridStrokeRects[count];
        vec4 logical = gridStrokeLogical[count];
        uint node = gridStrokeNodes[count];
        if (any(lessThan(uv + reach, rect.xy)) || any(greaterThan(uv - reach, rect.zw))) continue;
        float halfCount, boundary;
        int axis = gridSplit(rect.xy, rect.zw, logical.xy, logical.zw, cells, node, halfCount, boundary);
        if (axis < 0) {
            if (all(equal(rect.xy, ownerLo)) && all(equal(rect.zw, ownerHi))) continue;
            float candidate;
            gridFrame(uv, rect.xy, rect.zw, resolution, aa, candidate);
            if (candidate > stroke && gridNeighbourHasGuides(rect.xy, rect.zw)) stroke = candidate;
            continue;
        }
        vec4 rightRect = rect;
        vec4 rightLogical = logical;
        rightRect[axis] = boundary;
        rightLogical[axis] += halfCount;
        rect[axis + 2] = boundary;
        logical[axis + 2] = logical[axis] + halfCount;
        gridStrokeRects[count] = rightRect;
        gridStrokeLogical[count] = rightLogical;
        gridStrokeNodes[count++] = node * 2u + 1u;
        gridStrokeRects[count] = rect;
        gridStrokeLogical[count] = logical;
        gridStrokeNodes[count++] = node * 2u;
    }
    return stroke;
}


void gridGuides(inout vec3 rgb, inout float alpha, float stroke, float marker) {
    rgb = mix(rgb, strokeColor, stroke);
    alpha = mix(alpha, 1.0, stroke);
    rgb = mix(rgb, markerColor, marker);
    alpha = mix(alpha, 1.0, marker);
}

vec3 gridBackgroundBlend(vec3 base, vec3 src) {
    if (backgroundBlendMode == 1)  return blendDarken(base, src);
    if (backgroundBlendMode == 2)  return blendMultiply(base, src);
    if (backgroundBlendMode == 3)  return blendColorBurn(base, src);
    if (backgroundBlendMode == 4)  return blendLinearBurn(base, src);
    if (backgroundBlendMode == 5)  return blendLighten(base, src);
    if (backgroundBlendMode == 6)  return blendScreen(base, src);
    if (backgroundBlendMode == 7)  return blendColorDodge(base, src);
    if (backgroundBlendMode == 8)  return blendLinearDodge(base, src);
    if (backgroundBlendMode == 9)  return blendOverlay(base, src);
    if (backgroundBlendMode == 10) return blendSoftLight(base, src);
    if (backgroundBlendMode == 11) return blendHardLight(base, src);
    if (backgroundBlendMode == 12) return blendVividLight(base, src);
    if (backgroundBlendMode == 13) return blendLinearLight(base, src);
    if (backgroundBlendMode == 14) return blendPinLight(base, src);
    if (backgroundBlendMode == 15) return blendHardMix(base, src);
    if (backgroundBlendMode == 16) return blendDifference(base, src);
    if (backgroundBlendMode == 17) return blendExclusion(base, src);
    if (backgroundBlendMode == 18) return blendSubtract(base, src);
    if (backgroundBlendMode == 19) return blendDivide(base, src);
    if (backgroundBlendMode == 20) return blendHueChannel(base, src);
    if (backgroundBlendMode == 21) return blendSaturationChannel(base, src);
    if (backgroundBlendMode == 22) return blendColorChannel(base, src);
    if (backgroundBlendMode == 23) return blendLuminosityChannel(base, src);
    return src;
}



vec3 gridCompositeBackground(vec2 uv, vec3 foreground) {
    if (backgroundBlendMode == 0) return foreground;
    vec4 base = gridInput(uv);
    return mix(foreground, gridBackgroundBlend(base.rgb, foreground), base.a);
}


vec4 gridRender(vec2 uv, vec2 resolution, vec2 cells, float aa) {
    vec2 lo;
    vec2 hi;
    gridBounds(uv, cells, lo, hi, aa);
    vec2 center = (lo + hi) * 0.5;
    vec2 size = hi - lo;
    float stroke;
    float cover = gridFrame(uv, lo, hi, resolution, aa, stroke);
    
    float marker = min(gridMarker((uv - center) * resolution, aa), cover);
    int state = gridTileState(lo, hi);
    if (!gridHasGuides(state)) {
        stroke = 0.0;
        marker = 0.0;
    }
    
    
    
    
    if (!gridHasGuides(state) || (strokeMode != 0 && strokeGap > 0.0) || (stroke > 0.0 && stroke < 1.0)) {
        stroke = gridStrokeUnion(uv, cells, resolution, aa, lo, hi, stroke);
    }
    if (state == 1) {
        
        
        
        vec4 source = gridInput(uv);
        vec3 rgb = source.rgb * source.a * cover;
        float alpha = source.a * cover;
        gridGuides(rgb, alpha, stroke, marker);
        return vec4(rgb + bgColor * (1.0 - alpha), 1.0);
    }
    
    if (state == 2) {
        vec3 rgb = gridCompositeBackground(uv, bgColor);
        float alpha = 1.0;
        gridGuides(rgb, alpha, stroke, marker);
        return vec4(rgb, 1.0);
    }
    vec4 linear;
    float rotationVariation;
    gridTransformVariation(lo, hi, linear, rotationVariation);

    vec2 shift = uvShift * linear.xy;
    vec2 stretch = uvStretch * linear.zw;
    float angle = radians(tileRotation * rotationVariation);
    float c = cos(angle);
    float s = sin(angle);
    
    vec2 local = (uv - center - shift * size) * resolution;
    local = mat2(c, -s, s, c) * local;
    local /= exp2(stretch);
    vec2 sampleUV = center + local / resolution;
    sampleUV = 1.0 - abs(mod(sampleUV, 2.0) - 1.0);
    vec4 color = gridInput(sampleUV);

    float tileAlpha = color.a * cover;
    vec3 foreground = mix(bgColor, color.rgb, tileAlpha);
    vec3 rgb = gridCompositeBackground(uv, foreground);
    float alpha = 1.0;
    gridGuides(rgb, alpha, stroke, marker);
    return vec4(rgb, 1.0);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 resolution = winSrcResolution();
    vec2 uv = winSrcUV(fragCoord);
    
    vec2 pixelWidth = max(fwidth(uv * resolution), vec2(0.0001));
    fragColor = gridRender(uv, resolution, gridCells(), max(pixelWidth.x, pixelWidth.y));
}
