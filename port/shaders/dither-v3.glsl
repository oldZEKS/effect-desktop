// @processor=ditherpalette channel=2


uniform float pattern_type;         // value=0, min=0, max=22, step=1, desc=Dither Pattern (0=Random, 1=Bayer16x16, 2=XOR, 3=ADD, 4=Bayer2x2, 5=Bayer4x4, 6=Bayer8x8, 7=HatchH, 8=HatchV, 9=HatchR, 10=HatchL, 11=CrossHatchH, 12=CrossHatchV, 13=ZigzagH4x4, 14=ZigzagV4x4, 15=ZigzagH8x8, 16=ZigzagV8x8, 17=Checkerboard, 18=Fishnet, 19=Dot4x4, 20=Dot8x8, 21=Halftone, 22=Square4x4)
uniform float palette_type;         // ui=option-slider, label="Color Palette", options=[Adaptive:0|Elevate:1|Primaries:2|Imperial:3|Galaxy:4|Ocean:5|Sepia:6|Neon:7|Monochrome:8|Wildberry:9|Crystals:10|Faded:11|Sunny:12], value=0
uniform float palette_editor;       // ui=palette, label="Palette", value=0, random=0


uniform vec3 js_palette[18];
uniform float color_count;          // value=18, min=2, max=18, step=1, desc=Number of Colors
uniform float distance_mode;        // value=2, min=0, max=2, step=1, desc=Color Distance (0=RGB, 1=Luma, 2=OKLab)
uniform float dither_strength;      // value=2.0, min=0.0, max=2.0, step=0.1, desc=Dither Strength
uniform float gamma;                // value=1.6, min=0.5, max=5.0, step=0.1, desc=Gamma Correction
uniform float pixelStep;            // value=2.0, min=1.0, max=4.0, step=1, desc=Pixelation Step (Log2)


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







const float bayer2[4] = float[4](
    0.0/4.0, 2.0/4.0,
    3.0/4.0, 1.0/4.0
);

const float bayer4[16] = float[16](
    0.0/16.0, 8.0/16.0, 2.0/16.0, 10.0/16.0,
    12.0/16.0, 4.0/16.0, 14.0/16.0, 6.0/16.0,
    3.0/16.0, 11.0/16.0, 1.0/16.0, 9.0/16.0,
    15.0/16.0, 7.0/16.0, 13.0/16.0, 5.0/16.0
);

const float bayer8[64] = float[64](
    0.0/64.0, 32.0/64.0, 8.0/64.0, 40.0/64.0, 2.0/64.0, 34.0/64.0, 10.0/64.0, 42.0/64.0,
    48.0/64.0, 16.0/64.0, 56.0/64.0, 24.0/64.0, 50.0/64.0, 18.0/64.0, 58.0/64.0, 26.0/64.0,
    12.0/64.0, 44.0/64.0, 4.0/64.0, 36.0/64.0, 14.0/64.0, 46.0/64.0, 6.0/64.0, 38.0/64.0,
    60.0/64.0, 28.0/64.0, 52.0/64.0, 20.0/64.0, 62.0/64.0, 30.0/64.0, 54.0/64.0, 22.0/64.0,
    3.0/64.0, 35.0/64.0, 11.0/64.0, 43.0/64.0, 1.0/64.0, 33.0/64.0, 9.0/64.0, 41.0/64.0,
    51.0/64.0, 19.0/64.0, 59.0/64.0, 27.0/64.0, 49.0/64.0, 17.0/64.0, 57.0/64.0, 25.0/64.0,
    15.0/64.0, 47.0/64.0, 7.0/64.0, 39.0/64.0, 13.0/64.0, 45.0/64.0, 5.0/64.0, 37.0/64.0,
    63.0/64.0, 31.0/64.0, 55.0/64.0, 23.0/64.0, 61.0/64.0, 29.0/64.0, 53.0/64.0, 21.0/64.0
);

