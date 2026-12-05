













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



uniform vec3  u_paperColor;   // label="Paper color", ui=color, value=(0.96, 0.945, 0.91), desc=off-white / cream stock, random=0
uniform float u_grainScale;   // label="Grain scale", value=0.18, min=0.1, max=3.0, step=0.01, desc=grain plate zoom (PS Pattern Overlay scale), random=0
uniform float u_grainOpacity; // label="Grain opacity", value=0.85, min=0.0, max=1.0, step=0.01, desc=Pattern Overlay opacity (PS default 50%)
uniform float u_grainSoftness;// label="Grain softness", value=0.50, min=0.0, max=0.5, step=0.01, desc=0 = true PS Hard Mix step, higher keeps midtone gradient
uniform float u_grainContrast;// label="Grain contrast", value=1.00, min=0.5, max=3.0, step=0.01, desc=stretch grain around mid-grey; widens the tone range that speckles

const float INK_CONTRAST = -0.25; 


uniform float u_ch1_on;   // label="Ink 1", ui=switch, value=1.0, min=0.0, max=1.0, step=1.0, random=0
uniform int   u_ch1_ink;  // label="Color 1", ui=option-slider, value=20, options=[Black:0|Black Simulated:1|Risofederal Blue:2|Medium Blue:3|Blue:4|Cornflower:5|Aqua:6|Mint:7|Teal:8|Hunter Green:9|Green:10|Kelly Green:11|Moss:12|Yellow:13|Sunflower:14|Melon:15|Apricot:16|Orange:17|Red:18|Coral:19|Bright Red:20|Marine Red:21|Burgundy:22|Violet:23|Grape:24|Purple:25|Brown:26|Light Grey:27|Flat Gold:28|Metallic Gold:29|Fluorescent Pink:30|Fluorescent Orange:31|Fluorescent Red:32|Fluorescent Yellow:33|Fluorescent Green:34]
uniform vec3  u_ch1_bwA;  // label=(Ink 1 reds, Ink 1 yellows, Ink 1 greens), value=(-0.78, 1.90, 3.00), min=-2.0, max=3.0, step=0.01
uniform vec3  u_ch1_bwB;  // label=(Ink 1 cyans, Ink 1 blues, Ink 1 magentas), value=(3.00, 3.00, 3.00), min=-2.0, max=3.0, step=0.01
uniform vec2  u_ch1_reg;  // label="Ink 1 shift", value=(0.0, 0.0), min=-0.01, max=0.01, step=0.001


uniform float u_ch2_on;   // label="Ink 2", ui=switch, value=1.0, min=0.0, max=1.0, step=1.0, random=0
uniform int   u_ch2_ink;  // label="Color 2", ui=option-slider, value=4, options=[Black:0|Black Simulated:1|Risofederal Blue:2|Medium Blue:3|Blue:4|Cornflower:5|Aqua:6|Mint:7|Teal:8|Hunter Green:9|Green:10|Kelly Green:11|Moss:12|Yellow:13|Sunflower:14|Melon:15|Apricot:16|Orange:17|Red:18|Coral:19|Bright Red:20|Marine Red:21|Burgundy:22|Violet:23|Grape:24|Purple:25|Brown:26|Light Grey:27|Flat Gold:28|Metallic Gold:29|Fluorescent Pink:30|Fluorescent Orange:31|Fluorescent Red:32|Fluorescent Yellow:33|Fluorescent Green:34]
uniform vec3  u_ch2_bwA;  // label=(Ink 2 reds, Ink 2 yellows, Ink 2 greens), value=(2.08, 1.50, -2.00), min=-2.0, max=3.0, step=0.01
uniform vec3  u_ch2_bwB;  // label=(Ink 2 cyans, Ink 2 blues, Ink 2 magentas), value=(-0.50, 0.96, -2.00), min=-2.0, max=3.0, step=0.01
uniform vec2  u_ch2_reg;  // label="Ink 2 shift", value=(0.000, -0.002), min=-0.01, max=0.01, step=0.001


uniform float u_ch3_on;   // label="Ink 3", ui=switch, value=1.0, min=0.0, max=1.0, step=1.0, random=0
uniform int   u_ch3_ink;  // label="Color 3", ui=option-slider, value=13, options=[Black:0|Black Simulated:1|Risofederal Blue:2|Medium Blue:3|Blue:4|Cornflower:5|Aqua:6|Mint:7|Teal:8|Hunter Green:9|Green:10|Kelly Green:11|Moss:12|Yellow:13|Sunflower:14|Melon:15|Apricot:16|Orange:17|Red:18|Coral:19|Bright Red:20|Marine Red:21|Burgundy:22|Violet:23|Grape:24|Purple:25|Brown:26|Light Grey:27|Flat Gold:28|Metallic Gold:29|Fluorescent Pink:30|Fluorescent Orange:31|Fluorescent Red:32|Fluorescent Yellow:33|Fluorescent Green:34]
uniform vec3  u_ch3_bwA;  // label=(Ink 3 reds, Ink 3 yellows, Ink 3 greens), value=(0.44, -2.00, 3.00), min=-2.0, max=3.0, step=0.01
uniform vec3  u_ch3_bwB;  // label=(Ink 3 cyans, Ink 3 blues, Ink 3 magentas), value=(3.00, 3.00, 3.00), min=-2.0, max=3.0, step=0.01
uniform vec2  u_ch3_reg;  // label="Ink 3 shift", value=(0.003, -0.001), min=-0.01, max=0.01, step=0.001


