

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


uniform float intensity;       // label=Intensity, value=0.7, min=0.0, max=1.0, step=0.01
uniform float hue;             // label=Hue, value=0.5, min=0.0, max=1.0, step=0.01
uniform float backgroundGain;  // label=Background Gain, value=0.85, min=0.0, max=1.0, step=0.01
uniform float blueComp;        // label=Compensation, value=0.5, min=0.0, max=1.0, step=0.01
uniform float amplify;         // value=0.5, hidden

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    vec2 glow = texture(iChannel0, uv).rg;
    vec4 original = texture(iChannel7, uv);
    vec3 base = sRGBToLinear(original.rgb);
    float bgY = luminance(base);

    float energy = clamp(glow.r * 3.0, 0.0, 1.0);
    vec3 red = vec3(1.0, 0.0, 0.0);
    vec3 orange = vec3(1.0, 0.45, 0.06);
    float greenSensitivity = clamp(hue + amplify * 0.4, 0.0, 1.0);
    vec3 localTint = mix(red, orange, energy * greenSensitivity);

    vec3 halo = localTint * glow.r + red * glow.g * 0.5;

    float darkOnly = 1.0 - smoothstep(0.0, 0.5, bgY);
    float bgGate = mix(darkOnly, 1.0, backgroundGain);

    float blueBg = max(0.0, base.b - bgY);
    float blueDamp = 1.0 - blueBg * (1.0 - blueComp);

    halo *= bgGate * blueDamp * intensity;

    vec3 result = 1.0 - (1.0 - base) * (1.0 - halo);
    fragColor = vec4(linearTosRGB(result), original.a);
}
