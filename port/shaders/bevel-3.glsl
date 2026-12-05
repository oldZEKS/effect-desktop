














precision highp float;

const int MAX_RANGE = 1024;     
const float RANGE_MARGIN = 8.0; 


uniform float bevelWidth; // label=size, value=40.0, min=1.0, max=1000.0, step=1.0, unit=px, hidden, desc=bevel width in pixels
uniform float processRes; // label=resolution, value=4096.0, min=256.0, max=4096.0, step=32.0, hidden, random=0

float pxStep() {
    return max(1.0, max(iResolution.x, iResolution.y) / processRes);
}

float activeRangePx() {
    return clamp(bevelWidth + RANGE_MARGIN, 1.0, float(MAX_RANGE) * pxStep());
}

ivec2 clampCoord(ivec2 p) {
    return clamp(p, ivec2(0), textureSize(iChannel0, 0) - 1);
}


vec2 unpackRow(ivec2 p) {
    vec4 t = texelFetch(iChannel0, clampCoord(p), 0);
    float v = (t.r + t.g / 255.0) * 2.0 - 1.0;
    return vec2(v * activeRangePx(), t.b - 0.5);
}

vec4 packSigned(float signedDistPx) {
    float v = clamp(signedDistPx / activeRangePx(), -1.0, 1.0) * 0.5 + 0.5;
    return vec4(floor(v * 255.0) / 255.0, fract(v * 255.0), 0.0, 1.0);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    ivec2 p = ivec2(fragCoord);
    float st = pxStep();
    float range = activeRangePx();
    int activeI = int(ceil(range / st));

    
    
    vec2 own = unpackRow(p);
    float side = own.x < 0.0 ? -1.0 : 1.0;
    float best = length(vec2(own.x, own.y));

    
    
    
    for (int i = 1; i <= MAX_RANGE; ++i) {
        if (i > activeI) break;

        int o = int(round(float(i) * st));
        float fo = float(o);
        if (fo - 0.5 > best) break;

        vec2 up = unpackRow(p + ivec2(0, o));
        best = min(best, length(vec2(up.x, fo + up.y)));

        vec2 dn = unpackRow(p - ivec2(0, o));
        best = min(best, length(vec2(dn.x, -fo + dn.y)));
    }

    fragColor = packSigned(side * best);
}
