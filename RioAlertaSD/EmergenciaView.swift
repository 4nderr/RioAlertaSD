import SwiftUI

struct EmergenciaView: View {
    @Environment(Ubicacion.self) private var ubicacion
    @Environment(Almacen.self) private var almacen
    @Environment(\.openURL) private var openURL
    @AppStorage("mochila") private var mochilaGuardada = ""
    @State private var sinGPS = false
    @State private var contactos = ContactosEmergencia()
    @State private var nuevoContacto = false
    @State private var elegirDestino = false
    @State private var redactorSMS: SMSPendiente?

    private let mochila = ["Agua (3 litros por persona)", "Linterna y pilas", "Documentos en funda plástica",
                           "Botiquín y medicinas", "Radio a pilas", "Cargador portátil",
                           "Ropa abrigada e impermeable", "Comida no perecible", "Silbato"]

    private let lineas: [(String, String, String)] = [
        ("ECU 911", "911", "phone.fill"),
        ("Cuerpo de Bomberos", "102", "flame.fill"),
        ("Cruz Roja", "131", "cross.case.fill")
    ]

    private func mensaje() -> String? {
        guard let p = ubicacion.actual else {
            ubicacion.solicitar()
            sinGPS = true
            return nil
        }
        let lat = String(format: "%.6f", p.latitude)
        let lon = String(format: "%.6f", p.longitude)
        var cuerpo = "Estoy a salvo. Mi ubicación: https://www.google.com/maps/search/?api=1&query=\(lat),\(lon)"
        if let precision = ubicacion.precision, precision > 0 {
            cuerpo += " (precisión ±\(Int(precision)) m)"
        }
        return cuerpo + " — Río Alerta SD"
    }

    private func codificar(_ texto: String) -> String {
        var permitidos = CharacterSet.urlQueryAllowed
        permitidos.remove(charactersIn: "&=?+#")
        return texto.addingPercentEncoding(withAllowedCharacters: permitidos) ?? ""
    }

    private func whatsapp(a contacto: ContactoEmergencia?) {
        guard let texto = mensaje() else { return }
        let t = codificar(texto)
        let app = contacto.map { "whatsapp://send?phone=\($0.numeroInternacional)&text=\(t)" } ?? "whatsapp://send?text=\(t)"
        let web = contacto.map { "https://wa.me/\($0.numeroInternacional)?text=\(t)" } ?? "https://wa.me/?text=\(t)"
        guard let urlApp = URL(string: app) else { return }
        UIApplication.shared.open(urlApp) { abierta in
            if !abierta, let urlWeb = URL(string: web) { UIApplication.shared.open(urlWeb) }
        }
    }

    private func sms() {
        guard let texto = mensaje() else { return }
        let numeros = contactos.lista.map { "+" + $0.numeroInternacional }
        if RedactorSMS.disponible {
            redactorSMS = SMSPendiente(destinatarios: numeros, texto: texto)
        } else {
            let destino = numeros.isEmpty ? "sms:&body=\(codificar(texto))" : "sms:/open?addresses=\(numeros.joined(separator: ","))&body=\(codificar(texto))"
            if let url = URL(string: destino) { openURL(url) }
        }
    }

