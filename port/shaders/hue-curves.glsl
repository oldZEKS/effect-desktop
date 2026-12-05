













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


uniform int curve_model;     // ui=switcher, label=Model, options=[HSV:0|OKLAB:1]
uniform float d_hue_hue;    // ui=hue-curve, channel=4, label="Hue vs Hue"
uniform float d_hue_sat;    // ui=hue-curve, channel=5, label="Hue vs Saturation"
uniform float d_hue_lum;    // ui=hue-curve, channel=6, label="Hue vs Luminance"

uniform float hue_softness;  // label="Hue softness", value=0.025, min=0.0, max=0.25, step=0.005
uniform float luma_softness; // label="Luma softness", value=0.08, min=0.0, max=0.35, step=0.005
uniform float amount;       // label=Amount, value=1.0, min=0.0, max=1.0, step=0.01

#define TAU 6.28318530717958647
#define DITHERING 1.0
#define HUE_LUT_WIDTH 1024.0

#define RED_HUE 0.0812

float unpackCurveValue(vec4 texel) {
    return (texel.r * 65280.0 + texel.g * 255.0) / 65535.0;
}

float sampleCurveRaw(sampler2D curve, float x) {
    float scaled = fract(x) * HUE_LUT_WIDTH - 0.5;
    float i0 = floor(scaled);
    float f = fract(scaled);
    float u0 = (mod(i0, HUE_LUT_WIDTH) + 0.5) / HUE_LUT_WIDTH;
    float u1 = (mod(i0 + 1.0, HUE_LUT_WIDTH) + 0.5) / HUE_LUT_WIDTH;
    float v0 = unpackCurveValue(texture(curve, vec2(u0, 0.5)));
    float v1 = unpackCurveValue(texture(curve, vec2(u1, 0.5)));
    return mix(v0, v1, f);
}

float sampleCurveSoft(sampler2D curve, float x, float softness) {
    if (softness <= 0.0001) return sampleCurveRaw(curve, x);

    float r = max(softness, 1.0 / HUE_LUT_WIDTH);
    return
        sampleCurveRaw(curve, x) * 0.227027 +
        (sampleCurveRaw(curve, x - r * 0.5) + sampleCurveRaw(curve, x + r * 0.5)) * 0.194594 +
        (sampleCurveRaw(curve, x - r) + sampleCurveRaw(curve, x + r)) * 0.121621 +
        (sampleCurveRaw(curve, x - r * 1.5) + sampleCurveRaw(curve, x + r * 1.5)) * 0.054054 +
        (sampleCurveRaw(curve, x - r * 2.0) + sampleCurveRaw(curve, x + r * 2.0)) * 0.016216;
}

vec3 rgbToHsv(vec3 c) {
    vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
    vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
    vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
    float d = q.x - min(q.w, q.y);
    float e = 1e-10;
    return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

vec3 hsvToRgb(vec3 c) {
    vec3 p = abs(fract(c.xxx + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
    return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

vec3 fitGamut(vec3 lin) {
    
    float y = max(luminance(lin), 1e-5);
    float mn = min(min(lin.r, lin.g), lin.b);
    if (mn < 0.0) lin = y + (lin - y) * (y / (y - mn));
    return clamp(lin, 0.0, 1.0);
}

vec3 applyLumaMultiplier(vec3 lin, float mul) {
    return lin * max(mul, 0.0);
}

vec3 scaleToLuma(vec3 lin, float targetY) {
    float y = luminance(lin);
    if (y <= 1e-6) return vec3(targetY);
    return lin * (targetY / y);
}

void sampleHueCurves(float hx, out float hueShift, out float satMul, out float lumMul) {
    float hueSoft = clamp(hue_softness, 0.0, 0.25);
    float lumaSoft = clamp(luma_softness, 0.0, 0.35);
    float vHue = d_hue_hue > 0.5 ? 0.5 : sampleCurveSoft(iChannel4, hx, hueSoft);
    float vSat = d_hue_sat > 0.5 ? 0.5 : sampleCurveSoft(iChannel5, hx, hueSoft);
    float vLum = d_hue_lum > 0.5 ? 0.5 : sampleCurveSoft(iChannel6, hx, lumaSoft);

    hueShift = vHue - 0.5;
    satMul = vSat * 2.0;
    lumMul = vLum * 2.0;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    vec4 src = texture(iChannel0, uv);

    vec3 linIn = sRGBToLinear(src.rgb);

    float hueShift;
    float satMul;
    float lumMul;
    vec3 lin;

    if (curve_model == 0) {
        vec3 hsv = rgbToHsv(linIn);
        sampleHueCurves(hsv.x, hueShift, satMul, lumMul);

        float gate = smoothstep(0.02, 0.12, hsv.y);
        hsv.x = fract(hsv.x + hueShift * gate);
        hsv.y = clamp(hsv.y * mix(1.0, satMul, gate), 0.0, 1.0);

        lin = scaleToLuma(hsvToRgb(hsv), luminance(linIn));
        lin = applyLumaMultiplier(lin, mix(1.0, lumMul, gate));
    } else {
        vec3 lab = linearToOklab(linIn);
        float C = length(lab.yz);
        float hue = atan(lab.z, lab.y) / TAU;
        sampleHueCurves(fract(hue - RED_HUE), hueShift, satMul, lumMul);

        float gate = smoothstep(0.004, 0.035, C);
        hue += hueShift * gate;
        C *= mix(1.0, satMul, gate);

        lab = vec3(lab.x, C * vec2(cos(hue * TAU), sin(hue * TAU)));
        lin = oklabToLinear(lab);
        lin = applyLumaMultiplier(lin, mix(1.0, lumMul, gate));
    }

    lin = fitGamut(lin);

    lin = mix(linIn, lin, clamp(amount, 0.0, 1.0));

    vec3 outColor = linearTosRGB(lin);
    if (DITHERING > 0.5) outColor += (hash12(fragCoord) - 0.5) / 255.0;

    fragColor = vec4(outColor, src.a);
}
