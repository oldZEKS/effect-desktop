// @animated
// @resolution-lock — the signal is defined per SOURCE pixel (subcarrier wavelength, taps, noise seeds); decoding it needs a gesture-invariant sampling density, so the chain renders full-frame



precision highp float;
precision highp int;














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








#define PI 3.14159265359


const float AM_CARRIERSIGNAL_WAVELENGTH = 2.0;
const float AM_DECODE_HIGHPASS_WAVELENGTH = 2.0;
const float AM_DEMODULATE_WAVELENGTH = 2.0;
const float COLORBURST_WAVELENGTH_ENCODER = 3.0;
const float COLORBURST_WAVELENGTH_DECODER = 3.0;
const float DECODE_LOWPASS_WAVELENGTH = 4.5;
const float PHASE_ALTERNATION = 0.0;



uniform int WINDOW_RADIUS;  // label=ringing, value=20, min=5, max=30, step=1


uniform float NTSC_SCALE;  // label=encoding, value=1.0, min=0.5, max=5.0, step=0.1


uniform float NOISE_STRENGTH;  // label=noise, value=0.01, min=0.0, max=1.0, step=0.01


uniform float SATURATION;  // label=saturation, value=2.0, min=0.0, max=5.0, step=0.1


uniform float WINDOW_BIAS;  // label=smear, value=0.0, min=-0.2, max=0.2, step=0.01


uniform float YLOWPASS_WAVELENGTH;  // label=fringes, value=1.0, min=1.0, max=20.0, step=0.5
uniform float ILOWPASS_WAVELENGTH;  // label=color 1, value=8.0, min=1.0, max=20.0, step=0.5
uniform float QLOWPASS_WAVELENGTH;  // label=color 2, value=11.0, min=1.0, max=20.0, step=0.5


mat3 MatrixRGBToYIQ = mat3(0.299, 0.587, 0.114,
                           0.595,-0.274,-0.3213,
                           0.2115,-0.5227, 0.3112);

mat3 MatrixYIQToRGB = mat3(1.0,  0.956,  0.619,
                           1.0, -0.272, -0.647,
                           1.0, -1.106, 1.703);



float hash1(float p)
{
    
    p = fract(p * 0.1031);
    p *= p + 33.33;
    p *= p + p;
    
    
    p = fract(p * 0.2067);
    p *= p + 19.19;
    p *= p + p;
    
    
    p = fract(p * 0.3897);
    p *= p + 29.29;
    
    return fract(p);
}


float RandomFloat01(inout float state) {
    state = hash1(state);
    return state;
}


float Sinc(float x)
{
    x *= PI;
    return (x == 0.0) ? 1.0 : sin(x)/x;   
}

float WindowCosine(float x)
{
    
    float x_clamped = clamp(x, -0.9999, 0.9999);  
    float atanh_x = 0.5 * log((1.0 + x_clamped) / (1.0 - x_clamped));
    
    
    float biased = atanh_x + WINDOW_BIAS;
    
    
    float biased2 = biased * biased;
    float tanh_result = biased * (27.0 + biased2) / (27.0 + 9.0 * biased2);
    
    return cos(PI * tanh_result) * 0.5 + 0.5;    
}

float Encode(sampler2D sampler, in vec2 uv, in float pixelWidth, bool alternatePhase)
{
    vec3 yiq = vec3(0.0);
    float windowWeight = 0.0;
    for(int i = -WINDOW_RADIUS; i <= WINDOW_RADIUS; i++)
    {
        
        float window = WindowCosine(float(i) / float(WINDOW_RADIUS+1)); 
        float sincY = Sinc(float(i)/YLOWPASS_WAVELENGTH)/YLOWPASS_WAVELENGTH;
        float sincI = Sinc(float(i)/ILOWPASS_WAVELENGTH)/ILOWPASS_WAVELENGTH;
        float sincQ = Sinc(float(i)/QLOWPASS_WAVELENGTH)/QLOWPASS_WAVELENGTH;
        
        vec2 uvWithOffset = vec2(uv.x + float(i) * pixelWidth, uv.y);

        vec4 texColor = texture2D(sampler, winBufUV(uvWithOffset * winSrcResolution()));
        vec3 rgbSample = clamp(texColor.rgb, vec3(0.0), vec3(1.0));
        vec3 yiqSample = MatrixRGBToYIQ * rgbSample;

        yiq.x += yiqSample.x * sincY * window;
        yiq.y += yiqSample.y * sincI * window;
        yiq.z += yiqSample.z * sincQ * window;
        windowWeight += window;
    }
    
    
    highp float phase = uv.x * PI / (COLORBURST_WAVELENGTH_ENCODER * pixelWidth);
    
    if(alternatePhase)
    {
        phase += PHASE_ALTERNATION;
    }
    
    highp float phaseAM = uv.x * PI / (AM_CARRIERSIGNAL_WAVELENGTH * pixelWidth);
    
    return (yiq.x 
         + sin(phase) * yiq.y
         + cos(phase) * yiq.z) * sin(phaseAM);
}

