#version 460 core
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uTamanho;
uniform vec4 uArea;
uniform float uRaio;
uniform float uBorda;
uniform float uDesfoque;
uniform sampler2D uFundo;

out vec4 cor;

const int AMOSTRAS = 36;
const float ANGULO_AUREO = 2.39996323;

float distancia(vec2 p, vec2 metade, float raio) {
  vec2 q = abs(p) - metade + raio;
  return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - raio;
}

vec3 fundo(vec2 ponto) {
  vec2 uv = clamp(ponto / uTamanho, vec2(0.001), vec2(0.999));
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  return texture(uFundo, uv).rgb;
}

vec3 desfocado(vec2 ponto, vec2 aberracao) {
  vec3 soma = vec3(0.0);
  bool aberra = dot(aberracao, aberracao) > 0.25;
  for (int i = 0; i < AMOSTRAS; i++) {
    float t = (float(i) + 0.5) / float(AMOSTRAS);
    float a = float(i) * ANGULO_AUREO;
    vec2 d = vec2(cos(a), sin(a)) * sqrt(t) * uDesfoque;
    if (aberra) {
      soma.r += fundo(ponto + d + aberracao).r;
      soma.g += fundo(ponto + d).g;
      soma.b += fundo(ponto + d - aberracao).b;
    } else {
      soma += fundo(ponto + d);
    }
  }
  return soma / float(AMOSTRAS);
}

void main() {
  vec2 ponto = FlutterFragCoord().xy;
  vec2 metade = uArea.zw * 0.5;
  vec2 p = ponto - uArea.xy - metade;
  float d = distancia(p, metade, uRaio);
  if (d > 1.0) {
    cor = vec4(fundo(ponto), 1.0);
    return;
  }
  vec2 e = vec2(1.0, 0.0);
  vec2 normal = vec2(
    distancia(p + e.xy, metade, uRaio) - distancia(p - e.xy, metade, uRaio),
    distancia(p + e.yx, metade, uRaio) - distancia(p - e.yx, metade, uRaio)
  );
  normal /= max(length(normal), 0.0001);
  float curva = pow(clamp(1.0 + d / uBorda, 0.0, 1.0), 2.5);
  vec2 desvio = -normal * curva * uBorda * 1.6;
  cor = vec4(desfocado(ponto + desvio, normal * curva * uBorda * 0.12), 1.0);
}
