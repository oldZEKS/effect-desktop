
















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









precision highp int;








#define GEN_ZERO min(int(iResolution.x), 0)

uvec3 genPcg3(uvec3 v) {
    v = v * 1664525u + 1013904223u;
    v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y;
    v ^= v >> 16u;
    v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y;
    return v;
}

uvec3 genCellHash(ivec2 cell, uint seed) {
    return genPcg3(uvec3(uvec2(cell), seed));
}


float genUnit(uint x) { return float(x >> 8u) * (1.0 / 16777216.0); }
vec2 genUnit2(uvec2 x) { return vec2(x >> 8u) * (1.0 / 16777216.0); }
vec3 genUnit3(uvec3 x) { return vec3(x >> 8u) * (1.0 / 16777216.0); }


float genNext(inout uint state) {
    state = state * 747796405u + 2891336453u;
    uint w = ((state >> ((state >> 28u) + 4u)) ^ state) * 277803737u;
    return genUnit((w >> 22u) ^ w);
}








vec2 genNoise2(vec2 p, uint seed) {
    vec2 i = floor(p), f = p - i;
    ivec2 c = ivec2(i);
    vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
    uvec3 h00 = genCellHash(c, seed), h10 = genCellHash(c + ivec2(1, 0), seed);
    uvec3 h01 = genCellHash(c + ivec2(0, 1), seed), h11 = genCellHash(c + ivec2(1, 1), seed);
    vec4 a = vec4(genUnit2(h00.xy), genUnit2(uvec2(h00.z, (h00.x ^ h00.y) << 8u))) * 2.0 - 1.0;
    vec4 b = vec4(genUnit2(h10.xy), genUnit2(uvec2(h10.z, (h10.x ^ h10.y) << 8u))) * 2.0 - 1.0;
    vec4 d = vec4(genUnit2(h01.xy), genUnit2(uvec2(h01.z, (h01.x ^ h01.y) << 8u))) * 2.0 - 1.0;
    vec4 e = vec4(genUnit2(h11.xy), genUnit2(uvec2(h11.z, (h11.x ^ h11.y) << 8u))) * 2.0 - 1.0;
    vec2 fa = f, fb = f - vec2(1, 0), fd = f - vec2(0, 1), fe = f - vec2(1, 1);
    vec2 va = vec2(dot(a.xy, fa), dot(a.zw, fa)), vb = vec2(dot(b.xy, fb), dot(b.zw, fb));
    vec2 vd = vec2(dot(d.xy, fd), dot(d.zw, fd)), ve = vec2(dot(e.xy, fe), dot(e.zw, fe));
    return mix(mix(va, vb, u.x), mix(vd, ve, u.x), u.y);
}


float genNoise(vec2 p, uint seed) {
    vec2 i = floor(p), f = p - i;
    ivec2 c = ivec2(i);
    vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
    vec2 g00 = genUnit2(genCellHash(c, seed).xy) * 2.0 - 1.0;
    vec2 g10 = genUnit2(genCellHash(c + ivec2(1, 0), seed).xy) * 2.0 - 1.0;
    vec2 g01 = genUnit2(genCellHash(c + ivec2(0, 1), seed).xy) * 2.0 - 1.0;
    vec2 g11 = genUnit2(genCellHash(c + ivec2(1, 1), seed).xy) * 2.0 - 1.0;
    float a = dot(g00, f), b = dot(g10, f - vec2(1, 0));
    float d = dot(g01, f - vec2(0, 1)), e = dot(g11, f - vec2(1, 1));
    return mix(mix(a, b, u.x), mix(d, e, u.x), u.y);
}



float genResolved(float size, float footprint) {
    return 1.0 - smoothstep(0.5, 1.5, footprint / max(size, 1e-6));
}











struct GenFrame {
    vec2 mm;         
    vec2 halfSize;   
    float mmPerPx;   
    float footprint; 
    vec2 texel;      
};

