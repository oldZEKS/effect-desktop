
















// @gips_version=1

uniform int mode;            // ui=option-slider, label=Mode, options=[Hi-Res:0|Hi-Res Mono:1|Double Hi-Res:2], value=0
uniform int screen_43;       // ui=switch, label="4:3 raster", on=1, off=0, value=0, desc="Squash the source into the real 280x192 screen"

// @group Encoding
uniform float exposure;      // label=Exposure, value=0.0, min=-2.0, max=2.0, step=0.01, unit=EV
uniform float color_drive;   // label="Color priority", value=0.5, min=0.0, max=1.0, step=0.01, desc="How much chroma steers the 1-bit decision. At 0 it is a pure luma dither"
uniform float dither;        // label=Dither, value=1.0, min=0.0, max=1.0, step=0.01
uniform int dither_mode;     // ui=option-slider, label="Dither pattern", options=[Ordered 4x4:0|Ordered 8x8:1|Noise:2], value=0

// @group NTSC decoder
uniform float luma_bw;       // label="Luma blur", value=4.0, min=1.0, max=8.0, step=0.1, desc="Luma filter width in 14 MHz samples"
uniform float chroma_bw;     // label="Color bleed", value=8.0, min=2.0, max=8.0, step=0.1, desc="Chroma filter width in 14 MHz samples. Color modes only"
uniform float tint;          // label=Tint, value=0.0, min=-60.0, max=60.0, step=0.5, unit=deg
uniform float saturation;    // label=Saturation, value=1.0, min=0.0, max=2.0, step=0.01

// @group Monitor
uniform float crt_gamma;     // label="CRT gamma", value=0.3, min=0.0, max=0.6, step=0.01, random=0
uniform vec3 phosphor;       // ui=color, label=Phosphor, value=(0.29, 1.0, 0.44), random=0, desc="Mono mode only"
uniform float scanline;      // label=Scanlines, value=0.0, min=0.0, max=1.0, step=0.01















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


const float A2_PI    = 3.14159265359;
const float A2_QUART = 1.57079632679;   
const float A2_PHASE = 1.57079632679;   
const vec3  A2_LUMA  = vec3(0.2999, 0.5865, 0.1135);

float gDots;     
float gRows;
float gRow;
float gGamma;
vec2  gSrcRes;



vec3 a2Signal(vec3 rgb) {
    float yd = max(dot(rgb, A2_LUMA), 0.2);
    vec3 s = rgb * pow(yd, gGamma / (1.0 - gGamma));
    float y = dot(s, A2_LUMA);
    return vec3(y, (s.b - y) / 0.31, (s.r - y) / 0.43);
}

vec3 a2Display(float y, vec2 c) {
    vec3 rgb = vec3(y) + vec3(0.43 * c.y,
                              -0.06 * c.x - 0.22 * c.y,
                               0.31 * c.x);
    return clamp(rgb * pow(max(y, 0.1), -gGamma), 0.0, 1.0);
}


vec3 a2Fetch(float px) {
    vec2 cell = vec2(1.0 / gDots, 1.0 / gRows);
    vec2 uv = vec2((px + 0.5) * cell.x, (gRow + 0.5) * cell.y);
    
    vec2 o = cell * 0.25;
    vec2 a = clamp(uv - o, 0.0, 1.0);
    vec2 b = clamp(uv + o, 0.0, 1.0);
    vec3 c = 0.5 * (texture2D(iChannel0, winBufUV(a * gSrcRes)).rgb
                  + texture2D(iChannel0, winBufUV(b * gSrcRes)).rgb);
    return clamp(c * exp2(exposure), 0.0, 1.0);
}




float a2HighBit(float byteIdx) {
    vec3 s = a2Signal(a2Fetch(byteIdx * 7.0 + 3.0));
    return step(abs(s.y + s.z) + 1e-3, abs(s.y - s.z));   
}

float a2Bayer2(vec2 p) {
    vec2 q = mod(p, 2.0);
    return 2.0 * q.x + 3.0 * q.y - 4.0 * q.x * q.y;      
}

float a2Bayer4(vec2 p) {
    return 4.0 * a2Bayer2(floor(p * 0.5)) + a2Bayer2(p); 
}