const float bayer16[256] = float[256](
    0.0/256.0, 128.0/256.0, 32.0/256.0, 160.0/256.0, 8.0/256.0, 136.0/256.0, 40.0/256.0, 168.0/256.0, 2.0/256.0, 130.0/256.0, 34.0/256.0, 162.0/256.0, 10.0/256.0, 138.0/256.0, 42.0/256.0, 170.0/256.0,
    192.0/256.0, 64.0/256.0, 224.0/256.0, 96.0/256.0, 200.0/256.0, 72.0/256.0, 232.0/256.0, 104.0/256.0, 194.0/256.0, 66.0/256.0, 226.0/256.0, 98.0/256.0, 202.0/256.0, 74.0/256.0, 234.0/256.0, 106.0/256.0,
    48.0/256.0, 176.0/256.0, 16.0/256.0, 144.0/256.0, 56.0/256.0, 184.0/256.0, 24.0/256.0, 152.0/256.0, 50.0/256.0, 178.0/256.0, 18.0/256.0, 146.0/256.0, 58.0/256.0, 186.0/256.0, 26.0/256.0, 154.0/256.0,
    240.0/256.0, 112.0/256.0, 208.0/256.0, 80.0/256.0, 248.0/256.0, 120.0/256.0, 216.0/256.0, 88.0/256.0, 242.0/256.0, 114.0/256.0, 210.0/256.0, 82.0/256.0, 250.0/256.0, 122.0/256.0, 218.0/256.0, 90.0/256.0,
    12.0/256.0, 140.0/256.0, 44.0/256.0, 172.0/256.0, 4.0/256.0, 132.0/256.0, 36.0/256.0, 164.0/256.0, 14.0/256.0, 142.0/256.0, 46.0/256.0, 174.0/256.0, 6.0/256.0, 134.0/256.0, 38.0/256.0, 166.0/256.0,
    204.0/256.0, 76.0/256.0, 236.0/256.0, 108.0/256.0, 196.0/256.0, 68.0/256.0, 228.0/256.0, 100.0/256.0, 206.0/256.0, 78.0/256.0, 238.0/256.0, 110.0/256.0, 198.0/256.0, 70.0/256.0, 230.0/256.0, 102.0/256.0,
    60.0/256.0, 188.0/256.0, 28.0/256.0, 156.0/256.0, 52.0/256.0, 180.0/256.0, 20.0/256.0, 148.0/256.0, 62.0/256.0, 190.0/256.0, 30.0/256.0, 158.0/256.0, 54.0/256.0, 182.0/256.0, 22.0/256.0, 150.0/256.0,
    252.0/256.0, 124.0/256.0, 220.0/256.0, 92.0/256.0, 244.0/256.0, 116.0/256.0, 212.0/256.0, 84.0/256.0, 254.0/256.0, 126.0/256.0, 222.0/256.0, 94.0/256.0, 246.0/256.0, 118.0/256.0, 214.0/256.0, 86.0/256.0,
    3.0/256.0, 131.0/256.0, 35.0/256.0, 163.0/256.0, 11.0/256.0, 139.0/256.0, 43.0/256.0, 171.0/256.0, 1.0/256.0, 129.0/256.0, 33.0/256.0, 161.0/256.0, 9.0/256.0, 137.0/256.0, 41.0/256.0, 169.0/256.0,
    195.0/256.0, 67.0/256.0, 227.0/256.0, 99.0/256.0, 203.0/256.0, 75.0/256.0, 235.0/256.0, 107.0/256.0, 193.0/256.0, 65.0/256.0, 225.0/256.0, 97.0/256.0, 201.0/256.0, 73.0/256.0, 233.0/256.0, 105.0/256.0,
    51.0/256.0, 179.0/256.0, 19.0/256.0, 147.0/256.0, 59.0/256.0, 187.0/256.0, 27.0/256.0, 155.0/256.0, 49.0/256.0, 177.0/256.0, 17.0/256.0, 145.0/256.0, 57.0/256.0, 185.0/256.0, 25.0/256.0, 153.0/256.0,
    243.0/256.0, 115.0/256.0, 211.0/256.0, 83.0/256.0, 251.0/256.0, 123.0/256.0, 219.0/256.0, 91.0/256.0, 241.0/256.0, 113.0/256.0, 209.0/256.0, 81.0/256.0, 249.0/256.0, 121.0/256.0, 217.0/256.0, 89.0/256.0,
    15.0/256.0, 143.0/256.0, 47.0/256.0, 175.0/256.0, 7.0/256.0, 135.0/256.0, 39.0/256.0, 167.0/256.0, 13.0/256.0, 141.0/256.0, 45.0/256.0, 173.0/256.0, 5.0/256.0, 133.0/256.0, 37.0/256.0, 165.0/256.0,
    207.0/256.0, 79.0/256.0, 239.0/256.0, 111.0/256.0, 199.0/256.0, 71.0/256.0, 231.0/256.0, 103.0/256.0, 205.0/256.0, 77.0/256.0, 237.0/256.0, 109.0/256.0, 197.0/256.0, 69.0/256.0, 229.0/256.0, 101.0/256.0,
    63.0/256.0, 191.0/256.0, 31.0/256.0, 159.0/256.0, 55.0/256.0, 183.0/256.0, 23.0/256.0, 151.0/256.0, 61.0/256.0, 189.0/256.0, 29.0/256.0, 157.0/256.0, 53.0/256.0, 181.0/256.0, 21.0/256.0, 149.0/256.0,
    255.0/256.0, 127.0/256.0, 223.0/256.0, 95.0/256.0, 247.0/256.0, 119.0/256.0, 215.0/256.0, 87.0/256.0, 253.0/256.0, 125.0/256.0, 221.0/256.0, 93.0/256.0, 245.0/256.0, 117.0/256.0, 213.0/256.0, 85.0/256.0
);


const float hatchHorizontal[16] = float[16](
    7.0/15.0, 0.0/15.0, 7.0/15.0, 15.0/15.0,
    7.0/15.0, 0.0/15.0, 7.0/15.0, 15.0/15.0,
    7.0/15.0, 0.0/15.0, 7.0/15.0, 15.0/15.0,
    7.0/15.0, 0.0/15.0, 7.0/15.0, 15.0/15.0
);

const float hatchVertical[16] = float[16](
    7.0/15.0, 7.0/15.0, 7.0/15.0, 7.0/15.0,
    0.0/15.0, 0.0/15.0, 0.0/15.0, 0.0/15.0,
    7.0/15.0, 7.0/15.0, 7.0/15.0, 7.0/15.0,
    15.0/15.0, 15.0/15.0, 15.0/15.0, 15.0/15.0
);

