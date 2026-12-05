
#define PI 3.14159265

// @global-input — the FM integral scans input cells from the row/column edge;


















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



uniform float resolution; // label=resolution, value=1024.0, min=256.0, max=2048.0, step=16.0, desc=virtual cells along the long image side — the grid the signal is sampled and drawn on; lower = chunkier, faster
uniform float TC; // label=wave scale, value=420.0, min=10.0, max=500.0, step=5.0, desc=controls the frequency of the carrier wave (in virtual pixels)
uniform float KF; // label=FM sensitivity, value=0.25, min=0.1, max=1.0, step=0.05, desc=how much the input signal modulates the frequency
uniform float AM; // label=signal strength, value=0.2, min=0.1, max=20.0, step=0.1, desc=amplitude of the modulating signal
uniform float waveDirection; // label=wave direction, value=0, min=0, max=3, step=1, desc=0=left-to-right, 1=top-to-bottom, 2=right-to-left, 3=bottom-to-top
uniform float wavePhase; // label=phase, value=0.0, min=0.0, max=10.0, step=0.01, desc=shifts the pattern along the wave direction; every 1.0 is one full carrier period (seamless loop) — animate for pattern movement
const float AC = 0.5; 









































void gridSetup(out float P, out int cellsX, out int cellsY) {
    vec2 srcRes = winSrcResolution();
    float longSide = max(srcRes.x, srcRes.y);
    float resEff = clamp(resolution, 32.0, min(2048.0, longSide));
    P = longSide / resEff;
    cellsX = int(ceil(srcRes.x / P - 1e-3));
    cellsY = int(ceil(srcRes.y / P - 1e-3));
}






vec3 sampleCell(int cellX, int cellY, float P) {
    vec2 srcRes = winSrcResolution();
    vec2 centerSrcPx = (vec2(cellX, cellY) + 0.5) * P;
    centerSrcPx = clamp(centerSrcPx, vec2(0.5), srcRes - 0.5);
    return texture(iChannel0, winBufUV(centerSrcPx)).rgb;
}


ivec2 cellOf(int line, int s, int cellsX, int cellsY, int dir) {
    if (dir == 0) return ivec2(s, line);                
    if (dir == 1) return ivec2(line, s);                
    if (dir == 2) return ivec2(cellsX - 1 - s, line);   
    return ivec2(line, cellsY - 1 - s);                 
}

void mainImage( out vec4 fragColor, in vec2 fragCoord )
{
    float P; int cellsX; int cellsY;
    gridSetup(P, cellsX, cellsY);

    int dir = int(waveDirection);
    bool alongX = (dir == 0 || dir == 2);
    int scanLen = alongX ? cellsX : cellsY;
    int lines   = alongX ? cellsY : cellsX;
    int scanTexels = (scanLen + 7) / 8;

    
    int bufW = int(iResolution.x);
    ivec2 tc = ivec2(floor(fragCoord));
    int texelIndex = tc.y * bufW + tc.x;
    int line = texelIndex / scanTexels;
    int s0 = (texelIndex - line * scanTexels) * 8; 

    if (line >= lines) { 
        fragColor = vec4(0.0, 0.0, 0.0, 1.0);
        return;
    }

    
    
    
    
    
    
    vec3 sum = vec3(0.0);
    for (int k = 0; k < s0; ++k) {
        ivec2 c = cellOf(line, k, cellsX, cellsY, dir);
        sum += sampleCell(c.x, c.y, P);
    }

    ivec3 bytes = ivec3(0);
    for (int j = 0; j < 8; ++j) {
        int s = s0 + j;
        if (s >= scanLen) break;

        
        
        
        
        vec3 m = 0.5 + AC * cos(2.0 * PI * (float(s) / TC - wavePhase + KF * AM * sum));
        ivec3 bit = ivec3(step(0.5, m));
        bytes += bit << j;

        ivec2 c = cellOf(line, s, cellsX, cellsY, dir);
        sum += sampleCell(c.x, c.y, P);
    }

    fragColor = vec4(vec3(bytes) / 255.0, 1.0);
}
