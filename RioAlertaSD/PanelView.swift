import SwiftUI
import Charts
import MapKit

struct PanelView: View {
    @Environment(Almacen.self) private var almacen
    @Environment(Sesion.self) private var sesion
    @State private var mostrarLogin = false

    private var activos: [Reporte] { almacen.reportesActivos }

    private var promedioDias: Int {
        activos.isEmpty ? 0 : activos.map(\.diasSinAtender).reduce(0, +) / activos.count
    }

    private var priorizados: [(reporte: Reporte, puntaje: Int)] {
        activos.map { r in
            let zona = almacen.zona(en: r.coordenada)?.riesgoBase ?? 20
            return (r, min(100, r.confirmaciones * 3 + r.diasSinAtender / 2 + zona / 2))
        }
        .sorted { $0.puntaje > $1.puntaje }
    }

    private var porTipo: [(tipo: TipoIncidente, cantidad: Int)] {
        TipoIncidente.allCases.map { t in (t, activos.filter { $0.tipo == t }.count) }.filter { $0.cantidad > 0 }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    EstadoNube()
                    if sesion.activa {
                        BandejaMunicipal()
                    } else {
                        Button { mostrarLogin = true } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "person.badge.key.fill").font(.title2)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("¿Eres funcionario?").font(.subheadline.weight(.bold))
                                    Text("Inicia sesión para recibir y atender los reportes escalados.").font(.caption)
                                        .multilineTextAlignment(.leading)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                            }
                            .foregroundStyle(.white)
                            .padding(14)
                            .background(Color.indigo.gradient, in: RoundedRectangle(cornerRadius: 16))
                        }
                    }
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        Indicador(titulo: "Sin atender", valor: "\(activos.count)", icono: "exclamationmark.triangle.fill", color: .orange)
                        Indicador(titulo: "Escalados", valor: "\(almacen.escalados.count)", icono: "arrow.up.forward.circle.fill", color: .red)
                        Indicador(titulo: "Días promedio sin atención", valor: "\(promedioDias)", icono: "clock.fill", color: .purple)
                        Indicador(titulo: "Atendidos", valor: "\(almacen.reportes.filter(\.atendido).count)", icono: "checkmark.seal.fill", color: .green)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Mapa de calor").font(.headline)
                        Map(initialPosition: .region(MKCoordinateRegion(center: Geo.centroSantoDomingo, latitudinalMeters: 9000, longitudinalMeters: 9000))) {
                            ForEach(activos) { r in
                                MapCircle(center: r.coordenada, radius: 150 + Double(r.confirmaciones) * 40)
                                    .foregroundStyle(.red.opacity(0.18 + min(0.4, Double(r.diasSinAtender) / 150)))
                            }
                        }
                        .mapStyle(.standard(emphasis: .muted))
                        .frame(height: 200)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        Text("Más grande = más vecinos lo confirman. Más intenso = más días sin atender.")
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                    .tarjeta()

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Incidentes por tipo").font(.headline)
                        let maximo = max(1, porTipo.map(\.cantidad).max() ?? 1)
                        VStack(spacing: 14) {
                            ForEach(porTipo.sorted { $0.cantidad > $1.cantidad }, id: \.tipo) { item in
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack(spacing: 8) {
                                        Image(systemName: item.tipo.icono)
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(.white)
                                            .frame(width: 24, height: 24)
                                            .background(item.tipo.color, in: Circle())
                                        Text(item.tipo.rawValue).font(.subheadline.weight(.medium))
                                        Spacer()
                                        Text("\(item.cantidad)").font(.subheadline.weight(.bold).monospacedDigit())
                                    }
                                    GeometryReader { geo in
                                        ZStack(alignment: .leading) {
                                            Capsule().fill(Color(.tertiarySystemFill))
                                            Capsule().fill(item.tipo.color.gradient)
                                                .frame(width: max(10, geo.size.width * CGFloat(item.cantidad) / CGFloat(maximo)))
                                        }
                                    }
                                    .frame(height: 8)
                                }
                            }
                        }
                    }
                    .tarjeta()

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Prioridad de atención").font(.headline)
                        Text("Puntaje = confirmaciones + días sin atender + riesgo de la zona")
                            .font(.caption).foregroundStyle(.secondary)
                        ForEach(Array(priorizados.enumerated()), id: \.element.reporte.id) { i, item in
                            NavigationLink(value: item.reporte) {
                                HStack(spacing: 12) {
                                    Text("\(i + 1)")
                                        .font(.headline.monospacedDigit())
                                        .frame(width: 28, height: 28)
                                        .background(i < 3 ? Color.red : Color.gray.opacity(0.3), in: Circle())
                                        .foregroundStyle(i < 3 ? .white : .primary)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.reporte.titulo).font(.subheadline.weight(.semibold)).lineLimit(1)
                                        Text("\(item.reporte.diasSinAtender) días · \(item.reporte.confirmaciones) confirmaciones")
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Text("\(item.puntaje)")
                                        .font(.title3.weight(.black).monospacedDigit())
                                        .foregroundStyle(item.puntaje >= 60 ? .red : .orange)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .tarjeta()
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Panel municipal")
            .refreshable { await almacen.sincronizar() }
            .navigationDestination(for: Reporte.self) { ReporteDetalleView(reporteID: $0.id) }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if sesion.activa {
                        Menu {
                            Text("\(sesion.funcionario?.nombre ?? "") · \(sesion.funcionario?.institucion ?? "")")
                            Button("Cerrar sesión", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
                                Task { await sesion.cerrar() }
                            }
                        } label: {
                            Image(systemName: "person.crop.circle.badge.checkmark").foregroundStyle(.green)
                        }
                    } else {
                        Button("Iniciar sesión", systemImage: "person.crop.circle") { mostrarLogin = true }
                    }
                }
            }
            .sheet(isPresented: $mostrarLogin) { LoginView() }
        }
    }
}