const float hatchRight[16] = float[16](
    15.0/15.0, 7.0/15.0, 0.0/15.0, 7.0/15.0,
    7.0/15.0, 0.0/15.0, 7.0/15.0, 15.0/15.0,
    0.0/15.0, 7.0/15.0, 15.0/15.0, 7.0/15.0,
    7.0/15.0, 15.0/15.0, 7.0/15.0, 0.0/15.0
);

const float hatchLeft[16] = float[16](
    7.0/15.0, 0.0/15.0, 7.0/15.0, 15.0/15.0,
    15.0/15.0, 7.0/15.0, 0.0/15.0, 7.0/15.0,
    7.0/15.0, 15.0/15.0, 7.0/15.0, 0.0/15.0,
    0.0/15.0, 7.0/15.0, 15.0/15.0, 7.0/15.0
);


const float crossHatchHorizontal[16] = float[16](
    9.0/15.0, 2.0/15.0, 9.0/15.0, 15.0/15.0,
    5.0/15.0, 0.0/15.0, 5.0/15.0, 13.0/15.0,
    9.0/15.0, 2.0/15.0, 9.0/15.0, 15.0/15.0,
    5.0/15.0, 0.0/15.0, 5.0/15.0, 13.0/15.0
);

const float crossHatchVertical[16] = float[16](
    9.0/15.0, 5.0/15.0, 9.0/15.0, 5.0/15.0,
    2.0/15.0, 0.0/15.0, 2.0/15.0, 0.0/15.0,
    9.0/15.0, 5.0/15.0, 9.0/15.0, 5.0/15.0,
    15.0/15.0, 13.0/15.0, 15.0/15.0, 13.0/15.0
);



const float zigzagHorizontal4[16] = float[16](
    7.0/15.0, 0.0/15.0, 0.0/15.0, 7.0/15.0,
    0.0/15.0, 7.0/15.0, 7.0/15.0, 0.0/15.0,
    7.0/15.0, 15.0/15.0, 15.0/15.0, 7.0/15.0,
    15.0/15.0, 7.0/15.0, 7.0/15.0, 15.0/15.0
);


const float zigzagVertical4[16] = float[16](
    15.0/15.0, 7.0/15.0, 0.0/15.0, 7.0/15.0,
    7.0/15.0, 15.0/15.0, 7.0/15.0, 0.0/15.0,
    7.0/15.0, 15.0/15.0, 7.0/15.0, 0.0/15.0,
    15.0/15.0, 7.0/15.0, 0.0/15.0, 7.0/15.0
);


const float zigzagHorizontal8[64] = float[64](
    63.0/63.0, 31.0/63.0, 0.0/63.0, 31.0/63.0, 31.0/63.0, 0.0/63.0, 31.0/63.0, 63.0/63.0,
    31.0/63.0, 0.0/63.0, 31.0/63.0, 63.0/63.0, 63.0/63.0, 31.0/63.0, 0.0/63.0, 31.0/63.0,
    0.0/63.0, 31.0/63.0, 63.0/63.0, 31.0/63.0, 31.0/63.0, 63.0/63.0, 31.0/63.0, 0.0/63.0,
    31.0/63.0, 63.0/63.0, 31.0/63.0, 0.0/63.0, 0.0/63.0, 31.0/63.0, 63.0/63.0, 31.0/63.0,
    63.0/63.0, 31.0/63.0, 0.0/63.0, 31.0/63.0, 31.0/63.0, 0.0/63.0, 31.0/63.0, 63.0/63.0,
    31.0/63.0, 0.0/63.0, 31.0/63.0, 63.0/63.0, 63.0/63.0, 31.0/63.0, 0.0/63.0, 31.0/63.0,
    0.0/63.0, 31.0/63.0, 63.0/63.0, 31.0/63.0, 31.0/63.0, 63.0/63.0, 31.0/63.0, 0.0/63.0,
    31.0/63.0, 63.0/63.0, 31.0/63.0, 0.0/63.0, 0.0/63.0, 31.0/63.0, 63.0/63.0, 31.0/63.0
);


const float zigzagVertical8[64] = float[64](
    63.0/63.0, 31.0/63.0, 0.0/63.0, 31.0/63.0, 63.0/63.0, 31.0/63.0, 0.0/63.0, 31.0/63.0,
    31.0/63.0, 0.0/63.0, 31.0/63.0, 63.0/63.0, 31.0/63.0, 0.0/63.0, 31.0/63.0, 63.0/63.0,
    0.0/63.0, 31.0/63.0, 63.0/63.0, 31.0/63.0, 0.0/63.0, 31.0/63.0, 63.0/63.0, 31.0/63.0,
    31.0/63.0, 63.0/63.0, 31.0/63.0, 0.0/63.0, 31.0/63.0, 63.0/63.0, 31.0/63.0, 0.0/63.0,
    31.0/63.0, 63.0/63.0, 31.0/63.0, 0.0/63.0, 31.0/63.0, 63.0/63.0, 31.0/63.0, 0.0/63.0,
    0.0/63.0, 31.0/63.0, 63.0/63.0, 31.0/63.0, 0.0/63.0, 31.0/63.0, 63.0/63.0, 31.0/63.0,
    31.0/63.0, 0.0/63.0, 31.0/63.0, 63.0/63.0, 31.0/63.0, 0.0/63.0, 31.0/63.0, 63.0/63.0,
    63.0/63.0, 31.0/63.0, 0.0/63.0, 31.0/63.0, 63.0/63.0, 31.0/63.0, 0.0/63.0, 31.0/63.0
);

