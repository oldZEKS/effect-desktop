// @global-input
uniform float columns;     // label=Columns, value=4.0, min=1.0, max=16.0, step=1.0
uniform float rows;        // label=Rows, value=4.0, min=1.0, max=16.0, step=1.0
uniform float missing;     // label=Missing pieces, value=0.0, min=0.0, max=100.0, step=1.0, unit=%
uniform float global_seed; // label=Seed, value=0.0, min=0.0, max=100.0, step=1.0

//@group variation
uniform float rotation;    // label=Rotation, value=4.0, min=0.0, max=180.0, step=0.1
uniform float size_var;    // label=Size variation, value=0.0, min=0.0, max=2.0, step=0.01
uniform float width_var;   // label=Width variation, value=0.0, min=0.0, max=2.0, step=0.01
uniform float height_var;  // label=Height variation, value=0.0, min=0.0, max=2.0, step=0.01
uniform float uv_shift;    // label=UV shift, value=0.15, min=0.0, max=1.0, step=0.01
uniform float color_var;   // label=Color variation, value=0.3, min=0.0, max=1.0, step=0.01

//@group edges
uniform float tear_size;   // label=Tear size, value=0.65, min=0.0, max=1.0, step=0.01
uniform float chunk_size;  // label=Chunk size, value=0.7, min=0.0, max=1.0, step=0.01
uniform float roughness;   // label=Roughness, value=0.7, min=0.0, max=5.0, step=0.01
uniform float edge_width;  // label=White edge, value=0.25, min=0.0, max=1.0, step=0.01
uniform float unevenness;  // label=Unevenness, value=0.5, min=0.0, max=1.0, step=0.01

//@group background
uniform float shadow;      // label=Shadow, value=0.5, min=0.0, max=1.0, step=0.01
uniform float bg_image;    // label=Background image, value=1.0, ui=switch, random=0
uniform vec3 bg_color;     // label=Background color, value=(0.0, 0.0, 0.0), ui=color, random=0
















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



float fineCell()   { return mix(0.002, 0.005, tear_size); }
float coarseCell() { return mix(0.008, 0.025, chunk_size); }
#define EDGE_MAX 0.02

float vnoise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(
        mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
        mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x),
        u.y
    );
}

float fbm(vec2 p) {
    float v = 0.0;
    float a = 0.5;
    for (int i = 0; i < 3; i++) {
        v += a * vnoise(p);
        p = p * 2.03 + 19.19;
        a *= 0.5;
    }
    return v / 0.875;
}

float sdBox(vec2 p, vec2 b) {
    vec2 d = abs(p) - b;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

mat2 rot2(float a) {
    float c = cos(a);
    float s = sin(a);
    return mat2(c, -s, s, c);
}



vec2 mirrorWrap(vec2 t) {
    return 1.0 - abs(mod(t, 2.0) - 1.0);
}


float wavyAt(vec2 q, vec2 seed) {
    return (fbm(q * 4.0 + seed * 37.7) - 0.5) * 0.03;
}


vec2 voronoiFp(vec2 sp, float cellSize, out vec2 cellRnd) {
    float cs = max(cellSize, 1e-4);
    vec2 g = sp / cs;
    vec2 i = floor(g);
    vec2 f = fract(g);

    float bestD = 8.0;
    vec2 bestFp = sp;
    cellRnd = vec2(0.5);
    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            vec2 cellOffset = vec2(float(x), float(y));
            vec2 o = hash22(i + cellOffset);
            vec2 r = cellOffset + o - f;
            float dd = dot(r, r);
            if (dd < bestD) {
                bestD = dd;
                bestFp = (i + cellOffset + o) * cs;
                cellRnd = hash22(i + cellOffset + 7.7);
            }
        }
    }
    return bestFp;
}

vec2 gridCell() {
    float ar = winSrcAspect();
    return vec2(ar / max(columns, 1.0), 1.0 / max(rows, 1.0));
}



bool inGrid(vec2 canon) {
    return canon.x > -0.5 && canon.y > -0.5 &&
           canon.x < columns - 0.5 && canon.y < rows - 0.5;
}



bool pieceMissing(vec2 seed) {
    return hash12(seed + 77.7) * 100.0 < missing;
}



