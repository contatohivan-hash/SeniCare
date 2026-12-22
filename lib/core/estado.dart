// Estado global do app (Riverpod). Antes, tema, tamanho da fonte e outras
// preferências eram repassados de tela em tela por parâmetros
// (currentTheme, fontSizeMultiplier...) e cada tela recarregava o banco por
// conta própria. Agora as telas apenas OBSERVAM estes provedores: o banco
// (Drift) avisa quando algo muda e tudo se atualiza sozinho.

import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/repositorio.dart';
import '../domain/agenda.dart';
import '../domain/catalogo.dart';
import '../domain/medicamento.dart';
import '../services/notification_service.dart';
import 'preferencias.dart';

/// Sobrescrito em main() com a instância já carregada.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sobrescrito em main()'),
);

final repositorioProvider = Provider<Repositorio>(
  (ref) => Repositorio.instance,
);

final notificacoesProvider = Provider<NotificationService>(
  (ref) => NotificationService(),
);

// ---------------------------------------------------------------------------
// Preferências
// ---------------------------------------------------------------------------

class ControladorPreferencias extends Notifier<Preferencias> {
  @override
  Preferencias build() =>
      Preferencias.ler(ref.watch(sharedPreferencesProvider));

  Future<void> _salvar(Preferencias nova, {bool reagendar = false}) async {
    state = nova;
    await nova.salvar(ref.read(sharedPreferencesProvider));
    // Alarmes já agendados usam a configuração antiga: reconcilia.
    if (reagendar) {
      unawaited(ref.read(notificacoesProvider).sincronizarAlarmes());
    }
  }

  Future<void> definirTema(TemaApp t) => _salvar(state.copyWith(tema: t));

  Future<void> definirEscalaTexto(double e) => _salvar(
    state.copyWith(
      escalaTexto: e.clamp(
        Preferencias.escalaMinima,
        Preferencias.escalaMaxima,
      ),
    ),
  );

  Future<void> definirModoAviso(ModoAviso m) =>
      _salvar(state.copyWith(modoAviso: m), reagendar: true);

  Future<void> definirSom(bool v) =>
      _salvar(state.copyWith(somAlarme: v), reagendar: true);

  Future<void> definirVibracao(bool v) =>
      _salvar(state.copyWith(vibracaoAlarme: v), reagendar: true);

  Future<void> definirEstoque(bool v) =>
      _salvar(state.copyWith(estoqueAtivo: v), reagendar: true);

  Future<void> marcarApresentacaoVista() =>
      _salvar(state.copyWith(viuApresentacao: true));
}

final preferenciasProvider =
    NotifierProvider<ControladorPreferencias, Preferencias>(
      ControladorPreferencias.new,
    );

// ---------------------------------------------------------------------------
// Dados
// ---------------------------------------------------------------------------

final medicamentosAtivosProvider = StreamProvider<List<Medicamento>>(
  (ref) => ref.watch(repositorioProvider).observarAtivos(),
);

final medicamentosArquivadosProvider = StreamProvider<List<Medicamento>>(
  (ref) => ref.watch(repositorioProvider).observarArquivados(),
);

final todosMedicamentosProvider = StreamProvider<List<Medicamento>>(
  (ref) => ref.watch(repositorioProvider).observarTodos(),
);

final registrosDoDiaProvider =
    StreamProvider.family<List<RegistroDose>, DateTime>(
      (ref, dia) => ref.watch(repositorioProvider).observarRegistrosDoDia(dia),
    );

final resumoPorDiaProvider =
    StreamProvider<Map<String, ({int tomadas, int naoTomadas})>>(
      (ref) => ref.watch(repositorioProvider).observarResumoPorDia(),
    );

final _registrosDoMesProvider =
    StreamProvider.family<List<RegistroDose>, DateTime>((ref, mes) {
      final (DateTime inicio, DateTime fim) = _periodoDoCalendario(mes);
      return ref.watch(repositorioProvider).observarRegistrosEntre(inicio, fim);
    });

(DateTime, DateTime) _periodoDoCalendario(DateTime mes) =>
    (DateTime(mes.year, mes.month, -6), DateTime(mes.year, mes.month + 1, 14));

