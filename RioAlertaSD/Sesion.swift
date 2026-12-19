import Foundation
import Security
import Observation

enum Llavero {
    private static func consulta(_ clave: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "RioAlertaSD",
         kSecAttrAccount as String: clave]
    }

    static func guardar(_ valor: String, _ clave: String) {
        SecItemDelete(consulta(clave) as CFDictionary)
        var nuevo = consulta(clave)
        nuevo[kSecValueData as String] = Data(valor.utf8)
        nuevo[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(nuevo as CFDictionary, nil)
    }

    static func leer(_ clave: String) -> String? {
        var q = consulta(clave)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var resultado: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &resultado) == errSecSuccess, let data = resultado as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func borrar(_ clave: String) {
        SecItemDelete(consulta(clave) as CFDictionary)
    }
}

struct Funcionario: Codable {
    let nombre: String
    let institucion: String
}

@Observable
final class Sesion {
    static let compartida = Sesion()

    var correo: String?
    var funcionario: Funcionario?
    var cargando = false
    var error: String?

    private var accessToken: String?
    private var refreshToken: String?
    private var expira = Date.distantPast

    var activa: Bool { funcionario != nil && accessToken != nil }

    private struct RespuestaToken: Decodable {
        struct Usuario: Decodable { let email: String? }
        let access_token: String
        let refresh_token: String
        let expires_in: Double
        let user: Usuario?
    }

    private init() {
        accessToken = Llavero.leer("access_token")
        refreshToken = Llavero.leer("refresh_token")
        correo = Llavero.leer("correo")
        if let texto = Llavero.leer("expira"), let segundos = Double(texto) {
            expira = Date(timeIntervalSince1970: segundos)
        }
        if let texto = Llavero.leer("funcionario"), let data = texto.data(using: .utf8) {
            funcionario = try? JSONDecoder().decode(Funcionario.self, from: data)
        }
    }

    @MainActor
    func iniciar(correo: String, clave: String) async {
        cargando = true
        error = nil
        defer { cargando = false }
        do {
            try await pedirToken(tipo: "password", cuerpo: ["email": correo.trimmingCharacters(in: .whitespaces).lowercased(), "password": clave])
            let perfiles = try await Nube.funcionarioActual()
            guard let perfil = perfiles.first else {
                await cerrar()
                error = "Esta cuenta existe pero no está autorizada como funcionario municipal."
                return
            }
            funcionario = perfil
            if let data = try? JSONEncoder().encode(perfil), let texto = String(data: data, encoding: .utf8) {
                Llavero.guardar(texto, "funcionario")
            }
        } catch ErrorNube.servidor(let codigo, _) where codigo == 400 || codigo == 401 {
            error = "Correo o contraseña incorrectos."
        } catch {
            self.error = "No se pudo iniciar sesión: \(error.localizedDescription)"
        }
    }

    @MainActor
    func cerrar() async {
        if let token = accessToken {
            _ = try? await Nube.cerrarSesion(token: token)
        }
        accessToken = nil
        refreshToken = nil
        funcionario = nil
        expira = .distantPast
        for clave in ["access_token", "refresh_token", "expira", "funcionario"] {
            Llavero.borrar(clave)
        }
    }

    func tokenValido() async -> String? {
        guard let token = accessToken else { return nil }
        if expira.timeIntervalSinceNow > 60 { return token }
        guard let refresco = refreshToken else { return nil }
        do {
            try await pedirToken(tipo: "refresh_token", cuerpo: ["refresh_token": refresco])
            return accessToken
        } catch {
            await cerrar()
            return nil
        }
    }

    private func pedirToken(tipo: String, cuerpo: [String: String]) async throws {
        let data = try await Nube.autenticar(tipo: tipo, cuerpo: cuerpo)
        let r = try JSONDecoder().decode(RespuestaToken.self, from: data)
        accessToken = r.access_token
        refreshToken = r.refresh_token
        expira = Date.now.addingTimeInterval(r.expires_in)
        if let email = r.user?.email { correo = email }
        Llavero.guardar(r.access_token, "access_token")
        Llavero.guardar(r.refresh_token, "refresh_token")
        Llavero.guardar(String(expira.timeIntervalSince1970), "expira")
        if let correo { Llavero.guardar(correo, "correo") }
    }
}
