import Foundation
import SwiftUI
import Observation

enum Umbrales {
    static let normal24 = 8.3
    static let fuerte24 = 24.5
    static let extremo24 = 52.3
    static let p75_72 = 27.8
    static let p90_72 = 48.5
    static let p95_72 = 65.9
    static let p99_72 = 108.8
    static let fuente = "Percentiles de lluvia diaria ERA5 (Copernicus/ECMWF) en Santo Domingo, 2000–2025."
}

struct LluviaHora: Identifiable, Codable {
    var id: Date { hora }
    let hora: Date
    let mediana: Double
}

struct LluviaModelo: Identifiable, Codable {
    var id: String { nombre }
    let nombre: String
    let milimetros: Double
}

struct Pronostico: Codable {
    let horas: [LluviaHora]
    let mediana24h: Double
    let minimo24h: Double
    let maximo24h: Double
    let probFuerte: Double
    let probExtrema: Double
    let escenarios: Int
    let modelos: [LluviaModelo]
    let acumulado72h: Double
    let actualizado: Date
}

struct EntradasLluvia {
    let probFuerte: Double
    let probExtrema: Double
    let acumulado72h: Double
    let simulada: Bool
}

@Observable
final class ServicioClima {
    var pronostico: Pronostico?
    var cargando = false
    var error: String?
    var simulacion: Double?

    private let latLon = "latitude=-0.2532&longitude=-79.1719"
    private let zona = "timezone=America%2FGuayaquil"

    init() {
        if let data = UserDefaults.standard.data(forKey: "pronostico"),
           let guardado = try? JSONDecoder().decode(Pronostico.self, from: data) {
            pronostico = guardado
        }
    }

    var desactualizado: Bool {
        guard let p = pronostico else { return false }
        return Date.now.timeIntervalSince(p.actualizado) > 3 * 3600
    }

    var entradas: EntradasLluvia? {
        if let mm = simulacion {
            return EntradasLluvia(probFuerte: ServicioClima.rampa(mm, Umbrales.normal24, Umbrales.fuerte24),
                                  probExtrema: ServicioClima.rampa(mm, Umbrales.fuerte24, Umbrales.extremo24),
                                  acumulado72h: (pronostico?.acumulado72h ?? 0) + mm, simulada: true)
        }
        guard let p = pronostico else { return nil }
        return EntradasLluvia(probFuerte: p.probFuerte, probExtrema: p.probExtrema, acumulado72h: p.acumulado72h, simulada: false)
    }

    static func rampa(_ x: Double, _ desde: Double, _ hasta: Double) -> Double {
        min(1, max(0, (x - desde) / (hasta - desde)))
    }

    @MainActor
    func cargar() async {
        cargando = true
        defer { cargando = false }
        do {
            async let ensemble = descargar("https://ensemble-api.open-meteo.com/v1/ensemble?\(latLon)&hourly=precipitation&models=ecmwf_ifs025&forecast_days=3&\(zona)")
            async let modelos = descargar("https://api.open-meteo.com/v1/forecast?\(latLon)&hourly=precipitation&models=best_match,ecmwf_ifs025,gfs_seamless,icon_seamless&past_days=3&forecast_days=2&\(zona)")
            let nuevo = try ServicioClima.construir(ensemble: try await ensemble, modelos: try await modelos)
            pronostico = nuevo
            error = nil
            if let data = try? JSONEncoder().encode(nuevo) {
                UserDefaults.standard.set(data, forKey: "pronostico")
            }
        } catch {
            self.error = pronostico == nil ? "Sin conexión y sin datos guardados." : "Sin conexión: se muestran los últimos datos reales descargados."
        }
    }

    private func descargar(_ texto: String) async throws -> [String: Any] {
        let (data, respuesta) = try await URLSession.shared.data(from: URL(string: texto)!)
        guard (respuesta as? HTTPURLResponse)?.statusCode == 200,
              let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let horario = json["hourly"] as? [String: Any] else { throw URLError(.badServerResponse) }
        return horario
    }

