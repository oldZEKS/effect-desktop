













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

















uniform int   uPattern;    // label=Pattern, ui=option-slider, options=[Round:0|Euclidean:1|Elliptical:2|Square:3|Diamond:4|Lines:5|Cross-hatch:6], value=0, desc=dot shape; every shape prints the exact requested coverage
uniform float uFrequency;  // label=Frequency, value=80.0, min=10.0, max=300.0, step=1.0, desc=screen ruling in dots per image height
uniform vec3  uPaperColor; // label="Paper color", ui=color, value=(0.937, 0.945, 0.961), random=0

// @group Separation
uniform float uBlackGen;  // label="Black generation", value=0.5, min=0.0, max=1.0, step=0.01, desc=how much of the neutral tone ink 4 carries (GCR)
uniform float uInkLimit;  // label="Total ink", value=300.0, min=200.0, max=400.0, step=5.0, unit=%, desc=maximum combined coverage of all inks; about 300 for coated and 240 for newsprint

// @group Press
uniform float uDotGain;    // label="Dot gain", value=0.05, min=0.0, max=0.4, step=0.01, desc=ink spreading that fattens midtone dots beyond the separation
uniform float uInkDensity; // label="Ink density", value=1.0, min=0.0, max=1.0, step=0.01, desc=strength of the solid ink film
uniform float uRoughness;  // label="Edge roughness", value=0.3, min=0.0, max=1.0, step=0.01, desc=ragged dot edges; independent per ink
uniform float uSeed;       // label=Seed, value=0.0, min=0.0, max=100.0, step=1.0, desc=a fresh sheet per whole value: new ragged edges and paper texture plus sheet-to-sheet register and dot gain drift; animate it to re-print every frame

// @group Ink 1
uniform float uInk1On;    // label=Enable, ui=switch, value=1.0, min=0.0, max=1.0, step=1.0, random=0
uniform int   uInk1Color; // label=Color, ui=option-slider, value=4, options=[Black:0|Black Simulated:1|Risofederal Blue:2|Medium Blue:3|Blue:4|Cornflower:5|Aqua:6|Mint:7|Teal:8|Hunter Green:9|Green:10|Kelly Green:11|Moss:12|Yellow:13|Sunflower:14|Melon:15|Apricot:16|Orange:17|Red:18|Coral:19|Bright Red:20|Marine Red:21|Burgundy:22|Violet:23|Grape:24|Purple:25|Brown:26|Light Grey:27|Flat Gold:28|Metallic Gold:29|Fluorescent Pink:30|Fluorescent Orange:31|Fluorescent Red:32|Fluorescent Yellow:33|Fluorescent Green:34], desc=prints the cyan separation, random=0
uniform float uInk1Angle; // label=Angle, value=15.0, min=-90.0, max=90.0, step=0.5, unit=deg
uniform vec2  uInk1Shift; // label=Shift, value=(0.0, 0.0), min=-1.5, max=1.5, step=0.05, unit=%, desc=how far this ink prints out of register, in % of the image height; Seed varies it from sheet to sheet

// @group Ink 2
uniform float uInk2On;    // label=Enable, ui=switch, value=1.0, min=0.0, max=1.0, step=1.0, random=0
uniform int   uInk2Color; // label=Color, ui=option-slider, value=30, options=[Black:0|Black Simulated:1|Risofederal Blue:2|Medium Blue:3|Blue:4|Cornflower:5|Aqua:6|Mint:7|Teal:8|Hunter Green:9|Green:10|Kelly Green:11|Moss:12|Yellow:13|Sunflower:14|Melon:15|Apricot:16|Orange:17|Red:18|Coral:19|Bright Red:20|Marine Red:21|Burgundy:22|Violet:23|Grape:24|Purple:25|Brown:26|Light Grey:27|Flat Gold:28|Metallic Gold:29|Fluorescent Pink:30|Fluorescent Orange:31|Fluorescent Red:32|Fluorescent Yellow:33|Fluorescent Green:34], desc=prints the magenta separation, random=0
uniform float uInk2Angle; // label=Angle, value=75.0, min=-90.0, max=90.0, step=0.5, unit=deg
uniform vec2  uInk2Shift; // label=Shift, value=(0.0, 0.0), min=-1.5, max=1.5, step=0.05, unit=%, desc=how far this ink prints out of register, in % of the image height; Seed varies it from sheet to sheet

