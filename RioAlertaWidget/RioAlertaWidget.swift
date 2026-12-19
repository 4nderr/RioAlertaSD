import WidgetKit
import SwiftUI

struct EntradaRiesgo: TimelineEntry {
    let date: Date
    let indice: Int
    let probFuerte: Double
    let acumulado72h: Double
    let sinDatos: Bool

    var nivel: String {
        if sinDatos { return "Sin datos" }
        return indice >= 75 ? "Extremo" : indice >= 50 ? "Alto" : indice >= 25 ? "Moderado" : "Bajo"
    }

    var color: Color {
        if sinDatos { return .gray }
        return indice >= 75 ? .red : indice >= 50 ? .orange : indice >= 25 ? Color(red: 0.85, green: 0.55, blue: 0) : .green
    }

    var consejo: String {
        switch nivel {
        case "Extremo": "Evacúa si vives junto al río."
        case "Alto": "Prepárate para evacuar."
        case "Moderado": "Evita quebradas y calles con agua."
        case "Sin datos": "Abre la app con internet."
        default: "Sin amenaza inmediata."
        }
    }

    static func puntosAcumulado(_ mm: Double) -> Double {
        let tramos: [(Double, Double, Double, Double)] = [(0, 27.8, 0, 5), (27.8, 48.5, 5, 12), (48.5, 65.9, 12, 18), (65.9, 108.8, 18, 25)]
        for (d, h, p0, p1) in tramos where mm < h { return p0 + (p1 - p0) * (mm - d) / (h - d) }
        return 25
    }

    static func calcular(probFuerte: Double, probExtrema: Double, acumulado72h: Double) -> EntradaRiesgo {
        let total = 45 * (0.65 * probFuerte + 0.35 * probExtrema) + puntosAcumulado(acumulado72h) + 6
        return EntradaRiesgo(date: .now, indice: min(100, Int(total.rounded())), probFuerte: probFuerte, acumulado72h: acumulado72h, sinDatos: false)
    }

    static let ejemplo = EntradaRiesgo(date: .now, indice: 0, probFuerte: 0, acumulado72h: 0, sinDatos: true)
}

struct Proveedor: TimelineProvider {
    func placeholder(in context: Context) -> EntradaRiesgo { .ejemplo }

    func getSnapshot(in context: Context, completion: @escaping (EntradaRiesgo) -> Void) {
        Task { completion(await Proveedor.calcular() ?? .ejemplo) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<EntradaRiesgo>) -> Void) {
        Task {
            let entrada = await Proveedor.calcular() ?? .ejemplo
            completion(Timeline(entries: [entrada], policy: .after(.now.addingTimeInterval(1800))))
        }
    }

    private static func horario(_ texto: String) async -> [String: Any]? {
        guard let (data, _) = try? await URLSession.shared.data(from: URL(string: texto)!),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return json["hourly"] as? [String: Any]
    }

    private static func fechas(_ h: [String: Any]) -> [Date] {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd'T'HH:mm"
        f.timeZone = TimeZone(identifier: "America/Guayaquil")
        return (h["time"] as? [String] ?? []).map { f.date(from: $0) ?? .distantPast }
    }

    private static func serie(_ h: [String: Any], _ clave: String) -> [Double] {
        (h[clave] as? [Any] ?? []).map { ($0 as? Double) ?? 0 }
    }

