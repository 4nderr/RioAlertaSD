import SwiftUI
import Observation
import ContactsUI
import MessageUI

struct ContactoEmergencia: Identifiable, Codable, Hashable {
    var id = UUID()
    var nombre: String
    var telefono: String

    var numeroInternacional: String {
        var digitos = telefono.filter(\.isNumber)
        if telefono.trimmingCharacters(in: .whitespaces).hasPrefix("+") { return digitos }
        if digitos.hasPrefix("00") { digitos.removeFirst(2); return digitos }
        if digitos.hasPrefix("593") { return digitos }
        if digitos.hasPrefix("0") { digitos.removeFirst() }
        return "593" + digitos
    }

    var esValido: Bool { numeroInternacional.count >= 11 }
}

@Observable
final class ContactosEmergencia {
    private(set) var lista: [ContactoEmergencia] = []
    private let clave = "contactosEmergencia"

    init() {
        if let data = UserDefaults.standard.data(forKey: clave),
           let guardados = try? JSONDecoder().decode([ContactoEmergencia].self, from: data) {
            lista = guardados
        }
    }

    func agregar(_ c: ContactoEmergencia) {
        guard !lista.contains(where: { $0.numeroInternacional == c.numeroInternacional }) else { return }
        lista.append(c)
        guardar()
    }

    func borrar(_ indices: IndexSet) {
        lista.remove(atOffsets: indices)
        guardar()
    }

    private func guardar() {
        if let data = try? JSONEncoder().encode(lista) {
            UserDefaults.standard.set(data, forKey: clave)
        }
    }
}

struct NuevoContactoView: View {
    @Environment(\.dismiss) private var cerrar
    let alGuardar: (ContactoEmergencia) -> Void
    @State private var nombre = ""
    @State private var telefono = ""
    @State private var mostrarAgenda = false

    private var borrador: ContactoEmergencia { ContactoEmergencia(nombre: nombre.trimmingCharacters(in: .whitespaces), telefono: telefono) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Button {
                        mostrarAgenda = true
                    } label: {
                        Label("Elegir de mis contactos", systemImage: "person.crop.circle.badge.plus")
                    }
                }
                Section {
                    TextField("Nombre (ej. Mamá)", text: $nombre)
                        .textContentType(.name)
                    TextField("Celular (ej. 0991234567)", text: $telefono)
                        .keyboardType(.phonePad)
                        .textContentType(.telephoneNumber)
                } header: {
                    Text("O escríbelo")
                } footer: {
                    if !telefono.isEmpty {
                        Text(borrador.esValido ? "WhatsApp: +\(borrador.numeroInternacional)" : "Número incompleto")
                            .foregroundStyle(borrador.esValido ? Color.secondary : Color.red)
                    } else {
                        Text("Los números de Ecuador que empiezan con 09 se convierten solos a +593. Se guarda solo en este teléfono.")
                    }
                }
            }
            .navigationTitle("Contacto de emergencia")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { cerrar() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        alGuardar(borrador)
                        cerrar()
                    }
                    .disabled(borrador.nombre.isEmpty || !borrador.esValido)
                }
            }
            .sheet(isPresented: $mostrarAgenda) {
                SelectorContacto { n, t in
                    nombre = n
                    telefono = t
                }
                .ignoresSafeArea()
            }
        }
    }
}

struct SelectorContacto: UIViewControllerRepresentable {
    let alElegir: (String, String) -> Void

    func makeCoordinator() -> Coordinador { Coordinador(alElegir: alElegir) }

    func makeUIViewController(context: Context) -> CNContactPickerViewController {
        let picker = CNContactPickerViewController()
        picker.delegate = context.coordinator
        picker.displayedPropertyKeys = [CNContactPhoneNumbersKey]
        picker.predicateForEnablingContact = NSPredicate(format: "phoneNumbers.@count > 0")
        picker.predicateForSelectionOfContact = NSPredicate(format: "phoneNumbers.@count == 1")
        return picker
    }

    func updateUIViewController(_ uiViewController: CNContactPickerViewController, context: Context) {}

    final class Coordinador: NSObject, CNContactPickerDelegate {
        let alElegir: (String, String) -> Void
        init(alElegir: @escaping (String, String) -> Void) { self.alElegir = alElegir }

        func contactPicker(_ picker: CNContactPickerViewController, didSelect contact: CNContact) {
            guard let numero = contact.phoneNumbers.first?.value.stringValue else { return }
            alElegir(CNContactFormatter.string(from: contact, style: .fullName) ?? "Contacto", numero)
        }

        func contactPicker(_ picker: CNContactPickerViewController, didSelect contactProperty: CNContactProperty) {
            guard let numero = (contactProperty.value as? CNPhoneNumber)?.stringValue else { return }
            alElegir(CNContactFormatter.string(from: contactProperty.contact, style: .fullName) ?? "Contacto", numero)
        }
    }
}

struct RedactorSMS: UIViewControllerRepresentable {
    let destinatarios: [String]
    let texto: String
    @Environment(\.dismiss) private var cerrar

    static var disponible: Bool { MFMessageComposeViewController.canSendText() }

    func makeCoordinator() -> Coordinador { Coordinador(cerrar: { cerrar() }) }

    func makeUIViewController(context: Context) -> MFMessageComposeViewController {
        let vc = MFMessageComposeViewController()
        vc.recipients = destinatarios
        vc.body = texto
        vc.messageComposeDelegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ uiViewController: MFMessageComposeViewController, context: Context) {}

    final class Coordinador: NSObject, MFMessageComposeViewControllerDelegate {
        let cerrar: () -> Void
        init(cerrar: @escaping () -> Void) { self.cerrar = cerrar }

        func messageComposeViewController(_ controller: MFMessageComposeViewController, didFinishWith result: MessageComposeResult) {
            cerrar()
        }
    }
}
