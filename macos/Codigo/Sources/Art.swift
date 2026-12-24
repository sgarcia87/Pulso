import SwiftUI

extension Color {
    init(_ h: Int) { self.init(.sRGB,red:Double((h>>16)&255)/255,green:Double((h>>8)&255)/255,blue:Double(h&255)/255) }
    static let ink = Color(0x132F32)
    static let muted = Color(0x516A6C)
    static let accent = Color(0x007762)
    static let aqua = Color(0x60F0C1)
    static let border = Color(0xDCE5E2)
}

struct FaceArt: View {
    var body: some View {
        Canvas { ctx,size in
            let center=CGPoint(x:size.width*0.5,y:size.height*0.435)
            ctx.fill(Path(CGRect(origin:.zero,size:size)),with:.radialGradient(
                Gradient(colors:[Color(0x174A49),Color(0x0B282C),Color(0x081D22)]),
                center:center,startRadius:0,endRadius:max(size.width,size.height)*0.63))
            let scale=min(size.height*0.73,size.width*0.78)/240
            ctx.translateBy(x:center.x-120*scale,y:center.y-120*scale)
            ctx.scaleBy(x:scale,y:scale)
            var p=Path()
            p.move(to:CGPoint(x:18,y:219))
            p.addCurve(to:CGPoint(x:76,y:181),control1:CGPoint(x:22,y:198),control2:CGPoint(x:47,y:192))
            p.addCurve(to:CGPoint(x:94,y:152),control1:CGPoint(x:91,y:175),control2:CGPoint(x:94,y:166))
            p.addLine(to:CGPoint(x:146,y:152))
            p.addCurve(to:CGPoint(x:164,y:181),control1:CGPoint(x:146,y:166),control2:CGPoint(x:149,y:175))
            p.addCurve(to:CGPoint(x:222,y:219),control1:CGPoint(x:193,y:192),control2:CGPoint(x:218,y:198))
            ctx.fill(p,with:.color(Color(0x70CDBD).opacity(0.1)))
            ctx.stroke(p,with:.color(Color(0x8DE1CF).opacity(0.82)),style:StrokeStyle(lineWidth:2.25,lineCap:.round,lineJoin:.round))
            p=Path()
            p.move(to:CGPoint(x:81,y:180))
            p.addQuadCurve(to:CGPoint(x:159,y:180),control:CGPoint(x:120,y:214))
            ctx.stroke(p,with:.color(Color(0x8DE1CF).opacity(0.65)),style:StrokeStyle(lineWidth:2.1,lineCap:.round,lineJoin:.round))
            p=Path()
            p.move(to:CGPoint(x:65,y:92))
            p.addCurve(to:CGPoint(x:70,y:119),control1:CGPoint(x:50,y:83),control2:CGPoint(x:52,y:117))
            p.addCurve(to:CGPoint(x:120,y:167),control1:CGPoint(x:74,y:142),control2:CGPoint(x:99,y:167))
            p.addCurve(to:CGPoint(x:170,y:119),control1:CGPoint(x:141,y:167),control2:CGPoint(x:166,y:142))
            p.addCurve(to:CGPoint(x:175,y:92),control1:CGPoint(x:188,y:117),control2:CGPoint(x:190,y:83))
            p.addLine(to:CGPoint(x:173,y:78))
            p.addCurve(to:CGPoint(x:120,y:30),control1:CGPoint(x:170,y:39),control2:CGPoint(x:150,y:30))
            p.addCurve(to:CGPoint(x:67,y:78),control1:CGPoint(x:90,y:30),control2:CGPoint(x:68,y:39))
            p.closeSubpath()
            ctx.fill(p,with:.color(Color(0x173E43).opacity(1)))
            ctx.stroke(p,with:.color(Color(0xADEEDC).opacity(1)),style:StrokeStyle(lineWidth:2.4,lineCap:.round,lineJoin:.round))
            p=Path()
            p.move(to:CGPoint(x:65,y:92))
            p.addCurve(to:CGPoint(x:119,y:20),control1:CGPoint(x:55,y:49),control2:CGPoint(x:75,y:20))
            p.addCurve(to:CGPoint(x:175,y:92),control1:CGPoint(x:159,y:20),control2:CGPoint(x:186,y:41))
            p.addCurve(to:CGPoint(x:142,y:54),control1:CGPoint(x:169,y:81),control2:CGPoint(x:160,y:68))
            p.addCurve(to:CGPoint(x:75,y:74),control1:CGPoint(x:127,y:71),control2:CGPoint(x:93,y:75))
            p.addQuadCurve(to:CGPoint(x:65,y:92),control:CGPoint(x:71,y:83))
            p.closeSubpath()
            ctx.fill(p,with:.color(Color(0x38746E).opacity(1)))
            ctx.stroke(p,with:.color(Color(0xADEEDC).opacity(1)),style:StrokeStyle(lineWidth:2.4,lineCap:.round,lineJoin:.round))
            p=Path()
            p.move(to:CGPoint(x:94,y:97))
            p.addLine(to:CGPoint(x:94,y:103))
            p.move(to:CGPoint(x:146,y:97))
            p.addLine(to:CGPoint(x:146,y:103))
            ctx.stroke(p,with:.color(Color(0xBEF2E0).opacity(1)),style:StrokeStyle(lineWidth:4.2,lineCap:.round,lineJoin:.round))
            p=Path()
            p.move(to:CGPoint(x:108,y:132))
            p.addQuadCurve(to:CGPoint(x:132,y:132),control:CGPoint(x:120,y:141))
            ctx.stroke(p,with:.color(Color(0xBEF2E0).opacity(1)),style:StrokeStyle(lineWidth:2.45,lineCap:.round,lineJoin:.round))
            p=Path()
            p.move(to:CGPoint(x:36,y:47))
            p.addLine(to:CGPoint(x:36,y:32))
            p.addQuadCurve(to:CGPoint(x:51,y:17),control:CGPoint(x:36,y:17))
            p.addLine(to:CGPoint(x:66,y:17))
            p.move(to:CGPoint(x:174,y:17))
            p.addLine(to:CGPoint(x:189,y:17))
            p.addQuadCurve(to:CGPoint(x:204,y:32),control:CGPoint(x:204,y:17))
            p.addLine(to:CGPoint(x:204,y:47))
            p.move(to:CGPoint(x:36,y:136))
            p.addLine(to:CGPoint(x:36,y:151))
            p.addQuadCurve(to:CGPoint(x:51,y:166),control:CGPoint(x:36,y:166))
            p.addLine(to:CGPoint(x:66,y:166))
            p.move(to:CGPoint(x:174,y:166))
            p.addLine(to:CGPoint(x:189,y:166))
            p.addQuadCurve(to:CGPoint(x:204,y:151),control:CGPoint(x:204,y:166))
            p.addLine(to:CGPoint(x:204,y:136))
            ctx.stroke(p,with:.color(Color(0x62EBBA).opacity(0.81)),style:StrokeStyle(lineWidth:2.2,lineCap:.round,lineJoin:.round))
        }.accessibilityHidden(true)
    }
}

