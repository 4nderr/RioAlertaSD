import SwiftUI
import Charts

struct InicioView: View {
    @Environment(Almacen.self) private var almacen
    @State private var mostrarSimularUbicacion = false
    @Environment(ServicioClima.self) private var clima
    @Environment(Ubicacion.self) private var ubicacion

    private var evaluacion: EvaluacionRiesgo {
        let punto = ubicacion.efectiva
        return EvaluacionRiesgo.evaluar(entradas: clima.entradas,
                                        zona: almacen.zona(en: punto),
                                        reportesCercanos: almacen.reportesCercanos(a: punto).count)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if clima.simulacion != nil {
                        TarjetaSimulacion()
                    }
                    Semaforo(evaluacion: evaluacion, cargando: clima.cargando && clima.simulacion == nil)
                    EstadoNube()
                    if ubicacion.esSimulada {
                        Button { mostrarSimularUbicacion = true } label: {
                            Label("Ubicación simulada para la demo · toca para cambiarla", systemImage: "location.viewfinder")
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 12).padding(.vertical, 6)
                                .background(.indigo.opacity(0.12), in: Capsule())
                        }
                    } else if !ubicacion.estaEnSantoDomingo {
                        Label("Fuera de Santo Domingo: se usa el centro de la ciudad como referencia.", systemImage: "location.slash")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    TarjetaFactores(evaluacion: evaluacion)
                    if let aviso = clima.error {
                        Label(aviso, systemImage: "wifi.exclamationmark")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.orange)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .tarjeta()
                    }
                    if let p = clima.pronostico {
                        TarjetaLluvia(pronostico: p, desactualizado: clima.desactualizado)
                        TarjetaConfianza()
                    }
                    if let bus = almacen.casoBus {
                        NavigationLink(value: bus) {
                            TarjetaCaso(reporte: bus)
                        }
                        .buttonStyle(.plain)
                    }
                    TarjetaCriticos()
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Río Alerta SD")
            .refreshable {
                await clima.cargar()
                await almacen.sincronizar()
            }
            .onChange(of: evaluacion.nivel) { _, nuevo in
                Notificador.compartido.avisar(nivel: nuevo, indice: evaluacion.indice, simulado: clima.simulacion != nil)
            }
            .toolbar {
                Menu {
                    Button(ubicacion.esSimulada ? "Cambiar ubicación simulada" : "Simular mi ubicación", systemImage: "location.viewfinder") {
                        mostrarSimularUbicacion = true
                    }
                    Button(clima.simulacion == nil ? "Simular tormenta" : "Terminar simulación", systemImage: "cloud.bolt.rain.fill") {
                        withAnimation { clima.simulacion = clima.simulacion == nil ? 45 : nil }
                    }
                    Button("Actualizar pronóstico", systemImage: "arrow.clockwise") {
                        Task { await clima.cargar() }
                    }
                    Button("Restablecer datos de demo", systemImage: "arrow.uturn.backward", role: .destructive) {
                        almacen.restablecer()
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
            .navigationDestination(for: Reporte.self) { ReporteDetalleView(reporteID: $0.id) }
            .sheet(isPresented: $mostrarSimularUbicacion) { SimularUbicacionView() }
        }
    }
}

struct Semaforo: View {
    let evaluacion: EvaluacionRiesgo
    let cargando: Bool

    var body: some View {
        VStack(spacing: 12) {
            Text("Tu riesgo ahora")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white.opacity(0.9))
            ZStack {
                Circle().stroke(.white.opacity(0.25), lineWidth: 14)
                Circle()
                    .trim(from: 0, to: CGFloat(evaluacion.indice) / 100)
                    .stroke(.white, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 0) {
                    if cargando {
                        ProgressView().tint(.white)
                    } else {
                        Text("\(evaluacion.indice)")
                            .font(.system(size: 56, weight: .black, design: .rounded))
                            .contentTransition(.numericText())
                    }
                    Text(evaluacion.nivel.rawValue.uppercased())
                        .font(.headline.weight(.heavy))
                }
                .foregroundStyle(.white)
            }
            .frame(width: 160, height: 160)
            Text(evaluacion.nivel.consejo)
                .font(.callout.weight(.medium))
                .multilineTextAlignment(.center)
                .foregroundStyle(.white)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(colors: [evaluacion.nivel.color, evaluacion.nivel.color.opacity(0.7), .indigo],
                           startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 24)
        )
        .animation(.easeInOut, value: evaluacion.indice)
    }
}

