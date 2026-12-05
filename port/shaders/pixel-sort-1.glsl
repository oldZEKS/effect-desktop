
// @global-input: a span can reach across the whole row, far outside the

#define PS_INIT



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















































































uniform float angle;          // label=Angle, value=0.0, min=0.0, max=360.0, step=1.0, unit=deg, desc=direction of the sort lines; 0 sorts left to right, 90 bottom to top
uniform int sort_by;          // ui=option-slider, label="Sort by", options=[Brightness:0|Hue:1|Saturation:2|Key color:3], value=0, desc=what orders the pixels inside each streak; Key color orders them by closeness to the key color, closest last
uniform int mask_by;          // ui=option-slider, label="Mask by", options=[Brightness:0|Hue:1|Saturation:2|Key color:3], value=0, desc=what the thresholds measure to pick the pixels that get sorted; Key color measures closeness to the key color
uniform vec3 key_color;       // value=(1.0, 1.0, 1.0), ui=color, label=Key color, desc=used when Sort by or Mask by is Key color; closeness runs from 1 for this exact color to 0 for its opposite
uniform float threshold_low;  // label=Threshold low, value=0.25, min=0.0, max=1.0, step=0.01, desc=pixels measuring between Low and High get sorted; the rest stay put and split the streaks
uniform float threshold_high; // label=Threshold high, value=0.8, min=0.0, max=1.0, step=0.01
uniform float invert_mask;    // label=Invert mask, value=0.0, min=0.0, max=1.0, step=1.0, ui=switch, desc=sort the pixels outside the thresholds instead

// @group Cells
uniform vec2 cell_size;       // label=Cell size, value=(1.0, 1.0), min=1.0, max=32.0, step=1.0, value-flip-y=false, random=0, desc=sorts blocks instead of single pixels: length along the sort line and width across lines, in source pixels

// @group Random color
uniform float random_color;   // label=Amount, value=0.0, min=0.0, max=1.0, step=0.01, desc=how strongly random color is mixed in; 0 is off
uniform int color_stage;      // ui=option-slider, label="Stage", options=[Before mask:0|Before sort:1|After sort:2], value=1, desc=Before mask colors the image first, so color changes what gets sorted; Before sort only changes the order; After sort colors each finished streak
uniform int color_mode;       // ui=option-slider, label="Mode", options=[Mix:0|Hue shift:1], value=0, desc=Mix blends in a random color; Hue shift turns the existing colors to a random hue and keeps their light and texture
uniform float color_size;     // label=Patch size, value=48.0, min=1.0, max=512.0, step=1.0, unit=px, desc=random colors come in square patches fixed to the image; this is their size, 1 gives every pixel its own color

const int PS_CHUNK = 8192;
const int PS_BLOCK = 16;






bool gMajorX;   
bool gBack;     
int gLen;       
int gLines;     
int gSlope;     
int gCellX;     
int gCellY;     
int gCells;     
int gBands;     
float gScale;   
bool gTint;     

void psSetup() {
    float a = radians(angle);
    
    
    float c = cos(a), s = -sin(a);
    gMajorX = abs(c) >= abs(s);
    gBack = gMajorX ? c < 0.0 : s < 0.0;
    gLen = gMajorX ? int(iResolution.x) : int(iResolution.y);
    gLines = gMajorX ? int(iResolution.y) : int(iResolution.x);
    gSlope = int(floor((gMajorX ? s / c : c / s) * 65536.0 + 0.5));
    
    
    gScale = iResolution.x / winSrcResolution().x;
    gCellX = max(1, int(floor(cell_size.x * gScale + 0.5)));
    gCellY = max(1, int(floor(cell_size.y * gScale + 0.5)));
    
    gCells = int(ceil(float(gLen) / float(gCellX)));
    gBands = int(ceil(float(gLines) / float(gCellY)));
    gTint = random_color > 0.0 && color_stage < 2;
}


int psCellPos(int cell) { return min(cell * gCellX + gCellX / 2, gLen - 1); }
int psCentre(int band) { return min(band * gCellY + gCellY / 2, gLines - 1); }

int psShift(int x) {
    return (x * gSlope + 32768) >> 16;
}




