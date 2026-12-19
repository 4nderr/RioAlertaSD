import Foundation

enum ErrorNube: LocalizedError {
    case servidor(Int, String)

    var errorDescription: String? {
        switch self {
        case .servidor(let codigo, let detalle): "Error del servidor (\(codigo)): \(detalle)"
        }
    }
}

enum Nube {
    static var configurada: Bool {
        !Config.supabaseURL.isEmpty && !Config.supabaseKey.isEmpty
    }

    private static let codificador: JSONEncoder = {
        let e = JSONEncoder()
        e.keyEncodingStrategy = .convertToSnakeCase
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    private static let decodificador: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        let conFraccion = ISO8601DateFormatter()
        conFraccion.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let sinFraccion = ISO8601DateFormatter()
        d.dateDecodingStrategy = .custom { decoder in
            let texto = try decoder.singleValueContainer().decode(String.self)
            if let fecha = conFraccion.date(from: texto) ?? sinFraccion.date(from: texto) { return fecha }
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Fecha inválida: \(texto)"))
        }
        return d
    }()

    private static func peticion(_ ruta: String, metodo: String = "GET", cuerpo: Data? = nil, prefer: String? = nil) async throws -> Data {
        guard let url = URL(string: Config.supabaseURL + "/rest/v1/" + ruta) else { throw URLError(.badURL) }
        var req = URLRequest(url: url, timeoutInterval: 15)
        req.httpMethod = metodo
        req.setValue(Config.supabaseKey, forHTTPHeaderField: "apikey")
        let token = await Sesion.compartida.tokenValido() ?? Config.supabaseKey
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let prefer { req.setValue(prefer, forHTTPHeaderField: "Prefer") }
        req.httpBody = cuerpo
        let (data, respuesta) = try await URLSession.shared.data(for: req)
        let codigo = (respuesta as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(codigo) else {
            throw ErrorNube.servidor(codigo, String(data: data, encoding: .utf8) ?? "")
        }
        return data
    }

    static func listar() async throws -> [Reporte] {
        let data = try await peticion("reportes?select=*&order=fecha.desc")
        return try decodificador.decode([Reporte].self, from: data)
    }

    static func crear(_ reporte: Reporte) async throws {
        _ = try await peticion("reportes", metodo: "POST", cuerpo: try codificador.encode(reporte), prefer: "return=minimal")
    }

    static func confirmar(_ id: UUID) async throws {
        _ = try await peticion("rpc/confirmar_reporte", metodo: "POST", cuerpo: try codificador.encode(["reporte_id": id]))
    }

    static func actualizarAtencion(_ id: UUID, estado: EstadoMunicipal, nota: String) async throws {
        let cuerpo = ["p_reporte": id.uuidString, "p_estado": estado.rawValue, "p_nota": nota]
        _ = try await peticion("rpc/actualizar_atencion", metodo: "POST", cuerpo: try codificador.encode(cuerpo))
    }

    static func historial(_ id: UUID) async throws -> [EventoAtencion] {
        let data = try await peticion("historial_atencion?select=*&reporte_id=eq.\(id.uuidString)&order=fecha.asc")
        return try decodificador.decode([EventoAtencion].self, from: data)
    }

    static func funcionarioActual() async throws -> [Funcionario] {
        let data = try await peticion("funcionarios?select=nombre,institucion")
        return try decodificador.decode([Funcionario].self, from: data)
    }

    static func autenticar(tipo: String, cuerpo: [String: String]) async throws -> Data {
        guard let url = URL(string: Config.supabaseURL + "/auth/v1/token?grant_type=" + tipo) else { throw URLError(.badURL) }
        var req = URLRequest(url: url, timeoutInterval: 15)
        req.httpMethod = "POST"
        req.setValue(Config.supabaseKey, forHTTPHeaderField: "apikey")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONEncoder().encode(cuerpo)
        let (data, respuesta) = try await URLSession.shared.data(for: req)
        let codigo = (respuesta as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(codigo) else {
            throw ErrorNube.servidor(codigo, String(data: data, encoding: .utf8) ?? "")
        }
        return data
    }

    static func cerrarSesion(token: String) async throws {
        guard let url = URL(string: Config.supabaseURL + "/auth/v1/logout") else { return }
        var req = URLRequest(url: url, timeoutInterval: 10)
        req.httpMethod = "POST"
        req.setValue(Config.supabaseKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        _ = try await URLSession.shared.data(for: req)
    }
}
