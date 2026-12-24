import SwiftUI

struct VariationSample {
    let time: Double
    let value: Int?
}

struct VariationGraph: View {
    let points:[VariationSample]
    let color:Color
    var body: some View {
        Canvas { ctx,size in
            let values = points.compactMap{$0.value}
            let low=Double(values.min() ?? 0), high=Double(values.max() ?? 1)
            let mid=(low+high)*0.5
            let span=max(3,high-low)
            let last=points.last?.time ?? 0
            let w=size.width-6,h=size.height-6
            var dash=Path()
            dash.move(to:CGPoint(x:3,y:3+h*0.5));dash.addLine(to:CGPoint(x:3+w,y:3+h*0.5))
            ctx.stroke(dash,with:.color(Color.border),style:StrokeStyle(lineWidth:1,dash:[3,3]))
            var trace=Path()
            var previous:Double?
            var dot:CGPoint?
            for sample in points where sample.time >= last-60 {
                guard let y=sample.value else {previous=nil; dot=nil;continue}
                let p=CGPoint(x:3+w*(1-(last-sample.time)/60),y:3+h*(0.5-(Double(y)-mid)/span))
                if let before=previous,sample.time-before<1.6 {trace.addLine(to:p)}
                else {trace.move(to:p)}
                previous=sample.time; dot=p
            }
            ctx.stroke(trace,with:.color(color),style:StrokeStyle(lineWidth:1.75,lineCap:.round,lineJoin:.round))
            if let p=dot {ctx.fill(Path(ellipseIn:CGRect(x:p.x-2.5,y:p.y-2.5,width:5,height:5)),with:.color(color))}
        }.accessibilityHidden(true).frame(width:78,height:32)
    }
}
struct VariationView: View {
    @ObservedObject var model: Session
    private let hue=Color(0x865779)
    var body: some View {
        VStack(alignment:.leading,spacing:5) {
            HStack(spacing:6) {
                Image(systemName:"waveform.path").foregroundStyle(hue)
                Text("Variabilidad · PRV").font(.system(size:14,weight:.semibold))
            }
            HStack(alignment:.center,spacing:5) {
                Text(model.snap.variability.map(String.init) ?? "–")
                    .font(.system(size:34,weight:.semibold,design:.rounded)).monospacedDigit()
                    .foregroundStyle(model.phase == .live && model.snap.variability != nil ? hue : Color.muted)
                Text("ms").font(.system(size:14,weight:.medium)).foregroundStyle(Color.muted)
                Spacer(minLength:2)
                VariationGraph(points:model.samples,color:hue)
            }
            Text(model.variationHint).font(.system(size:12.5)).foregroundStyle(Color.muted)
                .lineLimit(1).minimumScaleFactor(0.90)
        }
        .frame(width:182,alignment:.leading)
        .help("Variación entre intervalos de pulso en milisegundos. La curva muestra el último minuto.")
    }
}
