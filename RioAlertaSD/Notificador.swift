import Foundation
import UserNotifications

final class Notificador: NSObject, UNUserNotificationCenterDelegate {
    static let compartido = Notificador()

    private var ultimoNivel: NivelRiesgo?

    func configurar() {
        let centro = UNUserNotificationCenter.current()
        centro.delegate = self
        centro.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    func avisar(nivel: NivelRiesgo, indice: Int, simulado: Bool) {
        defer { ultimoNivel = nivel }
        guard nivel == .alto || nivel == .extremo, nivel != ultimoNivel else { return }
        let contenido = UNMutableNotificationContent()
        contenido.title = nivel == .extremo ? "🔴 Riesgo EXTREMO de inundación" : "🟠 Riesgo ALTO de inundación"
        contenido.subtitle = "Índice \(indice)/100\(simulado ? " · simulación" : "")"
        contenido.body = nivel.consejo
        contenido.sound = .defaultCritical
        contenido.interruptionLevel = .timeSensitive
        let solicitud = UNNotificationRequest(identifier: UUID().uuidString, content: contenido,
                                              trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false))
        UNUserNotificationCenter.current().add(solicitud)
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound, .list])
    }
}