    private var marcados: Set<String> {
        Set(mochilaGuardada.split(separator: "|").map(String.init))
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        if let url = URL(string: "tel:911") { openURL(url) }
                    } label: {
                        BotonGrande(titulo: "Llamar al ECU 911", subtitulo: "Peligro inmediato", icono: "phone.fill", color: .red)
                    }
                    Button {
                        if contactos.lista.isEmpty { whatsapp(a: nil) } else { elegirDestino = true }
                    } label: {
                        BotonGrande(titulo: "Estoy a salvo · WhatsApp",
                                    subtitulo: contactos.lista.isEmpty ? "Elige a quién enviar tu ubicación GPS" : "Envía tu ubicación GPS a tus contactos", icono: "message.fill", color: Color(red: 0.07, green: 0.55, blue: 0.29))
                    }
                    Button {
                        sms()
                    } label: {
                        BotonGrande(titulo: "Estoy a salvo · SMS",
                                    subtitulo: contactos.lista.isEmpty ? "Respaldo: funciona sin datos móviles" : (contactos.lista.count == 1 ? "A \(contactos.lista[0].nombre), sin datos móviles" : "A tus \(contactos.lista.count) contactos a la vez, sin datos"), icono: "heart.fill", color: .green)
                    }
                }
                .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)

                Section {
                    ForEach(contactos.lista) { c in
                        HStack(spacing: 12) {
                            Image(systemName: "person.crop.circle.fill")
                                .font(.title2)
                                .foregroundStyle(.indigo)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(c.nombre).font(.subheadline.weight(.semibold))
                                Text("+\(c.numeroInternacional)").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button {
                                whatsapp(a: c)
                            } label: {
                                Image(systemName: "message.fill")
                                    .foregroundStyle(.white)
                                    .frame(width: 34, height: 34)
                                    .background(Color(red: 0.07, green: 0.55, blue: 0.29), in: Circle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Enviar ubicación a \(c.nombre) por WhatsApp")
                            Button {
                                if let url = URL(string: "tel:+\(c.numeroInternacional)") { openURL(url) }
                            } label: {
                                Image(systemName: "phone.fill")
                                    .foregroundStyle(.white)
                                    .frame(width: 34, height: 34)
                                    .background(.blue, in: Circle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Llamar a \(c.nombre)")
                        }
                    }
                    .onDelete { contactos.borrar($0) }
                    Button {
                        nuevoContacto = true
                    } label: {
                        Label("Añadir contacto de emergencia", systemImage: "plus.circle.fill")
                    }
                } header: {
                    Text("Mis contactos de emergencia")
                } footer: {
                    Text(contactos.lista.isEmpty
                         ? "Añade a tu familia para avisarles con un toque. Se guardan solo en este teléfono."
                         : "Desliza a la izquierda para borrar. Se guardan solo en este teléfono.")
                }

                Section {
                    ForEach(almacen.alojamientosOficiales) { a in
                        VStack(alignment: .leading, spacing: 4) {
                            Label(a.nombre, systemImage: "house.lodge.fill")
                                .font(.subheadline.weight(.semibold))
                            Text("\(a.parroquia) · abierto el \(a.apertura) · \(a.personas) personas (\(a.familias) familias)")
                                .font(.caption)
                            Text("Fuente: \(a.fuente)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text("Alojamientos oficiales en Santo Domingo")
                } footer: {
                    Text("Lista publicada por la Secretaría Nacional de Gestión de Riesgos. Puede haber cambiado: confirma con el ECU 911 antes de ir.")
                }

                Section("Contactos") {
                    ForEach(lineas, id: \.1) { c in
                        Button {
                            if let url = URL(string: "tel:\(c.1)") { openURL(url) }
                        } label: {
                            HStack {
                                Label(c.0, systemImage: c.2)
                                Spacer()
                                Text(c.1).font(.headline.monospacedDigit()).foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Section {
                    ForEach(mochila, id: \.self) { item in
                        Button {
                            alternar(item)
                        } label: {
                            Label(item, systemImage: marcados.contains(item) ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(marcados.contains(item) ? .green : .primary)
                        }
                    }
                } header: {
                    HStack {
                        Text("Mochila de emergencia")
                        Spacer()
                        Text("\(marcados.count)/\(mochila.count)")
                    }
                }

                Section("Si el agua sube") {
                    Consejo(icono: "arrow.up.circle.fill", texto: "Sube a un lugar alto y aléjate de ríos y quebradas.")
                    Consejo(icono: "car.fill", texto: "No cruces calles inundadas: 30 cm de agua pueden arrastrar un auto.")
                    Consejo(icono: "exclamationmark.triangle.fill", texto: "Si ves el suelo hundido o agrietado, no pases y repórtalo.")
                    Consejo(icono: "bolt.slash.fill", texto: "Corta la luz y el gas antes de salir de casa.")
                }
            }
            .onAppear { ubicacion.refrescarPreciso() }
            .sheet(isPresented: $nuevoContacto) {
                NuevoContactoView { contactos.agregar($0) }
            }
            .sheet(item: $redactorSMS) { p in
                RedactorSMS(destinatarios: p.destinatarios, texto: p.texto).ignoresSafeArea()
            }
            .confirmationDialog("¿A quién avisas que estás a salvo?", isPresented: $elegirDestino, titleVisibility: .visible) {
                ForEach(contactos.lista) { c in
                    Button(c.nombre) { whatsapp(a: c) }
                }
                Button("Elegir otro chat o grupo en WhatsApp") { whatsapp(a: nil) }
                Button("Cancelar", role: .cancel) {}
            } message: {
                Text("WhatsApp abre el chat con el mensaje y tu ubicación listos; solo toca enviar.")
            }
            .alert("No se obtuvo tu ubicación GPS", isPresented: $sinGPS) {
                Button("Abrir Ajustes") { if let u = URL(string: UIApplication.openSettingsURLString) { openURL(u) } }
                Button("Entendido", role: .cancel) {}
            } message: {
                Text(ubicacion.permisoDenegado
                     ? "Río Alerta no tiene permiso de ubicación. Actívalo en Ajustes para enviar dónde estás."
                     : "Aún no hay señal GPS. Sal a un lugar abierto y vuelve a intentarlo en unos segundos.")
            }
            .navigationTitle("Emergencia")
        }
    }

    private func alternar(_ item: String) {
        var s = marcados
        if s.contains(item) { s.remove(item) } else { s.insert(item) }
        mochilaGuardada = s.joined(separator: "|")
    }
}

struct BotonGrande: View {
    let titulo: String
    let subtitulo: String
    let icono: String
    let color: Color

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icono).font(.title)
            VStack(alignment: .leading) {
                Text(titulo).font(.title3.weight(.bold))
                Text(subtitulo).font(.caption)
            }
            Spacer()
        }
        .padding(18)
        .foregroundStyle(.white)
        .background(color.gradient, in: RoundedRectangle(cornerRadius: 18))
    }
}

struct Consejo: View {
    let icono: String
    let texto: String

    var body: some View {
        Label(texto, systemImage: icono).font(.subheadline)
    }
}

struct SMSPendiente: Identifiable {
    let id = UUID()
    let destinatarios: [String]
    let texto: String
}