int psFloorDiv(int a, int b) {
    return int(floor((float(a) + 0.5) / float(b)));
}


int psMajor(int p) {
    return gBack ? gLen - 1 - p : p;
}


ivec2 psImageW(int p, int line, out int wrap) {
    int x = psMajor(p);
    int y = line + psShift(x);
    wrap = psFloorDiv(y, gLines);
    y -= wrap * gLines;
    return gMajorX ? ivec2(x, y) : ivec2(y, x);
}

ivec2 psImage(int p, int line) {
    int wrap;
    return psImageW(p, line, wrap);
}


ivec2 psTexel(int p, int row) {
    return gMajorX ? ivec2(p, row) : ivec2(row, p);
}


ivec2 psSortPos(vec2 fragCoord) {
    ivec2 fc = ivec2(fragCoord);
    return gMajorX ? fc : fc.yx;
}


ivec2 psImagePos(vec2 fragCoord) {
    ivec2 fc = ivec2(fragCoord);
    int x = gMajorX ? fc.x : fc.y;
    int line = (gMajorX ? fc.y : fc.x) - psShift(x);
    line -= psFloorDiv(line, gLines) * gLines;
    return ivec2(psMajor(x), line);
}

#if !defined(PS_R) && !defined(PS_INIT)

float psMeasure(vec3 c, int mode) {
    if (mode == 0) return dot(c, vec3(0.2126, 0.7152, 0.0722));
    if (mode == 3) return 1.0 - distance(c, key_color) * 0.57735027;
    float mx = max(c.r, max(c.g, c.b));
    float mn = min(c.r, min(c.g, c.b));
    float d = mx - mn;
    if (mode == 2) return mx > 0.0 ? d / mx : 0.0;
    if (d <= 0.0) return 0.0;
    float h = mx == c.r ? (c.g - c.b) / d
            : mx == c.g ? 2.0 + (c.b - c.r) / d
            :             4.0 + (c.r - c.g) / d;
    return fract(h / 6.0);
}

uint psKey(vec3 c) {
    return uint(clamp(psMeasure(c, sort_by), 0.0, 1.0) * 255.0 + 0.5);
}

bool psMasked(vec3 c) {
    
    
    float v = clamp(psMeasure(c, mask_by), 0.0, 1.0);
    bool inside = v >= threshold_low && v <= threshold_high;
    return inside != (invert_mask > 0.5);
}



vec3 psHueTurn(vec3 c, float a) {
    const vec3 k = vec3(0.57735027);
    float cs = cos(a), sn = sin(a);
    return clamp(c * cs + cross(k, c) * sn + k * dot(k, c) * (1.0 - cs), 0.0, 1.0);
}



vec3 psField(ivec2 pos) {
    vec2 tile = floor((vec2(pos) + 0.5) / (gScale * color_size));
    return hash33(vec3(tile, 31.0));
}

vec3 psTint(vec3 c, vec3 rnd) {
    return color_mode == 1 ? psHueTurn(c, (rnd.x * 2.0 - 1.0) * 3.14159265 * random_color)
                           : mix(c, rnd, random_color);
}


vec3 psTinted(vec3 c, ivec2 pos) {
    return floor(psTint(c, psField(pos)) * 255.0 + 0.5) / 255.0;
}





void psSample(ivec2 pos, out bool m, out uint key) {
    vec3 c = texelFetch(iChannel7, pos, 0).rgb;
    vec3 t = gTint ? psTinted(c, pos) : c;
    m = psMasked(color_stage == 0 && gTint ? t : c);
    key = psKey(t);
}

#elif defined(PS_INIT)


void psSample(ivec2 pos, out bool m, out uint key) {
    vec4 v = texelFetch(iChannel0, pos, 0);
    key = uint(v.r * 255.0 + 0.5);
    m = v.g > 0.5;
}

#endif

uint psRead(int p, int row) {
    uvec4 b = uvec4(texelFetch(iChannel0, psTexel(p, row), 0) * 255.0 + 0.5);
    return b.r | (b.g << 8) | (b.b << 16) | (b.a << 24);
}

vec4 psWrite(uint v) {
    return vec4(uvec4(v, v >> 8, v >> 16, v >> 24) & 255u) / 255.0;
}

