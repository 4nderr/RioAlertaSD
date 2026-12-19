import SwiftUI
import MapKit

struct SimularUbicacionView: View {
    @Environment(Almacen.self) private var almacen
    @Environment(Ubicacion.self) private var ubicacion
    @Environment(\.dismiss) private var cerrar
    @State private var camara: MapCameraPosition = .region(MKCoordinateRegion(center: Geo.centroSantoDomingo, latitudinalMeters: 7000, longitudinalMeters: 7000))
    @State private var centro = Geo.centroSantoDomingo

    private var atajos: [(String, CLLocationCoordinate2D)] {
        var lista: [(String, CLLocationCoordinate2D)] = []
        if let bus = almacen.casoBus { lista.append(("Socavón del bus", bus.coordenada)) }
        for id in ["toachi", "colonos", "vallehermoso"] {
            if let z = almacen.zonas.first(where: { $0.id == id }) { lista.append((z.nombre, z.coordenada)) }
        }
        lista.append(("Centro", Geo.centroSantoDomingo))
        return lista
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ZStack {
                    Map(position: $camara) {
                        ForEach(almacen.zonas) { z in
                            MapCircle(center: z.coordenada, radius: z.radio)
                                .foregroundStyle((z.riesgoBase >= 70 ? Color.red : Color.orange).opacity(0.25))
                                .stroke(z.riesgoBase >= 70 ? Color.red : Color.orange, lineWidth: 1)
                        }
                        ForEach(almacen.reportesActivos.filter { $0.tipo == .socavon || $0.tipo == .deslizamiento }) { r in
                            MapCircle(center: r.coordenada, radius: Vigilante.radioSocavon)
                                .foregroundStyle(r.tipo.color.opacity(0.18))
                            Annotation(r.tipo.rawValue, coordinate: r.coordenada) {
                                Image(systemName: r.tipo.icono)
                                    .font(.caption.weight(.bold)).foregroundStyle(.white)
                                    .padding(6).background(r.tipo.color, in: Circle())
                            }
                        }
                    }
                    .onMapCameraChange(frequency: .continuous) { centro = $0.region.center }

                    Image(systemName: "figure.walk.circle.fill")
                        .font(.system(size: 40))
                        .foregroundStyle(.white, .indigo)
                        .shadow(radius: 4)
                        .allowsHitTesting(false)
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text("Mueve el mapa para ponerte en un punto. Las zonas rojas y el círculo de \(Int(Vigilante.radioSocavon)) m alrededor de cada socavón avisan al entrar.")
                        .font(.caption).foregroundStyle(.secondary)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(atajos, id: \.0) { nombre, punto in
                                Button(nombre) {
                                    withAnimation { camara = .region(MKCoordinateRegion(center: punto, latitudinalMeters: 1500, longitudinalMeters: 1500)) }
                                }
                                .buttonStyle(.bordered)
                                .font(.caption)
                            }
                        }
                    }
                    Button {
                        ubicacion.simulada = centro
                        cerrar()
                    } label: {
                        Label("Estoy aquí", systemImage: "location.fill").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    if ubicacion.esSimulada {
                        Button("Volver a mi GPS real", role: .destructive) {
                            ubicacion.simulada = nil
                            Vigilante.compartido.reiniciar()
                            cerrar()
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding()
            }
            .navigationTitle("Simular mi ubicación")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { cerrar() } }
            }
            .onAppear {
                if let p = ubicacion.simulada {
                    camara = .region(MKCoordinateRegion(center: p, latitudinalMeters: 2000, longitudinalMeters: 2000))
                }
            }
        }
    }
}