// @group Ink 3
uniform float uInk3On;    // label=Enable, ui=switch, value=1.0, min=0.0, max=1.0, step=1.0, random=0
uniform int   uInk3Color; // label=Color, ui=option-slider, value=13, options=[Black:0|Black Simulated:1|Risofederal Blue:2|Medium Blue:3|Blue:4|Cornflower:5|Aqua:6|Mint:7|Teal:8|Hunter Green:9|Green:10|Kelly Green:11|Moss:12|Yellow:13|Sunflower:14|Melon:15|Apricot:16|Orange:17|Red:18|Coral:19|Bright Red:20|Marine Red:21|Burgundy:22|Violet:23|Grape:24|Purple:25|Brown:26|Light Grey:27|Flat Gold:28|Metallic Gold:29|Fluorescent Pink:30|Fluorescent Orange:31|Fluorescent Red:32|Fluorescent Yellow:33|Fluorescent Green:34], desc=prints the yellow separation, random=0
uniform float uInk3Angle; // label=Angle, value=0.0, min=-90.0, max=90.0, step=0.5, unit=deg
uniform vec2  uInk3Shift; // label=Shift, value=(0.0, 0.0), min=-1.5, max=1.5, step=0.05, unit=%, desc=how far this ink prints out of register, in % of the image height; Seed varies it from sheet to sheet

// @group Ink 4
uniform float uInk4On;    // label=Enable, ui=switch, value=1.0, min=0.0, max=1.0, step=1.0, random=0
uniform int   uInk4Color; // label=Color, ui=option-slider, value=0, options=[Black:0|Black Simulated:1|Risofederal Blue:2|Medium Blue:3|Blue:4|Cornflower:5|Aqua:6|Mint:7|Teal:8|Hunter Green:9|Green:10|Kelly Green:11|Moss:12|Yellow:13|Sunflower:14|Melon:15|Apricot:16|Orange:17|Red:18|Coral:19|Bright Red:20|Marine Red:21|Burgundy:22|Violet:23|Grape:24|Purple:25|Brown:26|Light Grey:27|Flat Gold:28|Metallic Gold:29|Fluorescent Pink:30|Fluorescent Orange:31|Fluorescent Red:32|Fluorescent Yellow:33|Fluorescent Green:34], desc=prints the black separation, random=0
uniform float uInk4Angle; // label=Angle, value=45.0, min=-90.0, max=90.0, step=0.5, unit=deg
uniform vec2  uInk4Shift; // label=Shift, value=(0.0, 0.0), min=-1.5, max=1.5, step=0.05, unit=%, desc=how far this ink prints out of register, in % of the image height; Seed varies it from sheet to sheet

const float PI = 3.14159265;


const float PAPER_FIBRE = 0.3;



