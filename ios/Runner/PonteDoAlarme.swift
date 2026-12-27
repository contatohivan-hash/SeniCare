import Flutter
import UIKit
import UserNotifications

final class PonteDoAlarme {
  private static let nomeDoCanal = "senicare/overlay_alarm"
  private static var canalDaInterface: FlutterMethodChannel?
  private static var interfacePronta = false
  private static var aberturaPendente: [String: Any]?

  static func registrar(em registro: FlutterPluginRegistry, comInterface: Bool) {
    guard let mensageiro = registro.registrar(forPlugin: "PonteDoAlarme")?.messenger() else {
      return
    }
    let canal = FlutterMethodChannel(name: nomeDoCanal, binaryMessenger: mensageiro)
    canal.setMethodCallHandler(tratar)
    if comInterface {
      canalDaInterface = canal
      interfacePronta = false
    }
  }

  static func abrirAlarme(_ dados: [String: Any]) {
    guard interfacePronta, let canal = canalDaInterface else {
      aberturaPendente = dados
      return
    }
    canal.invokeMethod("onOverlayAlarm", arguments: dados)
  }

  private static func tratar(_ chamada: FlutterMethodCall, _ resultado: @escaping FlutterResult) {
    let argumentos = chamada.arguments as? [String: Any] ?? [:]
    switch chamada.method {
    case "consumePendingLaunch":
      resultado(aberturaPendente)
      aberturaPendente = nil
    case "interfacePronta":
      interfacePronta = true
      resultado(nil)
      if let dados = aberturaPendente {
        aberturaPendente = nil
        abrirAlarme(dados)
      }
    case "hasOverlayPermission":
      resultado(AlarmeDoIphone.autorizado)
    case "pedirPermissaoDeAlarme":
      Task { @MainActor in resultado(await AlarmeDoIphone.pedirPermissao()) }
    case "scheduleOverlayAlarm":
      Task { @MainActor in resultado(await AlarmeDoIphone.agendar(argumentos)) }
    case "cancelOverlayAlarm":
      if let id = argumentos["notificationId"] as? Int { AlarmeDoIphone.cancelar(id) }
      resultado(nil)
    case "manterAlarmes":
      AlarmeDoIphone.manter(Set(argumentos["ids"] as? [Int] ?? []))
      resultado(nil)
    case "getAlarmHealth":
      UNUserNotificationCenter.current().getNotificationSettings { ajustes in
        let permitidas = [.authorized, .provisional].contains(ajustes.authorizationStatus)
        DispatchQueue.main.async {
          resultado([
            "notifications": permitidas,
            "fullScreen": !AlarmeDoIphone.disponivel || AlarmeDoIphone.autorizado,
            "alarmeNativo": AlarmeDoIphone.disponivel,
          ])
        }
      }
    case "openPermissionSettings":
      Task { @MainActor in
        let pedeAlarme = argumentos["kind"] as? String == "fullScreen"
        let concedida = pedeAlarme ? await AlarmeDoIphone.pedirPermissao() : false
        if !concedida { abrirAjustes() }
        resultado(nil)
      }
    default:
      resultado(FlutterMethodNotImplemented)
    }
  }

  @MainActor
  private static func abrirAjustes() {
    guard let destino = URL(string: UIApplication.openSettingsURLString) else { return }
    UIApplication.shared.open(destino)
  }
}
