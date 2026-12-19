import SwiftUI

struct EventoCronologia: Identifiable {
    let id = UUID()
    let fecha: String
    let real: String
    let conRioAlerta: String?
    let tragedia: Bool
}

struct CronologiaBus: View {
    let dias: Int

    private var eventos: [EventoCronologia] {
        [
            EventoCronologia(fecha: "18 oct", real: "Se detecta el hundimiento en Av. De los Colonos y Esmeraldas.",
                             conRioAlerta: "Un vecino lo reporta con foto. Queda visible en el mapa para todos.", tragedia: false),
            EventoCronologia(fecha: "25 oct", real: "Sin respuesta registrada.",
                             conRioAlerta: "Con 5 confirmaciones se escala solo al municipio y al ECU 911.", tragedia: false),
            EventoCronologia(fecha: "16 nov", real: "Lluvias intensas agravan el socavón.",
                             conRioAlerta: "El semáforo pasa a ALTO: alerta a vecinos y conductores de la zona.", tragedia: false),
            EventoCronologia(fecha: "2 dic", real: "Un bus interprovincial cae al socavón: 2 fallecidos y 13 heridos.",
                             conRioAlerta: "Tras 38 días con aviso público y escalado, la vía debía estar cerrada.", tragedia: true),
            EventoCronologia(fecha: "Hoy", real: "\(dias) días desde el primer aviso.", conRioAlerta: nil, tragedia: false)
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("¿Se pudo evitar?").font(.title3.weight(.bold))
            HStack(spacing: 16) {
                Label("Lo que pasó", systemImage: "circle.fill").foregroundStyle(.red)
                Label("Con Río Alerta", systemImage: "circle.fill").foregroundStyle(.indigo)
            }
            .font(.caption.weight(.semibold))

            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(eventos.enumerated()), id: \.element.id) { indice, e in
                    HStack(alignment: .top, spacing: 12) {
                        VStack(spacing: 0) {
                            Circle()
                                .fill(e.tragedia ? Color.red : Color.primary.opacity(0.7))
                                .frame(width: e.tragedia ? 16 : 12, height: e.tragedia ? 16 : 12)
                                .padding(.top, 4)
                            if indice < eventos.count - 1 {
                                Rectangle().fill(Color.secondary.opacity(0.3)).frame(width: 2)
                            }
                        }
                        .frame(width: 16)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(e.fecha).font(.caption.weight(.heavy)).foregroundStyle(.secondary)
                            Text(e.real)
                                .fixedSize(horizontal: false, vertical: true)
                                .font(.subheadline.weight(e.tragedia ? .bold : .regular))
                                .foregroundStyle(e.tragedia ? .red : .primary)
                            if let alterno = e.conRioAlerta {
                                Label {
                                    Text(alterno).fixedSize(horizontal: false, vertical: true)
                                } icon: {
                                    Image(systemName: "checkmark.shield.fill")
                                }
                                    .font(.caption)
                                    .foregroundStyle(.indigo)
                                    .padding(8)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(.indigo.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
                            }
                        }
                        .padding(.bottom, 16)
                    }
                }
            }
            Text("Escenario hipotético basado en las fechas publicadas por la prensa.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18))
    }
}
