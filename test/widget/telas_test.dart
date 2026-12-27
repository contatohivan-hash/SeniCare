import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senicare/core/preferencias.dart';
import 'package:senicare/core/tema.dart';
import 'package:senicare/data/database.dart';
import 'package:senicare/domain/medicamento.dart';
import 'package:senicare/features/ajustes/ajustes_screen.dart';
import 'package:senicare/features/ajustes/seletor_de_tema.dart';
import 'package:senicare/features/historico/historico_screen.dart';
import 'package:senicare/features/historico/relatorio_screen.dart';
import 'package:senicare/features/inicio/inicio_screen.dart';
import 'package:senicare/features/remedios/formulario_remedio_screen.dart';
import 'package:senicare/features/remedios/remedios_screen.dart';
import 'package:senicare/features/shell/barra_de_vidro.dart';
import 'package:senicare/features/shell/main_shell.dart';
import 'package:senicare/services/notification_service.dart';

import '../util/ambiente.dart';

const Size _alta = Size(412, 3000);

Finder _semantica(String rotulo) => find.byWidgetPredicate(
  (w) => w is Semantics && w.properties.label == rotulo,
);

Finder _aba(String rotulo) =>
    find.descendant(of: find.byType(BarraDeVidro), matching: find.text(rotulo));

Finder _chip(String rotulo) => find.widgetWithText(ChoiceChip, rotulo);

bool _marcado(WidgetTester t, String rotulo) =>
    t.widget<ChoiceChip>(_chip(rotulo)).selected;