float getZigzagHorizontal8(ivec2 pos) {
    ivec2 p = pos & 7;
    int index = (p.y << 3) | p.x;
    return zigzagHorizontal8[index];
}

float getZigzagVertical8(ivec2 pos) {
    ivec2 p = pos & 7;
    int index = (p.y << 3) | p.x;
    return zigzagVertical8[index];
}


const float checkerboard[4] = float[4](
    1.0/3.0, 2.0/3.0,
    2.0/3.0, 1.0/3.0
);


const float fishnet[64] = float[64](
    47.0/63.0, 15.0/63.0, 15.0/63.0, 15.0/63.0, 15.0/63.0, 15.0/63.0, 15.0/63.0, 47.0/63.0,
    15.0/63.0, 31.0/63.0, 15.0/63.0, 15.0/63.0, 15.0/63.0, 15.0/63.0, 31.0/63.0, 15.0/63.0,
    15.0/63.0, 15.0/63.0, 47.0/63.0, 15.0/63.0, 15.0/63.0, 47.0/63.0, 15.0/63.0, 15.0/63.0,
    15.0/63.0, 15.0/63.0, 15.0/63.0, 63.0/63.0, 63.0/63.0, 15.0/63.0, 15.0/63.0, 15.0/63.0,
    15.0/63.0, 15.0/63.0, 15.0/63.0, 63.0/63.0, 63.0/63.0, 15.0/63.0, 15.0/63.0, 15.0/63.0,
    15.0/63.0, 15.0/63.0, 47.0/63.0, 15.0/63.0, 15.0/63.0, 47.0/63.0, 15.0/63.0, 15.0/63.0,
    15.0/63.0, 31.0/63.0, 15.0/63.0, 15.0/63.0, 15.0/63.0, 15.0/63.0, 31.0/63.0, 15.0/63.0,
    47.0/63.0, 15.0/63.0, 15.0/63.0, 15.0/63.0, 15.0/63.0, 15.0/63.0, 15.0/63.0, 47.0/63.0
);


const float dot4[16] = float[16](
    0.0/15.0, 2.0/15.0, 3.0/15.0, 0.0/15.0,
    2.0/15.0, 15.0/15.0, 12.0/15.0, 3.0/15.0,
    3.0/15.0, 13.0/15.0, 14.0/15.0, 2.0/15.0,
    0.0/15.0, 3.0/15.0, 2.0/15.0, 0.0/15.0
);

const float dot8[64] = float[64](
    0.0/63.0, 0.0/63.0, 15.0/63.0, 15.0/63.0, 15.0/63.0, 15.0/63.0, 0.0/63.0, 0.0/63.0,
    0.0/63.0, 15.0/63.0, 31.0/63.0, 31.0/63.0, 31.0/63.0, 31.0/63.0, 15.0/63.0, 0.0/63.0,
    15.0/63.0, 31.0/63.0, 31.0/63.0, 47.0/63.0, 47.0/63.0, 31.0/63.0, 31.0/63.0, 15.0/63.0,
    15.0/63.0, 31.0/63.0, 47.0/63.0, 63.0/63.0, 63.0/63.0, 47.0/63.0, 31.0/63.0, 15.0/63.0,
    15.0/63.0, 31.0/63.0, 47.0/63.0, 63.0/63.0, 63.0/63.0, 47.0/63.0, 31.0/63.0, 15.0/63.0,
    15.0/63.0, 31.0/63.0, 31.0/63.0, 47.0/63.0, 47.0/63.0, 31.0/63.0, 31.0/63.0, 15.0/63.0,
    0.0/63.0, 15.0/63.0, 31.0/63.0, 31.0/63.0, 31.0/63.0, 31.0/63.0, 15.0/63.0, 0.0/63.0,
    0.0/63.0, 0.0/63.0, 15.0/63.0, 15.0/63.0, 15.0/63.0, 15.0/63.0, 0.0/63.0, 0.0/63.0
);


const float halftone[64] = float[64](
    24.0/63.0, 10.0/63.0, 12.0/63.0, 26.0/63.0, 35.0/63.0, 47.0/63.0, 49.0/63.0, 37.0/63.0,
    8.0/63.0, 0.0/63.0, 2.0/63.0, 14.0/63.0, 45.0/63.0, 59.0/63.0, 61.0/63.0, 51.0/63.0,
    22.0/63.0, 6.0/63.0, 4.0/63.0, 16.0/63.0, 43.0/63.0, 57.0/63.0, 63.0/63.0, 53.0/63.0,
    30.0/63.0, 20.0/63.0, 18.0/63.0, 28.0/63.0, 33.0/63.0, 41.0/63.0, 55.0/63.0, 39.0/63.0,
    34.0/63.0, 46.0/63.0, 48.0/63.0, 36.0/63.0, 25.0/63.0, 11.0/63.0, 13.0/63.0, 27.0/63.0,
    44.0/63.0, 58.0/63.0, 60.0/63.0, 50.0/63.0, 9.0/63.0, 1.0/63.0, 3.0/63.0, 15.0/63.0,
    42.0/63.0, 56.0/63.0, 62.0/63.0, 52.0/63.0, 23.0/63.0, 7.0/63.0, 5.0/63.0, 17.0/63.0,
    32.0/63.0, 40.0/63.0, 54.0/63.0, 38.0/63.0, 31.0/63.0, 21.0/63.0, 19.0/63.0, 29.0/63.0
);