    private static func fechas(_ horario: [String: Any]) -> [Date] {
        let formato = DateFormatter()
        formato.dateFormat = "yyyy-MM-dd'T'HH:mm"
        formato.timeZone = TimeZone(identifier: "America/Guayaquil")
        return (horario["time"] as? [String] ?? []).map { formato.date(from: $0) ?? .distantPast }
    }

    private static func serie(_ horario: [String: Any], _ clave: String) -> [Double]? {
        (horario[clave] as? [Any])?.map { ($0 as? Double) ?? Double(($0 as? Int) ?? 0) }
    }

    private static func percentil(_ valores: [Double], _ p: Double) -> Double {
        let a = valores.sorted()
        guard !a.isEmpty else { return 0 }
        let i = Double(a.count - 1) * p
        let f = Int(i)
        return a[f] + (a[min(f + 1, a.count - 1)] - a[f]) * (i - Double(f))
    }

    static func construir(ensemble: [String: Any], modelos: [String: Any]) throws -> Pronostico {
        let ahora = Date.now.addingTimeInterval(-3600)
        let limite = ahora.addingTimeInterval(24 * 3600)

        let tiemposE = fechas(ensemble)
        let proximas = tiemposE.indices.filter { tiemposE[$0] >= ahora && tiemposE[$0] < limite }
        let claves = ensemble.keys.filter { $0.hasPrefix("precipitation") }.sorted()
        let miembros = claves.compactMap { serie(ensemble, $0) }
        guard !miembros.isEmpty, !proximas.isEmpty else { throw URLError(.cannotParseResponse) }

        let totales = miembros.map { m in proximas.reduce(0.0) { $0 + (m.indices.contains($1) ? m[$1] : 0) } }
        let horas = proximas.map { i in
            LluviaHora(hora: tiemposE[i], mediana: percentil(miembros.compactMap { $0.indices.contains(i) ? $0[i] : nil }, 0.5))
        }
        let n = Double(totales.count)

        let tiemposM = fechas(modelos)
        let futuro = tiemposM.indices.filter { tiemposM[$0] >= ahora && tiemposM[$0] < limite }
        let pasado = tiemposM.indices.filter { tiemposM[$0] < ahora && tiemposM[$0] >= ahora.addingTimeInterval(-72 * 3600) }
        let nombres = [("ecmwf_ifs025", "ECMWF"), ("gfs_seamless", "GFS (EE. UU.)"), ("icon_seamless", "ICON (Alemania)")]
        let porModelo = nombres.compactMap { clave, nombre -> LluviaModelo? in
            guard let s = serie(modelos, "precipitation_\(clave)") else { return nil }
            return LluviaModelo(nombre: nombre, milimetros: futuro.reduce(0) { $0 + (s.indices.contains($1) ? s[$1] : 0) })
        }
        let base = serie(modelos, "precipitation_best_match") ?? serie(modelos, "precipitation") ?? []
        let acumulado = pasado.reduce(0.0) { $0 + (base.indices.contains($1) ? base[$1] : 0) }

        return Pronostico(horas: horas,
                          mediana24h: percentil(totales, 0.5),
                          minimo24h: percentil(totales, 0.1),
                          maximo24h: percentil(totales, 0.9),
                          probFuerte: Double(totales.filter { $0 >= Umbrales.fuerte24 }.count) / n,
                          probExtrema: Double(totales.filter { $0 >= Umbrales.extremo24 }.count) / n,
                          escenarios: totales.count,
                          modelos: porModelo,
                          acumulado72h: acumulado,
                          actualizado: .now)
    }
}

enum NivelRiesgo: String {
    case bajo = "Bajo"
    case moderado = "Moderado"
    case alto = "Alto"
    case extremo = "Extremo"
    case sinDatos = "Sin datos"

    var color: Color {
        switch self {
        case .bajo: .green
        case .moderado: Color(red: 0.85, green: 0.55, blue: 0.0)
        case .alto: .orange
        case .extremo: .red
        case .sinDatos: .gray
        }
    }

