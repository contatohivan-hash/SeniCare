import Flutter
import UIKit
import UserNotifications
import flutter_local_notifications
import workmanager_apple

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private static let tarefaDeSincronizacao = "senicare.sincronizar_alarmes"
  private static let intervaloDaSincronizacao = NSNumber(value: 6 * 60 * 60)
  private static let tempoParaGravarResposta: TimeInterval = 15

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    FlutterLocalNotificationsPlugin.setPluginRegistrantCallback { registro in
      AppDelegate.registrarEmSegundoPlano(registro)
    }
    WorkmanagerPlugin.setPluginRegistrantCallback { registro in
      AppDelegate.registrarEmSegundoPlano(registro)
    }
    WorkmanagerPlugin.registerPeriodicTask(
      withIdentifier: Self.tarefaDeSincronizacao,
      earliestBeginInSeconds: Self.intervaloDaSincronizacao
    )
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    PonteDoAlarme.registrar(em: engineBridge.pluginRegistry, comInterface: true)
  }

  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    manterAcordado()
    super.userNotificationCenter(
      center, didReceive: response, withCompletionHandler: completionHandler)
  }

  private func manterAcordado() {
    let aplicativo = UIApplication.shared
    var tarefa = UIBackgroundTaskIdentifier.invalid
    let encerrar = {
      guard tarefa != .invalid else { return }
      aplicativo.endBackgroundTask(tarefa)
      tarefa = .invalid
    }
    tarefa = aplicativo.beginBackgroundTask(expirationHandler: encerrar)
    DispatchQueue.main.asyncAfter(
      deadline: .now() + Self.tempoParaGravarResposta, execute: encerrar)
  }

  private static func registrarEmSegundoPlano(_ registro: FlutterPluginRegistry) {
    GeneratedPluginRegistrant.register(with: registro)
    PonteDoAlarme.registrar(em: registro, comInterface: false)
  }
}
