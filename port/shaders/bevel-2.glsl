























precision highp float;

const int MAX_RANGE = 1024;     
const float RANGE_MARGIN = 8.0; 




uniform float bevelWidth; // label=size, value=40.0, min=1.0, max=1000.0, step=1.0, unit=px, desc=bevel width in pixels
uniform float processRes; // label=resolution, value=4096.0, min=256.0, max=4096.0, step=32.0, desc=processing resolution cap; sources larger than this are scanned at a coarser stride (faster, slightly coarser bevel), random=0



float pxStep() {
    return max(1.0, max(iResolution.x, iResolution.y) / processRes);
}



float activeRangePx() {
    return clamp(bevelWidth + RANGE_MARGIN, 1.0, float(MAX_RANGE) * pxStep());
}

ivec2 clampCoord(ivec2 p) {
    return clamp(p, ivec2(0), textureSize(iChannel0, 0) - 1);
}

vec4 packRow(float signedDistPx, float vOffsetPx) {
    float v = clamp(signedDistPx / activeRangePx(), -1.0, 1.0) * 0.5 + 0.5;
    return vec4(floor(v * 255.0) / 255.0, fract(v * 255.0), vOffsetPx + 0.5, 1.0);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 p = ivec2(fragCoord);
    float st = pxStep();
    float range = activeRangePx();
    int activeI = int(ceil(range / st));

    vec4 mask = texelFetch(iChannel0, clampCoord(p), 0);
    bool insideHere = mask.r > 0.5;

    
    
    
    
    float bestDist = range + 1.0; 
    float bestX = range + 1.0;    
    float bestY = 0.0;            

    
    if (mask.g > 0.5) {
        vec2 offset = mask.ba - 0.5;
        bestX = offset.x;
        bestY = offset.y;
        bestDist = length(offset);
    }

    for (int i = 1; i <= MAX_RANGE; ++i) {
        if (i > activeI) break;

        int o = int(round(float(i) * st));
        float fo = float(o);
        if (fo - 0.5 > bestDist) break;

        for (int s = 0; s < 2; ++s) {
            float dir = s == 0 ? 1.0 : -1.0;
            vec4 t = texelFetch(iChannel0, clampCoord(p + ivec2(int(dir) * o, 0)), 0);

            
            
            
            
            
            
            
            
            bool isSeed = t.g > 0.5;
            bool crossed = (t.r > 0.5) != insideHere;
            if (!isSeed && !crossed) continue;

            vec2 offset = isSeed ? t.ba - 0.5 : vec2(-dir * 0.5, 0.0);
            float dx = dir * fo + offset.x;
            float d = length(vec2(dx, offset.y));
            if (d < bestDist) {
                bestDist = d;
                bestX = dx;
                bestY = offset.y;
            }
        }
    }

    fragColor = packRow(insideHere ? abs(bestX) : -abs(bestX), bestY);
}
