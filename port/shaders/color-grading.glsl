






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



uniform vec2 tint_global;     // label="Global tint", value=(0.0, 0.0), min=-1.0, max=1.0, step=0.01, random=0, ui=wheel
uniform float exp_global;     // label="Global Exposure", value=0.0, min=-4.0, max=4.0, step=0.01, unit=stops, random=0
uniform float sat_global;     // label="Global Saturation", value=1.0, min=0.0, max=2.0, step=0.1, random=0

//@group Black
uniform vec2 tint_black;      // label="Black tint", value=(0.0, 0.0), min=-1.0, max=1.0, step=0.001, random=0, ui=wheel
uniform float exp_black;      // label="Black Exposure", value=0.0, min=-4.0, max=4.0, step=0.01, unit=stops, random=0
uniform float sat_black;      // label="Black Saturation", value=1.0, min=0.0, max=2.0, step=0.01, random=0

//@group Shadow
uniform vec2 tint_shadow;     // label="Shadow tint", value=(0.0, 0.0), min=-1.0, max=1.0, step=0.001, random=0, ui=wheel
uniform float exp_shadow;     // label="Shadow Exposure", value=0.0, min=-4.0, max=4.0, step=0.01, unit=stops, random=0
uniform float sat_shadow;     // label="Shadow Saturation", value=1.0, min=0.0, max=2.0, step=0.01, random=0

//@group Light
uniform vec2 tint_light;      // label="Light tint", value=(0.0, 0.0), min=-1.0, max=1.0, step=0.001, random=0, ui=wheel
uniform float exp_light;      // label="Light Exposure", value=0.0, min=-4.0, max=4.0, step=0.01, unit=stops, random=0
uniform float sat_light;      // label="Light Saturation", value=1.0, min=0.0, max=2.0, step=0.01, random=0

//@group Highlight
uniform vec2 tint_highlight;  // label="Highlight tint", value=(0.0, 0.0), min=-1.0, max=1.0, step=0.001, random=0, ui=wheel
uniform float exp_highlight;  // label="Highlight Exposure", value=0.0, min=-4.0, max=4.0, step=0.01, unit=stops, random=0
uniform float sat_highlight;  // label="Highlight Saturation", value=1.0, min=0.0, max=2.0, step=0.01, random=0

//@group Specular
uniform vec2 tint_spec;       // label="Specular tint", value=(0.0, 0.0), min=-1.0, max=1.0, step=0.001, random=0, ui=wheel
uniform float exp_spec;       // label="Specular Exposure", value=0.0, min=-4.0, max=4.0, step=0.01, unit=stops, random=0
uniform float sat_spec;       // label="Specular Saturation", value=1.0, min=0.0, max=2.0, step=0.01, random=0

// @group Zones
uniform float pivot_black;    // label="Black | Shadow", value=-4.0, min=-8.0, max=-1.0, step=0.05, unit=stops
uniform float pivot_mid;      // label="Shadow | Light", value=0.0, min=-3.0, max=1.5, step=0.05, unit=stops
uniform float pivot_high;     // label="Light | Highlight", value=1.2, min=0.0, max=2.4, step=0.05, unit=stops
uniform float pivot_spec;     // label="Highlight | Specular", value=2.0, min=0.5, max=2.5, step=0.05, unit=stops
uniform float falloff;        // label="Zone Falloff", value=1.0, min=0.25, max=2.5, step=0.01, unit=stops
uniform float tint_scale;     // value=0.15, hidden
uniform float show_zones;     // label="Show zones", value=0.0, ui=switch, random=0

uniform float strength;       // label="Strength", value=1.0, min=0.0, max=1.0, step=0.01, random=0

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    vec4 src = texture(iChannel0, uv);
    vec3 lin = sRGBToLinear(src.rgb);

    
    
    float e = log2(max(luminance(lin), 1e-6) / 0.18);

    
    
    float p1 = pivot_black;
    float p2 = max(pivot_mid, p1 + 0.05);
    float p3 = max(pivot_high, p2 + 0.05);
    float p4 = max(pivot_spec, p3 + 0.05);
    float f = max(falloff, 1e-3);

    float c1 = smoothstep(p1 - f, p1 + f, e);
    float c2 = smoothstep(p2 - f, p2 + f, e);
    float c3 = smoothstep(p3 - f, p3 + f, e);
    float c4 = smoothstep(p4 - f, p4 + f, e);

    float wBlack = 1.0 - c1;
    float wShad  = c1 - c2;
    float wLight = c2 - c3;
    float wHigh  = c3 - c4;
    float wSpec  = c4;

    
    if (show_zones > 0.5) {
        vec3 zone = wBlack * vec3(0.15, 0.15, 0.5)
                  + wShad  * vec3(0.2, 0.45, 1.0)
                  + wLight * vec3(0.3, 0.9, 0.4)
                  + wHigh  * vec3(1.0, 0.8, 0.2)
                  + wSpec  * vec3(1.0, 0.25, 0.2);
        float shade = 0.25 + 0.75 * linearTosRGB(vec3(luminance(lin))).x;
        fragColor = vec4(zone * shade, src.a);
        return;
    }

    
    float stops = exp_global
        + exp_black * wBlack
        + exp_shadow * wShad
        + exp_light * wLight
        + exp_highlight * wHigh
        + exp_spec * wSpec;
    vec3 linExp = lin * exp2(stops);

    
    
    vec3 lab = linearToOklab(linExp);

    vec2 push = tint_global
        + tint_black * wBlack
        + tint_shadow * wShad
        + tint_light * wLight
        + tint_highlight * wHigh
        + tint_spec * wSpec;
    lab.yz += push * tint_scale;

    
    float sat = sat_black * wBlack
        + sat_shadow * wShad
        + sat_light * wLight
        + sat_highlight * wHigh
        + sat_spec * wSpec;
    lab.yz *= sat * sat_global;

    vec3 linCorrected = oklabToLinear(lab);

    
    
    float y = max(luminance(linCorrected), 1e-5);
    float mn = min(min(linCorrected.r, linCorrected.g), linCorrected.b);
    if (mn < 0.0) linCorrected = y + (linCorrected - y) * (y / (y - mn));
    linCorrected = clamp(linCorrected, 0.0, 1.0);

    
    lin = mix(lin, linCorrected, clamp(strength, 0.0, 1.0));

    vec3 outColor = linearTosRGB(lin);
    
    outColor += (hash12(fragCoord) - 0.5) / 255.0;

    fragColor = vec4(outColor, src.a);
}