void piecePose(vec2 canon,
               out vec2 anchor, out vec2 he,
               out float ang, out vec2 seed) {
    vec2 cell = gridCell();
    float minC = min(cell.x, cell.y);
    anchor = (canon + 0.5) * cell;
    seed = canon * 1.13 + 0.37 + global_seed * 17.31;

    
    
    float sharedRnd = (hash12(seed + 2.71) - 0.5) * 2.0;
    vec2 axisRnd = (hash22(seed + 8.28) - 0.5) * 2.0;
    vec2 factor = 1.0 + (sharedRnd * size_var + axisRnd * vec2(width_var, height_var)) * 0.5;
    
    factor = clamp(factor, 0.3, 1.6);
    he = cell * 0.5 * factor + cell * 0.15;

    
    
    ang = (hash12(seed + 5.13) - 0.5) * 2.0 * radians(rotation);
    float cap = 0.6 * minC / max(he.x, he.y);
    ang = clamp(ang, -cap, cap);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = winSrcUV(fragCoord);
    vec4 src = texture(iChannel0, winBufUV(uv * winSrcResolution()));
    float ar = winSrcAspect();
    vec2 sp = uv * vec2(ar, 1.0);
    float aa = 1.5 / winSrcResolution().y;
    vec2 cell = gridCell();
    vec2 baseId = floor(sp / cell);
    
    
    float rejectMargin = coarseCell() * 1.7 + 0.02 + roughness * 0.03;

    
    
    vec2 fineRnd, coarseRnd;
    vec2 fpF = voronoiFp(sp, fineCell(), fineRnd);
    vec2 fpC = voronoiFp(sp, coarseCell(), coarseRnd);

    
    float bestPr = -1.0;
    float bestD = 1e5;
    vec2 bestSrc = sp;
    vec2 bestSeed = vec2(0.0);
    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            vec2 canon = baseId + vec2(float(x), float(y));
            if (!inGrid(canon)) continue;

            vec2 anchor, he, seed;
            float ang;
            piecePose(canon, anchor, he, ang, seed);
            if (pieceMissing(seed)) continue;

            vec2 localSp = rot2(-ang) * (sp - anchor);
            if (sdBox(localSp, he) > rejectMargin) continue;

            float pr = hash12(seed + 0.5);
            if (pr <= bestPr) continue;

            float wF = wavyAt(fpF, seed);
            float wC = wavyAt(fpC, seed);
            float dF = sdBox(rot2(-ang) * (fpF - anchor), he) + roughness * wF;
            float dC = sdBox(rot2(-ang) * (fpC - anchor), he) + roughness * wC;
            float d = mix(dF, dC, 0.4);

            if (d < 0.0) {
                bestPr = pr;
                bestD = d;
                bestSeed = seed;
                vec2 uvOff = (hash22(seed + 9.9) - 0.5) * uv_shift * min(cell.x, cell.y);
                bestSrc = anchor + localSp + uvOff;
            }
        }
    }

    
    
    
    float shade = 0.0;
    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            vec2 canon = baseId + vec2(float(x), float(y));
            if (!inGrid(canon)) continue;

            vec2 anchor, he, seed;
            float ang;
            piecePose(canon, anchor, he, ang, seed);
            if (pieceMissing(seed)) continue;

            float pr = hash12(seed + 0.5);
            if (pr <= bestPr) continue;

            vec2 localSp = rot2(-ang) * (sp - anchor);
            float quick = sdBox(localSp, he);
            if (quick > rejectMargin) continue;

            float wF = wavyAt(fpF, seed);
            float wC = wavyAt(fpC, seed);
            float dF = sdBox(rot2(-ang) * (fpF - anchor), he) + roughness * wF;
            float dC = sdBox(rot2(-ang) * (fpC - anchor), he) + roughness * wC;
            float dCr = mix(dF, dC, 0.4);
            
            
            float dSm = quick + roughness * wF;

            shade = max(shade, 1.0 - smoothstep(0.0, 0.004, 0.5 * (dCr + dSm)));
        }
    }

    
    vec3 lin = bg_image > 0.5 ? sRGBToLinear(src.rgb) : sRGBToLinear(bg_color);

    if (bestPr >= 0.0) {
        vec2 srcUV = mirrorWrap(bestSrc / vec2(ar, 1.0));
        lin = sRGBToLinear(texture(iChannel0, winBufUV(srcUV * winSrcResolution())).rgb);

        
        if (color_var > 0.0) {
            vec2 cv = hash22(bestSeed + 43.7);
            vec3 lab = linearToOklab(lin);
            lab.x += (cv.x - 0.5) * 0.12 * color_var;
            float hueA = cv.y * 6.2831853;
            lab.yz += vec2(cos(hueA), sin(hueA)) * 0.02 * color_var;
            lin = max(oklabToLinear(lab), vec3(0.0));
        }

        
        lin *= 0.97 + 0.06 * vnoise(sp * 300.0);
    }

    lin *= 1.0 - 0.5 * shadow * shade;

    
    
    if (bestPr >= 0.0 && edge_width > 0.0) {
        float clusters = fbm(sp * 3.0 + 27.4 + bestSeed * 7.3);
        float gate = smoothstep(0.0, 0.12, clusters - mix(0.2, 0.62, unevenness));
        float ragged = fbm(sp * 12.0 + 91.3 + bestSeed * 7.3);
        float w = edge_width * EDGE_MAX * gate * (0.25 + 1.1 * ragged + 0.9 * fineRnd.x);

        float white = (1.0 - smoothstep(-aa, aa, bestD))
                    * smoothstep(-w - aa, -w + aa, bestD);

        
        float chunkAlpha = mix(0.4, 1.0, smoothstep(0.15, 0.55, fineRnd.y));
        float fiberHi = vnoise(sp / fineCell() * 5.0);
        white *= chunkAlpha * clamp(0.7 + 0.6 * fiberHi, 0.0, 1.0);

        
        float tone = fbm(sp * 22.0 + 55.5);
        vec3 core = mix(vec3(0.985, 0.972, 0.945), vec3(0.87, 0.84, 0.79), tone * 0.65);
        vec3 coreLin = sRGBToLinear(core) * (0.9 + 0.2 * fiberHi);
        lin = mix(lin, coreLin, white);
    }

    fragColor = vec4(linearTosRGB(lin), src.a);
}