struct CameraLayout {
    let image:CGSize
    init(panel:CGSize,source:CGSize) {
        let w=max(1,panel.width),h=max(1,panel.height-146)
        let scale=min(w/max(1,source.width),h/max(1,source.height))
        image=CGSize(width:max(1,source.width*scale),height:max(1,source.height*scale))
    }
}

struct CameraView: View {
    let snap: Snapshot
    let selecting:Bool
    let onPick:(CGPoint?)->Void
    let choosingFace:Bool
    let onFace:(FaceOption)->Void
    static func focus(_ p:CGPoint,width:Double,height:Double,bottom:Double) -> CGPoint? {
        guard width>0,height>0,p.x>=0,p.x<=width,p.y>=bottom*height,p.y<=height else{return nil}
        return CGPoint(x:1-p.x/width,y:p.y/height)
    }
    var body: some View {
        GeometryReader { geo in
            if let image = snap.image {
                let size = geo.size
                let layout=CameraLayout(panel:size,source:CGSize(width:image.width,height:image.height))
                let w=layout.image.width,h=layout.image.height
                ZStack {
                    Image(decorative:image,scale:1).resizable().frame(width:w,height:h)
                    if let area=snap.breath.zone {
                        RoundedRectangle(cornerRadius:6).fill(Color(0x42BFFF).opacity(0.12))
                            .overlay(RoundedRectangle(cornerRadius:6).stroke(Color.black.opacity(0.56),lineWidth:3.5))
                            .overlay(RoundedRectangle(cornerRadius:6).stroke(Color(0x57CDFF),style:StrokeStyle(lineWidth:2,dash:snap.breath.rpm == nil ? [5,4] : [])))
                            .frame(width:area.width*w,height:area.height*h).position(x:area.midX*w,y:area.midY*h)
                    }
                    ForEach(Array(snap.zones.enumerated()),id:\.offset) { index,r in
                        let excluded = ((snap.reading?.mask ?? snap.mask) & UInt8(1<<index)) == 0
                        Ellipse().stroke(.black.opacity(0.42),lineWidth:3.5)
                            .overlay(Ellipse().stroke(excluded ? Color(0xD4D9DD) : snap.light ? Color.aqua : Color.orange,
                                style:StrokeStyle(lineWidth:1.6,dash:excluded ? [3,3] : [])))
                            .frame(width:r.width*w,height:r.height*h).position(x:r.midX*w,y:r.midY*h)
                    }
                }
                .frame(width:w,height:h).scaleEffect(x:-1,y:1)
                .overlay {
                    if selecting,let chin=snap.chin {
                        Rectangle().fill(Color(0x39B3EB).opacity(0.18))
                            .overlay(Rectangle().strokeBorder(.white.opacity(0.9),style:StrokeStyle(lineWidth:1.5,dash:[4,3])))
                            .frame(width:w,height:max(0,h*(1-chin)))
                            .position(x:w/2,y:h*(1+chin)/2)
                            .allowsHitTesting(false)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture(coordinateSpace:.local) { location in
                    guard selecting,let chin=snap.chin,let point=Self.focus(location,width:w,height:h,bottom:chin) else{return}
                    onPick(point)
                }
                // La imagen ya está reflejada. Los botones se dibujan por
                // encima para que sus etiquetas conserven la orientación.
                .overlay {
                    if choosingFace || snap.options.count>1 || snap.selectionRun>0 {
                        ForEach(snap.options) { option in
                            let r=option.displayed(width:w,height:h)
                            let active=snap.selectedID==option.id
                            let color:Color=active ? .aqua : option.blocked ? .orange:.white
                            Button { onFace(option) } label: {
                                RoundedRectangle(cornerRadius:10)
                                    .fill(color.opacity(choosingFace ? 0.06:0.01))
                                    .overlay(RoundedRectangle(cornerRadius:10)
                                        .stroke(.black.opacity(0.52),lineWidth:4))
                                    .overlay(RoundedRectangle(cornerRadius:10).stroke(color,
                                        style:StrokeStyle(lineWidth:active ? 2.8:1.9,dash:active || choosingFace ? []:[5,4])))
                                    .overlay(alignment:.topLeading) {
                                        if (choosingFace || active) && r.width>=26 && r.height>=32 {
                                            Image(systemName:active ? "checkmark":"plus")
                                                .font(.system(size:12,weight:.bold)).foregroundStyle(Color.ink)
                                                .frame(width:21,height:21).background(color,in:Circle())
                                                .offset(x:3,y:3)
                                        }
                                    }
                                    .frame(width:r.width,height:r.height).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(active ? "Rostro seleccionado":"Elegir rostro \(option.id)")
                            .accessibilityHint(option.blocked ? "Espera a que se separen las caras" : "Inicia una medición para este rostro")
                            .disabled(option.blocked)
                            .accessibilityHidden(!choosingFace)
                            .allowsHitTesting(choosingFace && !option.blocked)
                            .position(x:r.midX,y:r.midY)
                        }
                    }
                }
                .clipped()
                .position(x:size.width*0.5,y:size.height*0.5-18)
            }
        }.clipped().background(Color(0x0B282C))
    }
}
struct Wave: View {
    var values: [Double]
    var live: Bool
    var body: some View {
        Canvas { ctx,size in
            let w = size.width, h = size.height
            var grid = Path()
            for k in 0...18 {
                let x = w*Double(k)/18.0
                grid.move(to:CGPoint(x:x,y:0)); grid.addLine(to:CGPoint(x:x,y:h))
            }
            for k in 0...4 {
                let y = Double(k)*h*0.25
                grid.move(to:CGPoint(x:0,y:y)); grid.addLine(to:CGPoint(x:w,y:y))
            }
            ctx.stroke(grid,with:.color(Color(0xD8E9E3)),lineWidth:0.65)
            var graph = Path()
            guard values.count > 2, let much = values.map(abs).max(), much > 1e-8 else {
                graph.move(to:CGPoint(x:0,y:h*0.5));graph.addLine(to:CGPoint(x:w,y:h*0.5))
                ctx.stroke(graph,with:.color(Color.accent.opacity(0.42)),style:StrokeStyle(lineWidth:1.4,dash:[4,4]))
                return
            }
            for i in values.indices {
                let x = w*Double(i)/Double(values.count-1)
                let next = CGPoint(x:x,y:h*(0.5-0.43*values[i]/much))
                if i==0 { graph.move(to:next) } else { graph.addLine(to:next) }
            }
            ctx.stroke(graph,with:.color(.accent),style:StrokeStyle(lineWidth:live ? 2:1.5,lineCap:.round,lineJoin:.round))
        }.background(Color(0xF5FAF8)).clipShape(RoundedRectangle(cornerRadius:10)).accessibilityHidden(true)
    }
}