struct Indicador: View {
    let titulo: String
    let valor: String
    let icono: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icono).foregroundStyle(color)
            Text(valor).font(.system(size: 32, weight: .black, design: .rounded))
            Text(titulo).font(.caption).foregroundStyle(.secondary).lineLimit(2, reservesSpace: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }
}

struct BandejaMunicipal: View {
    @Environment(Almacen.self) private var almacen
    @Environment(Sesion.self) private var sesion

    private var bandeja: [Reporte] {
        almacen.reportes
            .filter { ($0.estadoMunicipal ?? .pendiente) != .atendido && !$0.atendido }
            .sorted { a, b in
                let ea = a.estado == .escalado, eb = b.estado == .escalado
                if ea != eb { return ea }
                return a.diasSinAtender > b.diasSinAtender
            }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Bandeja de \(sesion.funcionario?.nombre ?? "")", systemImage: "tray.full.fill")
                    .font(.headline)
                Spacer()
                Text("\(bandeja.count)").font(.headline).foregroundStyle(.indigo)
            }
            Text(sesion.funcionario?.institucion ?? "").font(.caption).foregroundStyle(.secondary)
            if bandeja.isEmpty {
                Text("No hay reportes pendientes.").font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(bandeja.prefix(8), id: \.id) { r in
                NavigationLink(value: r) {
                    HStack(spacing: 10) {
                        Image(systemName: r.tipo.icono)
                            .foregroundStyle(.white)
                            .frame(width: 30, height: 30)
                            .background(r.tipo.color, in: Circle())
                        VStack(alignment: .leading, spacing: 2) {
                            Text(r.titulo).font(.subheadline.weight(.semibold)).lineLimit(1)
                            let e = r.estadoMunicipal ?? .pendiente
                            Text("\(e.titulo) · \(r.diasSinAtender) días").font(.caption).foregroundStyle(e.color)
                        }
                        Spacer()
                        if r.estado == .escalado {
                            Text("ESCALADO").font(.caption2.weight(.black)).foregroundStyle(.red)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(.indigo.opacity(0.4)))
    }
}