GenFrame genFrame(vec2 fragCoord, float spanMm, float scale) {
    vec2 res = winSrcResolution();
    GenFrame f;
    f.mmPerPx = spanMm / (scale * min(res.x, res.y));
    f.mm = (winSrcCoord(fragCoord) - 0.5 * res) * f.mmPerPx;
    f.halfSize = 0.5 * res * f.mmPerPx;
    f.texel = winActive() ? iWindowSize / iResolution.xy : vec2(1.0);
    
    
    f.footprint = f.mmPerPx * max(max(f.texel.x, f.texel.y), 1.0);
    return f;
}








#define PULP_HEIGHT_RANGE_MM 2.0

uint pulpLayerSeed(uint seed, uint layer) {
    return genPcg3(uvec3(seed, layer, 0x632be5abu)).x;
}






float pulpRelief(float relief) { return max(relief, 0.001); }


vec2 pulpGrain(vec2 mm, float angle) {
    float a = radians(angle);
    return mat2(cos(a), -sin(a), sin(a), cos(a)) * mm;
}





float pulpCloud(vec2 p, uint seed, float fp, float size) {
    float cloud = 0.0, scale = size;
    for (int i = 0; i < 2 + GEN_ZERO; i++) {
        float fade = 1.0 - smoothstep(0.25, 0.5, fp / scale);
        cloud += (i == 0 ? 2.5 : 1.25) * fade * genNoise(p / scale + 31.0 * float(i), pulpLayerSeed(seed, 1u + uint(i)));
        scale /= 2.35;
    }
    return cloud;
}



float pulpPress(float smoothing) { return 0.67 * smoothing / (1.0 - 0.95 * smoothing); }






float pulpPackColored(float cover, float pick) {
    return (min(floor(pick * 8.0), 7.0) * 32.0 + floor(cover * 31.0 + 0.5)) / 255.0;
}


vec2 pulpUnpackColored(float a) {
    float b = floor(a * 255.0 + 0.5), idx = floor(b / 32.0);
    return vec2((b - idx * 32.0) / 31.0, (idx + 0.5) / 4.0 - 1.0);
}

vec2 pulpPackHeight(float heightMm) {
    float v = clamp(heightMm / (2.0 * PULP_HEIGHT_RANGE_MM) + 0.5, 0.0, 1.0) * 65535.0;
    float hi = floor(v / 256.0);
    return vec2(hi, floor(v - hi * 256.0)) / 255.0;
}

float pulpUnpackHeight(vec2 rg) {
    vec2 b = floor(rg * 255.0 + 0.5);
    return ((b.x * 256.0 + b.y) / 65535.0 - 0.5) * 2.0 * PULP_HEIGHT_RANGE_MM;
}






uniform vec3 paper_color; // value=(0.9373,0.9176,0.9020), hidden
uniform float ink_amount; // value=1.0, hidden
uniform float paper_size; // value=100.0, hidden
uniform float grain_angle; // value=95.0, hidden
uniform float paper_seed; // value=0.0, hidden
uniform float fiber_tone; // value=0.04, hidden
uniform float cloud_size; // value=4.0, hidden
uniform float mottle; // value=0.0, hidden
uniform float fiber_height; // value=0.056, hidden
uniform vec3 fiber_color; // value=(0.8196,0.7922,0.7529), hidden
uniform float color_variety; // value=0.03, hidden
uniform int pattern; // value=0, hidden
uniform float pattern_size; // value=1.0, hidden
uniform float pattern_depth; // value=0.03, hidden
uniform float felt_height; // value=0.0, hidden
uniform float felt_size; // value=1.2, hidden
uniform float coating; // value=0.0, hidden
uniform float calender; // value=0.0, hidden
uniform float ink_texture; // value=0.15, hidden
uniform float feathering; // value=0.5, hidden
uniform float grain_deform; // value=1.0, hidden
uniform float absorbency; // value=1.0, hidden
uniform float light_angle; // value=50.0, hidden
uniform float light_height; // value=28.0, hidden
uniform float shading; // value=1.0, hidden
uniform float sheen; // value=0.0, hidden
uniform float ink_sheen; // value=0.0, hidden



#define PULP_DEFORM_MAX_PX 56.0


#define PULP_FEATHER_MM 1.4
#define PULP_FEATHER_READS 8.0


#define PULP_FEATHER_FLAT 0.357

#define PULP_LEVEL_MM 0.35