uint psElemKey(uint v) { return (v >> 13) & 255u; }
uint psSlot(uint v) { return v >> 21; }


uint psSlotFor(int p, int a0, uint encF, uint encL) {
    int o = p - a0;
    return o == 0 ? encF & 2047u
         : o == 1 ? encF >> 11
         : o == 2 ? encL & 2047u
         : o == 3 ? encL >> 11
         : 0u;
}

#ifdef PS_MEASURE

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    psSetup();
    bool m;
    uint key;
    psSample(ivec2(fragCoord), m, key);
    fragColor = vec4(float(key) / 255.0, m ? 1.0 : 0.0, 0.0, 1.0);
}

#elif defined(PS_INIT)




#define PS_EACH(X) \
    X(0, C0.x) X(1, C0.y) X(2, C0.z) X(3, C0.w) \
    X(4, C1.x) X(5, C1.y) X(6, C1.z) X(7, C1.w) \
    X(8, C2.x) X(9, C2.y) X(10, C2.z) X(11, C2.w) \
    X(12, C3.x) X(13, C3.y) X(14, C3.z) X(15, C3.w)

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    psSetup();
    ivec2 pr = psSortPos(fragCoord);
    
    
    int W = pr.x < gCells && pr.y < gBands ? gCells : 0;
    int p = pr.x, line = psCentre(min(pr.y, gBands - 1));
    int b0 = p & ~(PS_BLOCK - 1);

    uvec4 C0, C1, C2, C3;
    uint encF = 0u, encL = 0u;
    uint seg = 0u;
    bool prevMasked = false;
    int prevWrap = 0;
    if (b0 > 0 && W > 0) {
        uint k;
        ivec2 at = psImageW(psCellPos(b0 - 1), line, prevWrap);
        psSample(at, prevMasked, k);
    }

    
    
    #define PS_LOAD(J, LANE) { \
        int q = b0 + J; \
        if (q < W) { \
            int wrap; \
            bool m; \
            uint key; \
            psSample(psImageW(psCellPos(q), line, wrap), m, key); \
            if (q == 0 || !m || !prevMasked || wrap != prevWrap) { \
                seg = uint(J); \
                if (encF == 0u) encF = uint(J + 1); \
                encL = uint(J + 1); \
            } \
            prevMasked = m; \
            prevWrap = wrap; \
            LANE = (seg << 12) | (key << 4) | uint(J); \
        } else { \
            LANE = 65536u | uint(J); \
        } \
    }
    PS_EACH(PS_LOAD)

    
    uint want = uint(p - b0);
    uint pick = 0u;
    #define PS_RANK(J, LANE) { \
        uvec4 n = uvec4(lessThan(C0, uvec4(LANE))) + uvec4(lessThan(C1, uvec4(LANE))) \
                + uvec4(lessThan(C2, uvec4(LANE))) + uvec4(lessThan(C3, uvec4(LANE))); \
        if (n.x + n.y + n.z + n.w == want) pick = LANE; \
    }
    PS_EACH(PS_RANK)

    uint idx = uint((b0 + int(pick & 15u)) & (PS_CHUNK - 1));
    uint key = (pick >> 4) & 255u;
    fragColor = psWrite(idx | (key << 13) | (psSlotFor(p, b0, encF, encL) << 21));
}

#elif defined(PS_SCAN)
















int psStart(uint v) { return int(v >> 14) - 1; }


