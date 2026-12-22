import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senicare/core/preferencias.dart';
import 'package:senicare/data/database.dart';
import 'package:senicare/domain/medicamento.dart';
import 'package:senicare/features/alarme/alarm_screen.dart';
import 'package:senicare/features/historico/relatorio_screen.dart';
import 'package:senicare/features/remedios/formulario_remedio_screen.dart';
import 'package:senicare/features/shell/barra_de_vidro.dart';
import 'package:senicare/features/shell/main_shell.dart';
import 'package:senicare/services/notification_service.dart';

import '../util/ambiente.dart';

const double _botoesDoAndroid = 48;

const Map<String, Size> _telas = {
  'celular pequeno': Size(320, 568),
  'celular comum': Size(360, 800),
  'celular grande': Size(448, 998),
  'celular deitado': Size(800, 360),
  'tablet': Size(800, 1280),
};

const List<double> _escalas = [1, 1.6, 2];

Future<Ambiente> _comDados(TemaApp tema) async {
  final Ambiente a = await Ambiente.criar(
    iniciais: Preferencias(
      tema: tema,
      viuApresentacao: true,
      estoqueAtivo: true,
    ),
  );
  final DateTime hoje = inicioDoDia(DateTime.now());
  final Medicamento med = await a.cadastrar(
    'Losartana',
    horarios: const [HoraDoDia(0, 1), HoraDoDia(12, 0), HoraDoDia(23, 59)],
  );
  await a.cadastrar('Dipirona + Orfenadrina + Cafeína', motivo: 'dor');
  final Medicamento antigo = await a.cadastrar('Amoxicilina Tri-hidratada');
  await a.repositorio.arquivar(antigo.id);
  await a.repositorio.registrarResposta(
    med,
    tomado: true,
    horarioDose: hoje.add(const Duration(minutes: 1)),
  );
  return a;
}

Future<void> _percorrer(WidgetTester t, String onde) async {
  final Object? erro = t.takeException();
  expect(
    erro,
    isNull,
    reason: '$onde ${erro is FlutterError ? erro.toStringDeep() : ''}',
  );
  for (int i = 0; i < 8; i++) {
    final Finder lista = find.byType(ListView).hitTestable();
    if (lista.evaluate().isEmpty) break;
    await t.drag(lista.first, const Offset(0, -500), warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 50));
    expect(t.takeException(), isNull, reason: '$onde (rolagem $i)');
  }
}

void main() {
  setUpAll(carregarFontes);

  for (final MapEntry(key: nome, value: tamanho) in _telas.entries) {
    for (final double escala in _escalas) {
      final TemaApp tema =
          TemaApp.values[(_telas.keys.toList().indexOf(nome) +
                  _escalas.indexOf(escala)) %
              TemaApp.values.length];
      final String cenario = '$nome, texto ${escala}x, tema ${tema.rotulo}';

      testWidgets('abas cabem na tela: $cenario', (t) async {
        t.definirTela(tamanho, topo: 32, botoes: _botoesDoAndroid);
        final Ambiente a = await _comDados(tema);
        await t.pumpWidget(a.app(const MainShell(), escala: escala));
        await t.assentar();
        for (final aba in ['Início', 'Remédios', 'Histórico', 'Ajustes']) {
          await t.tap(
            find.descendant(
              of: find.byType(BarraDeVidro),
              matching: find.text(aba),
            ),
          );
          await t.assentar();
          await _percorrer(t, '$aba: $cenario');
        }
      });

      testWidgets('botões do Android livres: $cenario', (t) async {
        t.definirTela(tamanho, topo: 32, botoes: _botoesDoAndroid);
        final Ambiente a = await _comDados(tema);
        await t.pumpWidget(a.app(const MainShell(), escala: escala));
        await t.assentar();
        final double limite = tamanho.height - _botoesDoAndroid;
        for (final aba in ['Início', 'Remédios', 'Histórico', 'Ajustes']) {
          final Rect r = t.getRect(
            find.descendant(
              of: find.byType(BarraDeVidro),
              matching: find.text(aba),
            ),
          );
          expect(r.bottom, lessThanOrEqualTo(limite));
        }
        await t.tap(
          find.descendant(
            of: find.byType(BarraDeVidro),
            matching: find.text('Remédios'),
          ),
        );
        await t.assentar();
        final Rect adicionar = t.getRect(find.byType(FloatingActionButton));
        final Rect inicio = t.getRect(
          find.descendant(
            of: find.byType(BarraDeVidro),
            matching: find.text('Início'),
          ),
        );
        expect(adicionar.bottom, lessThan(inicio.top));
      });

      testWidgets('cadastro e relatório: $cenario', (t) async {
        t.definirTela(tamanho, topo: 32, botoes: _botoesDoAndroid);
        final Ambiente a = await _comDados(tema);
        final Medicamento med = (await a.repositorio.ativos()).last;
        await t.pumpWidget(
          a.app(FormularioRemedioScreen(medicamento: med), escala: escala),
        );
        await t.assentar();
        expect(
          t.getRect(find.text('Salvar remédio')).bottom,
          lessThanOrEqualTo(tamanho.height - _botoesDoAndroid),
        );
        await _percorrer(t, 'cadastro: $cenario');
        await t.pumpWidget(const SizedBox());
        await t.pumpWidget(a.app(const RelatorioScreen(), escala: escala));
        await t.assentar();
        await _percorrer(t, 'relatório: $cenario');
      });

      testWidgets('alarme alcança os três botões: $cenario', (t) async {
        t.definirTela(tamanho, topo: 32, botoes: _botoesDoAndroid);
        final Ambiente a = await _comDados(tema);
        final int id = await a.repositorio.inserir(
          MedicamentosCompanion.insert(
            nome: 'Dipirona + Orfenadrina + Cafeína',
            horarios: const [HoraDoDia(8, 0)],
            diasSemana: const {1},
          ),
        );
        await t.pumpWidget(
          a.app(
            AlarmScreen(
              info: AlarmLaunchInfo(
                medicamentoId: id,
                notificationId: 1,
                horarioDose: DateTime(2026, 12, 22, 8),
              ),
            ),
            escala: escala,
          ),
        );
        await t.assentar();
        expect(t.takeException(), isNull);
        for (final rotulo in ['Tomei', 'Adiar 10 min', 'Não vou tomar']) {
          await t.ensureVisible(find.text(rotulo));
          await t.pump();
          expect(
            t.getRect(find.text(rotulo)).bottom,
            lessThanOrEqualTo(tamanho.height - _botoesDoAndroid),
          );
        }
      });

      testWidgets('ações da dose acima dos botões: $cenario', (t) async {
        t.definirTela(tamanho, topo: 32, botoes: _botoesDoAndroid);
        final Ambiente a = await _comDados(tema);
        await t.pumpWidget(a.app(const MainShell(), escala: escala));
        await t.assentar();
        await Scrollable.ensureVisible(
          t.element(find.text('Losartana').first),
          alignment: 0.3,
        );
        await t.pump();
        await t.tap(find.text('Losartana').first);
        await t.assentar();
        expect(t.takeException(), isNull);
        await t.ensureVisible(find.text('Editar remédio'));
        await t.pump();
        expect(
          t.getRect(find.text('Editar remédio')).bottom,
          lessThanOrEqualTo(tamanho.height - _botoesDoAndroid),
        );
      });
    }
  }
}
