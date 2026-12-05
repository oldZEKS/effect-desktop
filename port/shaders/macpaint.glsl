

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


precision highp int;

uniform int slots;            // ui=pattern-swatches, label="Patterns", value=131141, min=0, max=524287, step=1, desc=bitmask of enabled patterns, slots 0-18
uniform int slots_hi;         // hidden, value=410112, min=0, max=524287, step=1, desc=bitmask of enabled patterns, slots 19-37
uniform float bitmap_width;   // label="Bitmap width", value=342.0, min=32.0, max=4096.0, step=1.0, unit=px

uniform float threshold;      // label="Threshold", value=0.354, min=0.0, max=1.0, step=0.001
uniform float contrast;       // label="Contrast", value=2.5, min=0.1, max=4.0, step=0.01
uniform float grain;          // label="Grain", value=0.0, min=0.0, max=1.0, step=0.01

uniform float smoothing;      // label="Smooth", value=1.0, min=0.0, max=3.0, step=1.0, unit=cell, desc=flattens noise into even tone, keeping edges

uniform float sharpen;        // label="Sharpen", value=-0.83, min=-1.0, max=2.0, step=0.01, desc=negative values denoise
uniform float radius;         // label="Radius", value=1.2, min=0.5, max=5.0, step=0.1, unit=cell

uniform int edge_mode;        // label="Edges", options=[Off:0|Ink:1|Shade:2], value=1, ui=option-slider
uniform float edge_threshold; // label="Edge threshold", value=0.1, min=0.01, max=1.0, step=0.01
uniform float edge_width;     // label="Edge width", value=1.1, min=0.5, max=3.0, step=0.1, unit=cell

uniform vec3 ink_color;       // label="Ink", value=(0.06,0.06,0.07), ui=color, random=0
uniform vec3 paper_color;     // label="Paper", value=(0.97,0.96,0.92), ui=color, random=0
uniform float blend;          // label="Blend", value=1.0, min=0.0, max=1.0, step=0.01, random=0


const int MP_SLOTS = 38;
const int MP_SLOT_BITS = 19;

const uvec2 MP_PATTERN[38] = uvec2[38](
    uvec2(0x00000000u, 0x00000000u),  
    uvec2(0x80000000u, 0x00000000u),  
    uvec2(0x80000800u, 0x80000800u),  
    uvec2(0x80402000u, 0x02040800u),  
    uvec2(0x40A00000u, 0x040A0000u),  
    uvec2(0x80100220u, 0x01084004u),  
    uvec2(0x88002200u, 0x88002200u),  
    uvec2(0x01020408u, 0x10204080u),  
    uvec2(0xAA008000u, 0x88008000u),  
    uvec2(0x081C22C1u, 0x80010204u),  
    uvec2(0x03844830u, 0x0C020101u),  
    uvec2(0x20508888u, 0x88880502u),  
    uvec2(0x88142241u, 0x8800AA00u),  
    uvec2(0x82443944u, 0x82010101u),  
    uvec2(0xFF808080u, 0x80808080u),  
    uvec2(0x88888888u, 0x88888888u),  
    uvec2(0x55A04040u, 0x550A0404u),  
    uvec2(0x88228822u, 0x88228822u),  
    uvec2(0xAA00AA00u, 0xAA00AA00u),  
    uvec2(0x11224488u, 0x11224488u),  
    uvec2(0xFF000000u, 0xFF000000u),  
    uvec2(0x0008142Au, 0x552A1408u),  
    uvec2(0x8080413Eu, 0x080814E3u),  
    uvec2(0x102054AAu, 0xFF020408u),  
    uvec2(0xFF808080u, 0xFF080808u),  
    uvec2(0xB130031Bu, 0xD8C00C8Du),  
    uvec2(0xFF888888u, 0xFF888888u),  
    uvec2(0xF8742247u, 0x8F172271u),  
    uvec2(0xAA55AA55u, 0xAA55AA55u),  
    uvec2(0xAAAAAAAAu, 0xAAAAAAAAu),  
    uvec2(0xFF00FF00u, 0xFF00FF00u),  
    uvec2(0xBF00BFBFu, 0xB0B0B0B0u),  
    uvec2(0x77898F8Fu, 0x7798F8F8u),  
    uvec2(0xDD77DD77u, 0xDD77DD77u),  
    uvec2(0x55FF55FFu, 0x55FF55FFu),  
    uvec2(0xEEDDBB77u, 0xEEDDBB77u),  
    uvec2(0xDDFF77FFu, 0xDDFF77FFu),  
    uvec2(0xFFFFFFFFu, 0xFFFFFFFFu)   
);