#define PULP_INK_LOW -0.25
#define PULP_INK_HIGH 0.2


#define PULP_REACH_LOW 0.1
#define PULP_REACH_HIGH 0.3



#define PULP_INK_PATTERN 0.5



#define PULP_GLARE_REACH 0.6


#define PULP_GLARE_TURN 0.9


#define PULP_GLARE_SIZE 0.2


#define PULP_GLARE_ROUGH 0.35




vec3 pulpTurnHue(vec3 srgb, float turn) {
    vec3 lab = linearToOklab(sRGBToLinear(srgb));
    float c = cos(6.2831853 * turn), s = sin(6.2831853 * turn);
    lab.yz *= mix(1.0, max(0.12 / max(length(lab.yz), 1e-4), 1.0), min(4.0 * abs(turn), 1.0));
    return clamp(linearTosRGB(oklabToLinear(vec3(lab.x, c * lab.y - s * lab.z, s * lab.y + c * lab.z))), 0.0, 1.0);
}

float pulpHeightAt(ivec2 px, ivec2 last) {
    return pulpUnpackHeight(texelFetch(iChannel0, clamp(px, ivec2(0), last), 0).rg);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 px = ivec2(fragCoord);
    ivec2 last = textureSize(iChannel0, 0) - 1;
    vec4 surface = texelFetch(iChannel0, px, 0);
    float h = pulpUnpackHeight(surface.rg);
    float hl = pulpHeightAt(px - ivec2(1, 0), last), hr = pulpHeightAt(px + ivec2(1, 0), last);
    float hd = pulpHeightAt(px - ivec2(0, 1), last), hu = pulpHeightAt(px + ivec2(0, 1), last);

    
    GenFrame g = genFrame(fragCoord, paper_size, 1.0);
    vec2 texelMm = g.mmPerPx * g.texel;
    vec2 slope = vec2(hr - hl, hu - hd) / (2.0 * texelMm);
    float steep = length(slope);
    
    
    vec3 n = normalize(vec3(-shading * slope, 1.0));

    
    
    
    float azimuth = radians(light_angle), elevation = radians(light_height);
    vec3 L = vec3(cos(azimuth) * cos(elevation), -sin(azimuth) * cos(elevation), sin(elevation));
    const float ambient = 0.3;
    float light = ambient + (1.0 - ambient) * max(dot(n, L), 0.0) / L.z;

    
    
    float fiber = 4.0 * (surface.b - 0.5);
    vec2 colored = pulpUnpackColored(surface.a);
    float cloud = pulpCloud(pulpGrain(g.mm, grain_angle), uint(paper_seed + 0.5), g.footprint, cloud_size);

    
    
    vec2 deformPx = (1.0 - coating) * grain_deform * 0.15 * slope / texelMm;
    float reach = length(deformPx);
    if (reach > 0.5 * PULP_DEFORM_MAX_PX) deformPx *= 0.5 * PULP_DEFORM_MAX_PX / reach;
    vec2 uv = (fragCoord + deformPx) / iResolution.xy;
    vec3 image = texture(iChannel7, uv).rgb;
    
    
    
    
    
    
    
    
    
    
    
    float open = (1.0 - coating) * (1.0 - coating);
    if (feathering * open > 0.0) {
        float wick = open * clamp(0.35 - 0.9 * fiber, 0.0, 1.5);
        float far_px = min(feathering * wick * PULP_FEATHER_MM / max(texelMm.x, texelMm.y), 0.5 * PULP_DEFORM_MAX_PX);
        vec2 creep = vec2(-slope.y, slope.x) / (steep + PULP_FEATHER_FLAT * pulpRelief(fiber_height) / (1.0 + pulpPress(calender))) / iResolution.xy * far_px;
        
        
        
        int reads = int(clamp(ceil(0.4 * far_px), 3.0, PULP_FEATHER_READS));
        for (int i = 1; i <= reads; i++) {
            float t = float(i) / float(reads);
            vec3 far = min(textureLod(iChannel7, uv + t * creep, 0.0).rgb, textureLod(iChannel7, uv - t * creep, 0.0).rgb);
            image = min(image, mix(vec3(1.0), far, 1.0 - 0.55 * t));
        }
    }

    
    
    
    float inkAccept = max(1.0 + absorbency * (0.1 * cloud - 0.12 * fiber), 0.0) * (1.0 - min(0.4 * absorbency, 0.9) * colored.x);
    
    
    
    
    
    
    
    
    
    
    float lumpy = smoothstep(0.5, 2.0, felt_height / pulpRelief(fiber_height));
    ivec2 ring = ivec2(clamp(max(PULP_LEVEL_MM, lumpy * 0.4 * felt_size) / texelMm, vec2(2.0), vec2(24.0)) + 0.5);
    ivec2 diag = ivec2(0.7071 * vec2(ring) + 0.5);
    float r0 = pulpHeightAt(px + ivec2(ring.x, 0), last), r1 = pulpHeightAt(px - ivec2(ring.x, 0), last);
    float r2 = pulpHeightAt(px + ivec2(0, ring.y), last), r3 = pulpHeightAt(px - ivec2(0, ring.y), last);
    float r4 = pulpHeightAt(px + diag, last), r5 = pulpHeightAt(px - diag, last);
    float r6 = pulpHeightAt(px + ivec2(diag.x, -diag.y), last), r7 = pulpHeightAt(px + ivec2(-diag.x, diag.y), last);
    float level = 0.125 * (r0 + r1 + r2 + r3 + r4 + r5 + r6 + r7);
    float unit = pulpRelief(fiber_height) + felt_height;
    float top = smoothstep(PULP_INK_LOW, PULP_INK_HIGH, (h - level) / unit);
    if (ink_texture > 0.0) {
        
        
        
        
        float crest = max(max(max(r0, r1), max(r2, r3)), max(max(r4, r5), max(r6, r7)));
        top = max(top, 1.0 - smoothstep(PULP_REACH_LOW, PULP_REACH_HIGH, (crest - h) / unit));
    }
    
    
    
    if (pattern > 0) {
        float lost = pattern_depth * (1.0 - genResolved((pattern == 1 ? 0.3 : 0.5) * pattern_size, g.footprint));
        top = mix(top, PULP_INK_PATTERN, min(lost / unit, 1.0) * step(0.0, ink_texture));
    }
    inkAccept *= ink_texture > 0.0 ? 1.0 - ink_texture * (1.0 - top) : 1.0 - 0.7 * ink_texture * (1.0 - 2.0 * top);

    
    
    vec3 deposit = -log(max(sRGBToLinear(image), vec3(1e-3))) * (inkAccept * ink_amount);

    
    
    
    float turn = 0.5 * sign(colored.y) * pow(abs(colored.y), 1.0 / max(color_variety, 0.02)) * step(0.005, color_variety);
    vec3 lin = min(sRGBToLinear(mix(paper_color, pulpTurnHue(fiber_color, turn), colored.x)), vec3(0.95));
    
    
    
    
    
    
    float tone = fiber_tone * fiber + 0.64 * mottle * cloud;
    vec3 paperLin = pow(lin, vec3(max(1.0 - 2.2 * tone / -log(luminance(lin)), 0.0)));
    vec3 lit = paperLin * exp(-deposit) * light;
    
    
    
    
    
    
    
    if (sheen + ink_sheen > 0.0) {
        vec2 need = PULP_GLARE_TURN * (PULP_GLARE_REACH * L.xy - g.mm / paper_size);
        float off = length(-shading * slope - need);
        float rough = PULP_GLARE_ROUGH * (1.0 - 0.6 * coating) * (1.0 - 0.4 * calender);
        float inked = 1.0 - exp(-dot(deposit, vec3(1.0 / 3.0)));
        const float size = PULP_GLARE_SIZE;
        for (int i = 0; i < 2; i++) {
            float r = i == 0 ? rough : 0.6 * rough;
            float amount = i == 0 ? 0.6 * sheen : 0.4 * ink_sheen * inked;
            lit += amount * size * size / (size * size + r * r) * (1.0 - smoothstep(size - 1.2 * r, size + 1.2 * r, off));
        }
    }
    fragColor = vec4(clamp(linearTosRGB(lit), 0.0, 1.0), 1.0);
}