const float square4[16] = float[16](
    15.0/15.0, 11.0/15.0, 7.0/15.0, 3.0/15.0,
    11.0/15.0, 7.0/15.0, 3.0/15.0, 3.0/15.0,
    7.0/15.0, 3.0/15.0, 3.0/15.0, 3.0/15.0,
    3.0/15.0, 3.0/15.0, 3.0/15.0, 0.0/15.0
);







const vec3 palette_elevate[18] = vec3[18](
    vec3(0.125, 0.102, 0.043),  
    vec3(0.988, 0.980, 0.886),  
    vec3(0.286, 0.161, 0.063),  
    vec3(0.663, 0.133, 0.059),  
    vec3(0.169, 0.204, 0.486),  
    vec3(0.957, 0.702, 0.541),  
    vec3(0.988, 0.906, 0.431),  
    vec3(0.169, 0.455, 0.035),  
    vec3(0.031, 0.000, 0.000),  
    vec3(0.416, 0.580, 0.671),  
    vec3(0.816, 0.792, 0.251),  
    vec3(0.137, 0.263, 0.035),  
    vec3(0.675, 0.235, 0.776),  
    vec3(0.318, 0.027, 0.067),  
    vec3(0.208, 0.090, 0.341),  
    vec3(0.278, 0.757, 0.820),  
    vec3(0.800, 0.239, 0.114),  
    vec3(0.510, 0.878, 0.388)   
);

const vec3 palette_primaries[18] = vec3[18](
    vec3(0.000, 0.000, 0.000),  
    vec3(1.000, 1.000, 1.000),  
    vec3(0.769, 0.000, 0.000),  
    vec3(0.000, 0.000, 0.459),  
    vec3(1.000, 1.000, 0.541),  
    vec3(0.435, 0.125, 0.478),  
    vec3(0.973, 0.761, 0.969),  
    vec3(0.133, 0.325, 0.102),  
    vec3(1.000, 0.533, 0.000),  
    vec3(0.251, 0.196, 0.118),  
    vec3(0.286, 0.361, 0.643),  
    vec3(0.529, 0.824, 0.333),  
    vec3(0.878, 0.396, 0.871),  
    vec3(0.361, 0.216, 0.247),  
    vec3(0.859, 0.824, 0.102),  
    vec3(0.255, 0.482, 0.976),  
    vec3(0.925, 0.580, 0.365),  
    vec3(0.255, 0.957, 0.675)   
);

const vec3 palette_imperial[18] = vec3[18](
    vec3(0.769, 0.231, 0.047),  
    vec3(0.475, 0.722, 0.737),  
    vec3(0.494, 0.137, 0.659),  
    vec3(0.839, 0.247, 0.255),  
    vec3(0.378, 0.510, 0.682),  
    vec3(0.525, 0.227, 0.486),  
    vec3(0.337, 0.616, 0.882),  
    vec3(0.208, 0.467, 0.549),  
    vec3(0.369, 0.745, 0.396),  
    vec3(0.176, 0.537, 0.557),  
    vec3(0.682, 0.349, 0.580),  
    vec3(0.886, 0.953, 0.996),  
    vec3(0.035, 1.000, 0.859),  
    vec3(0.486, 0.733, 0.408),  
    vec3(0.949, 0.204, 0.447),  
    vec3(0.929, 0.773, 0.373),  
    vec3(0.690, 0.153, 0.765),  
    vec3(0.122, 0.192, 0.090)   
);

const vec3 palette_galaxy[18] = vec3[18](
    vec3(0.051, 0.212, 0.467),  
    vec3(0.824, 0.922, 0.941),  
    vec3(0.463, 0.227, 0.439),  
    vec3(0.976, 0.824, 0.957),  
    vec3(0.141, 0.141, 0.251),  
    vec3(0.804, 0.125, 0.804),  
    vec3(0.773, 0.773, 0.396),  
    vec3(0.694, 0.463, 0.200),  
    vec3(0.333, 0.302, 0.157),  
    vec3(0.180, 0.200, 0.478),  
    vec3(0.996, 0.992, 0.914),  
    vec3(0.094, 0.094, 0.137),  
    vec3(0.741, 0.659, 0.200),  
    vec3(0.784, 0.400, 0.769),  
    vec3(0.569, 0.263, 0.263),  
    vec3(0.957, 0.933, 0.592),  
    vec3(0.498, 0.071, 0.447),  
    vec3(0.976, 0.910, 0.973)   
);

const vec3 palette_ocean[18] = vec3[18](
    vec3(0.161, 0.631, 1.000),  
    vec3(0.024, 0.031, 0.047),  
    vec3(0.906, 0.961, 1.000),  
    vec3(0.796, 0.890, 0.984),  
    vec3(0.631, 0.788, 0.890),  
    vec3(0.345, 0.737, 1.000),  
    vec3(0.000, 0.561, 0.827),  
    vec3(0.235, 0.604, 0.463),  
    vec3(0.733, 0.694, 0.537),  
    vec3(0.384, 0.682, 0.690),  
    vec3(0.361, 0.486, 0.314),  
    vec3(0.133, 0.439, 0.635),  
    vec3(0.204, 0.227, 0.149),  
    vec3(0.231, 0.341, 0.224),  
    vec3(0.071, 0.518, 0.345),  
    vec3(0.035, 0.380, 0.420),  
    vec3(0.682, 0.604, 0.424),  
    vec3(0.000, 0.298, 0.455)   
);

