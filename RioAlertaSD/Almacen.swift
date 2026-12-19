import Foundation
import CoreLocation
import Observation

@Observable
final class Almacen {
    var reportes: [Reporte] = []
    var confirmados: Set<UUID> = [] {
        didSet { UserDefaults.standard.set(confirmados.map(\.uuidString), forKey: "confirmados") }
    }
    var pendientes: Set<UUID> = [] {
        didSet { UserDefaults.standard.set(pendientes.map(\.uuidString), forKey: "pendientes") }
    }
    var enLinea = false
    var sincronizando = false
    var ultimaSincronizacion: Date?
    var errorNube: String?

    let zonas: [ZonaRiesgo] = [
        ZonaRiesgo(id: "toachi", nombre: "Riberas del río Toachi", latitud: -0.2700, longitud: -79.1450, radio: 1200, riesgoBase: 80, motivo: "Referencial: riberas bajas del río. Por validar con el mapa de amenazas de la SNGR."),
        ZonaRiesgo(id: "pove", nombre: "Quebradas del río Pove", latitud: -0.2350, longitud: -79.1600, radio: 800, riesgoBase: 70, motivo: "Referencial: quebradas urbanas. Por validar con el mapa de amenazas de la SNGR."),
        ZonaRiesgo(id: "colonos", nombre: "Av. De los Colonos", latitud: -0.2440, longitud: -79.1820, radio: 700, riesgoBase: 75, motivo: "Basada en prensa: socavones reportados desde octubre de 2026 (El Comercio, La Hora)."),
        ZonaRiesgo(id: "vallehermoso", nombre: "Valle Hermoso – río Blanco", latitud: -0.0960, longitud: -79.2760, radio: 1500, riesgoBase: 85, motivo: "Basada en prensa: desborde del río Blanco el 16 de noviembre de 2026 (El Universo)."),
        ZonaRiesgo(id: "centro", nombre: "Centro urbano", latitud: -0.2532, longitud: -79.1719, radio: 900, riesgoBase: 40, motivo: "Referencial: centro urbano. Por validar con el GAD municipal.")
    ]

    let albergues: [Albergue] = []

    let alojamientosOficiales: [AlojamientoOficial] = [
        AlojamientoOficial(nombre: "Unidad Educativa José Orozco", parroquia: "Santo Domingo de los Colorados",
                           apertura: "7 de diciembre de 2026", familias: 6, personas: 22,
                           fuente: "SNGR, SitRep 133 (8 de diciembre de 2026)")
    ]