uniform float u_ch4_on;   // label="Ink 4", ui=switch, value=0.0, min=0.0, max=1.0, step=1.0, random=0
uniform int   u_ch4_ink;  // label="Color 4", ui=option-slider, value=0, options=[Black:0|Black Simulated:1|Risofederal Blue:2|Medium Blue:3|Blue:4|Cornflower:5|Aqua:6|Mint:7|Teal:8|Hunter Green:9|Green:10|Kelly Green:11|Moss:12|Yellow:13|Sunflower:14|Melon:15|Apricot:16|Orange:17|Red:18|Coral:19|Bright Red:20|Marine Red:21|Burgundy:22|Violet:23|Grape:24|Purple:25|Brown:26|Light Grey:27|Flat Gold:28|Metallic Gold:29|Fluorescent Pink:30|Fluorescent Orange:31|Fluorescent Red:32|Fluorescent Yellow:33|Fluorescent Green:34]
uniform vec3  u_ch4_bwA;  // label=(Ink 4 reds, Ink 4 yellows, Ink 4 greens), value=(0.4, 0.6, 0.4), min=-2.0, max=3.0, step=0.01
uniform vec3  u_ch4_bwB;  // label=(Ink 4 cyans, Ink 4 blues, Ink 4 magentas), value=(0.6, 0.2, 0.8), min=-2.0, max=3.0, step=0.01
uniform vec2  u_ch4_reg;  // label="Ink 4 shift", value=(0.0, 0.0), min=-0.01, max=0.01, step=0.001


vec3 inkRGB(int i) {
    if (i ==  0) return vec3(0.000, 0.000, 0.000); 
    if (i ==  1) return vec3(0.137, 0.122, 0.125); 
    if (i ==  2) return vec3(0.196, 0.333, 0.643); 
    if (i ==  3) return vec3(0.239, 0.333, 0.533); 
    if (i ==  4) return vec3(0.000, 0.471, 0.749); 
    if (i ==  5) return vec3(0.384, 0.659, 0.898); 
    if (i ==  6) return vec3(0.369, 0.784, 0.898); 
    if (i ==  7) return vec3(0.510, 0.847, 0.835); 
    if (i ==  8) return vec3(0.000, 0.514, 0.541); 
    if (i ==  9) return vec3(0.251, 0.439, 0.376); 
    if (i == 10) return vec3(0.000, 0.663, 0.361); 
    if (i == 11) return vec3(0.404, 0.702, 0.275); 
    if (i == 12) return vec3(0.318, 0.431, 0.353); 
    if (i == 13) return vec3(1.000, 0.910, 0.000); 
    if (i == 14) return vec3(1.000, 0.710, 0.067); 
    if (i == 15) return vec3(1.000, 0.682, 0.231); 
    if (i == 16) return vec3(0.965, 0.627, 0.302); 
    if (i == 17) return vec3(1.000, 0.424, 0.184); 
    if (i == 18) return vec3(1.000, 0.400, 0.369); 
    if (i == 19) return vec3(1.000, 0.557, 0.569); 
    if (i == 20) return vec3(0.945, 0.314, 0.376); 
    if (i == 21) return vec3(0.824, 0.318, 0.369); 
    if (i == 22) return vec3(0.569, 0.306, 0.447); 
    if (i == 23) return vec3(0.616, 0.478, 0.824); 
    if (i == 24) return vec3(0.467, 0.365, 0.478); 
    if (i == 25) return vec3(0.463, 0.357, 0.655); 
    if (i == 26) return vec3(0.573, 0.373, 0.322); 
    if (i == 27) return vec3(0.533, 0.537, 0.541); 
    if (i == 28) return vec3(0.733, 0.545, 0.255); 
    if (i == 29) return vec3(0.675, 0.576, 0.431); 
    if (i == 30) return vec3(1.000, 0.282, 0.690); 
    if (i == 31) return vec3(1.000, 0.455, 0.467); 
    if (i == 32) return vec3(0.965, 0.314, 0.345); 
    if (i == 33) return vec3(1.000, 0.925, 0.000); 
    return vec3(0.890, 0.929, 0.333);              
}