float DecodeAM(sampler2D sampler, in vec2 uv, in float pixelWidth)
{
    float phaseAM = uv.x * PI / (AM_DEMODULATE_WAVELENGTH * pixelWidth);
    
    float decoded = 0.0;
    float windowWeight = 0.0;
    for(int i = -WINDOW_RADIUS; i <= WINDOW_RADIUS; i++)
    {
        
        float window = WindowCosine(float(i) / float(WINDOW_RADIUS+1)); 
        
        vec2 uvWithOffset = vec2(uv.x + float(i) * pixelWidth, uv.y);
        float sinc = Sinc(float(i)/AM_DECODE_HIGHPASS_WAVELENGTH)/AM_DECODE_HIGHPASS_WAVELENGTH;
        float encodedSample = texture2D(sampler, uvWithOffset).r;
        
        decoded += encodedSample * sinc * window;
        windowWeight += window;
    }
    
    return (decoded) * sin(phaseAM) * 4.0;
}

vec3 DecodeNTSC(sampler2D sampler, in vec2 uv, in float pixelWidth, vec2 rng, bool alternatePhase)
{
    float seed = rng.y;
    vec2 originalUV = uv;
    
    
    float noise1 = RandomFloat01(seed);
    float noise2 = RandomFloat01(seed);
    float noise3 = RandomFloat01(seed);
    vec3 rowNoiseIntensity = vec3(noise1, noise2, noise3);
    rowNoiseIntensity = pow(rowNoiseIntensity, vec3(500.0)) * 1.0;
    
    float horizOffsetNoise = RandomFloat01(seed) * 2.0 - 1.0;
    horizOffsetNoise *= rowNoiseIntensity.x * 0.5 * NOISE_STRENGTH;
    uv.x += horizOffsetNoise;
    
    float phaseNoise = RandomFloat01(seed) * 2.0 - 1.0;
    phaseNoise *= rowNoiseIntensity.y * 0.5 * 3.1415927 * NOISE_STRENGTH;

    float frequencyNoise = RandomFloat01(seed) * 2.0 - 1.0;
    frequencyNoise *= rowNoiseIntensity.z * 0.5 * 3.1415927 * NOISE_STRENGTH;
    
    float alt = 0.0;  
    if(alternatePhase)
        alt = PHASE_ALTERNATION;
    
    
    vec3 yiq = vec3(0.0);
    float windowWeight = 0.0;
    for(int i = -WINDOW_RADIUS; i <= WINDOW_RADIUS; i++)
    {
        
        float window = WindowCosine(float(i) / float(WINDOW_RADIUS+1)); 
        
        vec2 uvWithOffset = vec2(uv.x + float(i) * pixelWidth, uv.y);
        vec2 originalUVWithOffset = vec2(originalUV.x + float(i) * pixelWidth, originalUV.y);
        float phase = originalUVWithOffset.x * PI / ((COLORBURST_WAVELENGTH_DECODER + frequencyNoise) * pixelWidth) + phaseNoise + alt;
        
        float sincY = Sinc(float(i)/DECODE_LOWPASS_WAVELENGTH)/DECODE_LOWPASS_WAVELENGTH;
        float sinI = sin(phase);
        float sinQ = cos(phase);
        
        float encodedSample = texture2D(sampler, uvWithOffset).r;
        
        yiq.x += encodedSample * sincY * window;
        yiq.y += encodedSample * sinI * window;
        yiq.z += encodedSample * sinQ * window;
        windowWeight += window;
    }
    
    yiq.yz *= SATURATION / windowWeight;
    
    
    vec3 rgb;
    rgb.r = yiq.x + yiq.y * 0.956 + yiq.z * 0.619;
    rgb.g = yiq.x - yiq.y * 0.272 - yiq.z * 0.647;
    rgb.b = yiq.x - yiq.y * 1.106 + yiq.z * 1.703;
    
    return max(vec3(0.0), rgb);
}


void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = winSrcUV(fragCoord);
    
    
    
    
    
    
    vec2 srcCoord = winSrcCoord(fragCoord);
    float pixelWidth = NTSC_SCALE / winSrcResolution().x;

    
    
    float rngStateRow = float(srcCoord.y * 9277.0 + float(iFrame) * 26699.0) + 1.0;
    float rngStateSnow = hash1(float(srcCoord.x * 3.14159 + srcCoord.y * 2.71828 + float(iFrame) * 1.618));
    float rngStatePepper = hash1(float(srcCoord.y * 0.1 + float(iFrame) * 0.3));

    float encoded = Encode(iChannel0, uv, pixelWidth, mod(float(iFrame) + srcCoord.y, 2.0) < 0.5);
    
    
    float snowNoise = (RandomFloat01(rngStateSnow) - 0.5) * 2.0;  
    float sineNoise = sin(uv.x * 200.0 + uv.y * -50.0 + fract(iTime * iTime) * 3.1415927 * 2.0) * 0.065;
    
    
    float saltPepperNoise = (RandomFloat01(rngStatePepper) * 2.0 - 1.0);
    saltPepperNoise = sign(saltPepperNoise) * pow(abs(saltPepperNoise), 200.0) * 10.0;
    
    
    float rowNoise = (RandomFloat01(rngStateRow) * 2.0 - 1.0) * 0.1;
    
    
    float rowSaltPepper = (RandomFloat01(rngStateRow) * 2.0 - 1.0);
    rowSaltPepper = sign(rowSaltPepper) * pow(abs(rowSaltPepper), 200.0) * 1.0;
    
    
    encoded += (snowNoise + saltPepperNoise + sineNoise + rowNoise + rowSaltPepper) * NOISE_STRENGTH; 
    
    
    
    encoded = clamp(encoded * 0.25 + 0.5, 0.0, 1.0);
    
    fragColor.rgb = vec3(encoded);
    fragColor.a = 1.0;
}