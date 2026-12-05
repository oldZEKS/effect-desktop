// @processor=jpegglitch channel=2






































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


uniform float compression;    // label="Compression", value=96.0, min=0.0, max=100.0, step=1.0
uniform float block_size;     // label="Block size", value=1.0, min=1.0, max=16.0, step=1.0
uniform float ac_gain;        // label="AC gain", value=1.0, min=-2.0, max=2.0, step=0.01

//@group Corruption
uniform float corruption;     // label="Corruption", value=0.0, min=0.0, max=100.0, step=1.0
uniform float ac_collapse;    // label="Detail loss", value=100.0, min=0.0, max=100.0, step=1.0
uniform float damage_start;   // label="Start", value=0.0, min=0.0, max=100.0, step=0.1
uniform float damage_end;     // label="End", value=100.0, min=0.0, max=100.0, step=0.1
uniform float seed;           // label="Seed", value=1.0, min=1.0, max=9999.0, step=1.0



//@group Quantization table
uniform float breaking_bytes; // label="Breaking bytes", value=0.0, min=0.0, max=64.0, step=1.0
uniform float max_random;     // label="Max random value", value=255.0, min=1.0, max=255.0, step=1.0
uniform float table_bias;     // label="Chroma / luma", value=0.0, min=-1.0, max=1.0, step=0.01
uniform float table_mismatch; // label="Decoder mismatch", value=0.0, min=0.0, max=100.0, step=1.0
uniform float qtc_position;   // label="QTC position", value=-1.0, min=-1.0, max=63.0, step=1.0
uniform float qtc_value;      // label="QTC value", value=16.0, min=1.0, max=255.0, step=1.0
uniform int   qtc_target;     // ui=option-slider, label="QTC target", options=[Luma:0|Chroma:1|Both:2], value=2

//@group Decode stages
uniform float inverse_dct;    // ui=switch, label="Inverse DCT", value=1.0, random=0
uniform float ycbcr_to_rgb;   // ui=switch, label="YCbCr to RGB", value=1.0, random=0
uniform float dequantize;     // ui=switch, label="Dequantize", value=1.0, random=0

uniform float js_ready;       // value=0.0, hidden

const float PI = 3.14159265358979;


float dctCos(float x, float u) {
    return cos((2.0 * x + 1.0) * u * PI / 16.0);
}


float dctC(float u) {
    return u < 0.5 ? 0.7071067811865476 : 1.0;
}




const int QT_ENTRIES = 64;
const int QT_TEXELS = QT_ENTRIES * 2;
const float LUT_ENTRIES = 512.0;




vec3 coefEntry(int n) {
    return texelFetch(iChannel2, ivec2(n, 0), 0).rgb * 255.0;
}






vec2 encEntry(int n) {
    return texelFetch(iChannel2, ivec2(n + QT_ENTRIES, 0), 0).rg * 255.0;
}






vec4 desyncAt(float t, out float collapse) {
    int i = int(clamp(t, 0.0, 1.0) * (LUT_ENTRIES - 1.0) + 0.5);
    int base = QT_TEXELS + i * 2;
    vec3 dc = texelFetch(iChannel2, ivec2(base, 0), 0).rgb * 255.0 - 128.0;
    vec2 sc = texelFetch(iChannel2, ivec2(base + 1, 0), 0).rg;
    collapse = sc.y;
    return vec4(dc, sc.x * 255.0 - 128.0);
}





const float AAN_INV[8] = float[8](
    1.0, 0.720959822, 0.765366865, 0.850430095,
    1.0, 1.272758580, 1.847759065, 3.624509785
);




