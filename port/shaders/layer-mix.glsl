




uniform int d_texture;          // ui=texture, label="Texture", channel=2, default=paint-chips-texture.jpg
uniform int fit; // ui=switcher, label=Fit type, options=[Fill:0|Stretch:1|Tile:2]
uniform float textureScale;   // label=texture scale, value=1.0, min=1.0, max=5.0, step=0.01, desc=zoom (mode 0) or tile repetitions (mode 2)
uniform int blendChannel;        // value=0, min=0, max=3, step=1, desc=blend if channel: 0=gray, 1=red, 2=green, 3=blue
uniform float currentLayerMin;   // value=0.0, min=0.0, max=1.0, step=0.01, desc=current layer min threshold
uniform float currentLayerMax;   // value=0.72, min=0.0, max=1.0, step=0.01, desc=current layer max threshold
uniform float currentMinShoulder; // value=0.0, min=0.0, max=0.2, step=0.01, desc=current layer min shoulder (soft transition)
uniform float currentMaxShoulder; // value=0.0, min=0.0, max=0.2, step=0.01, desc=current layer max shoulder (soft transition)
uniform float underlyingMin;     // value=0.0, min=0.0, max=1.0, step=0.01, desc=underlying layer min threshold
uniform float underlyingMax;     // value=1.0, min=0.0, max=1.0, step=0.01, desc=underlying layer max threshold
uniform float underlyingMinShoulder; // value=0.2, min=0.0, max=0.2, step=0.01, desc=underlying layer min shoulder (soft transition)
uniform float underlyingMaxShoulder; // value=0.0, min=0.0, max=0.2, step=0.01, desc=underlying layer max shoulder (soft transition)
uniform float opacity;           // value=1.0, min=0.0, max=1.0, step=0.01, desc=layer opacity
uniform int blendMode;           // value=1, min=0, max=6, step=1, desc=blend mode: 0=normal, 1=multiply, 2=screen, 3=overlay, 4=soft light, 5=hard light, 6=color dodge


