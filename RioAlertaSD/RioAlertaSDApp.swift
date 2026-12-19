import SwiftUI

@main
struct RioAlertaSDApp: App {
    @State private var almacen = Almacen()
    @State private var clima = ServicioClima()
    @State private var ubicacion = Ubicacion()

    private func vigilar() {
        guard let p = ubicacion.actual else { return }
        Vigilante.compartido.revisar(punto: p, almacen: almacen, entradas: clima.entradas, simulada: ubicacion.esSimulada)
    }

    var body: some Scene {
        WindowGroup {
            TabView {
                InicioView()
                    .tabItem { Label("Inicio", systemImage: "gauge.with.dots.needle.67percent") }
                MapaView()
                    .tabItem { Label("Mapa", systemImage: "map.fill") }
                ReportarView()
                    .tabItem { Label("Reportar", systemImage: "plus.circle.fill") }
                PanelView()
                    .tabItem { Label("Municipio", systemImage: "building.columns.fill") }
                EmergenciaView()
                    .tabItem { Label("Emergencia", systemImage: "sos") }
            }
            .tint(.indigo)
            .environment(almacen)
            .environment(clima)
            .environment(ubicacion)
            .environment(Sesion.compartida)
            .onChange(of: ubicacion.clave) { vigilar() }
            .onChange(of: almacen.reportes.count) { vigilar() }
            .task {
                Notificador.compartido.configurar()
                ubicacion.solicitar()
                await clima.cargar()
            }
            .task {
                while !Task.isCancelled {
                    await almacen.sincronizar()
                    try? await Task.sleep(for: .seconds(20))
                }
            }
        }
    }
}