struct TarjetaSimulacion: View {
    @Environment(ServicioClima.self) private var clima

    var body: some View {
        @Bindable var clima = clima
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("MODO SIMULACIÓN", systemImage: "cloud.bolt.rain.fill")
                    .font(.caption.weight(.heavy))
                Spacer()
                Button("Terminar") { withAnimation { clima.simulacion = nil } }
                    .font(.caption.weight(.bold))
            }
            HStack {
                Text("Lluvia de las próximas 24 h")
                Spacer()
                Text(String(format: "%.0f mm", clima.simulacion ?? 0))
                    .font(.title3.weight(.black).monospacedDigit())
            }
            Slider(value: Binding(get: { clima.simulacion ?? 0 }, set: { clima.simulacion = $0 }), in: 0...80, step: 1)
                .tint(.white)
            Text("Escenario hipotético: la lluvia se suma a la acumulada real de los últimos 3 días. Lluvia fuerte en Santo Domingo: 25 mm o más (percentil 95 desde 2000).")
                .font(.caption2)
                .opacity(0.85)
        }
        .foregroundStyle(.white)
        .padding(16)
        .background(LinearGradient(colors: [.indigo, .purple], startPoint: .leading, endPoint: .trailing),
                    in: RoundedRectangle(cornerRadius: 18))
    }
}

struct TarjetaCaso: View {
    let reporte: Reporte

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "bus.fill")
                .font(.title)
                .foregroundStyle(.white)
                .frame(width: 54, height: 54)
                .background(.red.gradient, in: RoundedRectangle(cornerRadius: 14))
            VStack(alignment: .leading, spacing: 3) {
                Text("¿Se pudo evitar?").font(.headline)
                Text("El socavón del bus se conocía 45 días antes. Mira cómo habría cambiado con Río Alerta.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
        }
        .tarjeta()
    }
}

struct TarjetaFactores: View {
    let evaluacion: EvaluacionRiesgo

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("¿Por qué este nivel?").font(.headline)
            ForEach(evaluacion.factores) { f in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(f.nombre).font(.subheadline.weight(.semibold))
                        Spacer()
                        Text("\(f.puntos)/\(f.maximo)").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                    }
                    ProgressView(value: Double(f.puntos), total: Double(f.maximo))
                        .tint(evaluacion.nivel.color)
                    Text(f.detalle).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .tarjeta()
    }
}

struct TarjetaLluvia: View {
    let pronostico: Pronostico
    let desactualizado: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Pronóstico de lluvia · 24 h").font(.headline)

