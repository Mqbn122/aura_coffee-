#version 460 core
#include <flutter/runtime_effect.glsl>

// Slow folds of crema with fine golden veins and a soft light that follows the
// pointer. Sine warping only (no noise textures), so it stays cheap on phones.

precision highp float;

uniform vec2 uSize;
uniform float uTime;
uniform vec2 uPointer;  // pixels
uniform float uShift;   // moves the folds when the tab changes
uniform vec3 uBase;
uniform vec3 uMid;
uniform vec3 uGlow;
uniform float uGain;    // overall strength, lower on light theme

out vec4 fragColor;

void main() {
  vec2 frag = FlutterFragCoord().xy;
  float unit = clamp(min(uSize.x, uSize.y), 320.0, 820.0);
  vec2 p = (frag - 0.5 * uSize) / unit;
  vec2 m = (uPointer - 0.5 * uSize) / unit;
  vec2 toPointer = p - m;
  float near = exp(-dot(toPointer, toPointer) * 3.2);

  vec2 q = p * 1.35 + toPointer * near * 0.35;
  float t = uTime * 0.11;
  for (float k = 1.0; k < 5.0; k += 1.0) {
    q.x += 0.62 / k * sin(1.45 * k * q.y + t * 1.3 + uShift + 1.7 * k);
    q.y += 0.54 / k * cos(1.35 * k * q.x - t + 0.6 * uShift + 2.3 * k);
  }

  float fold = 0.5 + 0.5 * sin(1.7 * q.x + 1.3 * q.y);
  float vein = pow(1.0 - abs(sin(1.15 * q.x - 0.85 * q.y + 0.4 * t)), 14.0);
  float sheen = pow(0.5 + 0.5 * sin(2.4 * q.x + 0.6 * q.y - t), 4.0);

  vec3 col = mix(uBase, uMid, smoothstep(0.12, 0.95, fold) * uGain);
  col = mix(col, uGlow, sheen * fold * 0.15 * uGain);
  col = mix(col, uGlow, vein * (0.20 + 0.26 * near) * uGain);
  col = mix(col, uGlow, near * 0.09 * uGain);

  // Settle toward the base colour at the edges so content stays readable.
  vec2 uv = frag / uSize;
  float edge = smoothstep(0.0, 0.30, uv.y) * smoothstep(0.0, 0.22, 1.0 - uv.y);
  col = mix(uBase, col, 0.55 + 0.45 * edge);

  // Dither: dark gradients band badly without it.
  float grain = fract(52.9829189 * fract(dot(frag, vec2(0.06711056, 0.00583715))));
  col += (grain - 0.5) / 160.0;

  fragColor = vec4(col, 1.0);
}
