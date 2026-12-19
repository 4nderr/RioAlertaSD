import SwiftUI
import MapKit

struct ReporteDetalleView: View {
    @Environment(Almacen.self) private var almacen
    let reporteID: UUID

    var body: some View {
        if let r = almacen.reportes.first(where: { $0.id == reporteID }) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Map(initialPosition: .region(MKCoordinateRegion(center: r.coordenada, latitudinalMeters: 800, longitudinalMeters: 800))) {
                        Marker(r.tipo.rawValue, systemImage: r.tipo.icono, coordinate: r.coordenada)
                            .tint(r.tipo.color)
                    }
                    .frame(height: 180)
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                    .allowsHitTesting(false)

                    if let data = r.fotoData, let img = UIImage(data: data) {
                        Image(uiImage: img).resizable().scaledToFill()
                            .frame(height: 200).clipShape(RoundedRectangle(cornerRadius: 18))
                    }

                    Text(r.titulo).font(.title2.weight(.bold))

                    if !r.atendido {
                        HStack(alignment: .firstTextBaseline) {
                            Text("\(r.diasSinAtender)")
                                .font(.system(size: 64, weight: .black, design: .rounded))
                                .foregroundStyle(.red)
                            Text("días sin atender").font(.title3.weight(.semibold))
                        }
                        Text("Reportado el \(r.fecha.formatted(date: .long, time: .omitted))")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }

                    LineaEstado(estado: r.estado)

                    if r.clave == "bus" {
                        CronologiaBus(dias: r.diasSinAtender)
                    }

                    Text(r.descripcion).font(.body)

                    if r.nivelAgua != .ninguno {
                        Label("Nivel del agua: \(r.nivelAgua.rawValue)", systemImage: "drop.fill").foregroundStyle(.blue)
                    }

                    if r.esHistorico, let fuente = r.fuente {
                        Label("Caso documentado en prensa · \(fuente). Ubicación aproximada.", systemImage: "newspaper.fill")
                            .font(.caption).padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(.yellow.opacity(0.18), in: RoundedRectangle(cornerRadius: 12))
                    }

                    Label("\(r.confirmaciones) vecinos confirman este reporte", systemImage: "person.3.fill")
                        .font(.subheadline.weight(.semibold))
                    if r.estado == .reportado || r.estado == .confirmado {
                        Text("Faltan \(r.confirmacionesParaEscalar) confirmaciones para escalarlo al municipio y al ECU 911.")
                            .font(.caption).foregroundStyle(.secondary)
                    }

                    if !r.atendido {
                        Button {
                            almacen.confirmar(r.id)
                        } label: {
                            Label(almacen.confirmados.contains(r.id) ? "Ya confirmaste" : "Yo también lo veo (+1)",
                                  systemImage: "hand.raised.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .disabled(almacen.confirmados.contains(r.id))

                        ShareLink(item: textoDenuncia(r)) {
                            Label("Enviar al municipio / redes", systemImage: "square.and.arrow.up")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                    }

                    AtencionMunicipal(reporte: r)
                }
                .padding()
            }
            .navigationTitle(r.tipo.rawValue)
            .navigationBarTitleDisplayMode(.inline)
        } else {
            ContentUnavailableView("Reporte no encontrado", systemImage: "questionmark.folder")
        }
    }

    private func textoDenuncia(_ r: Reporte) -> String {
        "⚠️ \(r.tipo.rawValue) en Santo Domingo: \(r.titulo). Lleva \(r.diasSinAtender) días sin atender y \(r.confirmaciones) vecinos lo confirman. Ubicación: https://maps.apple.com/?ll=\(r.latitud),\(r.longitud) — Reportado con Río Alerta SD"
    }
}

struct LineaEstado: View {
    let estado: EstadoReporte

    var body: some View {
        HStack(spacing: 4) {
            ForEach(EstadoReporte.allCases, id: \.self) { e in
                VStack(spacing: 6) {
                    Capsule()
                        .fill(e.paso <= estado.paso ? estado.color : Color.gray.opacity(0.25))
                        .frame(height: 6)
                    Text(e.rawValue)
                        .font(.system(size: 10, weight: e == estado ? .bold : .regular))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(e == estado ? estado.color : .secondary)
                }
            }
        }
    }
}
