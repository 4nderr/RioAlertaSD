import SwiftUI

struct AtencionMunicipal: View {
    @Environment(Almacen.self) private var almacen
    @Environment(Sesion.self) private var sesion
    let reporte: Reporte

    @State private var historial: [EventoAtencion] = []
    @State private var nota = ""
    @State private var enviando = false
    @State private var error: String?
    @State private var confirmarAtendido = false

    private var estado: EstadoMunicipal { reporte.estadoMunicipal ?? .pendiente }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Respuesta del municipio").font(.headline)

            HStack(spacing: 10) {
                Image(systemName: estado.icono)
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(estado.color, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(estado.titulo).font(.subheadline.weight(.bold)).foregroundStyle(estado.color)
                    if let responsable = reporte.responsable {
                        Text(responsable).font(.caption).foregroundStyle(.secondary)
                    } else if reporte.estado == .escalado {
                        Text("Escalado hace \(reporte.diasSinAtender) días sin respuesta").font(.caption).foregroundStyle(.red)
                    }
                }
            }

            if !historial.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(historial) { e in
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: e.estado.icono).foregroundStyle(e.estado.color).frame(width: 18)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(e.estado.titulo).font(.caption.weight(.bold))
                                Text("\(e.funcionario) · \(e.institucion)").font(.caption2).foregroundStyle(.secondary)
                                Text(e.fecha.formatted(date: .abbreviated, time: .shortened)).font(.caption2).foregroundStyle(.secondary)
                                if let n = e.nota {
                                    Text("“\(n)”").font(.caption).italic()
                                }
                            }
                        }
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12))
            }

            Text("Historial público: cualquier ciudadano ve quién atendió el reporte y cuándo.")
                .font(.caption2)
                .foregroundStyle(.secondary)

            if sesion.activa && estado != .atendido {
                accionesFuncionario
            }
        }
        .padding(16)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18))
        .task(id: reporte.actualizadoMunicipal) { await cargarHistorial() }
        .confirmationDialog("¿Confirmas que el problema fue resuelto en el lugar?", isPresented: $confirmarAtendido, titleVisibility: .visible) {
            Button("Sí, marcar como atendido") { Task { await cambiar(.atendido) } }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("El reporte saldrá de la lista de pendientes y quedará registrado a tu nombre.")
        }
    }

    private var accionesFuncionario: some View {
        VStack(alignment: .leading, spacing: 10) {
            Divider()
            Label("Actuando como \(sesion.funcionario?.nombre ?? "")", systemImage: "person.badge.shield.checkmark.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.indigo)
            TextField("Nota para la ciudadanía (opcional)", text: $nota, axis: .vertical)
                .lineLimit(2...4)
                .textFieldStyle(.roundedBorder)
            HStack {
                if estado == .pendiente {
                    botón(.recibido)
                }
                if estado != .enAtencion {
                    botón(.enAtencion)
                }
                Button {
                    confirmarAtendido = true
                } label: {
                    Label("Atendido", systemImage: EstadoMunicipal.atendido.icono)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)
            }
            .disabled(enviando)
            if enviando { ProgressView().frame(maxWidth: .infinity) }
            if let error {
                Text(error).font(.caption).foregroundStyle(.red)
            }
        }
    }

    private func botón(_ e: EstadoMunicipal) -> some View {
        Button {
            Task { await cambiar(e) }
        } label: {
            Label(e == .recibido ? "Recibido" : "En atención", systemImage: e.icono)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .tint(e.color)
    }

    private func cargarHistorial() async {
        guard Nube.configurada else { return }
        historial = (try? await Nube.historial(reporte.id)) ?? []
    }

    @MainActor
    private func cambiar(_ nuevo: EstadoMunicipal) async {
        enviando = true
        error = nil
        defer { enviando = false }
        do {
            try await almacen.actualizarAtencion(reporte.id, estado: nuevo, nota: nota)
            nota = ""
            await cargarHistorial()
        } catch ErrorNube.servidor(let codigo, _) where codigo == 401 || codigo == 403 {
            error = "Tu sesión no tiene permiso. Vuelve a iniciar sesión."
        } catch {
            self.error = "No se pudo guardar: \(error.localizedDescription)"
        }
    }
}
