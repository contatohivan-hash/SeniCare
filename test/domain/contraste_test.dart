import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senicare/core/preferencias.dart';
import 'package:senicare/core/tema.dart';

double _contraste(Color a, Color b) {
  final double x = a.computeLuminance() + 0.05;
  final double y = b.computeLuminance() + 0.05;
  return math.max(x, y) / math.min(x, y);
}

Iterable<Color> _fundosPossiveis(CoresSeniCare c) sync* {
  final List<Color> gradiente = c.fundoGradiente.colors;
  yield* gradiente;
  for (final ManchaDeLuz m in c.manchas) {
    final Color base = Color.lerp(gradiente.first, gradiente.last, m.y)!;
    yield Color.alphaBlend(m.cor, base);
  }
}

double _pior(Color texto, Iterable<Color> fundos) =>
    fundos.map((f) => _contraste(texto, f)).reduce(math.min);

void main() {
  for (final TemaApp tema in TemaApp.values) {
    final CoresSeniCare c = coresDoTema(tema);
    final List<Color> fundos = _fundosPossiveis(c).toList();
    final List<Color> cartoes = [
      for (final f in fundos)
        for (final v in c.vidro) Color.alphaBlend(v, f),
    ];

    group('contraste do tema ${tema.rotulo}', () {
      test('texto principal sobre o fundo', () {
        expect(_pior(c.texto, fundos), greaterThanOrEqualTo(4.5));
      });
      test('texto principal sobre os cartões de vidro', () {
        expect(_pior(c.texto, cartoes), greaterThanOrEqualTo(4.5));
      });
      test('texto secundário sobre os cartões', () {
        expect(_pior(c.textoSecundario, cartoes), greaterThanOrEqualTo(3.5));
      });
      test('botão principal', () {
        expect(
          _contraste(c.sobreDestaque, c.destaque),
          greaterThanOrEqualTo(4.5),
        );
      });
      test('estados da dose sobre os cartões', () {
        for (final cor in [c.sucesso, c.atencao, c.perigo]) {
          expect(_pior(cor, cartoes), greaterThanOrEqualTo(3));
        }
      });
      test('texto sobre janelas', () {
        expect(_contraste(c.texto, c.janela), greaterThanOrEqualTo(7));
      });
    });
  }

  test('bordas do tema Claro continuam visíveis', () {
    const CoresSeniCare c = CoresSeniCare.claro;
    expect(_contraste(c.borda, c.superficie), greaterThanOrEqualTo(3));
    expect(_contraste(c.bordaControle, c.superficie), greaterThanOrEqualTo(4));
    expect(_contraste(c.campo, c.superficie), greaterThanOrEqualTo(4.5));
  });
}
