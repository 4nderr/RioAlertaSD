import Foundation
import CoreLocation
import MapKit
import SwiftUI

enum TipoIncidente: String, Codable, CaseIterable, Identifiable {
    case socavon = "Socavón"
    case inundacion = "Inundación"
    case deslizamiento = "Deslizamiento"
    case desbordamiento = "Río desbordado"
    case viaCerrada = "Vía cerrada"

    var id: String { rawValue }

    var icono: String {
        switch self {
        case .socavon: "exclamationmark.triangle.fill"
        case .inundacion: "house.fill"
        case .deslizamiento: "mountain.2.fill"
        case .desbordamiento: "water.waves"
        case .viaCerrada: "xmark.octagon.fill"
        }
    }

    var color: Color {
        switch self {
        case .socavon: .orange
        case .inundacion: .blue
        case .deslizamiento: .brown
        case .desbordamiento: .cyan
        case .viaCerrada: .red
        }
    }
}

enum NivelAgua: String, Codable, CaseIterable, Identifiable {
    case ninguno = "Sin agua"
    case tobillo = "Tobillo"
    case rodilla = "Rodilla"
    case cintura = "Cintura"
    case pecho = "Pecho o más"

    var id: String { rawValue }
}

enum EstadoReporte: String, CaseIterable {
    case reportado = "Reportado"
    case confirmado = "Confirmado por vecinos"
    case escalado = "Escalado a autoridades"
    case atendido = "Atendido"

    var paso: Int {
        switch self {
        case .reportado: 0
        case .confirmado: 1
        case .escalado: 2
        case .atendido: 3
        }
    }

    var color: Color {
        switch self {
        case .reportado: .gray
        case .confirmado: .orange
        case .escalado: .red
        case .atendido: .green
        }
    }
}

struct Reporte: Identifiable, Codable, Hashable {
    var id = UUID()
    var tipo: TipoIncidente
    var titulo: String
    var descripcion: String
    var latitud: Double
    var longitud: Double
    var fecha: Date
    var nivelAgua: NivelAgua
    var confirmaciones: Int
    var atendido: Bool
    var fotoData: Data?
    var esHistorico: Bool
    var fuente: String?
    var clave: String?
    var estadoMunicipal: EstadoMunicipal?
    var responsable: String?
    var notaMunicipal: String?
    var actualizadoMunicipal: Date?

    var coordenada: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitud, longitude: longitud)
    }

    var diasSinAtender: Int {
        max(0, Calendar.current.dateComponents([.day], from: fecha, to: .now).day ?? 0)
    }

    var estado: EstadoReporte {
        if atendido { return .atendido }
        if confirmaciones >= 5 || (confirmaciones >= 3 && diasSinAtender >= 7) { return .escalado }
        if confirmaciones >= 2 { return .confirmado }
        return .reportado
    }

    var confirmacionesParaEscalar: Int {
        max(0, 5 - confirmaciones)
    }
}

struct ZonaRiesgo: Identifiable {
    let id: String
    let nombre: String
    let latitud: Double
    let longitud: Double
    let radio: Double
    let riesgoBase: Int
    let motivo: String

    var coordenada: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitud, longitude: longitud)
    }

    func contiene(_ punto: CLLocationCoordinate2D) -> Bool {
        Geo.distancia(coordenada, punto) <= radio
    }
}

struct Albergue: Identifiable {
    let id: String
    let nombre: String
    let latitud: Double
    let longitud: Double
    let capacidad: Int

    var coordenada: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitud, longitude: longitud)
    }
}

enum EstadoMunicipal: String, Codable, CaseIterable {
    case pendiente
    case recibido
    case enAtencion = "en_atencion"
    case atendido

    var titulo: String {
        switch self {
        case .pendiente: "Sin respuesta del municipio"
        case .recibido: "Recibido por el municipio"
        case .enAtencion: "En atención"
        case .atendido: "Atendido"
        }
    }

    var accion: String {
        switch self {
        case .pendiente: ""
        case .recibido: "Marcar como recibido"
        case .enAtencion: "Marcar en atención"
        case .atendido: "Marcar como atendido"
        }
    }

    var icono: String {
        switch self {
        case .pendiente: "hourglass"
        case .recibido: "tray.and.arrow.down.fill"
        case .enAtencion: "wrench.and.screwdriver.fill"
        case .atendido: "checkmark.seal.fill"
        }
    }

    var color: Color {
        switch self {
        case .pendiente: .gray
        case .recibido: .blue
        case .enAtencion: .orange
        case .atendido: .green
        }
    }
}

struct EventoAtencion: Identifiable, Codable {
    let id: Int
    let estado: EstadoMunicipal
    let nota: String?
    let funcionario: String
    let institucion: String
    let fecha: Date
}

struct AlojamientoOficial: Identifiable {
    var id: String { nombre }
    let nombre: String
    let parroquia: String
    let apertura: String
    let familias: Int
    let personas: Int
    let fuente: String
}

enum Geo {
    private static let contornoEcuador: [(lon: Double, lat: Double)] = [
        (-78.85, 1.50), (-79.05, 1.35), (-79.70, 1.10), (-80.15, 0.90), (-80.20, 0.05),
        (-80.55, -0.60), (-80.85, -0.95), (-80.95, -1.55), (-81.10, -2.20), (-80.50, -2.75),
        (-80.05, -2.70), (-80.10, -3.20), (-80.35, -3.45), (-80.40, -3.95), (-80.55, -4.40),
        (-79.95, -4.50), (-79.45, -4.65), (-79.20, -5.05), (-78.65, -4.65), (-78.30, -3.40),
        (-77.80, -2.95), (-76.60, -2.55), (-75.50, -1.55), (-75.15, -0.95), (-75.20, -0.05),
        (-76.40, 0.30), (-77.40, 0.45), (-77.70, 0.90), (-78.20, 1.25)
    ]

    static func estaEnEcuador(_ p: CLLocationCoordinate2D) -> Bool {
        let galapagos = (-1.6...0.8).contains(p.latitude) && (-92.2...(-89.1)).contains(p.longitude)
        if galapagos { return true }
        var dentro = false
        var j = contornoEcuador.count - 1
        for i in contornoEcuador.indices {
            let a = contornoEcuador[i], b = contornoEcuador[j]
            if (a.lat > p.latitude) != (b.lat > p.latitude),
               p.longitude < (b.lon - a.lon) * (p.latitude - a.lat) / (b.lat - a.lat) + a.lon {
                dentro.toggle()
            }
            j = i
        }
        return dentro
    }

    static let limitesEcuador = MapCameraBounds(
        centerCoordinateBounds: MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: -1.67, longitude: -83.65),
            span: MKCoordinateSpan(latitudeDelta: 6.8, longitudeDelta: 17.0)),
        minimumDistance: 150,
        maximumDistance: 1_800_000)

    static let centroSantoDomingo = CLLocationCoordinate2D(latitude: -0.2532, longitude: -79.1719)

    static func distancia(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
        CLLocation(latitude: a.latitude, longitude: a.longitude)
            .distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude))
    }

    static func texto(_ metros: Double) -> String {
        metros < 1000 ? "\(Int(metros)) m" : String(format: "%.1f km", metros / 1000)
    }
}
