import SwiftUI
import PhotosUI
import MapKit

struct ReportarView: View {
    @Environment(Almacen.self) private var almacen
    @Environment(Ubicacion.self) private var ubicacion

    @State private var tipo: TipoIncidente = .socavon
    @State private var titulo = ""
    @State private var descripcion = ""
    @State private var nivel: NivelAgua = .ninguno
    @State private var fotoItem: PhotosPickerItem?
    @State private var fotoData: Data?
    @State private var enviado = false
    @State private var camara: MapCameraPosition = .region(MKCoordinateRegion(center: Geo.centroSantoDomingo, latitudinalMeters: 600, longitudinalMeters: 600))
    @State private var punto: CLLocationCoordinate2D?
    @FocusState private var escribiendo: Bool

    private var puntoElegido: CLLocationCoordinate2D { punto ?? ubicacion.efectiva }

    var body: some View {
        NavigationStack {
            Form {
                Section("¿Qué está pasando?") {
                    Picker("Tipo", selection: $tipo) {
                        ForEach(TipoIncidente.allCases) { t in
                            Label(t.rawValue, systemImage: t.icono).tag(t)
                        }
                    }
                    TextField("Título corto (ej. Hueco crece en mi calle)", text: $titulo)
                        .focused($escribiendo)
                    TextField("Describe lo que ves", text: $descripcion, axis: .vertical)
                        .lineLimit(3...6)
                        .focused($escribiendo)
                }

                Section("Nivel del agua") {
                    Picker("Nivel", selection: $nivel) {
                        ForEach(NivelAgua.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }

                Section("Foto") {
                    PhotosPicker(selection: $fotoItem, matching: .images) {
                        Label(fotoData == nil ? "Adjuntar foto" : "Cambiar foto", systemImage: "camera.fill")
                    }
                    if let fotoData, let img = UIImage(data: fotoData) {
                        Image(uiImage: img).resizable().scaledToFill()
                            .frame(height: 160).clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }

                Section {
                    ZStack {
                        Map(position: $camara, bounds: Geo.limitesEcuador) {
                            UserAnnotation()
                        }
                        .onMapCameraChange(frequency: .continuous) { contexto in
                            punto = contexto.region.center
                        }
                        Image(systemName: "mappin.circle.fill")
                            .font(.system(size: 40))
                            .foregroundStyle(.white, tipo.color)
                            .shadow(radius: 3)
                            .offset(y: -20)
                            .allowsHitTesting(false)
                    }
                    .frame(height: 280)
                    .listRowInsets(EdgeInsets())
                    Button("Volver a mi ubicación", systemImage: "location.fill") {
                        centrar()
                    }
                } header: {
                    Text("Ubicación del incidente")
                } footer: {
                    if Geo.estaEnEcuador(puntoElegido) {
                        Text("Mueve el mapa hasta que el pin quede sobre el incidente. Pellizca para acercar. \(String(format: "%.5f, %.5f", puntoElegido.latitude, puntoElegido.longitude))")
                    } else {
                        Label("El pin está fuera de Ecuador. Río Alerta solo recibe reportes dentro del país.", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                    }
                }

                Section {
                    Button {
                        enviar()
                    } label: {
                        Label("Enviar reporte", systemImage: "paperplane.fill")
                            .frame(maxWidth: .infinity)
                            .font(.headline)
                    }
                    .disabled(titulo.trimmingCharacters(in: .whitespaces).isEmpty || !Geo.estaEnEcuador(puntoElegido))
                } footer: {
                    Text("Con 5 confirmaciones de vecinos, o 3 confirmaciones y una semana sin atención, el reporte se escala automáticamente al municipio y al ECU 911.")
                }
            }
            .navigationTitle("Nuevo reporte")
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Listo") { escribiendo = false }
                        .fontWeight(.semibold)
                }
            }
            .onAppear { if punto == nil { centrar() } }
            .onChange(of: fotoItem) {
                Task {
                    guard let data = try? await fotoItem?.loadTransferable(type: Data.self) else { fotoData = nil; return }
                    fotoData = ReportarView.comprimir(data)
                }
            }
            .alert("Reporte enviado", isPresented: $enviado) {
                Button("Listo", role: .cancel) {}
            } message: {
                Text("Ya aparece en el mapa. Pide a tus vecinos que lo confirmen para escalarlo más rápido.")
            }
        }
    }

    private func enviar() {
        escribiendo = false
        let p = puntoElegido
        guard Geo.estaEnEcuador(p) else { return }
        almacen.agregar(Reporte(tipo: tipo, titulo: titulo, descripcion: descripcion.isEmpty ? "Sin descripción." : descripcion,
                                latitud: p.latitude, longitud: p.longitude, fecha: .now, nivelAgua: nivel,
                                confirmaciones: 1, atendido: false, fotoData: fotoData, esHistorico: false, fuente: nil))
        titulo = ""
        descripcion = ""
        nivel = .ninguno
        fotoItem = nil
        fotoData = nil
        enviado = true
        centrar()
    }

    static func comprimir(_ data: Data) -> Data? {
        guard let imagen = UIImage(data: data) else { return nil }
        let lado: CGFloat = 800
        let escala = min(1, lado / max(imagen.size.width, imagen.size.height))
        let tamano = CGSize(width: imagen.size.width * escala, height: imagen.size.height * escala)
        let formato = UIGraphicsImageRendererFormat()
        formato.scale = 1
        let reducida = UIGraphicsImageRenderer(size: tamano, format: formato).image { _ in
            imagen.draw(in: CGRect(origin: .zero, size: tamano))
        }
        return reducida.jpegData(compressionQuality: 0.5)
    }

    private func centrar() {
        let centro = ubicacion.efectiva
        punto = centro
        camara = .region(MKCoordinateRegion(center: centro, latitudinalMeters: 600, longitudinalMeters: 600))
    }
}
