import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senicare/core/morph.dart';
import 'package:senicare/features/alarme/alarm_screen.dart';
import 'package:senicare/features/remedios/formulario_remedio_screen.dart';
import 'package:senicare/features/shell/main_shell.dart';
import 'package:senicare/services/notification_service.dart';

import '../util/ambiente.dart';

void main() {
  setUpAll(carregarFontes);

  const Size tela = Size(400, 800);
  const Rect cartao = Rect.fromLTWH(20, 300, 360, 120);

  test('a transição começa no elemento tocado e termina na tela toda', () {
    expect(RotaMorfica.recorte(tela, cartao, 0).outerRect, cartao);
    final RRect fim = RotaMorfica.recorte(tela, cartao, 1);
    expect(fim.outerRect, Offset.zero & tela);
    expect(fim.tlRadiusX, closeTo(0, 0.001));
  });

  test('o recorte nunca sai da tela nem encolhe', () {
    double altura = 0;
    for (int i = 0; i <= 20; i++) {
      final RRect r = RotaMorfica.recorte(tela, cartao, i / 20);
      expect(r.height, greaterThanOrEqualTo(altura));
      expect(r.left, greaterThanOrEqualTo(0));
      expect(r.right, lessThanOrEqualTo(tela.width));
      altura = r.height;
    }
  });

  test('sem origem útil, nasce no centro', () {
    final RRect r = RotaMorfica.recorte(tela, Offset.zero & tela, 0);
    expect(r.center, tela.center(Offset.zero));
    expect(r.height, lessThan(100));
  });

  test('a bolha estica no caminho e volta ao tamanho nos dois sentidos', () {
    const (double, double) a = (0, 0.25);
    const (double, double) b = (0.75, 1);
    for (final (origem, destino) in [(a, b), (b, a)]) {
      expect(bordasDaBolha(origem, destino, 0), origem);
      expect(bordasDaBolha(origem, destino, 1), destino);
      final (double, double) meio = bordasDaBolha(origem, destino, 0.4);
      expect(meio.$2 - meio.$1, greaterThan(0.25));
    }
  });

  testWidgets('o botão Adicionar vira o cadastro e volta', (t) async {
    t.definirTela(tela);
    final Ambiente a = await Ambiente.criar();
    await a.cadastrar('Losartana');
    await t.pumpWidget(a.app(const MainShell()));
    await t.assentar();
    await t.tap(find.text('Remédios'));
    await t.assentar();
    await t.tap(find.byType(FloatingActionButton));
    await t.pump();
    await t.pump(const Duration(milliseconds: 150));
    expect(t.takeException(), isNull);
    await t.assentar();
    expect(find.byType(FormularioRemedioScreen), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.assentar();
    expect(find.byType(FormularioRemedioScreen), findsNothing);
  });

  testWidgets('animações removidas no Android são respeitadas', (t) async {
    t.definirTela(tela);
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final Ambiente a = await Ambiente.criar();
    final med = await a.cadastrar('Losartana');
    await t.pumpWidget(
      a.app(
        AlarmScreen(
          info: AlarmLaunchInfo(
            medicamentoId: med.id,
            notificationId: 1,
            horarioDose: DateTime(2026, 12, 22, 8),
          ),
        ),
      ),
    );
    await t.assentar();
    expect(find.byType(GotaViva), findsOneWidget);
    expect(t.hasRunningAnimations, isFalse);
  });

  testWidgets('trocar de aba no meio da animação não quebra', (t) async {
    t.definirTela(tela);
    final Ambiente a = await Ambiente.criar();
    await t.pumpWidget(a.app(const MainShell()));
    await t.assentar();
    for (final aba in ['Ajustes', 'Início', 'Histórico', 'Remédios']) {
      await t.tap(find.text(aba).last);
      await t.pump(const Duration(milliseconds: 90));
    }
    await t.assentar();
    expect(t.takeException(), isNull);
  });
}