const vec3 palette_sepia[18] = vec3[18](
    vec3(0.188, 0.102, 0.102),  
    vec3(0.851, 0.796, 0.753),  
    vec3(0.408, 0.216, 0.216),  
    vec3(0.702, 0.565, 0.463),  
    vec3(0.247, 0.047, 0.012),  
    vec3(0.114, 0.098, 0.098),  
    vec3(0.392, 0.329, 0.235),  
    vec3(0.620, 0.549, 0.447),  
    vec3(0.953, 0.922, 0.890),  
    vec3(0.490, 0.227, 0.055),  
    vec3(0.349, 0.200, 0.173),  
    vec3(0.941, 0.773, 0.573),  
    vec3(0.192, 0.165, 0.157),  
    vec3(0.961, 0.918, 0.863),  
    vec3(0.286, 0.220, 0.149),  
    vec3(0.749, 0.714, 0.608),  
    vec3(0.341, 0.263, 0.114),  
    vec3(0.667, 0.525, 0.337)   
);

const vec3 palette_neon[18] = vec3[18](
    vec3(0.631, 0.004, 0.663),  
    vec3(0.663, 0.627, 0.953),  
    vec3(0.173, 0.102, 0.369),  
    vec3(0.561, 0.149, 0.612),  
    vec3(0.412, 0.729, 0.176),  
    vec3(0.980, 0.647, 0.800),  
    vec3(0.773, 0.592, 0.482),  
    vec3(0.996, 0.694, 0.502),  
    vec3(0.318, 0.878, 0.059),  
    vec3(0.149, 0.776, 0.776),  
    vec3(0.624, 0.992, 0.365),  
    vec3(0.741, 0.094, 0.439),  
    vec3(0.180, 0.118, 0.176),  
    vec3(0.573, 0.286, 0.627),  
    vec3(0.918, 0.941, 0.784),  
    vec3(0.867, 0.357, 0.867),  
    vec3(0.624, 0.451, 0.835),  
    vec3(0.792, 0.776, 0.243)   
);

const vec3 palette_monochrome[18] = vec3[18](
    vec3(0.000, 0.000, 0.000),  
    vec3(1.000, 1.000, 1.000),  
    vec3(0.294, 0.294, 0.294),  
    vec3(0.647, 0.647, 0.647),  
    vec3(0.059, 0.059, 0.059),  
    vec3(0.588, 0.588, 0.588),  
    vec3(0.941, 0.941, 0.941),  
    vec3(0.706, 0.706, 0.706),  
    vec3(0.412, 0.412, 0.412),  
    vec3(0.118, 0.118, 0.118),  
    vec3(0.882, 0.882, 0.882),  
    vec3(0.765, 0.765, 0.765),  
    vec3(0.353, 0.353, 0.353),  
    vec3(0.529, 0.529, 0.529),  
    vec3(0.176, 0.176, 0.176),  
    vec3(0.824, 0.824, 0.824),  
    vec3(0.235, 0.235, 0.235),  
    vec3(0.471, 0.471, 0.471)   
);

const vec3 palette_wildberry[18] = vec3[18](
    vec3(0.906, 0.737, 0.400),  
    vec3(0.976, 0.384, 0.149),  
    vec3(0.510, 0.871, 0.816),  
    vec3(0.784, 0.725, 0.514),  
    vec3(0.588, 0.098, 0.176),  
    vec3(0.478, 0.659, 0.835),  
    vec3(0.647, 0.012, 0.820),  
    vec3(0.247, 0.024, 0.435),  
    vec3(0.341, 0.016, 0.227),  
    vec3(0.871, 0.529, 0.525),  
    vec3(0.859, 0.318, 0.416),  
    vec3(0.451, 0.506, 0.600),  
    vec3(0.169, 0.161, 0.216),  
    vec3(0.569, 0.322, 0.706),  
    vec3(0.973, 0.835, 0.725),  
    vec3(0.988, 0.204, 0.780),  
    vec3(0.996, 0.494, 0.620),  
    vec3(0.471, 0.071, 0.839)   
);

const vec3 palette_crystals[18] = vec3[18](
    vec3(0.627, 0.835, 0.761),  
    vec3(0.020, 0.294, 0.612),  
    vec3(0.004, 0.247, 0.686),  
    vec3(0.749, 0.965, 0.596),  
    vec3(0.322, 0.635, 0.592),  
    vec3(0.820, 0.169, 0.298),  
    vec3(0.263, 0.098, 0.667),  
    vec3(0.918, 0.067, 0.655),  
    vec3(0.796, 0.565, 0.271),  
    vec3(0.984, 0.443, 0.596),  
    vec3(0.216, 0.004, 0.027),  
    vec3(0.063, 0.463, 0.475),  
    vec3(0.141, 0.141, 0.239),  
    vec3(0.918, 0.918, 0.812),  
    vec3(0.286, 0.165, 0.302),  
    vec3(0.333, 0.318, 0.451),  
    vec3(0.671, 0.267, 0.620),  
    vec3(0.827, 0.839, 0.451)   
);