const float MP_DENSITY[38] = float[38](
    0.00000, 0.01562, 0.06250, 0.09375, 0.09375, 0.12500, 0.12500, 0.12500, 0.12500, 0.20312,
    0.20312, 0.21875, 0.21875, 0.23438, 0.23438, 0.25000, 0.25000, 0.25000, 0.25000, 0.25000,
    0.25000, 0.25000, 0.28125, 0.31250, 0.34375, 0.37500, 0.43750, 0.46875, 0.50000, 0.50000,
    0.50000, 0.51562, 0.59375, 0.75000, 0.75000, 0.75000, 0.87500, 1.00000
);

uint mpRow(uvec2 pattern, int y) {
    uint word = y < 4 ? pattern.x : pattern.y;
    return (word >> uint((3 - (y & 3)) * 8)) & 0xFFu;
}

bool mpEnabled(ivec2 mask, int slot) {
    int bits = slot < MP_SLOT_BITS ? mask.x : mask.y;
    int bit = slot < MP_SLOT_BITS ? slot : slot - MP_SLOT_BITS;
    return ((bits >> bit) & 1) == 1;
}






int mpSlotFor(ivec2 mask, float coverage) {
    float best = 1e9;
    int slot = 0;
    for (int i = 0; i < MP_SLOTS; i++) {
        if (mpEnabled(mask, i)) {
            float e = abs(MP_DENSITY[i] - coverage);
            if (e < best) { best = e; slot = i; }
        }
    }
    return slot;
}

int mpCount(ivec2 mask) {
    int n = 0;
    for (int i = 0; i < MP_SLOTS; i++) n += mpEnabled(mask, i) ? 1 : 0;
    return n;
}


float mpBit(int slot, ivec2 cell) {
    uint row = mpRow(MP_PATTERN[slot], cell.y);
    return float((row >> uint(7 - cell.x)) & 1u);
}






float mpCellLuma(vec2 g, float cell) {
    return luma709(texture(iChannel0, winBufUV((g + 0.5) * cell)).rgb);
}









const int MP_MAX_SMOOTH = 3;




const float MP_EDGE_SOFT = 0.25;

float mpSmoothLuma(vec2 g, float cell, int r) {
    float best = 1e9;
    float flattest = 0.0;

    for (int q = 0; q < 4; q++) {
        vec2 dir = vec2(q == 0 || q == 3 ? -1.0 : 1.0, q < 2 ? -1.0 : 1.0);

        float sum = 0.0;
        float sumSq = 0.0;
        float n = 0.0;

        for (int j = 0; j <= MP_MAX_SMOOTH; j++) {
            if (j > r) break;
            for (int i = 0; i <= MP_MAX_SMOOTH; i++) {
                if (i > r) break;
                float v = mpCellLuma(g + vec2(float(i), float(j)) * dir, cell);
                sum += v;
                sumSq += v * v;
                n += 1.0;
            }
        }

        float mean = sum / n;
        float variance = abs(sumSq / n - mean * mean);
        if (variance < best) { best = variance; flattest = mean; }
    }

    return flattest;
}





