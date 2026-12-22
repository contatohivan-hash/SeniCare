import 'package:flutter_test/flutter_test.dart';
import 'package:senicare/domain/agenda.dart';
import 'package:senicare/domain/medicamento.dart';

import '../util/fabricas.dart';

void main() {
  final DateTime agora = DateTime(2026, 9, 10, 12);
  final Medicamento med = medFixo(
    horarios: const [HoraDoDia(8, 0), HoraDoDia(20, 0)],
  );

  Map<String, ResumoDoDia> resumir(List<RegistroDose> registros) =>
      resumirPeriodo(
        inicio: DateTime(2026, 9, 8),
        fim: DateTime(2026, 9, 30),
        medicamentos: [med],
        registros: registros,
        agora: agora,
      );

  test('dose esquecida conta como perdida', () {
    final DateTime dose = DateTime(2026, 9, 8, 8);
    final resumo = resumir([resposta(med: med, em: dose, horarioDose: dose)]);
    expect(resumo['2026-09-08'], (tomadas: 1, perdidas: 1));
  });

  test('dia completo não tem perdas', () {
    final resumo = resumir([
      for (final h in [8, 20])
        resposta(
          id: h,
          med: med,
          em: DateTime(2026, 9, 8, h),
          horarioDose: DateTime(2026, 9, 8, h),
        ),
    ]);
    expect(resumo['2026-09-08'], (tomadas: 2, perdidas: 0));
  });

  test('dose de hoje que ainda não chegou não é perda', () {
    expect(resumir([])['2026-09-10'], (tomadas: 0, perdidas: 1));
  });

  test('dias futuros ficam sem marca', () {
    expect(resumir([]).containsKey('2026-09-11'), isFalse);
  });

  test('resposta de remédio apagado continua contando', () {
    final Medicamento apagado = medFixo(id: 99);
    final resumo = resumir([
      resposta(med: apagado, em: DateTime(2026, 9, 9, 7)),
    ]);
    expect(resumo['2026-09-09'], (tomadas: 1, perdidas: 2));
  });
}