    private var archivo: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("reportes.json")
    }

    init() {
        if let data = try? Data(contentsOf: archivo),
           let guardados = try? JSONDecoder().decode([Reporte].self, from: data) {
            reportes = guardados
            for i in reportes.indices where reportes[i].titulo.hasPrefix("Hundimiento en Av. De los Colonos") {
                reportes[i].clave = "bus"
            }
        } else {
            reportes = Almacen.datosIniciales()
        }
        confirmados = Set((UserDefaults.standard.stringArray(forKey: "confirmados") ?? []).compactMap(UUID.init))
        pendientes = Set((UserDefaults.standard.stringArray(forKey: "pendientes") ?? []).compactMap(UUID.init))
    }

    @MainActor
    func sincronizar() async {
        guard Nube.configurada, !sincronizando else { return }
        sincronizando = true
        defer { sincronizando = false }
        for id in pendientes {
            guard let r = reportes.first(where: { $0.id == id }) else { pendientes.remove(id); continue }
            if (try? await Nube.crear(r)) != nil { pendientes.remove(id) }
        }
        do {
            let remotos = try await Nube.listar()
            let locales = reportes.filter { pendientes.contains($0.id) }
            reportes = locales + remotos
            enLinea = true
            errorNube = nil
            ultimaSincronizacion = .now
            guardar()
        } catch {
            enLinea = false
            errorNube = error.localizedDescription
        }
    }

    var reportesActivos: [Reporte] {
        reportes.filter { !$0.atendido }.sorted { $0.diasSinAtender > $1.diasSinAtender }
    }

    var escalados: [Reporte] {
        reportes.filter { $0.estado == .escalado }
    }

    func zona(en punto: CLLocationCoordinate2D) -> ZonaRiesgo? {
        zonas.filter { $0.contiene(punto) }.max { $0.riesgoBase < $1.riesgoBase }
    }

    func reportesCercanos(a punto: CLLocationCoordinate2D, radio: Double = 1500) -> [Reporte] {
        reportesActivos.filter { Geo.distancia($0.coordenada, punto) <= radio }
    }

    func albergueMasCercano(a punto: CLLocationCoordinate2D) -> Albergue? {
        albergues.min { Geo.distancia($0.coordenada, punto) < Geo.distancia($1.coordenada, punto) }
    }

    var casoBus: Reporte? {
        reportes.first { $0.clave == "bus" }
    }

    func agregar(_ reporte: Reporte) {
        reportes.insert(reporte, at: 0)
        guardar()
        guard Nube.configurada else { return }
        pendientes.insert(reporte.id)
        Task { @MainActor in
            if (try? await Nube.crear(reporte)) != nil { pendientes.remove(reporte.id) }
            await sincronizar()
        }
    }

    func confirmar(_ id: UUID) {
        guard !confirmados.contains(id), let i = reportes.firstIndex(where: { $0.id == id }) else { return }
        reportes[i].confirmaciones += 1
        confirmados.insert(id)
        guardar()
        guard Nube.configurada, !pendientes.contains(id) else { return }
        Task { @MainActor in
            try? await Nube.confirmar(id)
            await sincronizar()
        }
    }

    @MainActor
    func actualizarAtencion(_ id: UUID, estado: EstadoMunicipal, nota: String) async throws {
        try await Nube.actualizarAtencion(id, estado: estado, nota: nota)
        await sincronizar()
    }

    func restablecer() {
        if Nube.configurada {
            Task { @MainActor in await sincronizar() }
            return
        }
        reportes = Almacen.datosIniciales()
        confirmados = []
        guardar()
    }

    private func guardar() {
        if let data = try? JSONEncoder().encode(reportes) {
            try? data.write(to: archivo, options: .atomic)
        }
    }

    private static func fecha(_ dia: Int, _ mes: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: mes, day: dia, hour: 8)) ?? .now
    }

    static func datosIniciales() -> [Reporte] {
        [
            Reporte(id: UUID(uuidString: "11111111-1111-4111-8111-000000000001")!, tipo: .socavon, titulo: "Hundimiento en Av. De los Colonos y Esmeraldas",
                    descripcion: "Hundimiento identificado el 18 de octubre cerca del redondel del Sueño de Bolívar. Las lluvias del 16 de noviembre lo agravaron. El 2 de diciembre un bus interprovincial cayó en el socavón: 2 fallecidos y 13 heridos.",
                    latitud: -0.2466, longitud: -79.1795, fecha: fecha(18, 10), nivelAgua: .ninguno,
                    confirmaciones: 14, atendido: false, fotoData: nil, esHistorico: true,
                    fuente: "El Comercio, 2 de diciembre de 2026", clave: "bus"),
            Reporte(id: UUID(uuidString: "11111111-1111-4111-8111-000000000002")!, tipo: .socavon, titulo: "Socavón en urbanizaciones Chigüilpe y Centenario",
                    descripcion: "Socavón en la Av. De los Colonos que dejó viviendas inundadas. Los vecinos protestaron por falta de atención municipal.",
                    latitud: -0.2400, longitud: -79.1850, fecha: fecha(26, 11), nivelAgua: .rodilla,
                    confirmaciones: 6, atendido: false, fotoData: nil, esHistorico: true,
                    fuente: "La Hora, 26 de noviembre de 2026"),
            Reporte(id: UUID(uuidString: "11111111-1111-4111-8111-000000000003")!, tipo: .desbordamiento, titulo: "Río Blanco desbordado en Valle Hermoso",
                    descripcion: "El río Blanco se desbordó la noche del 16 de noviembre tras lluvias intensas.",
                    latitud: -0.0960, longitud: -79.2760, fecha: fecha(16, 11), nivelAgua: .cintura,
                    confirmaciones: 4, atendido: false, fotoData: nil, esHistorico: true,
                    fuente: "El Universo, 16 de noviembre de 2026"),
            Reporte(id: UUID(uuidString: "11111111-1111-4111-8111-000000000004")!, tipo: .inundacion, titulo: "Viviendas inundadas en barrio Niño de Belén",
                    descripcion: "Acumulación de agua en la Av. Esmeraldas que afectó varias viviendas.",
                    latitud: -0.2330, longitud: -79.1900, fecha: fecha(16, 11), nivelAgua: .rodilla,
                    confirmaciones: 3, atendido: false, fotoData: nil, esHistorico: true,
                    fuente: "El Universo, 16 de noviembre de 2026"),
            Reporte(id: UUID(uuidString: "11111111-1111-4111-8111-000000000005")!, tipo: .viaCerrada, titulo: "Deslizamiento en vía Alóag–Santo Domingo, km 83",
                    descripcion: "Vía cerrada por deslizamiento de tierra; el talud sigue inestable.",
                    latitud: -0.3780, longitud: -78.9900, fecha: fecha(10, 11), nivelAgua: .ninguno,
                    confirmaciones: 9, atendido: false, fotoData: nil, esHistorico: true,
                    fuente: "Primicias, 10 de noviembre de 2026"),
            Reporte(id: UUID(uuidString: "11111111-1111-4111-8111-000000000006")!, tipo: .deslizamiento, titulo: "Deslizamiento sobre vivienda en Recinto Nuevo Israel",
                    descripcion: "Deslizamiento de tierra sobre una vivienda de cemento y zinc. Fallecieron 5 personas: 4 niños y 1 adolescente. 23 personas afectadas y 1 vivienda destruida. Ubicación aproximada: centro del recinto según OpenStreetMap.",
                    latitud: -0.2446, longitud: -79.3465, fecha: fecha(5, 12), nivelAgua: .ninguno,
                    confirmaciones: 1, atendido: false, fotoData: nil, esHistorico: true,
                    fuente: "SNGR, SitRep 133 (8 de diciembre de 2026)"),
            Reporte(id: UUID(uuidString: "11111111-1111-4111-8111-000000000007")!, tipo: .desbordamiento, titulo: "Desborde del río Baba en San Gabriel del Baba",
                    descripcion: "Las lluvias de la noche del 4 de diciembre desbordaron el río Baba: 82 personas damnificadas, 55 viviendas afectadas y 5 destruidas. Ubicación aproximada: centro del poblado según OpenStreetMap.",
                    latitud: -0.3041, longitud: -79.1541, fecha: fecha(4, 12), nivelAgua: .rodilla,
                    confirmaciones: 1, atendido: false, fotoData: nil, esHistorico: true,
                    fuente: "SNGR, SitRep 133 (8 de diciembre de 2026)")
        ]
    }
}
