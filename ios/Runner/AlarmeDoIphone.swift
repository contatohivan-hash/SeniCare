import ActivityKit
import AlarmKit
import AppIntents
import SwiftUI

enum AlarmeDoIphone {
  private static let primeiroIdDeOcorrencia = 1_000_000_000

  static var disponivel: Bool {
    if #available(iOS 26.0, *) { return true }
    return false
  }

  static var autorizado: Bool {
    guard #available(iOS 26.0, *) else { return false }
    return AlarmManager.shared.authorizationState == .authorized
  }

  @MainActor
  static func pedirPermissao() async -> Bool {
    guard #available(iOS 26.0, *) else { return false }
    let estado = try? await AlarmManager.shared.requestAuthorization()
    return estado == .authorized
  }

  @MainActor
  static func agendar(_ dados: [String: Any]) async -> Bool {
    guard #available(iOS 26.0, *), autorizado,
      let id = dados["notificationId"] as? Int,
      let medId = dados["medId"] as? Int,
      let instante = dados["triggerAtMillis"] as? Int
    else { return false }
    let uuid = identificador(id)
    if let atuais = try? AlarmManager.shared.alarms, atuais.contains(where: { $0.id == uuid }) {
      return true
    }
    let titulo = dados["titulo"] as? String ?? "Hora do remédio"
    let atributos = AlarmAttributes<DadosDoAlarme>(
      presentation: AlarmPresentation(alert: alerta("\(titulo)")),
      metadata: DadosDoAlarme(),
      tintColor: Color(red: 0.08, green: 0.4, blue: 0.75)
    )
    let configuracao = AlarmManager.AlarmConfiguration<DadosDoAlarme>.alarm(
      schedule: .fixed(Date(timeIntervalSince1970: Double(instante) / 1000)),
      attributes: atributos,
      stopIntent: nil,
      secondaryIntent: AbrirAlarmeIntent(
        medId: medId, notificationId: id, dose: dados["doseMillis"] as? Int ?? 0),
      sound: .default
    )
    do {
      _ = try await AlarmManager.shared.schedule(id: uuid, configuration: configuracao)
      return true
    } catch {
      return false
    }
  }

  static func cancelar(_ id: Int) {
    guard #available(iOS 26.0, *) else { return }
    encerrar(identificador(id))
  }

  static func manter(_ ids: Set<Int>) {
    guard #available(iOS 26.0, *), let atuais = try? AlarmManager.shared.alarms else { return }
    let mantidos = Set(ids.map(identificador))
    let limite = identificador(primeiroIdDeOcorrencia).uuidString
    for alarme in atuais
    where alarme.state != .alerting && alarme.id.uuidString >= limite
      && !mantidos.contains(alarme.id)
    {
      encerrar(alarme.id)
    }
  }

  static func identificador(_ id: Int) -> UUID {
    UUID(uuidString: String(format: "00000000-0000-4000-8000-%012lX", id))!
  }

  @available(iOS 26.0, *)
  private static func encerrar(_ id: UUID) {
    try? AlarmManager.shared.stop(id: id)
    try? AlarmManager.shared.cancel(id: id)
  }

  @available(iOS 26.0, *)
  private static func alerta(_ titulo: LocalizedStringResource) -> AlarmPresentation.Alert {
    let abrir = AlarmButton(text: "Abrir", textColor: .white, systemImageName: "pills.fill")
    if #available(iOS 26.1, *) {
      return AlarmPresentation.Alert(
        title: titulo, secondaryButton: abrir, secondaryButtonBehavior: .custom)
    }
    return AlarmPresentation.Alert(
      title: titulo,
      stopButton: AlarmButton(text: "Parar", textColor: .white, systemImageName: "stop.fill"),
      secondaryButton: abrir,
      secondaryButtonBehavior: .custom
    )
  }
}

@available(iOS 26.0, *)
nonisolated struct DadosDoAlarme: AlarmMetadata {}

@available(iOS 26.0, *)
struct AbrirAlarmeIntent: LiveActivityIntent {
  static var title: LocalizedStringResource = "Abrir o remédio"
  static var openAppWhenRun: Bool = true
  static var isDiscoverable: Bool = false

  @Parameter(title: "Remédio")
  var medId: Int

  @Parameter(title: "Aviso")
  var notificationId: Int

  @Parameter(title: "Dose")
  var dose: Int

  init() {}

  init(medId: Int, notificationId: Int, dose: Int) {
    self.medId = medId
    self.notificationId = notificationId
    self.dose = dose
  }

  @MainActor
  func perform() async throws -> some IntentResult {
    AlarmeDoIphone.cancelar(notificationId)
    var dados: [String: Any] = ["medId": medId, "notificationId": notificationId]
    if dose > 0 { dados["doseMillis"] = dose }
    PonteDoAlarme.abrirAlarme(dados)
    return .result()
  }
}
