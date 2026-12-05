




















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














































vec4 genFiberBytes(uint x) {
    return vec4((uvec4(x) >> uvec4(0u, 8u, 16u, 24u)) & 255u) * (1.0 / 255.0);
}

vec4 genFiberMat(vec2 p, uint seed, float len, float count, vec3 widths, vec2 thick, vec4 lay,
                 float swell, float footprint, float cut, float girth) {
    float cell = 0.5 * len;
    vec2 q = p / cell, base = floor(q);
    float f = footprint / cell;
    float lr = log(widths.y / widths.x);
    float height = 0.0, tone = 0.0, marked = 0.0, top = 0.0, pick = 0.0;
    int slots = int(ceil(count - 0.01));
    
    
    
    
    float far = max(1.0, 0.05 + widths.y * swell / cell + f);
    far *= 1.001 * far;
    
    
    
    
    
    
    
    float wcap = girth * (1.0 - f);
    vec2 wall = 1.001 * vec2(1.0 + lay.z * lay.z, f * f);
    for (int y = -1; y <= 1 + GEN_ZERO; y++)
    for (int x = -1; x <= 1 + GEN_ZERO; x++) {
        ivec2 c = ivec2(base) + ivec2(x, y);
        uvec3 h = genCellHash(c, seed);
        uvec3 salt = uvec3(0u);
        for (int s = 0; s < slots + GEN_ZERO; s++) {
            
            
            salt += uvec3(0x9e3779b9u, 0x85ebca6bu, 0xc2b2ae35u);
            uvec3 k = (h ^ salt) * 747796405u + 2891336453u;
            k ^= k >> 15u; k *= 277803737u;
            
            
            vec4 ra = genFiberBytes(k.x ^ (k.y >> 13u));
            if (float(s) + 0.996 * ra.w >= count) continue;
            vec2 d = q - vec2(c) - (ra.xy + ra.zw * (1.0 / 256.0));
            if (dot(d, d) >= far) continue;
            vec4 rb = genFiberBytes(k.y ^ (k.z >> 13u)), rc = genFiberBytes(k.z ^ (k.x >> 13u));
            float wmm = widths.x * exp(lr * rb.x * mix(1.0, rb.x, widths.z));
            float w = min(wmm * swell / cell, wcap);
            float bend = lay.y * (2.0 * rb.w - 1.0);
            float sbend = 0.6 * lay.y * (2.0 * rc.x - 1.0);
            float sway = abs(bend) + 0.4 * abs(sbend);
            
            
            float room = mix(0.45, 1.0, rb.y);
            float hl = max(min(room, 1.0 - w - f), 0.05);
            float reach = hl + w + f, w0 = w, hl0 = hl;
            if (dot(d, d) >= reach * reach) continue;
            
            
            bool mark = ra.z + ra.w * (1.0 / 256.0) < lay.w;
            float whole = mark ? mix(cut, 1.0, rb.y * rb.y * rb.y) : 1.0;
            hl *= whole;
            w = mix(0.7 * hl, w, whole);
            hl *= inversesqrt(1.0 + sway * sway);
            w = min(w, mix(1.0, 0.45, whole) * hl); 
            
            
            
            float ha = 0.7853982 * lay.x * (2.0 * rb.z - 1.0);
            float ta = ha * (1.0 + ha * ha * (0.3333 + 0.162 * ha * ha));
            vec2 dir = vec2(1.0 - ta * ta, 2.0 * ta) / (1.0 + ta * ta);
            float u = dot(d, dir), t = u / hl;
            if (abs(t) >= 1.0) continue;
            float line = hl * (bend * t * t + sbend * t * (1.0 - t * t));
            float slope = 2.0 * bend * t + sbend * (1.0 - 3.0 * t * t);
            
            float off = dot(d, vec2(-dir.y, dir.x)) - line, lean = 1.0 + slope * slope;
            if (off * off >= (w * w * wall.x + wall.y) * lean) continue;
            float v = off * inversesqrt(lean);
            float ends = clamp((hl - abs(u)) / (2.0 * w), 0.0, 1.0);
            float wide = w * mix(0.7, 1.0, rc.y) * ends * (2.0 - ends);
            float depth = rc.z; 
            float soft = lay.z * depth * wide;
            float bump = max(1.0 - v * v / (wide * wide + f * f + soft * soft), 0.0);
            float cover = wide * inversesqrt(wide * wide + f * f) * bump * bump;
            height += cover * thick.x * mix(1.0, sqrt(w * cell / widths.y), thick.y) * mix(0.6, 1.0, rc.w);
            tone += cover * (1.0 - depth) * (2.0 * rc.w - 1.0);
            if (mark) {
                
                
                
                
                
                float m = cover * (1.0 - depth) * max(min(room, 1.0 - w0), 0.05) / hl0;
                marked += m;
                if (m > top) { top = m; pick = rc.w; }
            }
        }
    }
    return vec4(height, tone, marked, pick);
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





























uniform vec3 paper_color; // label=Paper color, ui=color, value=(0.9373,0.9176,0.9020), random=0
uniform float ink_amount;  // label=Ink, value=1.0, min=0.0, max=1.0, step=0.01, random=0, desc=how much of the image is printed: 0 leaves a blank sheet
uniform float paper_size;  // label=Sheet size, value=180.0, min=10.0, max=600.0, step=1.0, unit=mm, random=0, desc=the short side of the image in millimetres of paper: 100 is a postcard; 210 an A4 sheet. This is the scale of the whole texture
uniform float grain_angle; // label=Grain direction, value=95.0, min=-180.0, max=180.0, step=1.0, unit=deg
uniform float paper_seed;  // label=Seed, value=0.0, min=0.0, max=100.0, step=1.0


// @group Fibers
uniform float fiber_length; // label=Fiber length, value=3.2, min=0.5, max=12.0, step=0.01, unit=mm, desc=how long the fibers are: their width and the sheet's scale stay as they are; only a bundle is never wider than about a third of its length
uniform float fiber_width; // label=Bundle width, value=1.4, min=0.1, max=3.0, step=0.01, unit=mm, desc=the widest bundle
uniform float width_range; // label=Width range, value=14.0, min=1.0, max=40.0, step=0.1, unit=x, desc=how many times wider the widest bundle is than the thinnest fiber
uniform float thin_share; // label=Thin share, value=0.0, min=0.0, max=1.0, step=0.01, desc=0 is as many wide bundles as thin fibers; 1 is mostly thin ones
uniform float fiber_curl; // label=Curl, value=0.5, min=0.0, max=1.0, step=0.01
uniform float fine_count; // label=Short fibers, value=3.0, min=0.0, max=6.0, step=1.0, desc=how much of the pulp is short broken fiber: the fine grain between the long ones. It shows only close up or in a large export
uniform float fiber_tone; // label=Fiber contrast, value=0.04, min=0.0, max=0.3, step=0.001, desc=how much paler or deeper in color one fiber is than the next


// @group Fiber layout
uniform float fiber_cover; // label=Density, value=3.0, min=0.5, max=6.0, step=0.05, desc=how many fibers lie over each other: more is a denser and more even sheet. Long or thin fibers at a high count cost more to draw
uniform float fiber_spread; // label=Spread, value=0.43, min=0.0, max=1.0, step=0.01, desc=0 is all fibers along the grain; 1 is any direction
uniform float clouds; // label=Unevenness, value=0.8, min=0.0, max=2.0, step=0.01, desc=how unevenly the pulp settled: fibers swell where it gathered into clouds and thin out between them
uniform float cloud_size; // label=Cloud size, value=4.0, min=0.5, max=40.0, step=0.1, unit=mm
uniform float mottle; // label=Mottling, value=0.0, min=0.0, max=0.15, step=0.001, desc=the clouds seen as tone: paler where the pulp gathered and deeper in color between. It is what still shows from far away


// @group Surface
uniform float fiber_height; // label=Fiber relief, value=0.056, min=0.0, max=0.2, step=0.001, unit=mm, desc=how high the widest bundle stands: the relief of the whole sheet follows it
uniform float softness; // label=Softness, value=0.09, min=0.0, max=0.25, step=0.005, unit=mm, desc=how far light travels inside the sheet: 0.04 is a coated paper; 0.11 an absorbent one. It rounds every fiber


// @group Colored fibers
uniform float colored_fibers; // label=Amount, value=2.5, min=0.0, max=100.0, step=0.5, random=0, desc=how many fibers of another color lie in a square centimetre: thin ones read as hairs and wide bundles as shives
uniform float colored_length; // label=Length, value=0.05, min=0.05, max=1.0, step=0.01, desc=1 leaves them whole: hairs and shives. Lower cuts most of them short; down to specks
uniform vec3 fiber_color; // label=Color, ui=color, value=(0.8196,0.7922,0.7529), random=0
uniform float color_variety; // label=Color variety, value=0.03, min=0.0, max=1.0, step=0.01, desc=0 is all of them the one color; a little gives a few of another hue; 1 is any hue


// @group Marks
uniform int pattern; // label=Pattern, ui=option-slider, options=[None:0|Wire mark:1|Laid:2|Linen:3|Canvas:4|Hammered:5], value=0, random=0, desc=what a wire or a mould or an embossing roll left in the sheet. Wire mark and Laid are made with the sheet: Smoothing presses them. Linen; Canvas and Hammered are embossed last: Coating and Smoothing leave them as they are
uniform float pattern_size; // label=Pattern size, value=1.0, min=0.15, max=8.0, step=0.01, unit=mm, desc=one wire; one line; one thread or one dent
uniform float pattern_depth; // label=Pattern depth, value=0.03, min=0.0, max=0.2, step=0.001, unit=mm
uniform float felt_height; // label=Felt mark, value=0.0, min=0.0, max=0.2, step=0.001, unit=mm, desc=soft lumps the felt pressed into the wet sheet: the tooth of drawing and watercolor paper
uniform float felt_size; // label=Felt size, value=1.2, min=0.3, max=6.0, step=0.01, unit=mm, desc=the largest lump
uniform float cockle; // label=Waves, value=0.0, min=0.0, max=1.0, step=0.01, unit=mm, random=0, desc=waves left by drying the sheet in the air



// @group Finish
uniform float coating; // label=Coating, value=0.0, min=0.0, max=1.0, step=0.01, random=0, desc=a layer of fine clay or chalk: it fills the hollows between the fibers first; then covers the fibers and their color. Patterns and felt marks show through it. Ink stays on top of it: no feathering
uniform float calender; // label=Smoothing, value=0.0, min=0.0, max=1.0, step=0.01, desc=the sheet run between hard rolls: what stands high is pressed flat and the hollows stay. Fibers; Felt mark; Wire mark and Laid are pressed alike. 0.2 is printer paper; 0.7 a hot-pressed sheet; 1 a glazed one. Ink still feathers on it

// @group Print
uniform float ink_texture; // label=Ink texture, value=0.07, min=-1.0, max=1.0, step=0.01, desc=above 0 the ink touches the tops of the fibers and misses the hollows like a dry press; below 0 it settles in the hollows like a wash
uniform float feathering; // label=Feathering, value=0.5, min=0.0, max=1.0, step=0.01, desc=ink creeps along the fibers: edges grow small feathers. Unsized paper feathers most; a coat stops it
uniform float grain_deform; // label=Edge ripple, value=1.0, min=0.0, max=4.0, step=0.01, desc=the print shifts a little along the slopes of the sheet: edges ripple where they cross a fiber or a lump
uniform float absorbency; // label=Print mottle, value=0.1, min=0.0, max=3.0, step=0.01, desc=ink takes unevenly: more in the clouds; differently on each fiber; less on fibers of another color

// @group Light
uniform float light_angle;  // label=Light angle, value=50.0, min=0.0, max=360.0, step=1.0, unit=deg
uniform float light_height; // label=Light height, value=28.0, min=10.0, max=90.0, step=1.0, unit=deg, desc=low light rakes the sheet and deepens the relief; high light flattens it
uniform float shading;      // label=Shading, value=1.0, min=0.0, max=3.0, step=0.01, desc=how strongly the light shows the relief: fibers; felt; pattern and waves together. The heights themselves and the way ink takes do not change
uniform float sheen;        // label=Sheen, value=0.0, min=0.0, max=1.0, step=0.01, random=0, desc=the glare of a broad light on the sheet. It lies toward Light angle: a low light keeps it at the edge and a high light brings it to the middle. Relief breaks it into glints; a smoothed or coated sheet shows it clean
uniform float ink_sheen;    // label=Ink sheen, value=0.0, min=0.0, max=1.0, step=0.01, random=0, desc=the same glare on the ink film: printed areas shine where it falls and it shows most on dark ink



uniform float fiber_taper; // label=Thin fibers lower, value=0.8, min=0.0, max=1.0, step=0.01, hidden
uniform float fiber_drape; // label=Drape, value=0.8, min=0.0, max=2.0, step=0.01, hidden
uniform float fine_size; // label=Fines size, value=0.6, min=0.1, max=3.0, step=0.01, unit=mm, hidden
uniform float fine_relief; // label=Fines relief, value=0.96, min=0.0, max=2.0, step=0.01, unit=x, hidden
uniform float fine_width; // label=Fines width, value=0.83, min=0.05, max=1.0, step=0.01, unit=x, hidden












float pulpFoot(float footprint) {
    return sqrt(1.69 * footprint * footprint + softness * softness);
}









float pulpSeen(float len, float foot, bool fine) {
    float r = 2.0 * foot / len;
    return 1.0 - (fine ? smoothstep(0.4, 0.5, r) : smoothstep(0.5, 0.85, r));
}


struct PulpPop {
    float len;   
    float count; 
    vec3 widths; 
    vec2 thick;  
    vec4 lay;    
};


PulpPop pulpPop(int pop) {
    float wide = 0.5 * fiber_width, thin = wide / max(width_range, 1.01);
    if (pop == 0) {
        
        
        wide = min(wide, 0.22 * fiber_length);
        thin = min(thin, wide / 1.01);
        
        
        
        float mean = (wide - thin) / log(wide / thin);
        float count = min(fiber_cover * fiber_length / (4.87 * mean), 16.0);
        
        
        
        float share = min(colored_fibers * 0.0025 * fiber_length * fiber_length / max(count, 0.01), 1.0);
        return PulpPop(fiber_length, count, vec3(thin, wide, thin_share),
            vec2(pulpRelief(fiber_height), fiber_taper), vec4(fiber_spread, fiber_curl, fiber_drape, share));
    }
    
    return PulpPop(fine_size, floor(fine_count + 0.5), vec3(thin, max(0.5 * fine_width * fine_size, 1.01 * thin), thin_share),
        vec2(fine_relief * pulpRelief(fiber_height), fiber_taper), vec4(1.0, fiber_curl, fiber_drape, 0.0));
}









float pulpCaliper() { return 0.22 * pulpRelief(fiber_height) * fiber_cover; }


float pulpUnder(float h, float top, float k) {
    float x = (top - h) / max(k, 1e-6);
    return x > 20.0 || k <= 0.0 ? min(h, top) : top - k * log(1.0 + exp(x));
}


float pulpWeave(vec2 q) {
    vec2 cell = floor(q);
    vec2 rib = sin(3.14159265 * (q - cell));
    float warp = rib.x * (0.5 + 0.5 * cos(3.14159265 * (q.y - 0.5 + cell.x)));
    float weft = rib.y * (0.5 - 0.5 * cos(3.14159265 * (q.x - 0.5 + cell.y)));
    return max(warp, weft);
}




#define PULP_GRAIN_MM 0.16
#define PULP_GRAIN_WEIGHTS vec2(0.8, 0.6)








vec4 pulpFields(vec2 p, uint seed, float fp, out vec2 grain) {
    vec4 f = vec4(0.0);
    grain = vec2(0.0);
    for (int i = 0; i < 8 + GEN_ZERO; i++) {
        float scale = i < 3 ? felt_size * exp2(-float(i)) : i == 3 ? 24.0 : i == 4 ? 9.0 : i == 5 ? 6.0 * pattern_size
            : i == 6 ? PULP_GRAIN_MM : 0.5 * PULP_GRAIN_MM;
        float on = i < 3 ? felt_height : i < 5 ? cockle : i == 5 ? (pattern > 1 && pattern < 5 ? pattern_depth : 0.0) : 1.0;
        if (on <= 0.0) continue;
        
        
        float fade = i < 6 ? 1.0 - smoothstep(0.25, 0.5, fp / scale) : genResolved(0.55 * scale, fp);
        if (fade <= 0.0) continue;
        vec2 n = fade * genNoise2(p / scale + 17.0 * float(i), pulpLayerSeed(seed, 50u + uint(i)));
        if (i < 3) f.x += (i == 0 ? 2.2 : i == 1 ? 1.3 : 0.75) * n.x;
        else if (i < 5) f.y += (i == 3 ? 2.5 : 1.0) * n.x;
        else if (i == 5) f.zw = n;
        else grain += (i == 6 ? PULP_GRAIN_WEIGHTS.x : PULP_GRAIN_WEIGHTS.y) * n;
    }
    return f;
}










#define PULP_DENT_MEAN 0.53
float pulpDents(vec2 q, uint seed) {
    vec2 base = floor(q), f = q - base;
    float deep = 0.0;
    for (int y = -1; y <= 1 + GEN_ZERO; y++)
    for (int x = -1; x <= 1 + GEN_ZERO; x++) {
        uvec3 h = genCellHash(ivec2(base) + ivec2(x, y), seed);
        vec3 r = genUnit3(h);                              
        vec3 lo = vec3(h & 255u) * (1.0 / 255.0);          
        vec2 d = f - vec2(x, y) - (0.05 + 0.9 * r.xy);
        
        
        float ha = 0.7853982 * (2.0 * lo.x - 1.0);
        float t = ha * (1.0 + ha * ha * (0.3333 + 0.162 * ha * ha));
        vec2 axis = vec2(1.0 - t * t, 2.0 * t) / (1.0 + t * t);
        float u = dot(d, axis), v = dot(d, vec2(-axis.y, axis.x));
        float l2 = 1.0 + 0.8 * lo.y;                       
        
        deep = max(deep, (1.0 - 0.5 * r.z) * min(1.19 * (1.0 - (u * u / l2 + v * v * l2) * (1.644 + 1.329 * lo.z)), 1.0));
    }
    return 1.0 - deep;
}



float pulpPattern(vec2 p, vec2 n, uint seed, float fp) {
    float s = pattern_size, e;
    if (pattern == 1) {
        
        vec2 q = 6.2831853 * p / s;
        e = 0.5 + 0.5 * cos(q.x) * cos(q.y);
    } else if (pattern == 2) {
        
        
        float laid = 0.5 + 0.5 * cos(6.2831853 * (p.x + 0.4 * s * n.x) / s);
        float cx = (fract(p.y / (24.0 * s)) - 0.5) * 24.0 * s;
        float cw = max(0.4 * s, fp);
        return clamp(1.0 - 0.75 * laid * genResolved(0.5 * s, fp) - 0.4 * s / cw * exp(-cx * cx / (cw * cw)), 0.0, 1.0);
    } else if (pattern == 5) {
        return mix(PULP_DENT_MEAN, pulpDents(p / s, pulpLayerSeed(seed, 60u)), genResolved(0.5 * s, fp));
    } else {
        
        e = pulpWeave(p / s + (pattern == 4 ? 1.2 : 0.6) * n);
        if (pattern == 4) e = sqrt(e);
    }
    return mix(0.5, e, genResolved((pattern == 1 ? 0.3 : 0.5) * s, fp));
}

struct PulpSurface {
    float height;  
    float fiber;   
    float colored; 
    float pick;    
};

PulpSurface pulpSurface(GenFrame g, uint seed) {
    vec2 p = pulpGrain(g.mm, grain_angle);
    float fp = g.footprint, foot = pulpFoot(fp);
    float cloud = pulpCloud(p, seed, fp, cloud_size);
    vec2 grain;
    vec4 fields = pulpFields(p, seed, fp, grain);
    bool marked = pattern > 0 && pattern_depth > 0.0;
    bool formed = pattern < 3; 
    float land = marked ? pulpPattern(p, fields.zw, seed, fp) : 1.0;
    float cal = pulpCaliper();
    
    float thin = marked && formed ? (1.0 - land) * min(pattern_depth / max(cal, 1e-4), 1.0) : 0.0;
    float swell = max((1.0 + clouds * cloud) * (1.0 - 0.5 * thin), 0.3);
    
    float shown = 1.0 - smoothstep(0.8, 0.95, coating);

    PulpSurface s = PulpSurface(0.0, 0.0, 0.0, 0.0);
    
    
    
    
    for (int pop = 0; pop < 2 + GEN_ZERO; pop++) {
        PulpPop o = pulpPop(pop);
        float seen = pulpSeen(o.len, foot, pop == 1) * shown;
        if (o.count * seen > 0.0) {
            
            
            vec4 m = genFiberMat(p, pulpLayerSeed(seed, 10u + uint(pop)), o.len, o.count, o.widths, o.thick, o.lay, swell, foot,
                pop == 0 ? colored_length : 1.0, pop == 0 ? 0.31 : 1e3);
            s.height += seen * m.x;
            s.fiber += seen * m.y;
            s.colored += seen * m.z;
            if (pop == 0) s.pick = m.w;
        }
    }
    
    
    s.colored = min(2.0 * s.colored, 1.0);
    
    
    s.height += 0.35 * pulpRelief(fiber_height) * grain.x;
    s.fiber += 1.6 * grain.y;

    
    
    
    
    float sunk = marked && formed ? pattern_depth : 0.0;
    float mid = cal;
    float groove = marked && formed ? pattern_depth * (1.0 - land) : 0.0;
    
    float lump = felt_height * fields.x;
    
    
    
    
    
    
    
    
    
    
    if (coating > 0.0) {
        float rise = cal * 5.0 * coating * coating;
        float level = rise, k = min(0.12 * cal, 0.5 * rise);
        float filled = -pulpUnder(-s.height, -level, k);
        float hide = 1.0 - exp(-(filled - s.height) / (0.35 * cal));
        s.height = filled;
        s.fiber *= 1.0 - hide;
        s.colored *= 1.0 - hide;
        mid = max(mid, level);
    }
    s.height -= groove;
    s.height += lump;
    
    
    
    
    
    
    
    if (calender > 0.0) {
        float low = 1.2 * felt_height + sunk, press = pulpPress(calender) / (cal + felt_height);
        
        
        float x = s.height + low;
        if (x > 0.0) s.height = x / (1.0 + press * x) - low;
        mid = (mid + low) / (1.0 + press * (mid + low)) - low;
    }
    
    
    if (marked && !formed) {
        float groove = 1.0 - land;
        s.height = mix(s.height, mid, 0.7 * groove * min(pattern_depth / max(cal, 1e-4), 1.0)) - pattern_depth * groove;
    }
    
    s.height += cockle * fields.y;
    return s;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    GenFrame g = genFrame(fragCoord, paper_size, 1.0);
    PulpSurface s = pulpSurface(g, uint(paper_seed + 0.5));
    fragColor = vec4(pulpPackHeight(s.height), clamp(0.5 + 0.25 * s.fiber, 0.0, 1.0), pulpPackColored(s.colored, s.pick));
}