float a2Threshold(vec2 p) {
    if (dither_mode == 2) return hash12(p + 0.5);
    if (dither_mode == 1) return (4.0 * a2Bayer4(p) + a2Bayer2(floor(p * 0.25)) + 0.5) / 64.0;
    return (a2Bayer4(p) + 0.5) / 16.0;
}

float a2Hann(float d, float L) {
    return (0.5 + 0.5 * cos(A2_PI * d / L)) * step(abs(d), L);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = winSrcUV(fragCoord);
    gSrcRes = winSrcResolution();
    gGamma  = clamp(crt_gamma, 0.0, 0.6);

    float dhgr = step(1.5, float(mode));
    gDots = mix(280.0, 560.0, dhgr);
    float slots = mix(2.0, 1.0, dhgr);              

    gRows = mix(256.0 / winSrcAspect(), 192.0, float(screen_43));
    gRows = max(floor(gRows + 0.5), 8.0);
    gRow  = floor(uv.y * gRows);

    float gx = uv.x * gDots;                        
    float u  = gx * slots;                          
    float x0 = floor(gx);

    float Ly = clamp(luma_bw, 1.0, 8.0);
    float Lc = clamp(chroma_bw, 2.0, 8.0);
    float drive = color_drive;

    
    
    
    float bL = floor((x0 - 6.5) / 7.0);
    float hgr = 1.0 - dhgr;
    float hbA = a2HighBit(bL) * hgr;
    float hbB = a2HighBit(bL + 1.0) * hgr;
    float hbC = a2HighBit(bL + 2.0) * hgr;

    float ysum = 0.0;
    vec2  csum = vec2(0.0);
    float prevEnd = -1e6;                           

    for (int j = 0; j < 15; j++) {
        float px = x0 + float(j) - 7.0;

        float bi = floor((px + 0.5) / 7.0);
        float hb = mix(mix(hbA, hbB, step(bL + 0.5, bi)), hbC, step(bL + 1.5, bi));

        
        vec3 sig = a2Signal(a2Fetch(px));
        float m0 = slots * px + hb;
        float dotPhase = A2_PHASE - A2_QUART * mod(m0 + (slots - 1.0) * 0.5, 4.0);
        float target = sig.x + drive * (sig.y * cos(dotPhase) + sig.z * sin(dotPhase));
        float thresh = mix(0.5, a2Threshold(vec2(px, gRow)), dither);
        float bit = step(thresh, target);

        
        
        
        float dup = step(m0 + 0.5, prevEnd);

        float m = m0;
        float w = bit * (1.0 - dup);
        float ph = A2_PHASE - A2_QUART * mod(m, 4.0);   
        ysum += w * a2Hann(m + 0.5 - u, Ly);
        csum += w * a2Hann(m + 0.5 - u, Lc) * vec2(cos(ph), sin(ph));

        m = m0 + 1.0;
        w = bit * step(1.5, slots);
        ph = A2_PHASE - A2_QUART * mod(m, 4.0);
        ysum += w * a2Hann(m + 0.5 - u, Ly);
        csum += w * a2Hann(m + 0.5 - u, Lc) * vec2(cos(ph), sin(ph));

        prevEnd = mix(prevEnd, m0 + slots, bit);
    }

    
    float Y = ysum / Ly;
    vec2  C = csum * (4.0 / Lc) * saturation;       

    float tr = radians(tint);
    float ct = cos(tr), st = sin(tr);
    C = vec2(C.x * ct - C.y * st, C.x * st + C.y * ct);

    vec3 col = a2Display(Y, C);
    if (mode == 1) {
        col = phosphor * pow(max(Y, 0.0), 1.0 - gGamma);
    }

    if (scanline > 0.0) {
        
        
        
        float rowPx = gSrcRes.y / (gRows * max(iWindowSize.y, 1.0)) * iResolution.y;
        float w  = 1.0 / max(rowPx, 1e-3);
        float t0 = uv.y * gRows - 0.5 * w;
        float t1 = t0 + w;
        float c0 = floor(t0) + 0.5 - 0.5 * cos(A2_PI * fract(t0));
        float c1 = floor(t1) + 0.5 - 0.5 * cos(A2_PI * fract(t1));
        float prof = (c1 - c0) / w;
        col *= mix(1.0, prof, scanline * smoothstep(1.0, 1.5, rowPx));
    }

    float alpha = texture2D(iChannel0, winBufUV(winSrcCoord(fragCoord))).a;
    fragColor = vec4(col, alpha);
}