    static func calcular() async -> EntradaRiesgo? {
        let base = "latitude=-0.2532&longitude=-79.1719&timezone=America%2FGuayaquil"
        guard let e = await horario("https://ensemble-api.open-meteo.com/v1/ensemble?\(base)&hourly=precipitation&models=ecmwf_ifs025&forecast_days=3"),
              let m = await horario("https://api.open-meteo.com/v1/forecast?\(base)&hourly=precipitation&past_days=3&forecast_days=1") else { return nil }
        let ahora = Date.now.addingTimeInterval(-3600)
        let te = fechas(e)
        let proximas = te.indices.filter { te[$0] >= ahora && te[$0] < ahora.addingTimeInterval(86400) }
        let miembros = e.keys.filter { $0.hasPrefix("precipitation") }.map { serie(e, $0) }
        guard !miembros.isEmpty, !proximas.isEmpty else { return nil }
        let totales = miembros.map { s in proximas.reduce(0.0) { $0 + (s.indices.contains($1) ? s[$1] : 0) } }
        let n = Double(totales.count)
        let tm = fechas(m)
        let lluvia = serie(m, "precipitation")
        let acumulado = tm.indices.filter { tm[$0] < ahora && tm[$0] >= ahora.addingTimeInterval(-72 * 3600) }
            .reduce(0.0) { $0 + (lluvia.indices.contains($1) ? lluvia[$1] : 0) }
        return .calcular(probFuerte: Double(totales.filter { $0 >= 24.5 }.count) / n,
                         probExtrema: Double(totales.filter { $0 >= 52.3 }.count) / n,
                         acumulado72h: acumulado)
    }
}

struct VistaWidget: View {
    @Environment(\.widgetFamily) private var familia
    let entrada: EntradaRiesgo

    var body: some View {
        switch familia {
        case .accessoryCircular:
            Gauge(value: Double(entrada.indice), in: 0...100) {
                Image(systemName: "drop.fill")
            } currentValueLabel: {
                Text("\(entrada.indice)")
            }
            .gaugeStyle(.accessoryCircular)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Label("Río Alerta", systemImage: "drop.triangle.fill").font(.caption2.weight(.bold))
                Text("Riesgo \(entrada.nivel) · \(entrada.indice)").font(.headline)
                Text("Lluvia fuerte: \(Int(entrada.probFuerte * 100))%").font(.caption2)
            }
        case .accessoryInline:
            Text("💧 Riesgo \(entrada.nivel) · \(entrada.indice)")
        case .systemMedium:
            HStack(spacing: 16) {
                anillo.frame(width: 110, height: 110)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Santo Domingo").font(.caption.weight(.semibold)).opacity(0.85)
                    Text("Riesgo \(entrada.nivel)").font(.title3.weight(.heavy))
                    Text(entrada.consejo).font(.caption).opacity(0.9)
                    Text(String(format: "🌧 %.0f%% lluvia fuerte · %.0f mm en 3 días", entrada.probFuerte * 100, entrada.acumulado72h)).font(.caption2.weight(.semibold))
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(.white)
        default:
            VStack(spacing: 6) {
                anillo.frame(width: 88, height: 88)
                Text(String(format: "%.0f%% lluvia fuerte", entrada.probFuerte * 100)).font(.caption2.weight(.semibold))
            }
            .foregroundStyle(.white)
        }
    }

    private var anillo: some View {
        ZStack {
            Circle().stroke(.white.opacity(0.3), lineWidth: 9)
            Circle()
                .trim(from: 0, to: CGFloat(entrada.indice) / 100)
                .stroke(.white, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: -2) {
                Text("\(entrada.indice)").font(.system(size: 30, weight: .black, design: .rounded))
                Text(entrada.nivel.uppercased()).font(.system(size: 9, weight: .heavy))
            }
        }
    }
}

struct RioAlertaWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "RioAlertaWidget", provider: Proveedor()) { entrada in
            VistaWidget(entrada: entrada)
                .containerBackground(for: .widget) {
                    LinearGradient(colors: [entrada.color, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing)
                }
        }
        .configurationDisplayName("Riesgo de inundación")
        .description("Riesgo por lluvia en Santo Domingo con el ensemble ECMWF (Open-Meteo). Se actualiza cada 30 minutos.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

@main
struct RioAlertaWidgetBundle: WidgetBundle {
    var body: some Widget {
        RioAlertaWidget()
    }
}