void main() {
  setUpAll(carregarFontes);

  Future<Ambiente> abrir(
    WidgetTester t,
    Widget Function(Ambiente a) tela, {
    Future<void> Function(Ambiente a)? dados,
    Preferencias iniciais = const Preferencias(viuApresentacao: true),
  }) async {
    t.definirTela(_alta);
    final Ambiente a = await Ambiente.criar(iniciais: iniciais);
    await dados?.call(a);
    await t.pumpWidget(a.app(tela(a)));
    await t.assentar();
    return a;
  }

  group('início', () {
    Widget tela(Ambiente a) =>
        Scaffold(body: InicioScreen(irParaRemedios: () {}));
    Future<void> umRemedio(Ambiente a) =>
        a.cadastrar('Losartana', horarios: const [HoraDoDia(12, 0)]);

    testWidgets('sem remédios convida a cadastrar', (t) async {
      await abrir(t, tela);
      expect(find.text('Vamos começar?'), findsOneWidget);
    });

    testWidgets('mostra a dose do dia', (t) async {
      await abrir(t, tela, dados: umRemedio);
      expect(find.text('Você tomou 0 de 1 dose hoje'), findsOneWidget);
      expect(find.text('12:00'), findsOneWidget);
    });

    testWidgets('"Tomei" conclui a dose', (t) async {
      final a = await abrir(t, tela, dados: umRemedio);
      await t.tap(find.text('12:00'));
      await t.assentar();
      await t.tap(find.text('Tomei'));
      await t.assentar();
      expect(find.text('Você tomou 1 de 1 dose hoje'), findsOneWidget);
      expect(a.notificacoes.dispensadas, isNotEmpty);
      await t.pump(const Duration(seconds: 5));
    });

    testWidgets('"Não vou tomar" aparece no resumo', (t) async {
      await abrir(t, tela, dados: umRemedio);
      await t.tap(find.text('12:00'));
      await t.assentar();
      await t.tap(find.text('Não vou tomar'));
      await t.assentar();
      expect(find.text('Não tomada'), findsOneWidget);
      expect(find.text('1 dose não foi tomada hoje.'), findsOneWidget);
      await t.pump(const Duration(seconds: 5));
    });

    testWidgets('"Desfazer" devolve a dose para pendente', (t) async {
      final a = await abrir(t, tela, dados: umRemedio);
      for (final acao in ['Tomei', 'Desfazer resposta']) {
        await t.tap(find.text('12:00'));
        await t.assentar();
        await t.tap(find.text(acao));
        await t.assentar();
      }
      expect(find.text('Você tomou 0 de 1 dose hoje'), findsOneWidget);
      expect(a.notificacoes.sincronizacoes, 1);
      await t.pump(const Duration(seconds: 5));
    });

    testWidgets('avisa quando as notificações estão desligadas', (t) async {
      await abrir(
        t,
        tela,
        dados: (a) async => a.notificacoes.saude = const AlarmHealth(
          notificacoes: false,
          alarmesExatos: true,
          telaCheia: true,
          sobreporApps: true,
          semOtimizacaoDeBateria: true,
        ),
      );
      expect(find.textContaining('NÃO vão tocar'), findsOneWidget);
    });
  });

  group('cadastro', () {
    Widget novo(Ambiente a) => const FormularioRemedioScreen();

    Future<void> escolher(WidgetTester t, String digitado, String nome) async {
      await t.enterText(find.byType(TextField).first, digitado);
      await t.assentar();
      await t.tap(find.widgetWithText(ListTile, nome).first);
      await t.assentar();
    }

    Future<void> escolherHorario(WidgetTester t) async {
      await t.tap(find.text('Adicionar horário'));
      await t.assentar();
      await t.tap(find.text('OK'));
      await t.assentar();
    }

    testWidgets('campos obrigatórios impedem salvar', (t) async {
      final a = await abrir(t, novo);
      await t.tap(find.text('Salvar remédio'));
      await t.assentar();
      expect(find.text('Escreva o nome do remédio.'), findsOneWidget);
      expect(find.text('Adicione pelo menos um horário.'), findsOneWidget);
      expect(await a.repositorio.todos(), isEmpty);
      await t.pump(const Duration(seconds: 5));
    });

    testWidgets('cadastro completo é salvo e agenda os alarmes', (t) async {
      final a = await abrir(t, novo);
      await escolher(t, 'losart', 'Losartana');
      await escolherHorario(t);
      await t.tap(find.text('Salvar remédio'));
      await t.assentar();
      final med = (await a.repositorio.todos()).single;
      expect(med.nome, 'Losartana');
      expect(med.motivo, 'pressao');
      expect(med.horarios, hasLength(1));
      expect(a.notificacoes.sincronizacoes, 1);
      await t.pump(const Duration(seconds: 5));
    });

    testWidgets('nome comercial é mantido', (t) async {
      await abrir(t, novo);
      await escolher(t, 'novalg', 'Novalgina');
      expect(find.text('Novalgina'), findsOneWidget);
      expect(find.textContaining('Princípio ativo: Dipirona'), findsOneWidget);
    });

    testWidgets('trocar de remédio não mantém a gramatura anterior', (t) async {
      await abrir(t, novo);
      await escolher(t, 'losart', 'Losartana');
      await t.tap(_chip('50 mg'));
      await t.pump();
      expect(_marcado(t, '50 mg'), isTrue);
      await escolher(t, 'metform', 'Metformina');
      final Iterable<ChoiceChip> marcados = t
          .widgetList<ChoiceChip>(find.byType(ChoiceChip))
          .where((c) => c.selected);
      expect(
        marcados.map((c) => (c.label as Text).data),
        isNot(contains('50 mg')),
      );
    });

    testWidgets('gramatura digitada passa pelo diálogo', (t) async {
      await abrir(t, novo);
      await t.tap(find.text('Informar gramatura'));
      await t.assentar();
      await t.enterText(find.widgetWithText(TextField, 'Valor'), '12.5');
      await t.pump();
      await t.tap(find.text('12,5 mg'));
      await t.assentar();
      expect(t.takeException(), isNull);
      expect(_marcado(t, '12,5 mg'), isTrue);
    });

    testWidgets('gotas não aceitam meia unidade', (t) async {
      await abrir(t, novo);
      await t.tap(find.byTooltip('Menos'));
      await t.pump();
      expect(find.text('½ comprimido'), findsOneWidget);
      await t.tap(_chip('Gotas'));
      await t.pump();
      expect(find.text('1 gota'), findsOneWidget);
    });

    testWidgets('"Uso contínuo" descreve o estado atual', (t) async {
      await abrir(t, novo);
      expect(find.text('Sem data para terminar'), findsOneWidget);
      await t.tap(find.text('Uso contínuo'));
      await t.pump();
      expect(find.text('Tem data para terminar'), findsOneWidget);
      expect(find.text('Escolher a data final'), findsOneWidget);
    });

    testWidgets('remover pede confirmação e guarda o histórico', (t) async {
      late Medicamento med;
      final a = await abrir(
        t,
        (_) => FormularioRemedioScreen(medicamento: med),
        dados: (a) async => med = await a.cadastrar('Losartana'),
      );
      await t.tap(find.byTooltip('Remover remédio'));
      await t.assentar();
      await t.tap(find.text('Remover'));
      await t.assentar();
      expect(await a.repositorio.ativos(), isEmpty);
      expect(await a.repositorio.todos(), hasLength(1));
      await t.pump(const Duration(seconds: 5));
    });
  });

  group('lista de remédios', () {
    Widget tela(Ambiente a) => const RemediosScreen();

    testWidgets('vazia oferece adicionar', (t) async {
      await abrir(t, tela);
      expect(find.text('Nenhum remédio ainda'), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets('mostra dose, frequência e motivo', (t) async {
      await abrir(t, tela, dados: (a) => a.cadastrar('Losartana'));
      expect(find.text('50 mg · 1 comprimido'), findsOneWidget);
      expect(find.text('Todos os dias às 08:00'), findsOneWidget);
      expect(find.text('Pressão alta'), findsOneWidget);
    });

    testWidgets('ordem alfabética', (t) async {
      await abrir(
        t,
        tela,
        dados: (a) async {
          await a.cadastrar('Sinvastatina');
          await a.cadastrar('atenolol');
        },
      );
      expect(
        t.getTopLeft(find.text('atenolol')).dy,
        lessThan(t.getTopLeft(find.text('Sinvastatina')).dy),
      );
    });

    testWidgets('tocar abre a edição', (t) async {
      await abrir(t, tela, dados: (a) => a.cadastrar('Losartana'));
      await t.tap(find.text('Losartana'));
      await t.assentar();
      expect(find.text('Editar remédio'), findsOneWidget);
    });

    testWidgets('tratamento encerrado é indicado', (t) async {
      await abrir(
        t,
        tela,
        dados: (a) => a.cadastrar(
          'Losartana',
          fim: DateTime.now().subtract(const Duration(days: 2)),
        ),
      );
      expect(find.textContaining('Terminou em'), findsOneWidget);
    });
  });

  group('histórico e relatório', () {
    Widget historico(Ambiente a) => const Scaffold(body: HistoricoScreen());

    testWidgets('dia vazio é informado', (t) async {
      await abrir(t, historico);
      expect(find.text('Nenhuma dose neste dia.'), findsOneWidget);
    });

    testWidgets('remédio removido continua no histórico', (t) async {
      await abrir(
        t,
        historico,
        dados: (a) async =>
            a.repositorio.arquivar((await a.cadastrar('Losartana')).id),
      );
      expect(find.text('Restaurar'), findsOneWidget);
      expect(find.text('0 doses tomadas'), findsOneWidget);
    });

    testWidgets('"Restaurar" devolve o remédio à lista', (t) async {
      final a = await abrir(
        t,
        historico,
        dados: (a) async =>
            a.repositorio.arquivar((await a.cadastrar('Losartana')).id),
      );
      await t.tap(find.text('Restaurar'));
      await t.assentar();
      expect(await a.repositorio.ativos(), hasLength(1));
      expect(find.text('De volta à lista: Losartana'), findsOneWidget);
      await t.pump(const Duration(seconds: 5));
    });

    testWidgets('relatório calcula a adesão da semana', (t) async {
      await abrir(
        t,
        (_) => const RelatorioScreen(),
        dados: (a) async {
          final DateTime ontem = DateTime.now().subtract(
            const Duration(days: 1),
          );
          final med = await a.cadastrar(
            'Losartana',
            horarios: const [HoraDoDia(8, 0), HoraDoDia(20, 0)],
          );
          await a.repositorio.atualizar(
            med.id,
            MedicamentosCompanion(
              dataInicio: Value(inicioDoDia(ontem)),
              dataFim: Value(inicioDoDia(ontem)),
            ),
          );
          await a.repositorio.registrarResposta(
            med,
            tomado: true,
            horarioDose: DateTime(ontem.year, ontem.month, ontem.day, 8),
          );
        },
      );
      expect(find.text('50%'), findsOneWidget);
      expect(find.text('1 de 2 doses tomadas'), findsOneWidget);
    });

    testWidgets('relatório sem doses não divide por zero', (t) async {
      await abrir(t, (_) => const RelatorioScreen());
      expect(find.text('—'), findsOneWidget);
      expect(find.text('Nenhuma dose prevista até agora.'), findsOneWidget);
    });
  });

  group('ajustes', () {
    Widget tela(Ambiente a) => const Scaffold(body: AjustesScreen());

    testWidgets('oferece os quatro temas', (t) async {
      await abrir(t, tela);
      for (final tema in TemaApp.values) {
        expect(_semantica('Tema ${tema.rotulo}'), findsOneWidget);
      }
    });

    testWidgets('escolher Cinza aplica e salva', (t) async {
      final a = await abrir(t, tela);
      await t.tap(_semantica('Tema Cinza'));
      await t.assentar();
      expect(a.salvas.tema, TemaApp.cinza);
      expect(t.element(find.byType(SeletorDeTema)).cores.tema, TemaApp.cinza);
    });

    testWidgets('todos os temas podem ser alternados', (t) async {
      final a = await abrir(t, tela);
      for (final tema in TemaApp.values.reversed) {
        await t.tap(_semantica('Tema ${tema.rotulo}'));
        await t.assentar();
        expect(a.salvas.tema, tema);
        expect(t.takeException(), isNull);
      }
    });

    testWidgets('som desligado é salvo e reagenda', (t) async {
      final a = await abrir(t, tela);
      await t.tap(find.text('Som do alarme'));
      await t.assentar();
      expect(a.salvas.somAlarme, isFalse);
      expect(a.notificacoes.sincronizacoes, 1);
    });

    testWidgets('modo de aviso é salvo e reagenda', (t) async {
      final a = await abrir(t, tela);
      await t.tap(find.text('Apenas notificações'));
      await t.assentar();
      expect(a.salvas.modoAviso, ModoAviso.apenasNotificacoes);
      expect(a.notificacoes.sincronizacoes, 1);
    });

    testWidgets(
      'no iPhone mostra só o que existe no iPhone',
      (t) async {
        await abrir(t, tela);
        expect(find.text('Vibração'), findsNothing);
        expect(find.text('Alarme do iPhone'), findsOneWidget);
        expect(find.text('Sem restrição de bateria'), findsNothing);
        expect(find.textContaining('Envie um convite'), findsOneWidget);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      'iPhone antigo não oferece o alarme nativo',
      (t) async {
        await abrir(
          t,
          tela,
          dados: (a) async => a.notificacoes.saude = const AlarmHealth(
            notificacoes: true,
            alarmesExatos: true,
            telaCheia: true,
            sobreporApps: true,
            semOtimizacaoDeBateria: true,
            alarmeNativo: false,
          ),
        );
        expect(find.text('Alarme do iPhone'), findsNothing);
        expect(find.text('Notificações'), findsOneWidget);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets('licenças mostram o autor', (t) async {
      await abrir(t, tela);
      await t.tap(find.text('Licenças'));
      await t.assentar();
      expect(find.textContaining(desenvolvedor), findsWidgets);
    });

    test('tema desconhecido volta ao Padrão', () {
      expect(TemaApp.doValor('inexistente'), TemaApp.padrao);
      expect(TemaApp.doValor('Gray'), TemaApp.cinza);
    });
  });

  group('navegação', () {
    Widget tela(Ambiente a) => const MainShell();

    testWidgets('abre no Início', (t) async {
      await abrir(t, tela);
      expect(find.byType(InicioScreen), findsOneWidget);
    });

    testWidgets('as outras abas só são criadas ao visitar', (t) async {
      await abrir(t, tela);
      expect(find.byType(HistoricoScreen, skipOffstage: false), findsNothing);
      await t.tap(_aba('Histórico'));
      await t.assentar();
      expect(find.byType(HistoricoScreen), findsOneWidget);
    });

    testWidgets('a aba visitada continua viva', (t) async {
      await abrir(t, tela);
      await t.tap(_aba('Ajustes'));
      await t.assentar();
      await t.tap(_aba('Início'));
      await t.assentar();
      expect(find.byType(AjustesScreen, skipOffstage: false), findsOneWidget);
      expect(find.byType(InicioScreen), findsOneWidget);
    });

    testWidgets('leitor de tela identifica a aba atual', (t) async {
      await abrir(t, tela);
      await t.tap(_aba('Remédios'));
      await t.assentar();
      final Semantics s = t.widget(_semantica('Remédios'));
      expect(s.properties.selected, isTrue);
    });

    testWidgets('tocar várias vezes na mesma aba não quebra', (t) async {
      await abrir(t, tela);
      for (int i = 0; i < 5; i++) {
        await t.tap(_aba('Histórico'));
        await t.pump(const Duration(milliseconds: 20));
      }
      await t.assentar();
      expect(t.takeException(), isNull);
    });
  });
}