float mpEdge(vec2 g, float cell, float w) {
    float tl = mpCellLuma(g + vec2(-w, -w), cell);
    float tm = mpCellLuma(g + vec2(0.0, -w), cell);
    float tr = mpCellLuma(g + vec2( w, -w), cell);
    float ml = mpCellLuma(g + vec2(-w, 0.0), cell);
    float mr = mpCellLuma(g + vec2( w, 0.0), cell);
    float bl = mpCellLuma(g + vec2(-w,  w), cell);
    float bm = mpCellLuma(g + vec2(0.0,  w), cell);
    float br = mpCellLuma(g + vec2( w,  w), cell);

    float gx = (tr + 2.0 * mr + br) - (tl + 2.0 * ml + bl);
    float gy = (bl + 2.0 * bm + br) - (tl + 2.0 * tm + tr);

    
    
    return length(vec2(gx, gy)) * 0.1767767;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 srcRes = winSrcResolution();
    vec2 srcPx = winSrcCoord(fragCoord);

    
    
    float cell = max(max(srcRes.x, srcRes.y) / max(bitmap_width, 1.0), 1e-4);
    vec2 g = floor(srcPx / cell);
    vec2 c = (g + 0.5) * cell;

    
    
    float o = cell;
    vec3 t0 = texture(iChannel0, winBufUV(c + vec2( 0.125,  0.375) * o)).rgb;
    vec3 t1 = texture(iChannel0, winBufUV(c + vec2( 0.375, -0.125) * o)).rgb;
    vec3 t2 = texture(iChannel0, winBufUV(c + vec2(-0.125, -0.375) * o)).rgb;
    vec3 t3 = texture(iChannel0, winBufUV(c + vec2(-0.375,  0.125) * o)).rgb;
    vec3 cellRgb = (t0 + t1 + t2 + t3) * 0.25;

    
    
    
    
    
    
    
    
    vec3 flatRgb = cellRgb;
    if (sharpen != 0.0) {
        vec3 blur = vec3(0.0);
        float wsum = 0.0;
        for (int j = -1; j <= 1; j++) {
            for (int i = -1; i <= 1; i++) {
                float w = (i == 0 ? 2.0 : 1.0) * (j == 0 ? 2.0 : 1.0);
                vec2 q = (g + vec2(float(i), float(j)) * radius + 0.5) * cell;
                blur += w * texture(iChannel0, winBufUV(q)).rgb;
                wsum += w;
            }
        }
        cellRgb += sharpen * (cellRgb - blur / wsum);
    }
    cellRgb = clamp(cellRgb, 0.0, 1.0);

    
    
    
    float y = luma709(cellRgb);

    
    
    
    
    
    
    int smoothRadius = int(clamp(smoothing, 0.0, float(MP_MAX_SMOOTH)));
    if (smoothRadius > 0) {
        float detail = y - luma709(flatRgb);
        y = clamp(mpSmoothLuma(g, cell, smoothRadius) + detail, 0.0, 1.0);
    }

    float edge = edge_mode == 0 ? 0.0 : mpEdge(g, cell, max(edge_width, 0.0));

    
    
    
    
    if (edge_mode == 2) {
        y *= 1.0 - smoothstep(edge_threshold, edge_threshold + MP_EDGE_SOFT, edge);
    }

    float t = clamp((y - threshold) * contrast + 0.5, 0.0, 1.0);

    
    
    
    int all = (1 << MP_SLOT_BITS) - 1;
    ivec2 mask = ivec2(slots, slots_hi) & all;
    if (mask == ivec2(0)) mask = ivec2(all, (1 << (MP_SLOTS - MP_SLOT_BITS)) - 1);

    
    
    float coverage = 1.0 - t;
    if (grain != 0.0) {
        float n = float(mpCount(mask));
        coverage += grain * (hash12(g + 0.5) - 0.5) / max(n - 1.0, 1.0);
    }

    float bit = mpBit(mpSlotFor(mask, coverage), ivec2(mod(g, 8.0)));

    
    
    if (edge_mode == 1) bit = max(bit, step(edge_threshold, edge));

    vec4 base = texture(iChannel0, winBufUV(srcPx));
    vec3 mac = mix(paper_color, ink_color, bit);

    fragColor = vec4(mix(base.rgb, mac, clamp(blend, 0.0, 1.0)), base.a);
}
