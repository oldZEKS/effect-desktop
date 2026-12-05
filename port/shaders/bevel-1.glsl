// @resolution-lock — the EDT passes (bevel-2/3) measure distance in fixed





























precision highp float;


uniform int maskSource;  // label=shape from, value=0, ui=switcher, options=[Luma:0|Alpha:1], desc=what defines the shape; luma reads brightness and works on any source; alpha reads transparency for cut-outs / text / video with alpha and ignores how the subject looks, random=0
uniform float threshold; // label=threshold, value=0.01, min=0.01, max=0.99, step=0.01, desc=cutoff splitting inside from outside; around 0.5 is the neutral cut for alpha; raise it to reject soft alpha haze, random=0
uniform int maskInvert;  // label=invert mask, value=0, ui=switch, desc=flip which side counts as the shape; enable for dark subjects on bright backgrounds, random=0


const float EDGE_SOFTNESS = 0.02; 
const float MASK_BLUR = 1.5;      

vec3 srgbToLinear(vec3 c) {
    return pow(max(c, vec3(0.0)), vec3(2.2));
}

float maskSignal(vec2 uv) {
    vec4 src = texture(iChannel0, uv);
    if (maskSource == 1) return src.a;
    vec3 linearRgb = srgbToLinear(src.rgb);
    
    return dot(linearRgb, vec3(0.299, 0.587, 0.114)) * src.a;
}




float blurredMaskSignal(vec2 uv) {
    vec2 r = MASK_BLUR / iResolution.xy;

    float signal = maskSignal(uv) * 0.25;
    signal += maskSignal(uv + vec2(r.x, 0.0)) * 0.125;
    signal += maskSignal(uv - vec2(r.x, 0.0)) * 0.125;
    signal += maskSignal(uv + vec2(0.0, r.y)) * 0.125;
    signal += maskSignal(uv - vec2(0.0, r.y)) * 0.125;
    signal += maskSignal(uv + vec2(r.x, r.y)) * 0.0625;
    signal += maskSignal(uv + vec2(-r.x, r.y)) * 0.0625;
    signal += maskSignal(uv + vec2(r.x, -r.y)) * 0.0625;
    signal += maskSignal(uv - vec2(r.x, r.y)) * 0.0625;
    return signal;
}

float signalAt(vec2 uv) {
    return maskSource == 1 ? maskSignal(uv) : blurredMaskSignal(uv);
}








float axisSlope(float back, float mid, float fwd) {
    float f = fwd - mid;
    float b = mid - back;
    return abs(f) > abs(b) ? f : b;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    vec2 texel = 1.0 / iResolution.xy;

    float signal = signalAt(uv);

    
    
    
    
    
    
    float th = clamp(threshold, EDGE_SOFTNESS, 1.0 - EDGE_SOFTNESS);
    float inside = smoothstep(th - EDGE_SOFTNESS, th + EDGE_SOFTNESS, signal);
    if (maskInvert == 1) inside = 1.0 - inside;

    
    
    
    
    
    
    
    
    vec2 grad = vec2(
        axisSlope(signalAt(uv - vec2(texel.x, 0.0)), signal, signalAt(uv + vec2(texel.x, 0.0))),
        axisSlope(signalAt(uv - vec2(0.0, texel.y)), signal, signalAt(uv + vec2(0.0, texel.y)))
    );
    float gradLen = length(grad);
    float toEdge = gradLen > 1e-5 ? (signal - th) / gradLen : 1e9;
    float seed = abs(toEdge) <= 0.5 ? 1.0 : 0.0;
    vec2 offset = clamp(-toEdge * grad / max(gradLen, 1e-5), -0.5, 0.5);

    fragColor = vec4(inside, seed, offset + 0.5);
}
