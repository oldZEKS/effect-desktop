// @animated
// @global-input — pan/rotate/zoom can shift sample position well beyond the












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


uniform float motion_scale;       // label=Motion Scale, value=2.0, min=0.0, max=4.0, step=0.01
uniform float speed_scale;        // label=Speed Scale, value=0.899, min=0.0, max=4.0, step=0.001
uniform float motion_blur;        // label=Motion Blur, value=1.0, min=0.0, max=1.0, step=0.01


uniform float pan_amplitude;      // label=Pan Amplitude, value=0.597, min=0.0, max=1.0, step=0.001
uniform float tilt_amplitude;     // label=Tilt Amplitude, value=0.023, min=0.0, max=1.0, step=0.001
uniform float rotation_amplitude; // label=Rotation Amplitude, value=0.1, min=0.0, max=1.0, step=0.001
uniform float ptr_speed;          // label=PTR Speed, value=0.5, min=0.0, max=4.0, step=0.001
uniform float zoom_amplitude;     // label=Zoom Amplitude, value=0.0, min=0.0, max=1.0, step=0.001
uniform float zoom_speed;         // label=Zoom Speed, value=0.0, min=0.0, max=4.0, step=0.001


uniform float phase;              // label=Phase, value=0.75, min=0.0, max=1.0, step=0.001
uniform float randomness_scale;   // label=Randomness Scale, value=1.0, min=0.0, max=2.0, step=0.001
uniform float randomness_speed;   // label=Randomness Speed, value=1.457, min=0.0, max=4.0, step=0.001
uniform float pause_length;       // label=Pause Length, value=0.419, min=0.0, max=1.0, step=0.001
uniform float pause_interval;     // label=Pause Interval, value=18.0, min=1.0, max=60.0, step=1.0
uniform float pause_randomness;   // label=Pause Randomness, value=0.155, min=0.0, max=1.0, step=0.001
uniform float random_seed;        // label=Random Seed, value=8.0, min=0.0, max=100.0, step=1.0

uniform float iTimelineTime;

#define TAU 6.283185307179586
#define BLUR_SAMPLES 32


#define SHUTTER_TIME (1.0 / 48.0)

float hash11(float p) {
    p = fract(p * 0.1031);
    p *= p + 33.33;
    p *= p + p;
    return fract(p);
}




float pauseGate(float t) {
    
    if (pause_length == 0.0) return 1.0;
    float interval = max(pause_interval, 0.25);
    float x = t / interval;
    float cell = floor(x);
    float local = x - cell;

    float jitter = (hash11(cell * 7.13 + random_seed * 13.7) - 0.5) * 2.0 * pause_randomness;
    float pl = clamp(pause_length * (1.0 + jitter), 0.0, 0.9);
    if (pl <= 1e-3) return 1.0;

    float start = 1.0 - pl;              
    float fade = min(0.5 * pl, 0.12);    

    float down = 1.0 - smoothstep(start - fade, start + fade, local);
    float up = smoothstep(1.0 - fade, 1.0, local);
    return clamp(max(down, up), 0.0, 1.0);
}





float shakeSignal(float t, float freq, float seedOffset) {
    float s = random_seed * 0.618 + seedOffset;
    float p1 = hash11(s) * TAU;
    float p2 = hash11(s + 1.0) * TAU;
    float p3 = hash11(s + 2.0) * TAU;

    float globalPhase = phase * TAU;
    float rs = max(randomness_speed, 0.0);

    float base = sin(TAU * t * freq + p1 + globalPhase);
    float irregular =
        0.50 * sin(TAU * t * freq * 1.618 * rs + p2 + globalPhase) +
        0.25 * sin(TAU * t * freq * 2.483 * rs + p3 + globalPhase);

    return (base + randomness_scale * irregular) / (1.0 + 0.75 * randomness_scale);
}







vec2 camUV(vec2 srcUV, float t) {
    float gate = pauseGate(t);
    float amp = motion_scale * gate;

    float pan  = shakeSignal(t, ptr_speed, 0.0)  * pan_amplitude;
    float tilt = shakeSignal(t, ptr_speed, 10.0) * tilt_amplitude;
    float rotS = shakeSignal(t, ptr_speed, 20.0) * rotation_amplitude;

    
    float zoomS = shakeSignal(t, zoom_speed, 30.0) * 0.5 + 0.5;
    float zoom = 1.0 + zoomS * zoom_amplitude * 0.25 * amp;

    vec2 translate = vec2(pan, tilt) * 0.08 * amp;
    float angle = rotS * 0.12 * amp;

    float ar = winSrcAspect();
    vec2 p = srcUV - 0.5;
    p.x *= ar;

    float c = cos(angle);
    float s = sin(angle);
    p = mat2(c, -s, s, c) * p;
    p /= zoom;

    p.x /= ar;
    p += 0.5;
    p -= translate;
    return p;
}


vec2 mirrorUV(vec2 uv) {
    return 1.0 - abs(mod(uv, 2.0) - 1.0);
}


vec3 sampleScene(vec2 srcUV, float t) {
    vec2 wrappedSrcUV = mirrorUV(camUV(srcUV, t));
    vec2 bufUV = winBufUV(wrappedSrcUV * winSrcResolution());
    return sRGBToLinear(texture(iChannel0, bufUV).rgb);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 srcUV = winSrcUV(fragCoord);
    float t = iTimelineTime * speed_scale;
    vec2 wrappedSrcUV0 = mirrorUV(camUV(srcUV, t));
    vec4 centerSample = texture(iChannel0, winBufUV(wrappedSrcUV0 * winSrcResolution()));

    vec3 colLin;

    if (motion_blur <= 1e-3) {
        
        colLin = sRGBToLinear(centerSample.rgb);
    } else {
        
        
        
        float shutter = motion_blur * SHUTTER_TIME * speed_scale;

        colLin = vec3(0.0);
        if (motion_scale == 0.0) {
            
            
            
            vec3 stationary = sampleScene(srcUV, t);
            for (int i = 0; i < BLUR_SAMPLES; i++) {
                colLin += stationary;
            }
        } else {
            for (int i = 0; i < BLUR_SAMPLES; i++) {
                float f = float(i) / float(BLUR_SAMPLES - 1) - 0.5; 
                colLin += sampleScene(srcUV, t + f * shutter);
            }
        }
        colLin /= float(BLUR_SAMPLES);
    }

    fragColor = vec4(linearTosRGB(colLin), centerSample.a);
}
