// Estrutura principal: as quatro abas (Início, Remédios, Histórico, Ajustes)
// e tudo que acontece "por trás" delas — abrir a tela de alarme, pedir
// permissões na primeira abertura e manter os alarmes sincronizados.

import 'dart:async';
import 'dart:isolate';
import 'dart:ui' show IsolateNameServer;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/componentes.dart';
import '../../core/estado.dart';
import '../../data/database.dart';
import '../../services/miui_permission_helper.dart';
import '../../services/notification_service.dart';
import '../ajustes/ajustes_screen.dart';
import '../alarme/alarm_screen.dart';
import '../app.dart';
import '../historico/historico_screen.dart';
import '../inicio/inicio_screen.dart';
import '../remedios/remedios_screen.dart';
import 'barra_de_vidro.dart';

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell>
    with WidgetsBindingObserver {
  static const List<ItemDaBarra> _itens = [
    ItemDaBarra(
      icone: Icons.home_outlined,
      iconeSelecionado: Icons.home_rounded,
      rotulo: 'Início',
    ),
    ItemDaBarra(
      icone: Icons.medication_outlined,
      iconeSelecionado: Icons.medication_rounded,
      rotulo: 'Remédios',
    ),
    ItemDaBarra(
      icone: Icons.calendar_month_outlined,
      iconeSelecionado: Icons.calendar_month_rounded,
      rotulo: 'Histórico',
    ),
    ItemDaBarra(
      icone: Icons.settings_outlined,
      iconeSelecionado: Icons.settings_rounded,
      rotulo: 'Ajustes',
    ),
  ];

  int _aba = 0;
  final Set<int> _abasVisitadas = {0};
  DateTime? _ultimaSincronizacao;

  // Ocorrências com AlarmScreen aberta: o overlay nativo e a notificação de
  // tela cheia disparam juntos — sem isto, abririam duas telas iguais.
  final Set<int> _alarmesAbertos = {};

  late final NotificationService _notificacoes = ref.read(notificacoesProvider);

  /// Recebe "atualizar" do motor de segundo plano (botões da notificação).
  final ReceivePort _porta = ReceivePort();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _notificacoes.escutarAlarmesDeOverlay();
    _notificacoes.alarmePendente.addListener(_abrirAlarmePendente);
    IsolateNameServer.removePortNameMapping(
      NotificationService.portaDaInterface,
    );
    IsolateNameServer.registerPortWithName(
      _porta.sendPort,
      NotificationService.portaDaInterface,
    );
    _porta.listen((_) => AppDatabase.instance.recarregarTelas());

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      _sincronizar();
      // Prepara o catálogo de medicamentos em segundo plano: quando o
      // cadastro abrir, o autocompletar já está pronto.
      unawaited(ref.read(catalogoProvider.future));
      if (_notificacoes.alarmePendente.value != null) {
        _abrirAlarmePendente();
        return;
      }
      // Abertura normal (não por alarme): hora de pedir permissões —
      // nunca antes do runApp, nunca por cima de um alarme tocando.
      await MiuiPermissionHelper.mostrarAvisoSeNecessario(context);
      await _notificacoes.solicitarPermissoesIniciais();
      if (mounted) ref.invalidate(saudeDoAlarmeProvider);
    });
  }

  @override
  void dispose() {
    _notificacoes.alarmePendente.removeListener(_abrirAlarmePendente);
    IsolateNameServer.removePortNameMapping(
      NotificationService.portaDaInterface,
    );
    _porta.close();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // Respostas dadas pelos botões da notificação são gravadas por outro
    // motor Flutter: recarrega as telas ao voltar.
    AppDatabase.instance.recarregarTelas();
    ref.invalidate(saudeDoAlarmeProvider);
    final DateTime? ultima = _ultimaSincronizacao;
    if (ultima == null ||
        DateTime.now().difference(ultima) > const Duration(minutes: 15)) {
      _sincronizar();
    }
  }

  void _sincronizar() {
    _ultimaSincronizacao = DateTime.now();
    unawaited(_notificacoes.sincronizarAlarmes());
  }

  Future<void> _abrirAlarmePendente() async {
    final AlarmLaunchInfo? info = _notificacoes.alarmePendente.value;
    if (info == null) return;
    _notificacoes.alarmePendente.value = null;
    final NavigatorState? nav = navegadorRaiz.currentState;
    if (nav == null || !_alarmesAbertos.add(info.notificationId)) return;
    try {
      await nav.push(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => AlarmScreen(info: info),
        ),
      );
    } finally {
      _alarmesAbertos.remove(info.notificationId);
    }
  }

  void _irPara(int aba) => setState(() {
    _aba = aba;
    _abasVisitadas.add(aba);
  });

  Widget _tela(int aba) => switch (aba) {
    0 => InicioScreen(irParaRemedios: () => _irPara(1)),
    1 => const RemediosScreen(),
    2 => const HistoricoScreen(),
    _ => const AjustesScreen(),
  };

  @override
  Widget build(BuildContext context) {
    return FundoDoTema(
      child: Scaffold(
        extendBody: true,
        body: SafeArea(
          bottom: false,
          child: IndexedStack(
            index: _aba,
            children: [
              for (int i = 0; i < _itens.length; i++)
                _abasVisitadas.contains(i) ? _tela(i) : const SizedBox.shrink(),
            ],
          ),
        ),
        bottomNavigationBar: BarraDeVidro(
          itens: _itens,
          selecionado: _aba,
          aoSelecionar: _irPara,
        ),
      ),
    );
  }
}