vec2 calculateTextureUV(vec2 uv, int mode, float scale) {
    if (mode == 0) {
        
        float canvasAspect = iResolution.x / iResolution.y;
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
        
        
        float canvasAspect = iResolution.x / iResolution.y;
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


float getChannelValue(vec3 color, int channel) {
    if (channel == 0) {
        
        return dot(color, vec3(0.299, 0.587, 0.114));
    } else if (channel == 1) {
        return color.r; 
    } else if (channel == 2) {
        return color.g; 
    } else {
        return color.b; 
    }
}


float calculateBlendIfMask(vec3 currentColor, vec3 underlyingColor, int channel,
                          float currentMin, float currentMax, float currentMinShoulder, float currentMaxShoulder,
                          float underlyingMin, float underlyingMax, float underlyingMinShoulder, float underlyingMaxShoulder) {

    
    float currentValue = getChannelValue(currentColor, channel);
    float underlyingValue = getChannelValue(underlyingColor, channel);

    
    float currentMask = 1.0;
    if (currentMin > 0.0 || currentMax < 1.0) {
        
        float minTransition = max(currentMinShoulder, 0.01);
        float maxTransition = max(currentMaxShoulder, 0.01);

        
        float minMask = smoothstep(currentMin - minTransition, currentMin + minTransition, currentValue);
        float maxMask = 1.0 - smoothstep(currentMax - maxTransition, currentMax + maxTransition, currentValue);

        currentMask = minMask * maxMask;
    }

    
    float underlyingMask = 1.0;
    if (underlyingMin > 0.0 || underlyingMax < 1.0) {
        float minTransition = max(underlyingMinShoulder, 0.01);
        float maxTransition = max(underlyingMaxShoulder, 0.01);

        float minMask = smoothstep(underlyingMin - minTransition, underlyingMin + minTransition, underlyingValue);
        float maxMask = 1.0 - smoothstep(underlyingMax - maxTransition, underlyingMax + maxTransition, underlyingValue);

        underlyingMask = minMask * maxMask;
    }

    
    return currentMask * underlyingMask;
}








float blendLuma(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }


vec3 blendRgb2hsl(vec3 c) {
    float mx = max(c.r, max(c.g, c.b));
    float mn = min(c.r, min(c.g, c.b));
    float l = (mx + mn) * 0.5;
    float d = mx - mn;
    float h = 0.0;
    float s = 0.0;
    if (d > 1e-6) {
        s = d / (l < 0.5 ? mx + mn : 2.0 - mx - mn);
        if (mx == c.r)      h = (c.g - c.b) / d + (c.g < c.b ? 6.0 : 0.0);
        else if (mx == c.g) h = (c.b - c.r) / d + 2.0;
        else                h = (c.r - c.g) / d + 4.0;
        h *= 60.0 / 360.0;
    }
    return vec3(h, s, l);
}

vec3 blendHsl2rgb(vec3 hsl) {
    float h = hsl.x * 6.0;   
    float s = hsl.y;
    float l = hsl.z;
    float c = (1.0 - abs(2.0 * l - 1.0)) * s;
    float x = c * (1.0 - abs(mod(h, 2.0) - 1.0));
    float m = l - c * 0.5;
    vec3 rgb;
    if      (h < 1.0) rgb = vec3(c, x, 0.0);
    else if (h < 2.0) rgb = vec3(x, c, 0.0);
    else if (h < 3.0) rgb = vec3(0.0, c, x);
    else if (h < 4.0) rgb = vec3(0.0, x, c);
    else if (h < 5.0) rgb = vec3(x, 0.0, c);
    else              rgb = vec3(c, 0.0, x);
    return rgb + m;
}

vec3 blendNormal(vec3 base, vec3 src)    { return src; }
vec3 blendMultiply(vec3 base, vec3 src)  { return base * src; }
vec3 blendScreen(vec3 base, vec3 src)    { return 1.0 - (1.0 - base) * (1.0 - src); }
vec3 blendLighten(vec3 base, vec3 src)   { return max(base, src); }
vec3 blendSubtract(vec3 base, vec3 src)  { return max(base - src, 0.0); }
vec3 blendDivide(vec3 base, vec3 src) {
    return vec3(
        src.r <= 0.0 ? 1.0 : min(base.r / src.r, 1.0),
        src.g <= 0.0 ? 1.0 : min(base.g / src.g, 1.0),
        src.b <= 0.0 ? 1.0 : min(base.b / src.b, 1.0)
    );
}
vec3 blendOverlay(vec3 base, vec3 src) {
    return vec3(
        base.r < 0.5 ? 2.0*base.r*src.r : 1.0-2.0*(1.0-base.r)*(1.0-src.r),
        base.g < 0.5 ? 2.0*base.g*src.g : 1.0-2.0*(1.0-base.g)*(1.0-src.g),
        base.b < 0.5 ? 2.0*base.b*src.b : 1.0-2.0*(1.0-base.b)*(1.0-src.b)
    );
}
vec3 blendSoftLight(vec3 base, vec3 src) {
    return vec3(
        src.r < 0.5 ? 2.0*base.r*src.r + base.r*base.r*(1.0-2.0*src.r) : sqrt(base.r)*(2.0*src.r-1.0)+2.0*base.r*(1.0-src.r),
        src.g < 0.5 ? 2.0*base.g*src.g + base.g*base.g*(1.0-2.0*src.g) : sqrt(base.g)*(2.0*src.g-1.0)+2.0*base.g*(1.0-src.g),
        src.b < 0.5 ? 2.0*base.b*src.b + base.b*base.b*(1.0-2.0*src.b) : sqrt(base.b)*(2.0*src.b-1.0)+2.0*base.b*(1.0-src.b)
    );
}
vec3 blendHardLight(vec3 base, vec3 src) {
    return vec3(
        src.r < 0.5 ? 2.0*base.r*src.r : 1.0-2.0*(1.0-base.r)*(1.0-src.r),
        src.g < 0.5 ? 2.0*base.g*src.g : 1.0-2.0*(1.0-base.g)*(1.0-src.g),
        src.b < 0.5 ? 2.0*base.b*src.b : 1.0-2.0*(1.0-base.b)*(1.0-src.b)
    );
}
vec3 blendColorDodge(vec3 base, vec3 src) {
    return vec3(
        src.r >= 1.0 ? 1.0 : min(base.r / (1.0 - src.r), 1.0),
        src.g >= 1.0 ? 1.0 : min(base.g / (1.0 - src.g), 1.0),
        src.b >= 1.0 ? 1.0 : min(base.b / (1.0 - src.b), 1.0)
    );
}
vec3 blendColorBurn(vec3 base, vec3 src) {
    return vec3(
        src.r <= 0.0 ? 0.0 : max(1.0 - (1.0 - base.r) / src.r, 0.0),
        src.g <= 0.0 ? 0.0 : max(1.0 - (1.0 - base.g) / src.g, 0.0),
        src.b <= 0.0 ? 0.0 : max(1.0 - (1.0 - base.b) / src.b, 0.0)
    );
}
vec3 blendVividLight(vec3 base, vec3 src) {
    return vec3(
        src.r < 0.5 ? blendColorBurn(vec3(base.r), vec3(2.0*src.r)).r : blendColorDodge(vec3(base.r), vec3(2.0*(src.r-0.5))).r,
        src.g < 0.5 ? blendColorBurn(vec3(base.g), vec3(2.0*src.g)).g : blendColorDodge(vec3(base.g), vec3(2.0*(src.g-0.5))).g,
        src.b < 0.5 ? blendColorBurn(vec3(base.b), vec3(2.0*src.b)).b : blendColorDodge(vec3(base.b), vec3(2.0*(src.b-0.5))).b
    );
}
vec3 blendHardMix(vec3 base, vec3 src)  { return step(vec3(0.5), blendVividLight(base, src)); }
vec3 blendDarken(vec3 base, vec3 src)   { return min(base, src); }
vec3 blendDifference(vec3 base, vec3 src) { return abs(base - src); }
vec3 blendExclusion(vec3 base, vec3 src)  { return base + src - 2.0 * base * src; }
vec3 blendLinearBurn(vec3 base, vec3 src) { return max(base + src - 1.0, 0.0); }
vec3 blendLinearDodge(vec3 base, vec3 src) { return min(base + src, 1.0); }  
vec3 blendLinearLight(vec3 base, vec3 src) {
    return vec3(
        src.r < 0.5 ? blendLinearBurn(vec3(base.r), vec3(2.0*src.r)).r : blendLinearDodge(vec3(base.r), vec3(2.0*(src.r-0.5))).r,
        src.g < 0.5 ? blendLinearBurn(vec3(base.g), vec3(2.0*src.g)).g : blendLinearDodge(vec3(base.g), vec3(2.0*(src.g-0.5))).g,
        src.b < 0.5 ? blendLinearBurn(vec3(base.b), vec3(2.0*src.b)).b : blendLinearDodge(vec3(base.b), vec3(2.0*(src.b-0.5))).b
    );
}
vec3 blendPinLight(vec3 base, vec3 src) {
    return vec3(
        src.r < 0.5 ? min(base.r, 2.0*src.r) : max(base.r, 2.0*(src.r-0.5)),
        src.g < 0.5 ? min(base.g, 2.0*src.g) : max(base.g, 2.0*(src.g-0.5)),
        src.b < 0.5 ? min(base.b, 2.0*src.b) : max(base.b, 2.0*(src.b-0.5))
    );
}
vec3 blendHardMixPS(vec3 base, vec3 src) { return step(1.0 - src, base); }  




vec3 blendHueChannel(vec3 base, vec3 src) {
    vec3 bHSL = blendRgb2hsl(base);
    vec3 sHSL = blendRgb2hsl(src);
    return blendHsl2rgb(vec3(sHSL.x, bHSL.y, bHSL.z));
}
vec3 blendSaturationChannel(vec3 base, vec3 src) {
    vec3 bHSL = blendRgb2hsl(base);
    vec3 sHSL = blendRgb2hsl(src);
    return blendHsl2rgb(vec3(bHSL.x, sHSL.y, bHSL.z));
}
vec3 blendColorChannel(vec3 base, vec3 src) {
    vec3 bHSL = blendRgb2hsl(base);
    vec3 sHSL = blendRgb2hsl(src);
    return blendHsl2rgb(vec3(sHSL.x, sHSL.y, bHSL.z));
}



vec3 blendClipColor(vec3 c) {
    float l = blendLuma(c);
    float lo = min(c.r, min(c.g, c.b));
    float hi = max(c.r, max(c.g, c.b));
    if (lo < 0.0) c = l + (c - l) * l / max(l - lo, 1e-6);
    if (hi > 1.0) c = l + (c - l) * (1.0 - l) / max(hi - l, 1e-6);
    return c;
}


vec3 blendLuminosityChannel(vec3 base, vec3 src) {
    return blendClipColor(base + (blendLuma(src) - blendLuma(base)));
}


vec3 applyBlendMode(vec3 base, vec3 blend, int mode) {
    if (mode == 0) return blendNormal(base, blend);
    if (mode == 1) return blendMultiply(base, blend);
    if (mode == 2) return blendScreen(base, blend);
    if (mode == 3) return blendOverlay(base, blend);
    if (mode == 4) return blendSoftLight(base, blend);
    if (mode == 5) return blendHardLight(base, blend);
    if (mode == 6) return blendColorDodge(base, blend);
    return blendNormal(base, blend); 
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    
    vec2 uv = fragCoord.xy / iResolution.xy;

    
    vec4 baseColor = texture(iChannel0, uv);

    
    vec2 textureUV = calculateTextureUV(uv, fit, textureScale);
    
    vec2 sampleUV = (fit == 2) ? fract(textureUV) : clamp(textureUV, 0.0, 1.0);
    vec4 layerColor = texture(iChannel2, sampleUV);

    
    float blendIfMask = calculateBlendIfMask(layerColor.rgb, baseColor.rgb, blendChannel,
                                           currentLayerMin, currentLayerMax, currentMinShoulder, currentMaxShoulder,
                                           underlyingMin, underlyingMax, underlyingMinShoulder, underlyingMaxShoulder);

    
    vec3 blendedColor = applyBlendMode(baseColor.rgb, layerColor.rgb, blendMode);

    
    float finalOpacity = opacity * layerColor.a * blendIfMask;

    
    vec3 finalColor = mix(baseColor.rgb, blendedColor, finalOpacity);

    
    fragColor = vec4(finalColor, baseColor.a);
}