final resumoDoMesProvider = Provider.family<Map<String, ResumoDoDia>, DateTime>(
  (ref, mes) {
    final (DateTime inicio, DateTime fim) = _periodoDoCalendario(mes);
    return resumirPeriodo(
      inicio: inicio,
      fim: fim,
      medicamentos: ref.watch(todosMedicamentosProvider).value ?? const [],
      registros: ref.watch(_registrosDoMesProvider(mes)).value ?? const [],
      agora: ref.watch(relogioProvider).value ?? DateTime.now(),
    );
  },
);

final totalTomadasPorMedicamentoProvider = StreamProvider<Map<int, int>>(
  (ref) => ref.watch(repositorioProvider).observarTotalTomadasPorMedicamento(),
);

/// Relógio do app: mantém "atrasada", "agora" e a virada do dia corretos
/// com a tela aberta. Bate na virada de cada minuto (os horários do app são
/// em minutos — antes, a cada 30 s, metade das reconstruções da tela era à
/// toa) e para quando o app vai para segundo plano, sem gastar bateria;
/// ao voltar, atualiza na hora.
final relogioProvider = StreamProvider<DateTime>((ref) {
  final StreamController<DateTime> saida = StreamController<DateTime>();
  Timer? proximo;

  void agendar() {
    proximo?.cancel();
    final DateTime agora = DateTime.now();
    saida.add(agora);
    final DateTime viradaDoMinuto = DateTime(
      agora.year,
      agora.month,
      agora.day,
      agora.hour,
      agora.minute + 1,
    );
    proximo = Timer(viradaDoMinuto.difference(agora), agendar);
  }

  final AppLifecycleListener ciclo = AppLifecycleListener(
    onResume: agendar,
    onHide: () => proximo?.cancel(),
  );
  agendar();
  ref.onDispose(() {
    proximo?.cancel();
    ciclo.dispose();
    saida.close();
  });
  return saida.stream;
});

/// Agenda de hoje (doses com status), combinando remédios, respostas do dia
/// e relógio.
final agendaDeHojeProvider = Provider<AsyncValue<AgendaDoDia>>((ref) {
  final DateTime agora = ref.watch(relogioProvider).value ?? DateTime.now();
  final DateTime hoje = inicioDoDia(agora);
  final AsyncValue<List<Medicamento>> meds = ref.watch(
    medicamentosAtivosProvider,
  );
  final AsyncValue<List<RegistroDose>> registros = ref.watch(
    registrosDoDiaProvider(hoje),
  );
  if (meds.hasError) return AsyncError(meds.error!, meds.stackTrace!);
  if (registros.hasError) {
    return AsyncError(registros.error!, registros.stackTrace!);
  }
  if (!meds.hasValue || !registros.hasValue) return const AsyncLoading();
  return AsyncData(
    montarAgenda(
      dia: hoje,
      medicamentos: meds.value!,
      registros: registros.value!,
      agora: agora,
    ),
  );
});

/// Permissões que decidem se o alarme toca. Invalidado ao voltar ao app
/// (o usuário pode ter mudado algo nas configurações do Android).
final saudeDoAlarmeProvider = FutureProvider<AlarmHealth>(
  (ref) => ref.watch(notificacoesProvider).verificarSaudeDoAlarme(),
);

/// Catálogo offline de medicamentos (autocompletar do cadastro), com a base
/// inteira da ANVISA. A leitura do JSON e a preparação da busca (milhares de
/// nomes sem acento) rodam em outro isolate: a tela não trava nem em
/// aparelhos antigos. O MainShell já pede o catálogo logo após abrir, para
/// ele estar pronto quando o cadastro for aberto.
final catalogoProvider = FutureProvider<CatalogoMedicamentos>((ref) async {
  try {
    final String json = await rootBundle.loadString(
      'assets/data/medicamentos_br.json',
    );
    return await Isolate.run(
      () => CatalogoMedicamentos.fromJson(
        jsonDecode(json) as Map<String, dynamic>,
      ),
    );
  } catch (_) {
    return CatalogoMedicamentos.vazio;
  }
});
