// GIPS prelude for the effect passes.
//
// The 135 bodies in port/shaders/ are the app's own GLSL ES 3.00. They call
// built-ins the app supplies, so a pass compiles only when this text is
// prepended, verbatim, with nothing between `#version` and the body:
//
//   #version 300 es
//   <this file, from the precision lines down>
//   <pass source>
//
// Rules the bodies rely on:
//   - mainImage(out vec4, in vec2) is the entry point; main() is ours.
//   - fragCoord is gl_FragCoord: origin bottom-left, pixels, 0.5 centres.
//   - iChannelN are sampler2D, bound by role from port/data/channels.json.
//   - texture2D is GLSL 1 spelling; six bodies still use it.
//   - iResolution, iTime, iFrame are host-filled, never annotated.
//
// The port's generator must emit this same prelude into every ported file, so
// a compiled pass and an oracle render see identical declarations.

precision highp float;
precision highp int;
#define texture2D texture

uniform vec2 iResolution;
uniform float iTime;
uniform int iFrame;
uniform sampler2D iChannel0;
uniform sampler2D iChannel1;
uniform sampler2D iChannel2;
uniform sampler2D iChannel3;
uniform sampler2D iChannel4;
uniform sampler2D iChannel5;
uniform sampler2D iChannel6;
uniform sampler2D iChannel7;

out vec4 gips_FragColor;
void mainImage(out vec4 fragColor, in vec2 fragCoord);
void main() { mainImage(gips_FragColor, gl_FragCoord.xy); }
