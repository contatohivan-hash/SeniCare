import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senicare/domain/medicamento.dart';
import 'package:senicare/features/alarme/alarm_screen.dart';
import 'package:senicare/services/notification_service.dart';

import '../util/ambiente.dart';

void main() {
  setUpAll(carregarFontes);

  final DateTime horario = DateTime(2026, 12, 22, 8);

  Future<(Ambiente, Medicamento)> preparar(WidgetTester t) async {
    t.definirTela(const Size(412, 915));
    final Ambiente a = await Ambiente.criar();
    final Medicamento med = await a.cadastrar('Losartana');
    await t.pumpWidget(a.app(const Scaffold(body: Text('Fundo'))));
    return (a, med);
  }

  Future<void> tocar(WidgetTester t, Ambiente a, int medId, int id) async {
    a.notificacoes.ativas.add(id);
    a.navegador.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => AlarmScreen(
          info: AlarmLaunchInfo(
            medicamentoId: medId,
            notificationId: id,
            horarioDose: horario,
          ),
        ),
      ),
    );
    await t.assentar();
  }

  Future<List<RegistroDose>> respostas(Ambiente a) =>
      a.repositorio.registrosEntre(horario, horario);

  testWidgets('sem resposta, a tela some depois de um minuto', (t) async {
    final (a, med) = await preparar(t);
    await tocar(t, a, med.id, 10);
    expect(find.text('Tomei'), findsOneWidget);
    await t.pump(const Duration(seconds: 61));
    await t.assentar();
    expect(find.byType(AlarmScreen), findsNothing);
    expect(find.text('Fundo'), findsOneWidget);
    expect(a.notificacoes.dispensadas, [10]);
    expect(a.notificacoes.recolhimentos, 1);
    expect(a.notificacoes.sobreBloqueio.last, isFalse);
    expect(await respostas(a), isEmpty);
  });

  testWidgets('antes de um minuto a tela continua aberta', (t) async {
    final (a, med) = await preparar(t);
    await tocar(t, a, med.id, 10);
    await t.pump(const Duration(seconds: 57));
    expect(find.text('Tomei'), findsOneWidget);
    expect(a.notificacoes.dispensadas, isEmpty);
  });

  testWidgets('o limite do alarme é de exatamente um minuto', (t) async {
    expect(NotificationService.duracaoDoAlarme, const Duration(seconds: 60));
  });

  testWidgets('"Tomei" registra uma única dose e fecha', (t) async {
    final (a, med) = await preparar(t);
    await tocar(t, a, med.id, 10);
    await t.tap(find.text('Tomei'));
    await t.tap(find.text('Tomei'), warnIfMissed: false);
    await t.assentar();
    expect(find.byType(AlarmScreen), findsNothing);
    final registros = await respostas(a);
    expect(registros.single.tomado, isTrue);
    await t.pump(const Duration(seconds: 61));
    expect(a.notificacoes.recolhimentos, 0);
  });

  testWidgets('"Não vou tomar" registra a recusa', (t) async {
    final (a, med) = await preparar(t);
    await tocar(t, a, med.id, 10);
    await t.tap(find.text('Não vou tomar'));
    await t.assentar();
    expect((await respostas(a)).single.tomado, isFalse);
    expect(find.byType(AlarmScreen), findsNothing);
  });

  testWidgets('"Adiar" reagenda sem registrar resposta', (t) async {
    final (a, med) = await preparar(t);
    await tocar(t, a, med.id, 10);
    await t.tap(find.text('Adiar 10 min'));
    await t.assentar();
    expect(a.notificacoes.adiadas, [med.id]);
    expect(await respostas(a), isEmpty);
    expect(find.byType(AlarmScreen), findsNothing);
  });

  testWidgets('resposta pela notificação fecha a tela', (t) async {
    final (a, med) = await preparar(t);
    await tocar(t, a, med.id, 10);
    await t.pump(const Duration(seconds: 3));
    a.notificacoes.ativas.clear();
    await a.repositorio.registrarResposta(
      med,
      tomado: true,
      horarioDose: horario,
    );
    await t.pump(const Duration(seconds: 3));
    await t.assentar();
    expect(find.byType(AlarmScreen), findsNothing);
    expect(await respostas(a), hasLength(1));
  });

  testWidgets('adiamento pela notificação fecha a tela', (t) async {
    final (a, med) = await preparar(t);
    await tocar(t, a, med.id, 10);
    await t.pump(const Duration(seconds: 3));
    a.notificacoes
      ..ativas.clear()
      ..temAdiamento = true;
    await t.pump(const Duration(seconds: 3));
    await t.assentar();
    expect(find.byType(AlarmScreen), findsNothing);
  });

  testWidgets('notificação expirada não encurta o minuto da tela', (t) async {
    final (a, med) = await preparar(t);
    await tocar(t, a, med.id, 10);
    await t.pump(const Duration(seconds: 3));
    a.notificacoes.ativas.clear();
    await t.pump(const Duration(seconds: 20));
    expect(find.text('Tomei'), findsOneWidget);
    await t.pump(const Duration(seconds: 40));
    await t.assentar();
    expect(find.byType(AlarmScreen), findsNothing);
  });

  testWidgets('dois alarmes juntos expiram e só então o app recolhe', (
    t,
  ) async {
    final (a, med) = await preparar(t);
    final Medicamento outro = await a.cadastrar('Metformina');
    await tocar(t, a, med.id, 10);
    await tocar(t, a, outro.id, 11);
    await t.pump(const Duration(seconds: 61));
    await t.assentar();
    expect(find.byType(AlarmScreen, skipOffstage: false), findsNothing);
    expect(find.text('Fundo'), findsOneWidget);
    expect(a.notificacoes.dispensadas.toSet(), {10, 11});
    expect(a.notificacoes.recolhimentos, 1);
  });

  testWidgets('o alarme de baixo expira sem fechar o de cima', (t) async {
    final (a, med) = await preparar(t);
    final Medicamento outro = await a.cadastrar('Metformina');
    await tocar(t, a, med.id, 10);
    await t.pump(const Duration(seconds: 30));
    await tocar(t, a, outro.id, 11);
    await t.pump(const Duration(seconds: 32));
    await t.assentar();
    expect(find.byType(AlarmScreen, skipOffstage: false), findsOneWidget);
    expect(find.text('Metformina'), findsOneWidget);
    expect(a.notificacoes.recolhimentos, 0);
    await t.pump(const Duration(seconds: 40));
    await t.assentar();
    expect(find.text('Fundo'), findsOneWidget);
  });

  testWidgets('remédio removido não mostra alarme', (t) async {
    final (a, med) = await preparar(t);
    await a.repositorio.arquivar(med.id);
    await tocar(t, a, med.id, 10);
    expect(find.byType(AlarmScreen), findsNothing);
    expect(a.notificacoes.dispensadas, [10]);
  });

  testWidgets('dose já respondida não reabre o alarme', (t) async {
    final (a, med) = await preparar(t);
    await a.repositorio.registrarResposta(
      med,
      tomado: true,
      horarioDose: horario,
    );
    await tocar(t, a, med.id, 10);
    expect(find.byType(AlarmScreen), findsNothing);
    expect(a.notificacoes.toques, isEmpty);
    expect(await respostas(a), hasLength(1));
  });

  testWidgets('o botão Voltar não dispensa o alarme', (t) async {
    final (a, med) = await preparar(t);
    await tocar(t, a, med.id, 10);
    await t.binding.handlePopRoute();
    await t.assentar();
    expect(find.text('Tomei'), findsOneWidget);
  });

  testWidgets('o toque para quando a pessoa responde', (t) async {
    final (a, med) = await preparar(t);
    await tocar(t, a, med.id, 10);
    expect(a.notificacoes.toques, hasLength(1));
    expect(a.notificacoes.toquesParados, 0);
    await t.tap(find.text('Tomei'));
    await t.assentar();
    expect(a.notificacoes.toquesParados, 1);
  });

  group('tempo restante do toque', () {
    test('no horário, toca o minuto inteiro', () {
      expect(
        NotificationService.tempoRestante(horario, horario),
        const Duration(minutes: 1),
      );
    });

    test('aberto no meio, completa o minuto', () {
      expect(
        NotificationService.tempoRestante(
          horario,
          horario.add(const Duration(seconds: 20)),
        ),
        const Duration(seconds: 40),
      );
    });

    test('aberto tarde, não volta a tocar', () {
      expect(
        NotificationService.tempoRestante(
          horario,
          horario.add(const Duration(minutes: 5)),
        ),
        Duration.zero,
      );
    });

    test('sem horário conhecido, toca o minuto inteiro', () {
      expect(
        NotificationService.tempoRestante(null, horario),
        const Duration(minutes: 1),
      );
    });
  });
}
