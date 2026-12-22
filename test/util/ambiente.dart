import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:senicare/core/estado.dart';
import 'package:senicare/core/preferencias.dart';
import 'package:senicare/core/tema.dart';
import 'package:senicare/data/database.dart';
import 'package:senicare/data/repositorio.dart';
import 'package:senicare/domain/catalogo.dart';
import 'package:senicare/domain/medicamento.dart';
import 'package:senicare/services/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class NotificacoesFalsas implements NotificationService {
  @override
  final ValueNotifier<AlarmLaunchInfo?> alarmePendente = ValueNotifier(null);

  final Set<int> ativas = {};
  final List<int> dispensadas = [];
  final List<int> adiadas = [];
  final List<bool> sobreBloqueio = [];
  final List<Duration> toques = [];
  int toquesParados = 0;
  bool temAdiamento = false;
  int recolhimentos = 0;
  int sincronizacoes = 0;
  AlarmHealth saude = AlarmHealth.desconhecido;

  @override
  Future<bool> notificacaoAtiva(int id) async => ativas.contains(id);

  @override
  Future<bool> adiamentoPendente(int medId) async => temAdiamento;

  @override
  Future<DateTime?> horarioDaDose(int id) async => null;

  @override
  Future<void> dispensar(int id) async {
    ativas.remove(id);
    dispensadas.add(id);
  }

  @override
  Future<void> adiar(Medicamento med, {DateTime? horarioDose}) async =>
      adiadas.add(med.id);

  @override
  Future<void> iniciarToque(Duration duracao) async => toques.add(duracao);

  @override
  Future<void> pararToque() async => toquesParados++;

  @override
  Future<void> recolherAplicativo() async => recolhimentos++;

  @override
  Future<void> exibirSobreTelaDeBloqueio(bool exibir) async =>
      sobreBloqueio.add(exibir);

  @override
  Future<void> sincronizarAlarmes() async => sincronizacoes++;

  @override
  Future<void> dispensarAlarmeDaDose(int medId, DateTime horario) async =>
      dispensadas.add(medId);

  @override
  Future<AlarmHealth> verificarSaudeDoAlarme() async => saude;

  @override
  dynamic noSuchMethod(Invocation i) => Future<void>.value();
}

final CatalogoMedicamentos catalogoReal = CatalogoMedicamentos.fromJson(
  jsonDecode(File('assets/data/medicamentos_br.json').readAsStringSync())
      as Map<String, dynamic>,
);

class Ambiente {
  final AppDatabase banco;
  final Repositorio repositorio;
  final NotificacoesFalsas notificacoes;
  final SharedPreferences preferencias;
  final GlobalKey<NavigatorState> navegador = GlobalKey<NavigatorState>();

  Ambiente._(this.banco, this.notificacoes, this.preferencias)
    : repositorio = Repositorio(banco);

  static Future<Ambiente> criar({
    Preferencias iniciais = const Preferencias(viuApresentacao: true),
  }) async {
    await initializeDateFormatting('pt_BR');
    SharedPreferences.setMockInitialValues({});
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await iniciais.salvar(prefs);
    final Ambiente ambiente = Ambiente._(
      AppDatabase(
        DatabaseConnection(
          NativeDatabase.memory(),
          closeStreamsSynchronously: true,
        ),
      ),
      NotificacoesFalsas(),
      prefs,
    );
    addTearDown(ambiente.banco.close);
    return ambiente;
  }

  Preferencias get salvas => Preferencias.ler(preferencias);

  Future<Medicamento> cadastrar(
    String nome, {
    List<HoraDoDia> horarios = const [HoraDoDia(8, 0)],
    String? dosagem = '50 mg',
    String? motivo = 'pressao',
    DateTime? inicio,
    DateTime? fim,
  }) async {
    final int id = await repositorio.inserir(
      MedicamentosCompanion.insert(
        nome: nome,
        horarios: horarios,
        diasSemana: const {1, 2, 3, 4, 5, 6, 7},
        dosagem: Value(dosagem),
        quantidadePorDose: const Value(1),
        forma: const Value('comprimido'),
        motivo: Value(motivo),
        dataInicio: Value(
          inicio ?? DateTime.now().subtract(const Duration(days: 30)),
        ),
        dataFim: Value(fim),
      ),
    );
    return (await repositorio.porId(id))!;
  }

  Widget app(Widget tela, {double escala = 1}) => ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(preferencias),
      repositorioProvider.overrideWithValue(repositorio),
      notificacoesProvider.overrideWithValue(notificacoes),
      catalogoProvider.overrideWith((ref) => catalogoReal),
    ],
    child: Consumer(
      builder: (context, ref, _) => MaterialApp(
        navigatorKey: navegador,
        theme: construirTema(ref.watch(preferenciasProvider).tema),
        locale: const Locale('pt', 'BR'),
        supportedLocales: const [Locale('pt', 'BR')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(escala)),
          child: child!,
        ),
        home: tela,
      ),
    ),
  );
}

extension Tela on WidgetTester {
  void definirTela(Size tamanho, {double topo = 0, double botoes = 0}) {
    view.physicalSize = tamanho;
    view.devicePixelRatio = 1;
    final FakeViewPadding margens = FakeViewPadding(top: topo, bottom: botoes);
    view.padding = margens;
    view.viewPadding = margens;
    addTearDown(view.reset);
  }

  Future<void> assentar() async {
    for (int i = 0; i < 12; i++) {
      await pump(const Duration(milliseconds: 60));
    }
  }
}

Future<void> carregarFontes() async {
  final String raiz = Platform.environment['FLUTTER_ROOT'] ?? '';
  final String pasta = '$raiz/bin/cache/artifacts/material_fonts';
  if (!Directory(pasta).existsSync()) return;
  Future<void> carregar(String familia, List<String> arquivos) async {
    final FontLoader fonte = FontLoader(familia);
    for (final arquivo in arquivos) {
      final Uint8List bytes = File(arquivo).readAsBytesSync();
      fonte.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await fonte.load();
  }

  await carregar('Roboto', [
    '$pasta/Roboto-Regular.ttf',
    '$pasta/Roboto-Medium.ttf',
    '$pasta/Roboto-Bold.ttf',
  ]);
  await carregar('MaterialIcons', ['$pasta/MaterialIcons-Regular.otf']);
  await carregar('GreatVibes', ['assets/fonts/GreatVibes-Regular.ttf']);
}
