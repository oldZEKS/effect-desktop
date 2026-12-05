// @global-input — regions are measured across the whole image, not the crop.
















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


uniform float gridDensity;   // label=Grid density, value=8, min=1, max=64, step=1, desc=Tiles along the shorter canvas side
uniform float gridAspect;    // label=Grid aspect, value=0, min=-1, max=1, step=0.01, random=0, desc=-1 only rows; 0 balanced grid; 1 only columns


vec2 gridAspectUV(vec2 uv) {
    vec2 resolution = winSrcResolution();
    return uv * resolution / min(resolution.x, resolution.y);
}

vec2 gridCells() {
    vec2 base = gridAspectUV(vec2(1.0)) * gridDensity;
    float aspect = clamp(gridAspect, -1.0, 1.0);
    vec2 taper = vec2(max(-aspect, 0.0), max(aspect, 0.0));
    vec2 cells = max(floor(base * (1.0 - taper) + taper + 0.5), vec2(1.0));
    float total = cells.x * cells.y;
    if (total > 32768.0) {
        cells = max(floor(cells * sqrt(32768.0 / total)), vec2(1.0));
        cells.x = min(cells.x, 32768.0);
        cells.y = min(cells.y, floor(32768.0 / cells.x));
    }
    return cells;
}

vec4 sourceAt(vec2 uv) {
    return textureLod(iChannel0, winBufUV(clamp(uv, 0.0, 1.0) * winSrcResolution()), 0.0);
}

float lightAt(vec2 uv) {
    vec4 c = sourceAt(uv);
    return luma709(c.rgb) * c.a;
}

void mainImage(out vec4 color, in vec2 coord) {
    vec2 uv = winSrcUV(coord);
    vec4 c = sourceAt(uv);
    float high = max(max(c.r, c.g), c.b);
    float low = min(min(c.r, c.g), c.b);
    
    
    
    vec2 delta = max(0.2 / gridCells(), 1.0 / winSrcResolution());
    float edge = clamp(length(vec2(lightAt(uv + vec2(delta.x, 0.0)) - lightAt(uv - vec2(delta.x, 0.0)),
        lightAt(uv + vec2(0.0, delta.y)) - lightAt(uv - vec2(0.0, delta.y)))), 0.0, 1.0);
    color = vec4(luma709(c.rgb) * c.a, (high - low) / max(high, 0.00001) * c.a, edge, 1.0);
}