void psProbe(int q, int line, out bool m, out int wrap) {
    uint k;
    psSample(psImageW(psCellPos(q), line, wrap), m, k);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    psSetup();
#if PS_SCAN == 3
    ivec2 ip = psImagePos(fragCoord);
    int p = ip.x / gCellX, band = ip.y / gCellY;
#else
    ivec2 pr = psSortPos(fragCoord);
    int p = pr.x, band = pr.y;
#endif
    int line = psCentre(band);
    int c0 = p & ~(PS_CHUNK - 1);
    uint self = psRead(p, band);
    
    
    bool after = random_color > 0.0 && color_stage == 2 && p < gCells && band < gBands;
    int steps = after ? 32 : 0;

#if PS_SCAN == 1
    int lo = max(p - 31, c0);
    bool prevM = false, m = false;
    int prevW = 0, w = 0, best = -1;
    if (after && lo > c0) psProbe(lo - 1, line, prevM, prevW);
    for (int k = 0; k < steps; ++k) {
        int q = lo + k;
        if (q > p) break;
        psProbe(q, line, m, w);
        if (q == c0 || !m || !prevM || w != prevW) best = q;
        prevM = m;
        prevW = w;
    }
    fragColor = psWrite((self & 8191u) | (m ? 8192u : 0u) | (uint(best + 1) << 14));
#elif PS_SCAN == 2
    int best = psStart(self);
    for (int k = 1; k < steps; ++k) {
        int q = p - 32 * k;
        if (q < c0) break;
        best = max(best, psStart(psRead(q, band)));
    }
    fragColor = psWrite((self & 16383u) | (uint(best + 1) << 14));
#else
    int best = psStart(self);
    for (int k = 1; k < steps / 4; ++k) {
        int q = p - 1024 * k;
        if (q < c0) break;
        best = max(best, psStart(psRead(q, band)));
    }
    ivec2 own = ivec2(fragCoord);
    ivec2 from = psImage(psCellPos(c0 | int(self & 8191u)), line);
    vec4 col;
    if (random_color <= 0.0 && gCellX == 1 && gCellY == 1) {
        
        col = texelFetch(iChannel7, from, 0);
    } else {
        
        
        bool sorted;
        int w;
        psProbe(p, line, sorted, w);
        col = texelFetch(iChannel7, sorted ? from : own, 0);
        if (random_color > 0.0) {
            if (color_stage == 2) {
                if (sorted) col.rgb = psTint(col.rgb, psField(psImage(psCellPos(best), line)));
            } else if (sorted || color_stage == 0) {
                
                col.rgb = psTinted(col.rgb, sorted ? from : own);
            }
        }
    }
    fragColor = col;
#endif
}

#else

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    psSetup();
    int W = gCells;
    ivec2 pr = psSortPos(fragCoord);
    int p = pr.x, row = pr.y;
    int a0 = p & ~(2 * PS_R - 1);
    int m = a0 + PS_R;

    uint self = psRead(p, row);
    uint elem = self & 2097151u;
    uint slot = psSlot(self);

    
    
    if (m < W && p < W && row < gBands) {
        
        uint encFA = psSlot(psRead(a0, row)) | (psSlot(psRead(a0 + 1, row)) << 11);
        uint encLA = psSlot(psRead(a0 + 2, row)) | (psSlot(psRead(a0 + 3, row)) << 11);
        uint encFB = psSlot(psRead(m, row));
        if (m + 1 < W) encFB |= psSlot(psRead(m + 1, row)) << 11;
        uint encLB = 0u;
        if (m + 3 < W) encLB = psSlot(psRead(m + 2, row)) | (psSlot(psRead(m + 3, row)) << 11);

        uint R = uint(PS_R);
        uint encF = encFA != 0u ? encFA : (encFB != 0u ? R + encFB : 0u);
        uint encL = encLB != 0u ? R + encLB : encLA;
        slot = psSlotFor(p, a0, encF, encL);

        
        int lo = encLA != 0u ? a0 + int(encLA) - 1 : a0;
        int hi = encFB != 0u ? m + int(encFB) - 1 : min(a0 + 2 * PS_R, W);
        if (encFB != 1u && p >= lo && p < hi) {
            int nA = m - lo, nB = hi - m, k = p - lo;
            
            int iLo = max(0, k - nB), iHi = min(k, nA);
            for (int it = 0; it < 14; ++it) {
                if (iLo >= iHi) break;
                int mid = (iLo + iHi) >> 1;
                if (psElemKey(psRead(lo + mid, row)) <= psElemKey(psRead(m + k - 1 - mid, row))) iLo = mid + 1;
                else iHi = mid;
            }
            int j = k - iLo;
            uint a = iLo < nA ? psRead(lo + iLo, row) : 0u;
            uint b = j < nB ? psRead(m + j, row) : 0u;
            bool takeA = j >= nB || (iLo < nA && psElemKey(a) <= psElemKey(b));
            elem = (takeA ? a : b) & 2097151u;
        }
    }

    fragColor = psWrite(elem | (slot << 21));
}

#endif