void aan8(inout vec3 d[8]) {
    vec3 t0 = d[0] + d[7], t7 = d[0] - d[7];
    vec3 t1 = d[1] + d[6], t6 = d[1] - d[6];
    vec3 t2 = d[2] + d[5], t5 = d[2] - d[5];
    vec3 t3 = d[3] + d[4], t4 = d[3] - d[4];

    
    vec3 t10 = t0 + t3, t13 = t0 - t3;
    vec3 t11 = t1 + t2, t12 = t1 - t2;
    d[0] = t10 + t11;
    d[4] = t10 - t11;
    vec3 z1 = (t12 + t13) * 0.707106781;
    d[2] = t13 + z1;
    d[6] = t13 - z1;

    
    t10 = t4 + t5;
    t11 = t5 + t6;
    t12 = t6 + t7;
    vec3 z5 = (t10 - t12) * 0.382683433;
    vec3 z2 = t10 * 0.541196100 + z5;
    vec3 z4 = t12 * 1.306562965 + z5;
    vec3 z3 = t11 * 0.707106781;
    vec3 z11 = t7 + z3;
    vec3 z13 = t7 - z3;
    d[5] = z13 + z2;
    d[3] = z13 - z2;
    d[1] = z11 + z4;
    d[7] = z11 - z4;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 srcPx = winSrcCoord(fragCoord);
    vec4 src = textureLod(iChannel0, winBufUV(srcPx), 0.0);

    
    if (js_ready < 0.5) {
        fragColor = src;
        return;
    }

    
    
    float bs = max(1.0, floor(block_size));
    vec2 cell = floor(srcPx / bs);          

    
    
    
    vec2 mcu   = floor(cell / 16.0);
    vec2 inMcu = cell - mcu * 16.0;
    vec2 sub   = floor(inMcu / 8.0);        
    vec2 loc   = inMcu - sub * 8.0;         
    vec2 cloc  = floor(inMcu * 0.5);        

    
    
    vec2 mcuGrid = max(vec2(1.0), ceil(winSrcResolution() / (16.0 * bs)));
    float mcuCount = mcuGrid.x * mcuGrid.y;
    float mcuIndex = mcu.y * mcuGrid.x + mcu.x;
    float collapse;
    vec4 ds = desyncAt(mcuIndex / mcuCount, collapse);

    
    
    
    
    float cutoff = 63.0 * (1.0 - collapse * clamp(ac_collapse / 100.0, 0.0, 1.0));

    
    
    
    float srcIndex = clamp(mcuIndex + ds.w, 0.0, mcuCount - 1.0);
    vec2 mcuSrc = vec2(mod(srcIndex, mcuGrid.x), floor(srcIndex / mcuGrid.x));

    vec2 blk  = mcuSrc * 2.0 + sub;         
    vec2 cblk = mcuSrc;                     

    
    
    
    
    
    
    
    
    vec3 b[64];

    for (int j = 0; j < 8; j++) {
        for (int i = 0; i < 8; i++) {
            vec2 lp = (blk * 8.0 + vec2(float(i), float(j)) + 0.5) * bs;
            vec3 rgb0 = textureLod(iChannel0, winBufUV(lp), 0.0).rgb * 255.0;
            float y = dot(rgb0, vec3(0.299, 0.587, 0.114)) - 128.0;

            
            
            
            
            vec2 cp = (cblk * 16.0 + vec2(float(i), float(j)) * 2.0) * bs;
            vec3 t0 = textureLod(iChannel0, winBufUV(cp + vec2(0.5, 0.5) * bs), 0.0).rgb;
            vec3 t1 = textureLod(iChannel0, winBufUV(cp + vec2(1.5, 0.5) * bs), 0.0).rgb;
            vec3 t2 = textureLod(iChannel0, winBufUV(cp + vec2(0.5, 1.5) * bs), 0.0).rgb;
            vec3 t3 = textureLod(iChannel0, winBufUV(cp + vec2(1.5, 1.5) * bs), 0.0).rgb;
            vec3 m = (t0 + t1 + t2 + t3) * (0.25 * 255.0);
            b[j * 8 + i] = vec3(
                y,
                dot(m, vec3(-0.168736, -0.331264,  0.5)),
                dot(m, vec3( 0.5,      -0.418688, -0.081312))
            );
        }
    }

    
    for (int j = 0; j < 8; j++) {
        vec3 d[8];
        for (int x = 0; x < 8; x++) d[x] = b[j * 8 + x];
        aan8(d);
        for (int u = 0; u < 8; u++) b[j * 8 + u] = d[u];
    }
    for (int u = 0; u < 8; u++) {
        vec3 d[8];
        for (int y = 0; y < 8; y++) d[y] = b[y * 8 + u];
        aan8(d);
        for (int v = 0; v < 8; v++) b[v * 8 + u] = d[v];
    }

    
    bool doDequant = dequantize > 0.5;

    for (int n = 0; n < 64; n++) {
        vec3 entry = coefEntry(n);
        vec2 qd = max(entry.rg, vec2(1.0));   
        vec2 qe = max(encEntry(n), vec2(1.0)); 

        
        
        vec3 c = b[n] * (0.125 * AAN_INV[n & 7] * AAN_INV[n >> 3]);

        
        
        
        float ly = floor(c.x / qe.x + 0.5);
        vec2  lc = floor(c.yz / qe.y + 0.5);

        
        
        
        
        if (n == 0) {
            ly += ds.x;
            lc += ds.yz;
        }

        ly = clamp(ly, -1023.0, 1023.0);
        lc = clamp(lc, -1023.0, 1023.0);

        b[n].x = doDequant ? ly * qd.x : ly;
        b[n].yz = doDequant ? lc * qd.y : lc;

        if (n > 0) {
            b[n] *= ac_gain;

            
            if (entry.b > cutoff) b[n] = vec3(0.0);
        }
    }

    
    
    
    
    
    float outY;
    vec2  outC;
    if (inverse_dct > 0.5) {
        float gy[8];
        vec2  gc[8];
        for (int u = 0; u < 8; u++) {
            float sy = 0.0;
            vec2  sc = vec2(0.0);
            for (int v = 0; v < 8; v++) {
                float cv = dctC(float(v));
                sy += b[v * 8 + u].x  * cv * dctCos(loc.y,  float(v));
                sc += b[v * 8 + u].yz * cv * dctCos(cloc.y, float(v));
            }
            gy[u] = sy * 0.5;
            gc[u] = sc * 0.5;
        }
        float sy = 0.0;
        vec2  sc = vec2(0.0);
        for (int u = 0; u < 8; u++) {
            float cu = dctC(float(u));
            sy += gy[u] * cu * dctCos(loc.x,  float(u));
            sc += gc[u] * cu * dctCos(cloc.x, float(u));
        }
        outY = sy * 0.5;
        outC = sc * 0.5;
    } else {
        
        outY = b[int(loc.y)  * 8 + int(loc.x)].x;
        outC = b[int(cloc.y) * 8 + int(cloc.x)].yz;
    }

    outY += 128.0;

    vec3 rgb;
    if (ycbcr_to_rgb > 0.5) {
        rgb = vec3(
            outY + 1.402 * outC.y,
            outY - 0.344136 * outC.x - 0.714136 * outC.y,
            outY + 1.772 * outC.x
        );
    } else {
        
        rgb = vec3(outY, outC.x + 128.0, outC.y + 128.0);
    }

    fragColor = vec4(clamp(rgb / 255.0, 0.0, 1.0), src.a);
}
