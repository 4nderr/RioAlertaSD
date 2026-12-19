import SwiftUI
import MapKit

struct MapaView: View {
    @Environment(Almacen.self) private var almacen
    @Environment(Ubicacion.self) private var ubicacion
    @Environment(ServicioClima.self) private var clima

    @State private var posicion: MapCameraPosition = .region(MKCoordinateRegion(center: Geo.centroSantoDomingo, latitudinalMeters: 7000, longitudinalMeters: 7000))
    @State private var verZonas = true
    @State private var verReportes = true
    @State private var verAlbergues = true
    @State private var seleccionado: Reporte?

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                Map(position: $posicion) {
                    if verZonas {
                        ForEach(almacen.zonas) { z in
                            let nivel = nivelZona(z)
                            let color = nivel.color
                            MapCircle(center: z.coordenada, radius: z.radio)
                                .foregroundStyle(color.opacity(nivel == .extremo ? 0.4 : 0.22))
                                .stroke(color, lineWidth: 1.5)
                        }
                    }
                    if verReportes {
                        ForEach(almacen.reportesActivos) { r in
                            Annotation(r.tipo.rawValue, coordinate: r.coordenada) {
                                Button { seleccionado = r } label: {
                                    Image(systemName: r.tipo.icono)
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundStyle(.white)
                                        .padding(8)
                                        .background(r.tipo.color, in: Circle())
                                        .overlay(Circle().stroke(.white, lineWidth: 2))
                                        .shadow(radius: 3)
                                }
                            }
                        }
                    }
                    if verAlbergues {
                        ForEach(almacen.albergues) { a in
                            Marker(a.nombre, systemImage: "house.lodge.fill", coordinate: a.coordenada)
                                .tint(.green)
                        }
                    }
                    UserAnnotation()
                }
                .mapControls {
                    MapUserLocationButton()
                    MapCompass()
                    MapScaleView()
                }

                VStack(spacing: 10) {
                    if let mm = clima.simulacion {
                        Label("Simulación: \(Int(mm)) mm de lluvia en 24 h", systemImage: "cloud.bolt.rain.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12).padding(.vertical, 7)
                            .background(.indigo, in: Capsule())
                    }
                    if verZonas {
                        Text("Zonas referenciales: por validar con el mapa de amenazas de la SNGR. Su color cambia con la lluvia.")
                            .font(.caption2)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .background(.regularMaterial, in: Capsule())
                    }
                    HStack(spacing: 8) {
                        Filtro(titulo: "Zonas", icono: "circle.dashed", activo: $verZonas, color: .red)
                        Filtro(titulo: "Reportes", icono: "exclamationmark.triangle.fill", activo: $verReportes, color: .orange)
                        if !almacen.albergues.isEmpty {
                            Filtro(titulo: "Seguros", icono: "house.lodge.fill", activo: $verAlbergues, color: .green)
                        }
                    }
                    if let a = almacen.albergueMasCercano(a: ubicacion.efectiva) {
                        Button {
                            abrirRuta(a)
                        } label: {
                            HStack {
                                Image(systemName: "figure.walk.motion")
                                VStack(alignment: .leading) {
                                    Text("Ir al punto seguro más cercano").font(.subheadline.weight(.bold))
                                    Text("\(a.nombre) · \(Geo.texto(Geo.distancia(a.coordenada, ubicacion.efectiva)))")
                                        .font(.caption).lineLimit(1)
                                }
                                Spacer()
                                Image(systemName: "arrow.triangle.turn.up.right.circle.fill").font(.title2)
                            }
                            .padding(14)
                            .foregroundStyle(.white)
                            .background(.green.gradient, in: RoundedRectangle(cornerRadius: 16))
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Mapa de riesgo")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $seleccionado) { r in
                NavigationStack {
                    ReporteDetalleView(reporteID: r.id)
                }
                .presentationDetents([.medium, .large])
            }
        }
    }

    private func nivelZona(_ z: ZonaRiesgo) -> NivelRiesgo {
        EvaluacionRiesgo.evaluar(entradas: clima.entradas, zona: z,
                                 reportesCercanos: almacen.reportesCercanos(a: z.coordenada, radio: z.radio).count).nivel
    }

    private func abrirRuta(_ a: Albergue) {
        let destino = MKMapItem(placemark: MKPlacemark(coordinate: a.coordenada))
        destino.name = a.nombre
        destino.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking])
    }
}

struct Filtro: View {
    let titulo: String
    let icono: String
    @Binding var activo: Bool
    let color: Color

    var body: some View {
        Button {
            activo.toggle()
        } label: {
            Label(titulo, systemImage: icono)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 10).padding(.vertical, 7)
                .foregroundStyle(activo ? .white : .primary)
                .background(activo ? AnyShapeStyle(color) : AnyShapeStyle(.regularMaterial), in: Capsule())
        }
    }
}
