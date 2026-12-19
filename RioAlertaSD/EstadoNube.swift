import SwiftUI

struct EstadoNube: View {
    @Environment(Almacen.self) private var almacen

    var body: some View {
        HStack(spacing: 8) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(texto).font(.caption.weight(.semibold))
            if almacen.sincronizando { ProgressView().controlSize(.mini) }
            if !almacen.pendientes.isEmpty {
                Text("· \(almacen.pendientes.count) por subir").font(.caption).foregroundStyle(.orange)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 6)
        .background(color.opacity(0.12), in: Capsule())
        .foregroundStyle(.primary)
    }

    private var color: Color {
        if !Nube.configurada { return .gray }
        return almacen.enLinea ? .green : .orange
    }

    private var texto: String {
        if !Nube.configurada { return "Modo local: reportes solo en este teléfono" }
        if almacen.enLinea, let hora = almacen.ultimaSincronizacion {
            return "En línea · \(almacen.reportes.count) reportes · \(hora.formatted(date: .omitted, time: .shortened))"
        }
        return almacen.ultimaSincronizacion == nil ? "Conectando con el servidor…" : "Sin conexión: se subirán al volver la señal"
    }
}