    var consejo: String {
        switch self {
        case .bajo: "Sin amenaza inmediata. Revisa tu mochila de emergencia."
        case .moderado: "Evita cruzar quebradas y calles con agua. Mantente informado."
        case .alto: "Prepárate para evacuar si vives junto a un río o quebrada."
        case .extremo: "Evacúa ahora si vives junto al río o en zona baja. Llama al 911 si estás en peligro."
        case .sinDatos: "No hay datos de lluvia. Conéctate a internet y revisa las alertas del INAMHI."
        }
    }
}

struct Factor: Identifiable {
    let id = UUID()
    let nombre: String
    let detalle: String
    let puntos: Int
    let maximo: Int
}

struct EvaluacionRiesgo {
    let indice: Int
    let nivel: NivelRiesgo
    let factores: [Factor]

    static func puntosAcumulado(_ mm: Double) -> Int {
        let tramos: [(Double, Double, Double, Double)] = [
            (0, Umbrales.p75_72, 0, 5),
            (Umbrales.p75_72, Umbrales.p90_72, 5, 12),
            (Umbrales.p90_72, Umbrales.p95_72, 12, 18),
            (Umbrales.p95_72, Umbrales.p99_72, 18, 25)
        ]
        for (desde, hasta, p0, p1) in tramos where mm < hasta {
            return Int((p0 + (p1 - p0) * (mm - desde) / (hasta - desde)).rounded())
        }
        return 25
    }

    static func describirAcumulado(_ mm: Double) -> String {
        let nivel = mm >= Umbrales.p99_72 ? "más que el 99% de los periodos desde 2000"
            : mm >= Umbrales.p95_72 ? "más que el 95% de los periodos desde 2000"
            : mm >= Umbrales.p90_72 ? "más que el 90% de los periodos desde 2000"
            : mm >= Umbrales.p75_72 ? "por encima de lo normal"
            : "dentro de lo normal"
        return String(format: "%.0f mm en 3 días: %@", mm, nivel)
    }

    static func evaluar(entradas: EntradasLluvia?, zona: ZonaRiesgo?, reportesCercanos: Int) -> EvaluacionRiesgo {
        let reportes = min(15, reportesCercanos * 5)
        let base = Int((Double(zona?.riesgoBase ?? 20) * 0.15).rounded())
        let factorZona = Factor(nombre: "Zona donde estás (referencial)", detalle: zona?.nombre ?? "Fuera de zonas mapeadas", puntos: base, maximo: 15)
        let factorReportes = Factor(nombre: "Reportes cerca (1,5 km)", detalle: reportesCercanos == 1 ? "1 incidente sin atender" : "\(reportesCercanos) incidentes sin atender", puntos: reportes, maximo: 15)

        guard let e = entradas else {
            return EvaluacionRiesgo(indice: base + reportes, nivel: .sinDatos, factores: [
                Factor(nombre: "Pronóstico de lluvia", detalle: "Sin datos", puntos: 0, maximo: 45),
                Factor(nombre: "Lluvia acumulada 72 h", detalle: "Sin datos", puntos: 0, maximo: 25),
                factorZona, factorReportes
            ])
        }

        let pronostico = Int((45 * (0.65 * e.probFuerte + 0.35 * e.probExtrema)).rounded())
        let acumulado = puntosAcumulado(e.acumulado72h)
        let indice = min(100, pronostico + acumulado + base + reportes)
        let nivel: NivelRiesgo = indice >= 75 ? .extremo : indice >= 50 ? .alto : indice >= 25 ? .moderado : .bajo
        let detalleProno = e.simulada
            ? "Simulación"
            : "\(Int((e.probFuerte * 100).rounded()))% de probabilidad de lluvia fuerte (≥25 mm)"
        return EvaluacionRiesgo(indice: indice, nivel: nivel, factores: [
            Factor(nombre: "Pronóstico próximas 24 h", detalle: detalleProno, puntos: pronostico, maximo: 45),
            Factor(nombre: "Lluvia acumulada 72 h", detalle: describirAcumulado(e.acumulado72h), puntos: acumulado, maximo: 25),
            factorZona, factorReportes
        ])
    }
}
