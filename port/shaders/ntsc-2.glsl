// @resolution-lock — the signal is defined per SOURCE pixel (see ntsc-1); decoding it needs a gesture-invariant sampling density, so the chain renders full-frame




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


const float AM_DECODE_HIGHPASS_WAVELENGTH = 2.0;
const float AM_DEMODULATE_WAVELENGTH = 2.0;
const float PHASE_ALTERNATION = 0.0;



uniform int WINDOW_RADIUS;  // label=ringing, value=20, min=5, max=30, step=1


uniform float WINDOW_BIAS;  // label=smear, value=0.0, min=-0.2, max=0.2, step=0.01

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

float DecodeAM(sampler2D sampler, in vec2 uv, in float pixelWidth)
{
    highp float phaseAM = uv.x * PI / (AM_DEMODULATE_WAVELENGTH * pixelWidth);

    float decoded = 0.0;
    float windowWeight = 0.0;
    for(int i = -WINDOW_RADIUS; i <= WINDOW_RADIUS; i++)
    {
        
        float window = WindowCosine(float(i) / float(WINDOW_RADIUS+1));

        vec2 uvWithOffset = vec2(uv.x + float(i) * pixelWidth, uv.y);
        float sinc = Sinc(float(i)/AM_DECODE_HIGHPASS_WAVELENGTH)/AM_DECODE_HIGHPASS_WAVELENGTH;

        
        float encodedSample = (texture2D(sampler, winBufUV(uvWithOffset * winSrcResolution())).r - 0.5) * 4.0;

        decoded += encodedSample * sinc * window;
        windowWeight += window;
    }

    
    return (decoded) * sin(phaseAM) * 4.0;
}

void mainImage( out vec4 fragColor, in vec2 fragCoord )
{
    vec2 uv = winSrcUV(fragCoord);
    
    
    
    
    float value = DecodeAM(iChannel0, uv, 1.0 / winSrcResolution().x);

    
    value = clamp(value * 0.25 + 0.5, 0.0, 1.0);

    fragColor.rgb = vec3(value);
    fragColor.a = 1.0;

    
    

    
    
}