const vec3 palette_faded[18] = vec3[18](
    vec3(0.580, 0.675, 0.482),  
    vec3(0.314, 0.863, 0.631),  
    vec3(0.737, 0.129, 0.165),  
    vec3(0.118, 0.600, 0.639),  
    vec3(0.486, 0.227, 0.396),  
    vec3(0.710, 0.514, 0.035),  
    vec3(0.902, 0.106, 0.976),  
    vec3(0.408, 0.784, 0.275),  
    vec3(0.322, 0.792, 0.922),  
    vec3(0.525, 0.957, 0.525),  
    vec3(0.718, 0.016, 0.396),  
    vec3(0.604, 0.812, 0.631),  
    vec3(0.643, 0.349, 0.596),  
    vec3(0.008, 0.118, 0.439),  
    vec3(0.008, 0.165, 0.424),  
    vec3(0.118, 0.694, 0.286),  
    vec3(0.784, 0.965, 0.890),  
    vec3(0.831, 0.467, 0.012)   
);

const vec3 palette_sunny[18] = vec3[18](
    vec3(0.608, 0.396, 0.424),  
    vec3(0.635, 0.004, 0.937),  
    vec3(0.639, 0.020, 0.157),  
    vec3(0.098, 0.141, 0.553),  
    vec3(0.851, 0.922, 0.537),  
    vec3(0.588, 0.776, 0.773),  
    vec3(0.608, 0.114, 0.184),  
    vec3(0.020, 0.212, 0.275),  
    vec3(0.435, 0.424, 0.945),  
    vec3(0.925, 0.137, 0.925),  
    vec3(0.075, 0.196, 0.635),  
    vec3(0.212, 0.063, 0.290),  
    vec3(0.239, 0.592, 0.498),  
    vec3(0.204, 0.169, 0.216),  
    vec3(0.941, 0.949, 0.655),  
    vec3(0.549, 0.137, 0.263),  
    vec3(0.918, 0.859, 0.467),  
    vec3(0.506, 0.341, 0.600)   
);





float getPatternValue(ivec2 pos, int pattern) {
    int index;
    
    if (pattern == 0) { 
        uint hash = (uint(pos.x) * 374761393u + uint(pos.y) * 668265263u) ^ 0xB83ECB89u;
        hash = (hash ^ (hash >> 13u)) * 1274126177u;
        return fract(float(hash) / 4294967296.0);
    }
    else if (pattern == 1) { 
        index = ((pos.y & 15) << 4) | (pos.x & 15);
        return bayer16[index];
    }
    else if (pattern == 2) { 
        uint x = uint(pos.x);
        uint y = uint(pos.y);
        return float((x ^ (y * 149u)) * 1234u & 511u) / 511.0;
    }
    else if (pattern == 3) { 
        uint x = uint(pos.x);
        uint y = uint(pos.y);
        return float((x + y * 237u) * 119u & 255u) / 255.0;
    }
    else if (pattern == 4) { 
        index = ((pos.y & 1) << 1) | (pos.x & 1);
        return bayer2[index];
    } 
    else if (pattern == 5) { 
        index = ((pos.y & 3) << 2) | (pos.x & 3);
        return bayer4[index];
    } 
    else if (pattern == 6) { 
        index = ((pos.y & 7) << 3) | (pos.x & 7);
        return bayer8[index];
    }
    else if (pattern == 7) { 
        index = ((pos.y & 3) << 2) | (pos.x & 3);
        return hatchHorizontal[index];
    }
    else if (pattern == 8) { 
        index = ((pos.y & 3) << 2) | (pos.x & 3);
        return hatchVertical[index];
    }
    else if (pattern == 9) { 
        index = ((pos.y & 3) << 2) | (pos.x & 3);
        return hatchRight[index];
    }
    else if (pattern == 10) { 
        index = ((pos.y & 3) << 2) | (pos.x & 3);
        return hatchLeft[index];
    }
    else if (pattern == 11) { 
        index = ((pos.y & 3) << 2) | (pos.x & 3);
        return crossHatchHorizontal[index];
    }
    else if (pattern == 12) { 
        index = ((pos.y & 3) << 2) | (pos.x & 3);
        return crossHatchVertical[index];
    }
    else if (pattern == 13) { 
        index = ((pos.y & 3) << 2) | (pos.x & 3);
        return zigzagHorizontal4[index];
    }
    else if (pattern == 14) { 
        index = ((pos.y & 3) << 2) | (pos.x & 3);
        return zigzagVertical4[index];
    }
    else if (pattern == 15) { 
        return getZigzagHorizontal8(pos);
    }
    else if (pattern == 16) { 
        return getZigzagVertical8(pos);
    }
    else if (pattern == 17) { 
        index = ((pos.y & 1) << 1) | (pos.x & 1);
        return checkerboard[index];
    }
    else if (pattern == 18) { 
        index = ((pos.y & 7) << 3) | (pos.x & 7);
        return fishnet[index];
    }
    else if (pattern == 19) { 
        index = ((pos.y & 3) << 2) | (pos.x & 3);
        return dot4[index];
    }
    else if (pattern == 20) { 
        index = ((pos.y & 7) << 3) | (pos.x & 7);
        return dot8[index];
    }
    else if (pattern == 21) { 
        index = ((pos.y & 7) << 3) | (pos.x & 7);
        return halftone[index];
    }
    else if (pattern == 22) { 
        index = ((pos.y & 3) << 2) | (pos.x & 3);
        return square4[index];
    }
    
    return 0.5;
}






