import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:senicare/core/preferencias.dart';
import 'package:senicare/data/database.dart';
import 'package:senicare/data/repositorio.dart';
import 'package:senicare/domain/medicamento.dart';
import 'package:senicare/features/app.dart';
import 'package:senicare/main.dart' as app;
import 'package:senicare/services/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<int> _cadastrar(
  String nome,
  String dosagem,
  String motivo,
  List<HoraDoDia> horarios,
) => Repositorio.instance.inserir(
  MedicamentosCompanion.insert(
    nome: nome,
    horarios: horarios,
    diasSemana: const {1, 2, 3, 4, 5, 6, 7},
    dosagem: Value(dosagem),
    quantidadePorDose: const Value(1),
    forma: const Value('comprimido'),
    motivo: Value(motivo),
    dataInicio: Value(DateTime.now().subtract(const Duration(days: 5))),
  ),
);

Finder _semantica(String rotulo) => find.byWidgetPredicate(
  (w) => w is Semantics && w.properties.label == rotulo,
);

void main() {
  final IntegrationTestWidgetsFlutterBinding ligacao =
      IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  ligacao.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('percorre as telas do aplicativo', (t) async {
    Future<void> assentar([int segundos = 2]) =>
        t.pump(Duration(seconds: segundos));
    Future<void> aba(String nome) async {
      await t.tap(find.text(nome).last);
      await assentar();
    }

    await const Preferencias(
      viuApresentacao: true,
    ).salvar(await SharedPreferences.getInstance());
    final int losartana = await _cadastrar('Losartana', '50 mg', 'pressao', [
      const HoraDoDia(8, 0),
      const HoraDoDia(20, 0),
    ]);
    await _cadastrar('Glifage XR', '500 mg', 'diabetes', [
      const HoraDoDia(12, 0),
    ]);

    final bool? permitido = await FlutterLocalNotificationsPlugin()
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, sound: true, provisional: true);
    expect(permitido, isTrue);

    await app.main();
    await assentar(6);
    expect(find.text('Losartana'), findsWidgets);

    await NotificationService().sincronizarAlarmes();
    final int pendentes =
        (await FlutterLocalNotificationsPlugin().pendingNotificationRequests())
            .length;
    debugPrint('Avisos agendados: $pendentes');
    expect(pendentes, inInclusiveRange(1, 64));

    for (final TemaApp tema in TemaApp.values) {
      await aba('Ajustes');
      await t.tap(_semantica('Tema ${tema.rotulo}'));
      await assentar();
      await ligacao.takeScreenshot('${tema.name}_ajustes');
      await aba('Início');
      await ligacao.takeScreenshot('${tema.name}_inicio');
      expect(t.takeException(), isNull);
    }

    await aba('Histórico');
    await ligacao.takeScreenshot('historico');
    await aba('Remédios');
    await ligacao.takeScreenshot('remedios');
    await t.tap(find.text('Adicionar remédio'));
    await assentar();
    await ligacao.takeScreenshot('cadastro');
    await navegadorRaiz.currentState!.maybePop();
    await assentar();

    NotificationService().alarmePendente.value = AlarmLaunchInfo(
      medicamentoId: losartana,
      notificationId: 1,
      horarioDose: DateTime.now(),
    );
    await assentar(3);
    await ligacao.takeScreenshot('alarme');
    await t.tap(find.text('Tomei'));
    await assentar(4);
    expect(find.text('Tomei'), findsNothing);
    expect(t.takeException(), isNull);
  });
}
