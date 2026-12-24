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

// Coordenadas locales de las mejillas y la frente, con bordes difuminados.
// La capa se refleja con la imagen y nunca forma parte del búfer de captura.
private struct FaceMask: View {
    let snap: Snapshot
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private static let cheek: Path = {
        var p=Path()
        p.move(to:CGPoint(x:-0.97,y:-0.05))
        p.addCurve(to:CGPoint(x:0.02,y:-0.56),control1:CGPoint(x:-0.89,y:-0.53),control2:CGPoint(x:-0.42,y:-0.42))
        p.addCurve(to:CGPoint(x:0.95,y:-0.68),control1:CGPoint(x:0.52,y:-0.72),control2:CGPoint(x:0.8,y:-0.92))
        p.addCurve(to:CGPoint(x:0.38,y:0.68),control1:CGPoint(x:1.13,y:-0.39),control2:CGPoint(x:0.77,y:0.36))
        p.addCurve(to:CGPoint(x:-0.65,y:0.57),control1:CGPoint(x:0.05,y:0.94),control2:CGPoint(x:-0.34,y:0.82))
        p.addCurve(to:CGPoint(x:-0.97,y:-0.05),control1:CGPoint(x:-0.88,y:0.38),control2:CGPoint(x:-1.03,y:0.17))
        p.closeSubpath()
        return p
    }()
    private static let brow: Path = {
        var p=Path()
        p.move(to:CGPoint(x:-0.98,y:0.02))
        p.addCurve(to:CGPoint(x:0,y:-0.93),control1:CGPoint(x:-0.96,y:-0.68),control2:CGPoint(x:-0.58,y:-0.93))
        p.addCurve(to:CGPoint(x:0.98,y:0.02),control1:CGPoint(x:0.58,y:-0.93),control2:CGPoint(x:0.96,y:-0.68))
        p.addCurve(to:CGPoint(x:0.48,y:0.73),control1:CGPoint(x:1,y:0.59),control2:CGPoint(x:0.78,y:0.79))
        p.addCurve(to:CGPoint(x:0,y:0.8),control1:CGPoint(x:0.25,y:0.68),control2:CGPoint(x:0.18,y:0.8))
        p.addCurve(to:CGPoint(x:-0.48,y:0.73),control1:CGPoint(x:-0.18,y:0.8),control2:CGPoint(x:-0.25,y:0.68))
        p.addCurve(to:CGPoint(x:-0.98,y:0.02),control1:CGPoint(x:-0.78,y:0.79),control2:CGPoint(x:-1,y:0.59))
        p.closeSubpath()
        return p
    }()
    private static let feather=[0.12,0.32,0.58,0.84,1,1,0.84,0.58,0.32,0.12]
    private static let shine=Gradient(stops:[
        .init(color:Color(0xFF987D),location:0),
        .init(color:Color(0xFF5754),location:0.38),
        .init(color:Color(0xFF3048).opacity(0.5),location:0.72),
        .init(color:Color(0xFF3048).opacity(0),location:1)
    ])
    var body: some View {
        let zones=snap.zones, mask=(snap.reading?.mask ?? snap.mask) & snap.mask
        let strength=reduceMotion || snap.reading == nil ? 0 : snap.beatLevel
        Canvas { context,size in
            guard zones.count==3 else { return }
            let angle=atan2((zones[1].midY-zones[0].midY)*size.height,
                            (zones[1].midX-zones[0].midX)*size.width)
            for (i,r) in zones.enumerated() {
                let active=mask & (1<<i) != 0
                let glow=active ? strength : 0
                let path=i==2 ? Self.brow : Self.cheek
                var g=context
                g.translateBy(x:r.midX*size.width,y:r.midY*size.height)
                g.rotate(by:.radians(angle))
                g.scaleBy(x:r.width*size.width*(i==2 ? 0.82 : i==0 ? -0.715 : 0.715),
                          y:r.height*size.height*(i==2 ? 0.82 : 0.725))
                let tint=active ? Color(0xEF2547) : Color(0xC3D6D5)
                let opacity=active ? 0.049+0.084*glow : 0.027
                for (n,weight) in Self.feather.enumerated() {
                    var layer=g
                    let k=1.15-Double(n)*0.062
                    layer.scaleBy(x:k,y:k)
                    layer.opacity=opacity*weight
                    layer.fill(path,with:.color(tint))
                }
                if active {
                    if i != 2 { g.rotate(by:.radians(-0.27)) }
                    g.scaleBy(x:i==2 ? 0.97 : 0.91,y:i==2 ? 0.81 : 0.69)
                    g.opacity=0.16+0.62*glow
                    let box=Path(CGRect(x:-1,y:-1,width:2,height:2))
                    g.fill(box,with:.radialGradient(Self.shine,center:.zero,startRadius:0,endRadius:1))
                }
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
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
                    if !choosingFace && snap.face && snap.zones.count==3 {
                        FaceMask(snap:snap).frame(width:w,height:h)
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
