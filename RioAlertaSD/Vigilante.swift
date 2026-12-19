import Foundation
import CoreLocation
import UserNotifications

final class Vigilante {
    static let compartido = Vigilante()

    private var zonasDentro: Set<String> = []
    private var socavonesAvisados: Set<UUID> = []
    static let radioSocavon: Double = 200

    func revisar(punto: CLLocationCoordinate2D, almacen: Almacen, entradas: EntradasLluvia?, simulada: Bool) {
        let etiqueta = simulada ? " · ubicación simulada" : ""

        let zonasAhora = almacen.zonas.filter { $0.contiene(punto) }
        for z in zonasAhora where !zonasDentro.contains(z.id) {
            let eval = EvaluacionRiesgo.evaluar(entradas: entradas, zona: z,
                                                reportesCercanos: almacen.reportesCercanos(a: punto).count)
            let peligrosa = z.riesgoBase >= 70 || eval.nivel == .alto || eval.nivel == .extremo
            guard peligrosa else { continue }
            let rojo = eval.nivel == .extremo || eval.nivel == .alto
            enviar(titulo: rojo ? "🔴 Entraste a una zona de riesgo \(eval.nivel.rawValue.uppercased())" : "🟠 Entraste a una zona de riesgo de inundación",
                   subtitulo: "\(z.nombre)\(etiqueta)",
                   cuerpo: "Índice \(eval.indice)/100. \(eval.nivel.consejo)")
        }
        zonasDentro = Set(zonasAhora.map(\.id))

        let cercanos = almacen.reportesActivos
            .filter { $0.tipo == .socavon || $0.tipo == .deslizamiento }
            .map { ($0, Geo.distancia($0.coordenada, punto)) }
            .filter { $0.1 <= Self.radioSocavon }
            .sorted { $0.1 < $1.1 }
        for (r, d) in cercanos where !socavonesAvisados.contains(r.id) {
            enviar(titulo: "⚠️ \(r.tipo.rawValue) a \(Int(d)) m de ti",
                   subtitulo: "\(r.titulo)\(etiqueta)",
                   cuerpo: "Reportado hace \(r.diasSinAtender) días y sin atender. Evita la zona, sobre todo si llueve o vas en vehículo.")
            socavonesAvisados.insert(r.id)
        }
        socavonesAvisados.formIntersection(Set(cercanos.map(\.0.id)))
    }

    func reiniciar() {
        zonasDentro = []
        socavonesAvisados = []
    }

    private func enviar(titulo: String, subtitulo: String, cuerpo: String) {
        let c = UNMutableNotificationContent()
        c.title = titulo
        c.subtitle = subtitulo
        c.body = cuerpo
        c.sound = .defaultCritical
        c.interruptionLevel = .timeSensitive
        let s = UNNotificationRequest(identifier: UUID().uuidString, content: c,
                                      trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false))
        UNUserNotificationCenter.current().add(s)
    }
}
