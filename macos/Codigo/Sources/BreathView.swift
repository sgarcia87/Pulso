import SwiftUI

struct MotionPlot:View {
    let values:[Double?]
    let color:Color
    var body: some View {
        Canvas { ctx,size in
            let w=size.width,h=size.height
            var baseline=Path()
            baseline.move(to:CGPoint(x:0,y:h/2))
            baseline.addLine(to:CGPoint(x:w,y:h/2))
            ctx.stroke(baseline,with:.color(color.opacity(0.35)),style:StrokeStyle(lineWidth:1,dash:[4,4]))
            guard values.count>2 else{return}
            let maxV=max(0.35,values.compactMap{$0}.map(abs).max() ?? 0)
            var graph=Path(),drawing=false
            for (i,s) in values.enumerated() {
                guard let s else {drawing=false;continue}
                let p=CGPoint(x:w*Double(i)/Double(values.count-1),y:h*(0.5+0.43*s/maxV))
                if drawing {graph.addLine(to:p)} else {graph.move(to:p);drawing=true}
            }
            ctx.stroke(graph,with:.color(color),style:StrokeStyle(lineWidth:1.75,lineCap:.round,lineJoin:.round))
        }.padding(.horizontal,7).padding(.vertical,4)
        .background(color.opacity(0.055),in:RoundedRectangle(cornerRadius:8))
        .help("Movimiento vertical de la zona azul. Una oscilación por sí sola puede deberse a otra causa.")
    }
}

struct BreathView:View {
    @ObservedObject var model:Session
    private var data:BreathState {model.snap.breath}
    private var live:Bool {model.phase == .live}
    private let blue=Color(0x216697)
    private var caption:String {
        if model.snap.choosingFace {return "La respiración se medirá en la persona elegida."}
        if model.pickingArea {return "Haz clic en el cuello de tu camiseta en la imagen."}
        if live {return data.hint}
        if model.phase == .done || model.phase == .failed {
            return data.rpm != nil ? "Última estimación de la sesión." : "Sin estimación al terminar la sesión."
        }
        return "Deja visible la parte alta del pecho y respira con normalidad."
    }
    private var label:String {
        if model.pickingArea {return "Selección en la imagen"}
        if !live {return model.active || model.phase == .idle ? "De 20 a 30 s de señal" : "Medición detenida"}
        if data.rpm != nil {return data.label}
        switch data.phase {
        case .framing: return "Revisa el encuadre"
        case .contrast: return "Poco contraste"
        case .waiting: return "Esperando imagen"
        case .movement: return "Exceso de movimiento"
        default: return "\(Int(data.seconds)) s · \(data.areas) " + (data.areas==1 ? "zona activa":"zonas activas")
        }
    }
    var body: some View {
        VStack(alignment:.leading,spacing:7) {
            HStack(spacing:8) {
                Image(systemName:"lungs.fill").foregroundStyle(blue).font(.system(size:16))
                Text("Respiración").font(.system(size:17,weight:.semibold))
                Spacer(minLength:2)
                if data.manual && !model.pickingArea && live {
                    Button("Auto") {model.chooseBreathArea(nil)}.buttonStyle(.plain)
                        .font(.system(size:13,weight:.semibold)).foregroundStyle(blue)
                        .help("Volver a buscar la zona automáticamente")
                }
                Button {
                    model.pickingArea.toggle()
                } label: {
                    Label(model.pickingArea ? "Cancelar" : data.manual && live ? "Cambiar zona" : "Elegir zona",systemImage:model.pickingArea ? "xmark":"scope")
                        .font(.system(size:12.5,weight:.semibold))
                        .padding(.horizontal,10).padding(.vertical,6)
                        .foregroundStyle(blue).background(blue.opacity(0.08),in:Capsule())
                }.buttonStyle(.plain).disabled(!live || model.choosingFace || (!model.pickingArea && (!model.snap.face || model.snap.image==nil)))
            }
            HStack(spacing:16) {
                HStack(alignment:.firstTextBaseline,spacing:6) {
                    Text(data.rpm.map(String.init) ?? "– –").font(.system(size:37,weight:.medium,design:.rounded))
                        .monospacedDigit().foregroundStyle(data.rpm != nil && live ? blue : Color.muted)
                    Text("resp/min").font(.system(size:14,weight:.medium)).foregroundStyle(Color.muted)
                }.frame(width:145,alignment:.leading)
                MotionPlot(values:data.trace,color:blue).frame(height:40)
            }
            HStack {
                Text(label).fontWeight(.semibold).foregroundStyle(blue)
                Spacer(minLength:4)
                Text("Movimiento de la zona").foregroundStyle(Color.muted)
            }.font(.system(size:12)).lineLimit(1).minimumScaleFactor(0.85)
            Text(caption).font(.system(size:13)).foregroundStyle(Color.muted)
                .lineLimit(1).minimumScaleFactor(0.84)
        }.padding(.horizontal,20).frame(maxWidth:.infinity,maxHeight:.infinity).panel()
    }
}
