import Foundation
import CoreLocation
import Observation

@Observable
final class Ubicacion: NSObject, CLLocationManagerDelegate {
    var real: CLLocationCoordinate2D?
    var simulada: CLLocationCoordinate2D?
    var actual: CLLocationCoordinate2D? { simulada ?? real }
    var esSimulada: Bool { simulada != nil }
    var clave: String {
        guard let p = actual else { return "-" }
        return String(format: "%.5f,%.5f", p.latitude, p.longitude)
    }
    var precision: CLLocationAccuracy?
    var fechaLectura: Date?
    var permisoDenegado = false
    private let gestor = CLLocationManager()

    override init() {
        super.init()
        gestor.delegate = self
        gestor.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    func solicitar() {
        gestor.requestWhenInUseAuthorization()
        gestor.startUpdatingLocation()
    }

    func refrescarPreciso() {
        gestor.desiredAccuracy = kCLLocationAccuracyBest
        gestor.requestLocation()
    }

    var estaEnSantoDomingo: Bool {
        guard let actual else { return false }
        return Geo.distancia(actual, Geo.centroSantoDomingo) < 40_000
    }

    var efectiva: CLLocationCoordinate2D {
        estaEnSantoDomingo ? actual! : Geo.centroSantoDomingo
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let ultima = locations.last else { return }
        real = ultima.coordinate
        precision = ultima.horizontalAccuracy
        fechaLectura = ultima.timestamp
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        permisoDenegado = manager.authorizationStatus == .denied || manager.authorizationStatus == .restricted
        if manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways {
            manager.startUpdatingLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}
