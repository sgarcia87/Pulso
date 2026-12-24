import SwiftUI

struct HelpSheet: View {
    @Environment(\.dismiss) var dismiss
    var body: some View {
        VStack(alignment:.leading,spacing:10) {
            Text("Seguimiento continuo").font(.title.bold())
            item("sun.max","Encuadre","Usa luz suave de frente y deja visible la parte alta del pecho. La imagen mantiene el plano completo al elegir una cara o una zona de la ropa.")
            item("person.2","Varias caras","Haz clic en un recuadro. La marca verde sigue a la persona elegida aunque entre otra. Cambiar rostro inicia otra sesión. Mide solo con su permiso.")
            item("chart.xyaxis.line","Pulso y evolución","La barra reúne 12 s de imagen. Después se comprueba la señal cada segundo. Si faltan las ppm, mira el aviso bajo tu cara y pulsa Copiar diagnóstico para obtener los datos técnicos.")
            item("waveform.path","Variabilidad del pulso (PRV)","Indica cuánto varían los intervalos entre pulsos ópticos consecutivos. Requiere 30 s de señal y unos 20 fotogramas por segundo. Puede faltar aunque veas las ppm.")
            item("lungs","Respiración por movimiento","Deja visible el pecho y espera de 20 a 30 s. Si falta señal, pulsa Elegir zona y haz clic en el borde de tu camiseta. Auto recupera la búsqueda automática.")
            item("viewfinder.circle","Si se pierde la señal","La cifra gris es la última lectura válida. Pulso vuelve a medir automáticamente. Si las caras se cruzan y la app lo pide, vuelve a elegir una.")
            item("pip","Mantén las ppm visibles","Ventana mini sigue midiendo aunque la cierres. Para apagar la cámara, pulsa Detener, minimiza la ventana principal u oculta la app.")
            item("lock","Tus datos","El vídeo se procesa en el Mac sin guardarlo ni enviarlo. El historial y el CSV incluyen solo el pulso. Al salir se borra el historial y se conservan los archivos exportados.")
            HStack { Spacer(); Button("Entendido"){dismiss()}.buttonStyle(ActionStyle()).keyboardShortcut(.defaultAction) }
        }.frame(width:580).padding(28).foregroundStyle(Color.ink).background(.white).preferredColorScheme(.light)
    }
    func item(_ icon: String,_ title: String,_ body: String) -> some View {
        HStack(alignment:.top,spacing:15) {
            Image(systemName:icon).font(.system(size:20)).frame(width:26).foregroundStyle(Color.accent)
            VStack(alignment:.leading,spacing:4) {
                Text(title).font(.system(size:15,weight:.semibold))
                Text(body).font(.system(size:14)).lineSpacing(2).foregroundStyle(Color.muted).fixedSize(horizontal:false,vertical:true)
            }
        }
    }
}

struct HistorySheet: View {
    @ObservedObject var model: Session
    @Environment(\.dismiss) var dismiss
    var body: some View {
        VStack(alignment:.leading,spacing:18) {
            HStack {
                Text("Historial de pulso").font(.title.bold())
                Spacer()
                Button("Cerrar") { dismiss() }.buttonStyle(ActionStyle()).keyboardShortcut(.cancelAction)
            }
            Text("Las lecturas se borran al salir. El CSV contiene datos de salud sin cifrar. Guárdalo en un lugar privado.")
                .font(.system(size:14)).foregroundStyle(Color.muted).fixedSize(horizontal:false,vertical:true)
            line(["Sesión","Hora","Duración","Pulso","Zonas"])
                .font(.system(size:13,weight:.semibold)).foregroundStyle(Color.muted)
            Divider()
            if model.journal.rows.isEmpty {
                ContentUnavailableView("Aún no hay lecturas",systemImage:"waveform.path",description:Text("Inicia una medición y espera la primera lectura estable."))
            } else {
                ScrollView {
                    LazyVStack(alignment:.leading,spacing:12) {
                        ForEach(model.journal.rows.reversed()) { row in
                            line([String(row.run),row.date.formatted(.dateTime.hour().minute().second()),
                                  clockText(row.time),"\(row.value.bpm) ppm","\(row.value.agreement) de 3"])
                                .font(.system(size:14)).monospacedDigit()
                            Divider()
                        }
                    }
                }
            }
            Spacer(minLength:0)
            HStack {
                Button("Vaciar historial"){model.confirm=true}.buttonStyle(ActionStyle(danger:true))
                Spacer()
                Button {model.export()} label: {Label("Exportar CSV",systemImage:"square.and.arrow.up")}
                    .buttonStyle(ActionStyle(strong:true))
            }.disabled(model.journal.rows.isEmpty)
        }
        .frame(width:665,height:418).padding(26).foregroundStyle(Color.ink).background(.white).preferredColorScheme(.light)
        .alert("¿Borrar todo el historial?",isPresented:$model.confirm) {
            Button("Cancelar",role:.cancel){}
            Button("Borrar",role:.destructive){model.wipe()}
        } message:{Text("Se borrarán las lecturas de todas las sesiones abiertas. Los CSV exportados se conservan.")}
        .alert("No se pudo guardar el CSV",isPresented:$model.exportError) {
            Button("Aceptar",role:.cancel){}
        } message:{Text("Elige otro destino. Los datos siguen en el historial.")}
    }
    func line(_ values:[String]) -> some View {
        HStack(spacing:4) {
            ForEach(values.indices,id:\.self) { i in
                Text(values[i]).frame(width:[100.0,112,151,134,126][i],alignment:.leading)
            }
        }
    }
}