            HStack(alignment: .firstTextBaseline) {
                Text("\(Int((pronostico.probFuerte * 100).rounded()))%")
                    .font(.system(size: 40, weight: .black, design: .rounded))
                    .foregroundStyle(pronostico.probFuerte >= 0.5 ? .red : pronostico.probFuerte >= 0.2 ? .orange : .indigo)
                Text("de probabilidad de lluvia fuerte (25 mm o más)")
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(String(format: "Lo más probable: %.0f mm. En 8 de cada 10 escenarios, entre %.0f y %.0f mm.",
                        pronostico.mediana24h, pronostico.minimo24h, pronostico.maximo24h))
                .font(.caption)
                .foregroundStyle(.secondary)

            Chart(pronostico.horas) { h in
                BarMark(x: .value("Hora", h.hora, unit: .hour), y: .value("mm", h.mediana))
                    .foregroundStyle(h.mediana >= 5 ? Color.red : h.mediana >= 2 ? Color.orange : Color.indigo)
                    .cornerRadius(3)
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .hour, count: 6)) {
                    AxisValueLabel(format: .dateTime.hour())
                }
            }
            .chartYAxisLabel("mm/h (mediana)")
            .frame(height: 120)

            VStack(alignment: .leading, spacing: 6) {
                Text("¿Coinciden los modelos?").font(.subheadline.weight(.semibold))
                ForEach(pronostico.modelos) { m in
                    HStack {
                        Text(m.nombre).font(.caption)
                        Spacer()
                        Text(String(format: "%.0f mm", m.milimetros)).font(.caption.monospacedDigit().weight(.semibold))
                    }
                }
                Text(coincidencia).font(.caption2).foregroundStyle(.secondary)
            }

            Divider()
            Text("Fuente: ensemble ECMWF IFS de \(pronostico.escenarios) escenarios y modelos ECMWF, GFS e ICON, vía Open-Meteo. Lluvia de los últimos 3 días estimada por modelo, no medida por pluviómetro. Umbrales: \(Umbrales.fuente)")
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text("Actualizado: \(pronostico.actualizado.formatted(date: .abbreviated, time: .shortened))")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(desactualizado ? .orange : .secondary)
            Link(destination: URL(string: "https://www.inamhi.gob.ec")!) {
                Label("Ver alertas oficiales del INAMHI", systemImage: "arrow.up.right.square")
                    .font(.caption.weight(.semibold))
            }
            Link(destination: URL(string: "https://www.gestionderiesgos.gob.ec/mapa-de-monitoreo-de-amenaza-de-inundaciones-bajo-pronostico-de-precipitaciones/")!) {
                Label("Ver mapa de amenaza de inundación de la SNGR", systemImage: "arrow.up.right.square")
                    .font(.caption.weight(.semibold))
            }
        }
        .tarjeta()
    }

    private var coincidencia: String {
        let valores = pronostico.modelos.map(\.milimetros)
        guard let menor = valores.min(), let mayor = valores.max() else { return "" }
        return mayor - menor > max(10, menor) ? "Los modelos no coinciden: el pronóstico es incierto." : "Los modelos coinciden en lo general."
    }
}

struct TarjetaConfianza: View {
    var body: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 8) {
                Text("Comparamos los pronósticos de 2026 con la lluvia registrada (reanálisis ERA5) en Santo Domingo, día por día:")
                Label("Detectan entre 58% y 71% de los días de lluvia fuerte.", systemImage: "checkmark.circle")
                Label("Entre 48% y 69% de sus avisos de lluvia fuerte no se cumplen.", systemImage: "exclamationmark.circle")
                Label("Error promedio: 9 a 13 mm por día.", systemImage: "ruler")
                Text("Por eso Río Alerta muestra probabilidades y suma la lluvia de los últimos días, en lugar de un solo número. La lluvia ya caída es más confiable que la que se pronostica.")
                    .foregroundStyle(.secondary)
            }
            .font(.caption)
            .padding(.top, 6)
        } label: {
            Label("¿Qué tan confiable es el pronóstico?", systemImage: "checkmark.shield")
                .font(.subheadline.weight(.semibold))
        }
        .tarjeta()
    }
}

struct TarjetaCriticos: View {
    @Environment(Almacen.self) private var almacen

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Puntos críticos sin atender").font(.headline)
                Spacer()
                Text("\(almacen.escalados.count) escalados")
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(.red.opacity(0.15), in: Capsule())
                    .foregroundStyle(.red)
            }
            ForEach(almacen.reportesActivos.prefix(6)) { r in
                NavigationLink(value: r) {
                    FilaReporte(reporte: r)
                }
                .buttonStyle(.plain)
                if r.id != almacen.reportesActivos.prefix(6).last?.id { Divider() }
            }
        }
        .tarjeta()
    }
}

struct FilaReporte: View {
    let reporte: Reporte

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: reporte.tipo.icono)
                .font(.title3)
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(reporte.tipo.color, in: RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 2) {
                Text(reporte.titulo).font(.subheadline.weight(.semibold)).lineLimit(2)
                Text(reporte.estado.rawValue).font(.caption).foregroundStyle(reporte.estado.color)
            }
            Spacer()
            VStack(spacing: 0) {
                Text("\(reporte.diasSinAtender)")
                    .font(.title2.weight(.black).monospacedDigit())
                    .foregroundStyle(reporte.diasSinAtender > 14 ? .red : .orange)
                Text("días").font(.caption2).foregroundStyle(.secondary)
            }
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
    }
}

extension View {
    func tarjeta() -> some View {
        padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
    }
}
