import SwiftUI
import AppKit

struct ActionStyle: ButtonStyle {
    var strong = false
    var danger = false
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration:Configuration) -> some View {
        let color = danger ? Color(0xB53B43) : Color.accent
        return configuration.label
            .font(.system(size:strong ? 16:14,weight:.semibold))
            .foregroundStyle(strong ? Color.white : color)
            .padding(.horizontal,strong ? 20:14)
            .frame(height:strong ? 49:38)
            .background(strong ? color : color.opacity(0.08),in:RoundedRectangle(cornerRadius:12))
            .opacity(configuration.isPressed ? 0.72 : enabled ? 1:0.47)
            .contentShape(Rectangle())
    }
}
extension View {
    func panel() -> some View {
        self.background(.white,in:RoundedRectangle(cornerRadius:22))
            .overlay(RoundedRectangle(cornerRadius:22).strokeBorder(Color.border,lineWidth:1))
            .shadow(color:Color.ink.opacity(0.035),radius:9,y:3)
    }
}
struct Header: View {
    @ObservedObject var model: Session
    var body: some View {
        HStack(spacing:12) {
            Image(systemName:"waveform.path.ecg").font(.system(size:22,weight:.semibold))
                .foregroundStyle(Color.aqua).frame(width:40,height:40)
                .background(Color.ink,in:RoundedRectangle(cornerRadius:13))
            Text("Pulso").font(.system(size:25,weight:.bold,design:.rounded))
            Text("Versión 0.12").font(.system(size:15,weight:.medium)).foregroundStyle(Color.muted)
                .padding(.leading,11).overlay(alignment:.leading){Rectangle().fill(Color.border).frame(width:1,height:19)}
            Spacer()
            Button { model.toggleMini() } label: {
                Label(model.floating ? "Cerrar mini":"Ventana mini",systemImage:model.floating ? "pin.fill":"pip")
            }.buttonStyle(ActionStyle()).disabled(model.phase != .live)
                .help("Muestra las ppm por encima de las demás ventanas durante la medición")
            Button { model.sheet = .help } label: { Label("Cómo funciona",systemImage:"questionmark.circle") }
                .buttonStyle(.plain).foregroundStyle(Color.muted).padding(.trailing,6).disabled(model.active)
            Button { model.sheet = .history } label: {
                Label("Historial (\(model.journal.rows.count))",systemImage:"clock.arrow.circlepath")
            }.buttonStyle(ActionStyle()).disabled(model.active)
        }
    }
}
struct CameraPanel: View {
    @ObservedObject var model: Session
    var title: String {
        switch model.phase {
        case .idle: return "Encuadra el rostro y la parte alta del pecho"
        case .permission: return "Esperando permiso de cámara"
        case .live:
            if model.switchingFace {return "Elige otro rostro"}
            return model.pickingArea ? "Elige la zona de respiración" : model.snap.title
        case .done: return "Seguimiento detenido"
        case .failed: return model.denied ? "Permiso de cámara pendiente" : "Sin lectura"
        }
    }
    var subtitle: String {
        switch model.phase {
        case .idle:return "Usa luz suave de frente. Si hay varias caras, elige una con un clic."
        case .permission:return "Autoriza el acceso para empezar."
        case .live:
            if model.switchingFace {return "Al elegir otra persona, empezará una sesión nueva."}
            return model.pickingArea ? "Haz clic en la ropa, justo debajo de la cara." : model.snap.hint
        case .done:return "La cámara está apagada. Puedes iniciar otra sesión."
        case .failed:return model.reason
        }
    }
    var body: some View {
        let running = model.phase == .live
        ZStack {
            if running { CameraView(snap:model.snap,selecting:model.pickingArea,onPick:model.chooseBreathArea,choosingFace:model.choosingFace,onFace:model.chooseFace) } else { FaceArt() }
            VStack(spacing:0) {
                HStack {
                    Label(running ? "Cámara activa":"Cámara apagada",systemImage:running ? "video.fill":"video.slash")
                        .foregroundStyle(running ? Color.aqua : .white)
                    Spacer(minLength:2)
                    if model.canSwitch {
                        Button {model.toggleFaceMenu()} label: {
                            Label(model.switchingFace ? "Cancelar":"Cambiar rostro",
                                  systemImage:model.switchingFace ? "xmark":"person.crop.rectangle")
                                .font(.system(size:12.5,weight:.semibold)).foregroundStyle(Color.ink)
                                .padding(.horizontal,11).padding(.vertical,6).background(Color.aqua,in:Capsule())
                        }.buttonStyle(.plain)
                    } else {
                        Label("Solo en tu Mac",systemImage:"lock.fill").foregroundStyle(Color(0xC5DFDB))
                    }
                }.font(.system(size:13,weight:.medium)).padding(.horizontal,20).frame(height:52)
                    .background(LinearGradient(colors:[.black.opacity(running ? 0.58:0.06),.clear],startPoint:.top,endPoint:.bottom))
                Spacer().allowsHitTesting(false)
                VStack(spacing:7) {
                    Text(title).font(.system(size:17,weight:.semibold)).multilineTextAlignment(.center)
                    Text(subtitle).font(.system(size:13)).foregroundStyle(Color(0xCEE0DE))
                        .multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
                    if model.denied {
                        Button("Abrir ajustes de cámara") {
                            if let url=URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") {
                                NSWorkspace.shared.open(url)
                            }
                        }.buttonStyle(.plain).foregroundStyle(Color.aqua).underline().padding(.top,3)
                    }
                }.frame(maxWidth:.infinity).padding(.horizontal,22).padding(.bottom,16).padding(.top,40)
                    .background(LinearGradient(colors:[.clear,Color(0x071C20).opacity(0.86),Color(0x071C20).opacity(0.98)],startPoint:.top,endPoint:.bottom))
                    .allowsHitTesting(!running)
            }.foregroundStyle(.white)
        }.clipShape(RoundedRectangle(cornerRadius:22))
    }
}
struct PulsePanel: View {
    @ObservedObject var model: Session
    var status: String {
        switch model.phase {
        case .idle: return "Sin iniciar"
        case .permission: return "Permiso"
        case .live: return model.snap.choosingFace ? "Elige rostro" : model.fresh ? "En directo" : model.journal.latest != nil ? "Recuperando" : model.snap.progress>=1 ? "Verificando" : "Preparando"
        case .done: return "Detenido"
        case .failed: return "Interrumpido"
        }
    }
    var body: some View {
        let live = model.phase == .live
        let isOld = !model.fresh && model.journal.latest != nil
        let acquiring = live && model.snap.progress < 1 && !model.snap.choosingFace
        VStack(alignment:.leading,spacing:0) {
            HStack(spacing:18) {
                VStack(alignment:.leading,spacing:0) {
                    HStack(spacing:7) {
                        Image(systemName:"heart.fill").font(.system(size:17)).foregroundStyle(Color(0xE26A68))
                        Text("Pulso").font(.system(size:17,weight:.semibold))
                        Spacer(minLength:3)
                        Text(status).font(.system(size:12,weight:.semibold))
                            .foregroundStyle(model.fresh ? Color.accent : live && isOld ? Color(0x91430B) : Color.muted)
                            .padding(.horizontal,10).padding(.vertical,4)
                            .background(live && isOld ? Color(0xFFF0D7) : Color(0xEFF5F3),in:Capsule())
                    }
                    HStack(alignment:.firstTextBaseline,spacing:8) {
                        Text(model.valueText).font(.system(size:68,weight:.medium,design:.rounded))
                            .monospacedDigit().foregroundStyle(model.fresh ? Color.accent : isOld ? Color.muted : Color.ink)
                        Text("ppm").font(.system(size:19,weight:.medium)).foregroundStyle(Color.muted)
                    }.lineLimit(1).minimumScaleFactor(0.85)
                    Text(model.context).font(.system(size:13,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.85)
                        .foregroundStyle(live && isOld ? Color(0x91430B):Color.muted)
                }.frame(maxWidth:.infinity,alignment:.leading)
                Divider().frame(height:96)
                VariationView(model:model)
            }.padding(.bottom,16)
            HStack {
                Text("Señal óptica").fontWeight(.medium)
                Spacer()
                if model.fresh, let r = model.snap.reading { Text("\(r.agreement) de 3 zonas coinciden").help("La máscara se ilumina con los picos de la señal óptica. Las zonas grises quedan fuera del cálculo.") }
                else if live && model.snap.face {
                    let rate=model.snap.fps>0 ? "\(model.snap.fps) fps · ":""
                    Text("\(rate)\(model.snap.mask.nonzeroBitCount)/3 zonas visibles").monospacedDigit()
                } else {Text(model.snap.trace.isEmpty ? "En espera":"Último tramo")}
            }.font(.system(size:13)).foregroundStyle(Color.muted)
            Wave(values:model.snap.trace,live:live).frame(minHeight:52,maxHeight:.infinity).padding(.top,8)
            HStack {
                indicator("Rostro",model.snap.face)
                Spacer()
                indicator("Luz",model.snap.light)
                Spacer()
                indicator(model.snap.tracking ? "Seguimiento":"Estabilidad",model.snap.steady)
            }.padding(.vertical,13)
            Divider()
            HStack {
                Label("Tiempo de sesión",systemImage:"timer")
                Spacer()
                Text(clockText(model.snap.elapsed)).monospacedDigit().fontWeight(.semibold)
            }.foregroundStyle(Color.muted).font(.system(size:14)).padding(.top,12)
            if acquiring && model.snap.steady {
                GeometryReader { geo in
                    Capsule().fill(Color(0xE6EFEB)).overlay(alignment:.leading) {
                        Capsule().fill(Color.accent).frame(width:geo.size.width*model.snap.progress)
                    }
                }.frame(height:5).padding(.top,10).padding(.bottom,17)
            } else if !model.diagnostic.isEmpty && !model.choosingFace {
                HStack {
                    Text(live ? (model.fresh ? "\(model.snap.fps) fps" : model.snap.progress>=1 ? (isOld ? "Revisión cada segundo" : "12 s de imagen completos") : "Revisar señal") : "Último análisis")
                    Spacer()
                    Button {model.copyDiagnostic()} label: {
                        Label(model.copied ? "Copiado":"Copiar diagnóstico",systemImage:model.copied ? "checkmark":"doc.on.doc")
                            .fontWeight(.semibold).foregroundStyle(Color.accent)
                    }.buttonStyle(.plain)
                        .help("Copia datos técnicos de la última comprobación. Sin imágenes, ppm, PRV ni respiración.")
                }.font(.system(size:12)).foregroundStyle(Color.muted).frame(height:32)
            } else {
                Text(model.choosingFace ? "Medición en pausa hasta que elijas un rostro." : live ? "Preparando la señal…" : "Primer análisis tras 12 s de señal estable.")
                    .font(.system(size:12)).foregroundStyle(Color.muted).frame(height:32)
            }
            Button { model.toggle() } label: {
                Label(model.active ? "Detener":model.phase == .idle ? "Iniciar medición":"Nueva medición",
                      systemImage:model.active ? "stop.fill":"video.fill").frame(maxWidth:.infinity)
            }.buttonStyle(ActionStyle(strong:true,danger:model.active))
        }.padding(20).panel()
    }
    func indicator(_ name: String,_ ok: Bool) -> some View {
        HStack(spacing:6) {
            Image(systemName:ok ? "checkmark.circle.fill":"circle.dotted").foregroundStyle(ok ? Color.accent:Color(0x78918E))
            Text(name)
        }.font(.system(size:13,weight:.medium)).foregroundStyle(ok ? Color.accent:Color.muted)
            .accessibilityLabel(name+(ok ? " correcto":" pendiente"))
    }
}
struct Trend: View {
    let points: [Point]
    let end: Double
    var body: some View {
        Canvas { ctx,size in
            let x0=35.0, x1=size.width-7, y0=9.0, y1=size.height-23
            let values = points.map { $0.value.bpm }
            let a = Double(values.min() ?? 60)
            let b = Double(values.max() ?? 100)
            let middle = ((a+b)/10).rounded()*5
            let span = max(10,ceil((max(middle-a,b-middle)+3)/5)*5)
            let start = max(0,end-60)
            let c = Color.muted
            func coord(_ t:Double,_ n:Double) -> CGPoint {
                CGPoint(x:x0+(x1-x0)*(t-start)/60,y:y0+(y1-y0)*(middle+span-n)/(2*span))
            }
            for level in [middle+span,middle,middle-span] {
                let p = coord(start,level)
                var line = Path()
                line.move(to:p); line.addLine(to:CGPoint(x:x1,y:p.y))
                ctx.stroke(line,with:.color(Color.border),style:StrokeStyle(lineWidth:1,dash:[3,3]))
                if !points.isEmpty {
                    ctx.draw(Text(String(Int(level))).font(.system(size:11)).foregroundColor(c),at:CGPoint(x:x0-8,y:p.y),anchor:.trailing)
                }
            }
            for t in 0...4 {
                let pt = coord(start+Double(t)*15,middle)
                let label = clockText(start+Double(t)*15)
                let anchor: UnitPoint = t == 4 ? .trailing : t == 0 ? .leading:.center
                ctx.draw(Text(label).font(.system(size:11)).foregroundColor(c),at:CGPoint(x:pt.x,y:size.height-7),anchor:anchor)
            }
            var prev: Point?
            var path = Path()
            for item in points {
                let pos = coord(item.time,Double(item.value.bpm))
                if let p = prev, item.continuous(after:p) { path.addLine(to:pos) }
                else {
                    path.move(to:pos)
                    ctx.fill(Path(ellipseIn:CGRect(x:pos.x-2,y:pos.y-2,width:4,height:4)),with:.color(.accent))
                }
                prev = item
            }
            ctx.stroke(path,with:.color(.accent),style:StrokeStyle(lineWidth:2.5,lineCap:.round,lineJoin:.round))
            if let item = points.last {
                let p = coord(item.time,Double(item.value.bpm))
                ctx.fill(Path(ellipseIn:CGRect(x:p.x-4,y:p.y-4,width:8,height:8)),with:.color(.accent))
            } else {
                ctx.draw(Text("Esperando lecturas").font(.system(size:13,weight:.medium)).foregroundColor(c)
                    ,at:CGPoint(x:(x0+x1)/2,y:(y0+y1)/2 - 10))
            }
        }
    }
}
struct TrendPanel: View {
    @ObservedObject var model: Session
    var body: some View {
        VStack(alignment:.leading,spacing:9) {
            HStack(spacing:8) {
                Image(systemName:"chart.xyaxis.line").foregroundStyle(Color.accent).font(.system(size:18))
                Text("Evolución del pulso").font(.system(size:17,weight:.semibold))
                Spacer()
                Text("Últimos 60 s").font(.system(size:12,weight:.medium)).foregroundStyle(Color.muted)
            }
            Trend(points:model.journal.recent(until:model.snap.elapsed),end:model.snap.elapsed)
            HStack(spacing:12) {
                Text("Sesión · ppm").font(.system(size:12,weight:.medium)).foregroundStyle(Color.muted)
                Spacer(minLength:0)
                stat("Mín.",model.journal.minimum)
                Spacer(minLength:0)
                stat("Media",model.journal.mean)
                Spacer(minLength:0)
                stat("Máx.",model.journal.maximum)
            }
        }.padding(.horizontal,20).padding(.vertical,16).panel()
    }
    func stat(_ label:String,_ value:Int?) -> some View {
        HStack(spacing:5) {
            Text(label).font(.system(size:12.5,weight:.medium)).foregroundStyle(Color.muted)
            Text(value.map(String.init) ?? "–").font(.system(size:20,weight:.semibold,design:.rounded)).monospacedDigit()
                .foregroundStyle(label=="Media" ? Color.accent : Color.ink)
        }
    }
}
struct MiniMeter: View {
    @ObservedObject var model: Session
    var body: some View {
        VStack(spacing:6) {
            HStack {
                Image(systemName:"heart.fill").foregroundStyle(Color(0xFF8F89))
                Text(model.snap.choosingFace ? "Elige un rostro" : model.fresh ? "Pulso en directo" : "Buscando señal").font(.system(size:14,weight:.semibold))
                Spacer()
                Button {model.hideMini()} label: {Image(systemName:"xmark.circle.fill").font(.system(size:18))}
                    .buttonStyle(.plain).help("Cerrar mini y continuar midiendo")
            }
            HStack(alignment:.firstTextBaseline,spacing:6) {
                Text(model.valueText).font(.system(size:46,weight:.medium,design:.rounded)).monospacedDigit()
                    .foregroundStyle(model.fresh ? Color.aqua : Color(0xB4C7C4))
                Text("ppm").font(.system(size:15,weight:.medium))
                Spacer()
                Text(clockText(model.snap.elapsed)).monospacedDigit().font(.system(size:13,weight:.medium))
            }
            HStack {
                Text(model.context).font(.system(size:12)).foregroundStyle(model.fresh ? Color.aqua : Color(0xFFDE9F)).lineLimit(2)
                Spacer(minLength:2)
                Button { model.stop() } label: {
                    Text("Detener").font(.system(size:12,weight:.semibold)).padding(.horizontal,11).padding(.vertical,6)
                        .background(Color(0xAF3940),in:Capsule())
                }.buttonStyle(.plain)
            }
        }.padding(15).frame(width:268,height:148).foregroundStyle(.white)
            .background(Color.ink,in:RoundedRectangle(cornerRadius:18))
            .overlay(RoundedRectangle(cornerRadius:18).strokeBorder(.white.opacity(0.25)))
    }
}
struct Dashboard: View {
    @ObservedObject var model: Session
    var body: some View {
        VStack(spacing:12) {
            Header(model:model).padding(.bottom,2)
            GeometryReader { geo in
                HStack(spacing:12) {
                    CameraPanel(model:model)
                    PulsePanel(model:model).frame(width:max(460,geo.size.width*0.48))
                }
            }.frame(minHeight:431)
            GeometryReader { geo in
                HStack(spacing:12) {
                    TrendPanel(model:model)
                    BreathView(model:model).frame(width:max(460,geo.size.width*0.48))
                }
            }.frame(height:166)
            Text("Estimaciones ópticas de uso personal · Sin validación clínica")
                .font(.system(size:12.5)).foregroundStyle(Color.muted)
        }
        .padding(.top,28).padding(.horizontal,20).padding(.bottom,11)
        .frame(minWidth:910,minHeight:732)
        .foregroundStyle(Color.ink).background(Color(0xF3F7F5)).tint(Color.accent).preferredColorScheme(.light)
        .sheet(item:$model.sheet) { item in
            if item == .help { HelpSheet() } else { HistorySheet(model:model) }
        }
        .onDisappear { model.stop() }
        .onReceive(NotificationCenter.default.publisher(for:NSWindow.willMiniaturizeNotification)) { _ in model.stop() }
        .onReceive(NotificationCenter.default.publisher(for:NSApplication.didHideNotification)) { _ in model.stop() }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for:NSWorkspace.screensDidSleepNotification)) { _ in model.stop() }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for:NSWorkspace.sessionDidResignActiveNotification)) { _ in model.stop() }
    }
}
