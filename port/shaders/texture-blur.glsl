

#define PI 3.141596
#define GOLDEN_ANGLE 2.39996323
#define NUMBER 300.0
#define ITERATIONS (GOLDEN_ANGLE * NUMBER)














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



uniform int d_texture;          // ui=texture, label="Texture", channel=2, default=blur-texture.jpg
uniform int fit; // ui=switcher, label=Fit type, options=[Fill:0|Stretch:1|Tile:2]
uniform float textureScale;   // label=texture scale, value=1.0, min=1.0, max=5.0, step=0.01, desc=zoom (mode 0) or tile repetitions (mode 2)





uniform float maxRadius;   // label=blur strength, value=0.5, min=0.0, max=0.5, step=0.001, desc=maximum blur radius
uniform float highlightBlend; // label=highlight boost, value=0.0, min=0.0, max=1.0, step=0.01, desc=linear highlight boost amount
uniform float depthInfluence; // label=texture influence, value=1.0, min=0.0, max=1.0, step=0.1, desc=how much the depth map affects blur strength
uniform float d_depth_curve;  // ui=curve, label="Strength curve"
uniform float debugMask;   // label=Preview texture, value=0.0, min=0.0, max=1.0, step=1.0, desc=visualize the depth map, ui=switch, random=0




vec3 srgbToLinear(vec3 c) {
    vec3 lo = c / 12.92;
    vec3 hi = pow((c + 0.055) / 1.055, vec3(2.4));
    return mix(lo, hi, step(0.04045, c));
}

vec3 linearToSrgb(vec3 c) {
    c = max(c, vec3(0.0));
    vec3 lo = c * 12.92;
    vec3 hi = 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055;
    return mix(lo, hi, step(0.0031308, c));
}



float applyDepthCurve(float v) {
    if (d_depth_curve > 0.5) return v;
    return texture(iChannel5, vec2(clamp(v, 0.0, 1.0), 0.5)).a;
}



vec2 calculateTextureUV(vec2 uv, int mode, float scale) {
    if (mode == 0) {
        
        float canvasAspect = winSrcAspect();
        vec2 texSize = vec2(textureSize(iChannel2, 0));
        float textureAspect = texSize.x / texSize.y;

        
        vec2 adjustedUV = uv;
        if (canvasAspect > textureAspect) {
            
            
            float heightScale = canvasAspect / textureAspect;
            adjustedUV.y = (uv.y - 0.5) / heightScale + 0.5;
        } else {
            
            
            float widthScale = textureAspect / canvasAspect;
            adjustedUV.x = (uv.x - 0.5) / widthScale + 0.5;
        }

        
        vec2 scaledUV = (adjustedUV - 0.5) / scale + 0.5;
        return scaledUV;

    } else if (mode == 1) {
        
        return uv;

    } else {
        
        
        float canvasAspect = winSrcAspect();
        vec2 texSize = vec2(textureSize(iChannel2, 0));
        float textureAspect = texSize.x / texSize.y;

        
        vec2 adjustedUV = uv;
        if (canvasAspect > textureAspect) {
            
            adjustedUV.x = uv.x * (canvasAspect / textureAspect);
        } else {
            
            adjustedUV.y = uv.y * (textureAspect / canvasAspect);
        }

        
        vec2 tiledUV = adjustedUV * scale;
        return tiledUV;
    }
}



vec2 Sample(in float theta, inout float r)
{
    r += 1.0 / r;
    return (r - 1.0) * vec2(cos(theta), sin(theta));
}



vec3 Bokeh(sampler2D tex, vec2 uv, float radius, float highlightBlend)
{
    vec3 acc = vec3(0.0);
    vec3 div = vec3(0.0);

    
    vec2 pixel = vec2(1.0 / max(winSrcAspect(), 1e-6), 1.0) * radius * 0.006;

    float highlightPower = 9.0;
    float highlightAmount = mix(0.0, 150.0, highlightBlend);
    float baseWeight = 5.0;

    float r = 1.0;
    for (float j = 0.0; j < ITERATIONS; j += GOLDEN_ANGLE)
    {
        
        vec3 colSrgb = texture(tex, winBufUV((uv + pixel * Sample(j, r)) * winSrcResolution()), radius * 1.5).xyz;
        vec3 col = srgbToLinear(colSrgb);
        
        
        vec3 bokeh = vec3(baseWeight) + pow(col, vec3(highlightPower)) * highlightAmount;
        acc += col * bokeh;
        div += bokeh;
    }
    return acc / div;
}






vec3 BokehZero(sampler2D tex, vec2 uv, float highlightBlend)
{
    vec3 col = srgbToLinear(texture(tex, winBufUV(uv * winSrcResolution()), 0.0).xyz);
    vec3 bokeh = vec3(5.0) + pow(col, vec3(9.0)) * mix(0.0, 150.0, highlightBlend);
    vec3 acc = vec3(0.0);
    vec3 div = vec3(0.0);
    for (float j = 0.0; j < ITERATIONS; j += GOLDEN_ANGLE) {
        acc += col * bokeh;
        div += bokeh;
    }
    return acc / div;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord)
{
    vec2 uv = winSrcUV(fragCoord);

    
    vec2 depthUV = calculateTextureUV(uv, fit, textureScale);

    
    
    vec2 sampleUV = (fit == 2) ? fract(depthUV) : clamp(depthUV, 0.0, 1.0);
    vec3 depthColor = texture(iChannel2, sampleUV).rgb;
    float depth = dot(depthColor, vec3(0.299, 0.587, 0.114));
    float depthMapped = applyDepthCurve(depth);
    float depthFactor = mix(1.0, depthMapped, depthInfluence);

    
    if (debugMask > 0.5) {
        fragColor = vec4(vec3(depthMapped), 1.0);
        return;
    }

    float blurRadius = maxRadius * depthFactor; 

    
    vec3 linearColor;
    if (maxRadius == 0.0) {
        linearColor = BokehZero(iChannel0, uv, highlightBlend);
    } else {
        linearColor = Bokeh(iChannel0, uv, blurRadius, highlightBlend);
    }
    vec3 srgbColor = linearToSrgb(linearColor);

    fragColor = vec4(srgbColor, 1.0);
}