vec3 toLinear(vec3 c) {
    c = clamp(c, 0.0, 1.0);
    return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

vec3 toSrgb(vec3 c) {
    c = clamp(c, 0.0, 1.0);
    return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}




vec4 onehot4(int i) { return vec4(equal(ivec4(i), ivec4(0, 1, 2, 3))); }
vec3 onehot3(int i) { return vec3(equal(ivec3(i), ivec3(0, 1, 2))); }







vec3 sampleArea(vec2 uv, float radius) {
    vec2 res = winSrcResolution();
    vec2 r = vec2(radius / winSrcAspect(), radius);
    vec3 sum = vec3(0.0);
    for (int i = 0; i < 16; i++) {
        float t = (float(i) + 0.5) / 16.0;
        float ang = float(i) * 2.39996323;
        vec2 suv = clamp(uv + sqrt(t) * vec2(cos(ang), sin(ang)) * r, 0.0, 1.0);
        sum += toLinear(textureLod(iChannel0, winBufUV(suv * res), 0.0).rgb);
    }
    return sum / 16.0;
}








float psrdnoise(vec2 x, float alpha, out vec2 gradient)
{
	vec2 uv = vec2(x.x+x.y*0.5, x.y);
	vec2 i0 = floor(uv), f0 = fract(uv);
	float cmp = step(f0.y, f0.x);
	vec2 o1 = vec2(cmp, 1.0-cmp);
	vec2 i1 = i0 + o1, i2 = i0 + 1.0;
	vec2 v0 = vec2(i0.x - i0.y*0.5, i0.y);
	vec2 v1 = vec2(v0.x + o1.x - o1.y*0.5, v0.y + o1.y);
	vec2 v2 = vec2(v0.x + 0.5, v0.y + 1.0);
	vec2 x0 = x - v0, x1 = x - v1, x2 = x - v2;
	vec3 iu = vec3(i0.x, i1.x, i2.x), iv = vec3(i0.y, i1.y, i2.y);
	vec3 hash = mod(iu, 289.0);
	hash = mod((hash*51.0 + 2.0)*hash + iv, 289.0);
	hash = mod((hash*34.0 + 10.0)*hash, 289.0);
	vec3 psi = hash*0.07482 + alpha;
	vec3 gx = cos(psi); vec3 gy = sin(psi);
	vec2 g0 = vec2(gx.x, gy.x);
	vec2 g1 = vec2(gx.y, gy.y);
	vec2 g2 = vec2(gx.z, gy.z);
	vec3 w = 0.8 - vec3(dot(x0, x0), dot(x1, x1), dot(x2, x2));
	w = max(w, 0.0); vec3 w2 = w*w; vec3 w4 = w2*w2;
	vec3 gdotx = vec3(dot(g0, x0), dot(g1, x1), dot(g2, x2));
	float n = dot(w4, gdotx);
	vec3 w3 = w2*w; vec3 dw = -8.0*w3*gdotx;
	vec2 dn0 = w4.x*g0 + dw.x*x0;
	vec2 dn1 = w4.y*g1 + dw.y*x1;
	vec2 dn2 = w4.z*g2 + dw.z*x2;
	gradient = 10.9*(dn0 + dn1 + dn2);
	return 10.9*n;
}

float noise2(vec2 x) {
    vec2 g;
    return psrdnoise(x, 0.0, g);
}




float octaveFade(float scale, float pxSt) {
    return 1.0 - smoothstep(0.25, 0.5, scale * pxSt);
}






vec2 sheetOffset() {
    float k = floor(uSeed + 0.5);
    return hash22(vec2(k, 1.0));
}






vec3 sheetVariation(int ink) {
    float k = floor(uSeed + 0.5);
    float i = float(ink);
    vec3 h = vec3(hash22(vec2(k, i + 11.0)), hash12(vec2(k, i + 23.0)));
    return k < 0.5 ? vec3(0.0) : h * 2.0 - 1.0;
}












const float SHIFT_MAX = 1.5; 

vec2 inkShift(int ink, vec2 shift) {
    return clamp(shift * (1.0 + 0.75 * sheetVariation(ink).xy), -SHIFT_MAX, SHIFT_MAX) / 100.0;
}



float paperFibre(vec2 st, float pxSt) {
    st += sheetOffset();
    float f = 0.0;
    vec2 g = vec2(0.0);
    float s = 100.0;
    float w = 0.5;
    for (int i = 0; i < 6; i++) {
        float fade = octaveFade(s, pxSt);
        if (fade <= 0.0) break; 
        vec2 gi;
        f += fade * w * psrdnoise(s * vec2(2.0, 1.0) * st, 0.0, gi);
        g += fade * w * gi;
        w *= 0.55;
        s *= 2.2;
    }
    return 0.1 * f + 0.15 * length(g);
}


vec2 inkSeed(int ink) {
    vec4 m = onehot4(ink);
    return m.x * vec2(17.31, -41.70) + m.y * vec2(-63.12, 12.94)
         + m.z * vec2(38.55, 77.08) + m.w * vec2(-21.86, -90.43);
}




float edgeNoise(vec2 st, int ink, float pxSt) {
    float pxC = pxSt * uFrequency;
    float f1 = octaveFade(3.3, pxC), f2 = octaveFade(8.1, pxC);
    if (uRoughness <= 0.0 || f1 <= 0.0) return 0.0;
    vec2 p = (st + sheetOffset()) * uFrequency + inkSeed(ink);
    float n = 0.6 * f1 * noise2(p * 3.3);
    if (f2 > 0.0) n += 0.4 * f2 * noise2(p * 8.1 + 5.3);
    return n;
}







float roundArea(float d) {
    float a = PI * d * d;
    if (d > 0.5) a -= 4.0 * (d * d * acos(0.5 / d) - 0.5 * sqrt(d * d - 0.25));
    return min(a, 1.0);
}




const float EUCLID_AREA[33] = float[33](
    0.50005, 0.46295, 0.43465, 0.40966, 0.38680, 0.36551, 0.34545, 0.32645,
    0.30832, 0.29094, 0.27423, 0.25812, 0.24255, 0.22748, 0.21284, 0.19862,
    0.18478, 0.17130, 0.15815, 0.14531, 0.13275, 0.12047, 0.10845, 0.09669,
    0.08515, 0.07383, 0.06273, 0.05182, 0.04110, 0.03057, 0.02022, 0.01003,
    0.00000
);

const float ELLIPSE_AREA[33] = float[33](
    0.50000, 0.48087, 0.46158, 0.44192, 0.42162, 0.40022, 0.37653, 0.34814,
    0.32555, 0.30530, 0.28650, 0.26876, 0.25187, 0.23568, 0.22011, 0.20508,
    0.19053, 0.17641, 0.16270, 0.14934, 0.13633, 0.12362, 0.11122, 0.09908,
    0.08720, 0.07557, 0.06417, 0.05299, 0.04202, 0.03123, 0.02064, 0.01024,
    0.00000
);


vec2 cosineArea(float e, bool ellipse) {
    float x = clamp(abs(e), 0.0, 1.0) * 32.0;
    int i = int(min(floor(x), 31.0));
    float f = x - float(i);
    float g0 = ellipse ? ELLIPSE_AREA[i] : EUCLID_AREA[i];
    float g1 = ellipse ? ELLIPSE_AREA[i + 1] : EUCLID_AREA[i + 1];
    float g = mix(g0, g1, f);
    return vec2(e >= 0.0 ? g : 1.0 - g, (g0 - g1) * 32.0);
}




vec2 spotArea(vec2 q, int pattern) {
    vec2 aq = abs(q);
    if (pattern == 1 || pattern == 2) {
        float w = pattern == 1 ? 0.5 : 0.6;
        vec2 c = cos(2.0 * PI * q), sn = sin(2.0 * PI * q);
        vec2 ca = cosineArea(w * c.x + (1.0 - w) * c.y, pattern == 2);
        return vec2(ca.x, ca.y * 2.0 * PI * length(vec2(w * sn.x, (1.0 - w) * sn.y)));
    } else if (pattern == 3) {
        float m = min(max(aq.x, aq.y), 0.5);
        return vec2(4.0 * m * m, 8.0 * m);
    } else if (pattern == 4) {
        float r = aq.x + aq.y;
        if (r >= 1.0) return vec2(1.0, 0.0);
        float sd = r <= 0.5 ? 2.0 * r * r : 1.0 - 2.0 * (1.0 - r) * (1.0 - r);
        return vec2(sd, 4.0 * sqrt(2.0) * min(r, 1.0 - r));
    } else if (pattern == 5) {
        return vec2(min(2.0 * aq.y, 1.0), 2.0);
    } else if (pattern == 6) {
        float m = 1.0 - 2.0 * min(aq.x, aq.y);
        return vec2(1.0 - m * m, 4.0 * m);
    }
    float d = length(q);
    if (d >= 0.7071) return vec2(1.0, 0.0);
    float g = 2.0 * PI * d;
    if (d > 0.5) g -= 8.0 * d * acos(0.5 / d);
    return vec2(roundArea(d), g);
}




const vec3 RISO_INKS[35] = vec3[35](
    vec3(0.000, 0.000, 0.000), 
    vec3(0.137, 0.122, 0.125), 
    vec3(0.196, 0.333, 0.643), 
    vec3(0.239, 0.333, 0.533), 
    vec3(0.000, 0.471, 0.749), 
    vec3(0.384, 0.659, 0.898), 
    vec3(0.369, 0.784, 0.898), 
    vec3(0.510, 0.847, 0.835), 
    vec3(0.000, 0.514, 0.541), 
    vec3(0.251, 0.439, 0.376), 
    vec3(0.000, 0.663, 0.361), 
    vec3(0.404, 0.702, 0.275), 
    vec3(0.318, 0.431, 0.353), 
    vec3(1.000, 0.910, 0.000), 
    vec3(1.000, 0.710, 0.067), 
    vec3(1.000, 0.682, 0.231), 
    vec3(0.965, 0.627, 0.302), 
    vec3(1.000, 0.424, 0.184), 
    vec3(1.000, 0.400, 0.369), 
    vec3(1.000, 0.557, 0.569), 
    vec3(0.945, 0.314, 0.376), 
    vec3(0.824, 0.318, 0.369), 
    vec3(0.569, 0.306, 0.447), 
    vec3(0.616, 0.478, 0.824), 
    vec3(0.467, 0.365, 0.478), 
    vec3(0.463, 0.357, 0.655), 
    vec3(0.573, 0.373, 0.322), 
    vec3(0.533, 0.537, 0.541), 
    vec3(0.733, 0.545, 0.255), 
    vec3(0.675, 0.576, 0.431), 
    vec3(1.000, 0.282, 0.690), 
    vec3(1.000, 0.455, 0.467), 
    vec3(0.965, 0.314, 0.345), 
    vec3(1.000, 0.925, 0.000), 
    vec3(0.890, 0.929, 0.333)  
);

vec3 inkRGB(int i) {
    return RISO_INKS[clamp(i, 0, 34)];
}







const vec3 PROCESS_C = vec3(0.000, 0.471, 0.749); 
const vec3 PROCESS_M = vec3(1.000, 0.282, 0.690); 
const vec3 PROCESS_Y = vec3(1.000, 0.910, 0.000); 
const vec3 PROCESS_K = vec3(0.000, 0.000, 0.000); 



float coverageFor(float target, float T) {
    return clamp((1.0 - target) / max(1.0 - T, 1e-4), 0.0, 1.0);
}










vec4 separate(vec3 rho) {
    float dark = 1.0 - max(max(rho.r, rho.g), rho.b);
    float kDark = pow(dark, mix(4.0, 1.0, uBlackGen));

    vec3 tk = toLinear(PROCESS_K);
    float aK = coverageFor(1.0 - kDark, dot(tk, vec3(0.2126, 0.7152, 0.0722)));
    vec3 target = clamp(rho / max(1.0 - aK * (1.0 - tk), 1e-4), 0.0, 1.0);

    
    mat3 t = mat3(toLinear(PROCESS_C), toLinear(PROCESS_M), toLinear(PROCESS_Y));

    vec3 a = vec3(0.0);
    for (int i = 0; i < 9; i++) {
        vec3 sel = onehot3(i - 3 * (i / 3));
        vec3 tCh = vec3(dot(t[0], sel), dot(t[1], sel), dot(t[2], sel)); 
        vec3 m = mix(1.0 - a * (1.0 - tCh), vec3(1.0), sel);              
        float c = coverageFor(dot(target, sel) / max(m.x * m.y * m.z, 1e-4), dot(tCh, sel));
        a = mix(a, vec3(c), sel);
    }

    float limit = uInkLimit / 100.0;
    float cmy = a.x + a.y + a.z;
    if (cmy + aK > limit) a *= max(limit - aK, 0.0) / max(cmy, 1e-4);

    vec4 cov = vec4(a, aK);
    cov += uDotGain * 4.0 * cov * (1.0 - cov);
    return clamp(cov, 0.0, 1.0);
}








float cover(float a, float sEdge, float g, float width) {
    if (a <= 0.0) return 0.0;
    if (a >= 1.0) return 1.0;
    float aw = max(0.7 * g * width, 0.8 * width * width);
    float sLo = max(sEdge - aw, 0.0), sHi = min(sEdge + aw, 1.0);
    return clamp((a - sLo) / max(sHi - sLo, 1e-5), 0.0, 1.0);
}


vec3 inkTransmittance(vec3 inkColor, float fibre) {
    float density = uInkDensity * (1.0 - PAPER_FIBRE * 0.15 * fibre);
    return mix(vec3(1.0), toLinear(inkColor), clamp(density, 0.0, 1.0));
}

float insideImage(vec2 uv) {
    return step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = winSrcUV(fragCoord);
    float aspect = winSrcAspect();
    vec2 st = vec2(uv.x * aspect, uv.y); 

    float pxSt = max(length(dFdx(st)), length(dFdy(st)));
    float pxCell = uFrequency * pxSt; 
    float fibre = paperFibre(st, pxSt);

    vec4 inkOn = vec4(uInk1On, uInk2On, uInk3On, uInk4On);
    vec4 inkAngle = vec4(uInk1Angle, uInk2Angle, uInk3Angle, uInk4Angle);
    vec3 color1 = inkRGB(uInk1Color), color2 = inkRGB(uInk2Color);
    vec3 color3 = inkRGB(uInk3Color), color4 = inkRGB(uInk4Color);

    
    
    float toneRadius = 0.5 / uFrequency;

    
    
    vec2 shift1 = inkShift(0, uInk1Shift), shift2 = inkShift(1, uInk2Shift);
    vec2 shift3 = inkShift(2, uInk3Shift), shift4 = inkShift(3, uInk4Shift);
    bool sharedSep = shift1 == shift2 && shift1 == shift3 && shift1 == shift4;
    vec4 sharedCov = vec4(0.0);

    vec3 paper = toLinear(uPaperColor) * (1.0 - PAPER_FIBRE * 0.35 * fibre);
    vec3 printed = paper;
    vec3 mean = paper;

    for (int ink = 0; ink < 4; ink++) {
        vec4 sel = onehot4(ink);
        vec2 shift = sel.x * shift1 + sel.y * shift2 + sel.z * shift3 + sel.w * shift4;
        float ang = radians(dot(inkAngle, sel));
        float cs = cos(ang), sn = sin(ang);
        mat2 rot = mat2(cs, -sn, sn, cs);

        
        
        vec2 p = st - shift;
        vec2 q = fract(uFrequency * (rot * p)) - 0.5;

        float a;
        if (sharedSep && ink > 0) {
            a = dot(sharedCov, sel);
        } else {
            vec2 suv = vec2(p.x / aspect, p.y);
            sharedCov = separate(sampleArea(suv, toneRadius)) * insideImage(suv);
            a = dot(sharedCov, sel);
        }
        a *= dot(inkOn, sel);
        a = clamp(a + 0.02 * sheetVariation(ink).z * 4.0 * a * (1.0 - a), 0.0, 1.0); 

        vec2 sg = spotArea(q, uPattern);
        float noise = uRoughness * 0.15 * edgeNoise(st, ink, pxSt);
        float sharp = cover(a, sg.x - noise * sg.y, sg.y, pxCell);

        vec3 T = inkTransmittance(sel.x * color1 + sel.y * color2 + sel.z * color3 + sel.w * color4, fibre);
        printed *= 1.0 - sharp * (1.0 - T);
        
        mean *= 1.0 - a * (1.0 - T);
    }

    float distant = smoothstep(0.35, 0.7, pxCell);
    fragColor = vec4(toSrgb(mix(printed, mean, distant)), 1.0);
}