float bwMix(vec3 c, vec3 wA, vec3 wB) {
    float mn = min(min(c.r, c.g), c.b);
    vec3 cc = c - mn;
    float Y = min(cc.r, cc.g); 
    float C = min(cc.g, cc.b); 
    float M = min(cc.r, cc.b); 
    float r = cc.r - max(Y, M);
    float g = cc.g - max(Y, C);
    float b = cc.b - max(C, M);
    float gray = mn
        + r * wA.x + Y * wA.y + g * wA.z   
        + C * wB.x + b * wB.y + M * wB.z;  
    return clamp(gray, 0.0, 1.0);
}











const float GRAIN_ANG[4]  = float[4](0.0, 1.0472, 2.0944, 0.5236); 
const vec2  GRAIN_OFF[4]  = vec2[4](
    vec2(0.000, 0.000),
    vec2(0.370, 0.620),
    vec2(0.710, 0.190),
    vec2(0.130, 0.840)
);

vec3 grainSample(vec2 uv, int layer) {
    vec2 ts = vec2(textureSize(iChannel2, 0));
    float aspect = winSrcAspect();
    vec2 imgUV = vec2(uv.x * aspect, uv.y);

    
    
    float a = GRAIN_ANG[layer];
    float s = sin(a), c = cos(a);
    imgUV = mat2(c, -s, s, c) * imgUV + GRAIN_OFF[layer];

    
    vec2 g = fract(imgUV * winSrcResolution().y / (ts * max(u_grainScale, 0.01)));
    return texture(iChannel2, g).rgb;
}

float grainTone(vec2 uv, int layer) {
    vec3 g = grainSample(uv, layer);
    float t = dot(g, vec3(0.299, 0.587, 0.114));
    
    
    
    
    return clamp((t - 0.5) * u_grainContrast + 0.5, 0.0, 1.0);
}






float vividLight(float base, float blend) {
    if (blend <= 0.5) {
        float d = max(2.0 * blend, 1e-4);
        return 1.0 - min(1.0, (1.0 - base) / d);
    } else {
        float d = max(2.0 * (1.0 - blend), 1e-4);
        return min(1.0, base / d);
    }
}





float hardMixOpacity(float base, float blend, float opacity, float softness) {
    float t = base + blend;
    float hard = (softness < 1e-4)
        ? step(1.0, t)
        : smoothstep(1.0 - softness, 1.0 + softness, t);
    float vivid = clamp(vividLight(base, blend), 0.0, 1.0);
    
    
    float blended = mix(vivid, hard, opacity);
    return mix(base, blended, opacity);
}

float bwStage(vec3 src, vec3 bwA, vec3 bwB, float contrast) {
    float tone = bwMix(src, bwA, bwB);
    
    
    return clamp((tone - 0.5) * (1.0 + contrast) + 0.5, 0.0, 1.0);
}

vec3 grainHardMixStage(float tone, vec2 uv, vec2 reg, int layer) {
    
    
    float grain = grainTone(uv + reg, layer);
    float mixed = hardMixOpacity(tone, grain, u_grainOpacity, u_grainSoftness);
    return vec3(mixed);
}

vec3 screenColorStage(vec3 layer, int inkIdx) {
    
    
    
    
    return 1.0 - (1.0 - layer) * (1.0 - inkRGB(inkIdx));
}


vec3 inkLayer(float on, int inkIdx, vec3 bwA, vec3 bwB, vec2 reg, vec2 uv, int layer) {
    if (on < 0.5) return vec3(1.0);

    vec2 suv = clamp(uv + reg, 0.0, 1.0);
    vec3 src = texture(iChannel0, winBufUV(suv * winSrcResolution())).rgb;

    float tone = bwStage(src, bwA, bwB, INK_CONTRAST);
    vec3 layerColor = grainHardMixStage(tone, uv, reg, layer);
    return screenColorStage(layerColor, inkIdx);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = winSrcUV(fragCoord);

    
    vec3 result = u_paperColor;
    result *= inkLayer(u_ch1_on, u_ch1_ink, u_ch1_bwA, u_ch1_bwB, u_ch1_reg, uv, 0);
    result *= inkLayer(u_ch2_on, u_ch2_ink, u_ch2_bwA, u_ch2_bwB, u_ch2_reg, uv, 1);
    result *= inkLayer(u_ch3_on, u_ch3_ink, u_ch3_bwA, u_ch3_bwB, u_ch3_reg, uv, 2);
    result *= inkLayer(u_ch4_on, u_ch4_ink, u_ch4_bwA, u_ch4_bwB, u_ch4_reg, uv, 3);

    fragColor = vec4(clamp(result, 0.0, 1.0), 1.0);
}