float rgbDistance(vec3 c1, vec3 c2) {
    vec3 diff = c1 - c2;
    return dot(diff, diff);
}

float lumaDistance(vec3 c1, vec3 c2) {
    vec3 diff = c1 - c2;
    vec3 luma_weights = vec3(0.299, 0.587, 0.114);
    return dot(diff * diff, luma_weights);
}


float oklabDistance(vec3 lab1, vec3 lab2) {
    vec3 diff = lab1 - lab2;
    return dot(diff, diff);
}

vec3 applyGamma(vec3 color, float gammaValue) {
    return pow(max(color, vec3(0.0)), vec3(1.0 / gammaValue));
}






vec2 getBlockPos(vec2 fragCoord, float pixelSize) {
    return floor(winSrcCoord(fragCoord) / pixelSize);
}


float colorDistance(vec3 c1, vec3 c2, vec3 c1Lab, int distanceMode) {
    if (distanceMode == 2) {
        return oklabDistance(c1Lab, linearToOklab(sRGBToLinear(c2)));
    } else if (distanceMode == 1) {
        return lumaDistance(c1, c2);
    }
    return rgbDistance(c1, c2);
}

vec3 findClosestColorInPalette(vec3 inputColor, const vec3 palette[18], int numColors, int distanceMode) {
    float minDistance = 999999.0;
    vec3 closestColor = inputColor;
    
    vec3 inputLab = distanceMode == 2 ? linearToOklab(sRGBToLinear(inputColor)) : vec3(0.0);

    for (int i = 0; i < 18; i++) {
        if (i >= numColors) break;

        vec3 paletteColor = palette[i];
        float distance = colorDistance(inputColor, paletteColor, inputLab, distanceMode);

        if (distance < minDistance) {
            minDistance = distance;
            closestColor = paletteColor;
        }
    }

    return closestColor;
}

vec3 findClosestColor(vec3 inputColor, int paletteType, int numColors, int distanceMode) {
    if (paletteType == 0) {
        return findClosestColorInPalette(inputColor, palette_elevate, numColors, distanceMode);
    } else if (paletteType == 1) {
        return findClosestColorInPalette(inputColor, palette_primaries, numColors, distanceMode);
    } else if (paletteType == 2) {
        return findClosestColorInPalette(inputColor, palette_imperial, numColors, distanceMode);
    } else if (paletteType == 3) {
        return findClosestColorInPalette(inputColor, palette_galaxy, numColors, distanceMode);
    } else if (paletteType == 4) {
        return findClosestColorInPalette(inputColor, palette_ocean, numColors, distanceMode);
    } else if (paletteType == 5) {
        return findClosestColorInPalette(inputColor, palette_sepia, numColors, distanceMode);
    } else if (paletteType == 6) {
        return findClosestColorInPalette(inputColor, palette_neon, numColors, distanceMode);
    } else if (paletteType == 7) {
        return findClosestColorInPalette(inputColor, palette_monochrome, numColors, distanceMode);
    } else if (paletteType == 8) {
        return findClosestColorInPalette(inputColor, palette_wildberry, numColors, distanceMode);
    } else if (paletteType == 9) {
        return findClosestColorInPalette(inputColor, palette_crystals, numColors, distanceMode);
    } else if (paletteType == 10) {
        return findClosestColorInPalette(inputColor, palette_faded, numColors, distanceMode);
    } else {
        return findClosestColorInPalette(inputColor, palette_sunny, numColors, distanceMode);
    }
}


vec3 findClosestColorJsPalette(vec3 inputColor, int numColors, int distanceMode) {
    float minDistance = 999999.0;
    vec3 closestColor = inputColor;
    vec3 inputLab = distanceMode == 2 ? linearToOklab(sRGBToLinear(inputColor)) : vec3(0.0);

    for (int i = 0; i < 18; i++) {
        if (i >= numColors) break;

        vec3 paletteColor = js_palette[i];
        float distance = colorDistance(inputColor, paletteColor, inputLab, distanceMode);

        if (distance < minDistance) {
            minDistance = distance;
            closestColor = paletteColor;
        }
    }

    return closestColor;
}





void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    
    
    float actualPixelSize = pow(2.0, pixelStep - 1.0);
    vec2 blockPos = getBlockPos(fragCoord, actualPixelSize);
    vec2 blockCenterSrcPx = (blockPos + 0.5) * actualPixelSize;
    vec4 texColor = texture(iChannel0, winBufUV(blockCenterSrcPx));

    
    texColor.rgb = applyGamma(texColor.rgb, gamma);

    
    ivec2 pixelPos = ivec2(blockPos);
    float patternValue = getPatternValue(pixelPos, int(pattern_type));
    
    int distanceMode = int(distance_mode);

    
    vec3 adjustedColor = texColor.rgb + (patternValue - 0.5) * dither_strength * 0.1;
    adjustedColor = clamp(adjustedColor, 0.0, 1.0);
    int paletteType = int(palette_type);
    vec3 outputColor;
    if (palette_editor > 0.5 || paletteType == 0) {
        outputColor = findClosestColorJsPalette(adjustedColor, int(color_count), distanceMode);
    } else {
        outputColor = findClosestColor(adjustedColor, paletteType - 1, int(color_count), distanceMode);
    }
    
    fragColor = vec4(outputColor, texColor.a);
}
