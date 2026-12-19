import SwiftUI

struct LoginView: View {
    @Environment(Sesion.self) private var sesion
    @Environment(\.dismiss) private var cerrar
    @State private var correo = ""
    @State private var clave = ""
    @FocusState private var campo: Campo?

    private enum Campo { case correo, clave }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(spacing: 10) {
                        Image(systemName: "building.columns.fill")
                            .font(.system(size: 44))
                            .foregroundStyle(.indigo)
                        Text("Acceso para funcionarios")
                            .font(.title3.weight(.bold))
                        Text("GAD Municipal, SNGR, ECU 911 y Bomberos de Santo Domingo")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                }

                Section("Credenciales") {
                    TextField("Correo institucional", text: $correo)
                        .textContentType(.username)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($campo, equals: .correo)
                        .submitLabel(.next)
                        .onSubmit { campo = .clave }
                    SecureField("Contraseña", text: $clave)
                        .textContentType(.password)
                        .focused($campo, equals: .clave)
                        .submitLabel(.go)
                        .onSubmit { entrar() }
                }

                if let error = sesion.error {
                    Section {
                        Label(error, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                            .font(.subheadline)
                    }
                }

                Section {
                    Button {
                        entrar()
                    } label: {
                        HStack {
                            Spacer()
                            if sesion.cargando { ProgressView() } else { Text("Iniciar sesión").font(.headline) }
                            Spacer()
                        }
                    }
                    .disabled(correo.isEmpty || clave.isEmpty || sesion.cargando)
                } footer: {
                    Text("No hay registro público. Las cuentas las crea el administrador del sistema y solo las cuentas autorizadas pueden cambiar el estado de un reporte. Cada cambio queda registrado con el nombre del funcionario y es visible para la ciudadanía.")
                }
            }
            .navigationTitle("Iniciar sesión")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { cerrar() }
                }
            }
            .onAppear {
                sesion.error = nil
                correo = sesion.correo ?? ""
                campo = correo.isEmpty ? .correo : .clave
            }
            .onChange(of: sesion.activa) { _, activa in
                if activa { cerrar() }
            }
        }
    }

    private func entrar() {
        guard !correo.isEmpty, !clave.isEmpty else { return }
        Task {
            await sesion.iniciar(correo: correo, clave: clave)
            clave = ""
        }
    }
}
