
#define PI 3.14159265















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
uniform float lineWidth; // label=line width, value=1.05, min=1.05, max=10.0, step=0.05, desc=line thickness in virtual pixels — scales with resolution so the look is the same at any image size
uniform float waveDirection; // label=wave direction, value=0, min=0, max=3, step=1, desc=0=left-to-right, 1=top-to-bottom, 2=right-to-left, 3=bottom-to-top


uniform float modulateRed;   // label=red channel, value=1, ui=switch, desc=enable modulation for red channel
uniform float modulateGreen; // label=green channel, value=1, ui=switch, desc=enable modulation for green channel
uniform float modulateBlue;  // label=blue channel, value=1, ui=switch, desc=enable modulation for blue channel
































void gridSetup(out float P, out int cellsX, out int cellsY) {
    vec2 srcRes = winSrcResolution();
    float longSide = max(srcRes.x, srcRes.y);
    float resEff = clamp(resolution, 32.0, min(2048.0, longSide));
    P = longSide / resEff;
    cellsX = int(ceil(srcRes.x / P - 1e-3));
    cellsY = int(ceil(srcRes.y / P - 1e-3));
}



ivec3 waveBits(int line, int s, int scanTexels, int bufW) {
    int texelIndex = line * scanTexels + (s >> 3);
    ivec2 tc = ivec2(texelIndex % bufW, texelIndex / bufW);
    vec3 v = texelFetch(iChannel0, tc, 0).rgb;
    ivec3 bytes = ivec3(v * 255.0 + 0.5);
    return (bytes >> (s & 7)) & 1;
}

void mainImage( out vec4 fragColor, in vec2 fragCoord )
{
    vec3 channelMask = vec3(modulateRed, modulateGreen, modulateBlue);

    
    if (dot(channelMask, vec3(1.0)) == 0.0) {
        fragColor = vec4(0.0, 0.0, 0.0, 1.0);
        return;
    }

    float P; int cellsX; int cellsY;
    gridSetup(P, cellsX, cellsY);

    int dir = int(waveDirection);
    bool alongX = (dir == 0 || dir == 2);
    int scanLen = alongX ? cellsX : cellsY;
    int scanTexels = (scanLen + 7) / 8;
    int bufW = textureSize(iChannel0, 0).x;

    
    
    vec2 srcPx = winSrcCoord(fragCoord);
    float sd;
    int line;
    if (dir == 0)      { sd = srcPx.x;                       line = int(srcPx.y / P); }
    else if (dir == 1) { sd = srcPx.y;                       line = int(srcPx.x / P); }
    else if (dir == 2) { sd = float(cellsX) * P - srcPx.x;   line = int(srcPx.y / P); }
    else               { sd = float(cellsY) * P - srcPx.y;   line = int(srcPx.x / P); }
    line = clamp(line, 0, (alongX ? cellsY : cellsX) - 1);

    
    vec2 srcPerBuf = iWindowSize / iResolution.xy;
    float fw = alongX ? srcPerBuf.x : srcPerBuf.y;

    
    
    
    
    
    
    float halfT = 0.5 * lineWidth * P;
    int b0 = int(round(sd / P));
    int bLo = max(b0 - 4, 1);
    int bHi = min(b0 + 4, scanLen - 1);

    vec3 cov = vec3(0.0);
    for (int b = bLo; b <= bHi; ++b) {
        ivec3 lit = abs(waveBits(line, b,     scanTexels, bufW)
                      - waveBits(line, b - 1, scanTexels, bufW));
        if (lit.x + lit.y + lit.z == 0) continue;

        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        
        float gridPhase = sd - 0.5 * fw;
        float e = float(b) * P - halfT;
        e = gridPhase + floor((e - gridPhase) / fw + 0.5) * fw;

        
        
        float overlap = min(sd + 0.5 * fw, e + 2.0 * halfT) - max(sd - 0.5 * fw, e);
        cov = max(cov, vec3(lit) * clamp(overlap / fw, 0.0, 1.0));
    }

    
    fragColor = vec4(cov * channelMask, 1.0);
}
