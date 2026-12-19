import Foundation
import CoreLocation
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
    static let centroSantoDomingo = CLLocationCoordinate2D(latitude: -0.2532, longitude: -79.1719)

    static func distancia(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
        CLLocation(latitude: a.latitude, longitude: a.longitude)
            .distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude))
    }

    static func texto(_ metros: Double) -> String {
        metros < 1000 ? "\(Int(metros)) m" : String(format: "%.1f km", metros / 1000)
    }
}
