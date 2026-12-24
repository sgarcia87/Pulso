import Foundation
import CoreVideo

struct BreathState {
    enum Phase { case waiting, framing, contrast, movement, weak, gathering, unclear, live }
    var phase: Phase = .waiting
    var rpm: Int?
    var seconds = 0.0
    var zone: CGRect?
    var label = ""
    var areas = 0
    var trace: [Double?] = []
    var manual = false
    var hint: String {
        switch phase {
        case .waiting: return "Centra la cara y deja visible el pecho."
        case .framing: return "Aléjate un poco para mostrar la parte alta del pecho."
        case .contrast: return "Falta contraste. Prueba con el borde de la camiseta."
        case .movement: return "Evita hablar o balancearte. Apoya el Mac en una mesa."
        case .weak: return "Movimiento débil. Prueba otra zona de la ropa."
        case .gathering: return seconds>=20 ? "Comprobando si el movimiento se repite…" : "Mantén el cuerpo quieto y respira con normalidad."
        case .unclear: return "Sin ritmo claro. Prueba con el cuello de la camiseta."
        case .live: return "Ritmo repetido en la zona marcada en azul."
        }
    }
}

// El movimiento se calcula en la imagen original. Solo se reflejan las coordenadas en la vista.
struct Breathing {
    struct Area {
        let rect: CGRect
        let label: String
        var control = false
    }
    struct Point {
        let t: Double
        let v: Double?
    }
    struct Estimate {
        let rate: Double
        let score: Double
        let amplitude: Double
        let phase: Double
    }
    struct Track {
        let area: Area
        var last: Tile?
        var data = [Point]()
        var estimate: Estimate?
        var seen = 0.0
        var tooFast = false
    }
    // Muestreo de bloques pequeños con promedio de área. Los píxeles se descartan tras cada comparación.
    struct Tile {
        let w: Int, h: Int
        let factor: Double
        let values: [Double]
        static func read(_ r:CGRect, _ bytes:UnsafePointer<UInt8>, _ width:Int, _ height:Int, _ row:Int) -> Tile? {
            let x0=Int(r.minX*Double(width)), x1=Int(r.maxX*Double(width))
            let y0=Int(r.minY*Double(height)), y1=Int(r.maxY*Double(height))
            guard x0>=0,y0>=0,x1<=width,y1<=height,x1-x0>=14,y1-y0>=14 else{return nil}
            let sx=max(1,(x1-x0)/34),sy=max(1,(y1-y0)/34)
            let w=(x1-x0)/sx,h=(y1-y0)/sy
            var values=[Double](repeating:0,count:w*h)
            let scale=1.0/Double(4*sx*sy)
            for y in 0..<h {
                for x in 0..<w {
                    var sum=0
                    for k in 0..<sy {
                        var i=(y0+y*sy+k)*row+(x0+x*sx)*4
                        for _ in 0..<sx {
                            sum += Int(bytes[i])+2*Int(bytes[i+1])+Int(bytes[i+2])
                            i += 4
                        }
                    }
                    values[y*w+x]=Double(sum)*scale
                }
            }
            let mean=Pulse.mean(values)
            guard mean>9 && mean<248 else{return nil}
            var energy=0.0
            for i in values.indices {
                values[i] -= mean
                energy += values[i]*values[i]
            }
            let spread=sqrt(energy/Double(values.count))
            guard spread>1.55 else{return nil}
            for i in values.indices {values[i] /= spread}
            return Tile(w:w,h:h,factor:Double(sy)*720/Double(height),values:values)
        }
        // Flujo local de dos componentes. Normalización por bloque contra cambios de exposición.
        func motion(from prev:Tile) -> Double? {
            guard w==prev.w,h==prev.h,factor==prev.factor else{return nil}
            let a=prev.values,b=values
            var xx=0.0,xy=0.0,yy=0.0,xt=0.0,yt=0.0,tt=0.0
            for y in 1..<(h-1) {
                for x in 1..<(w-1) {
                    let i=y*w+x
                    let dx=(a[i+1]+b[i+1]-a[i-1]-b[i-1])*0.25
                    let dy=(a[i+w]+b[i+w]-a[i-w]-b[i-w])*0.25
                    let dt=b[i]-a[i]
                    xx+=dx*dx;xy+=dx*dy;yy+=dy*dy
                    xt+=dx*dt;yt+=dy*dt;tt+=dt*dt
                }
            }
            let count=Double((w-2)*(h-2))
            let penalty=0.003*(xx+yy)+1e-8
            let k=xy/(xx+penalty),norm=yy-k*xy
            guard norm>count*0.00055,tt<count*0.38 else{return nil}
            let vy=(k*xt-yt)/(norm+penalty)
            let vx=(-xt-vy*xy)/(xx+penalty)
            guard (tt+vx*xt+vy*yt)/count < 0.135 else{return nil}
            return vy*factor
        }
    }

    static func plan(_ f:Face,focus:CGPoint?) -> [Area] {
        let b=f.box,mid=b.midX,chin=b.maxY
        let frame=CGRect(x:0.012,y:0.012,width:0.976,height:0.976)
        guard chin<0.92 else {return []}
        var areas=[Area]()
        func add(_ x:Double,_ top:Double,_ w:Double,_ h:Double,_ tag:String) {
            let r=CGRect(x:mid+(x-w/2)*b.width,y:chin+top*b.height,width:w*b.width,height:h*b.height).intersection(frame)
            if !r.isNull && r.width>=0.045 && r.height>=0.059 {areas.append(Area(rect:r,label:tag))}
        }
        if let focus {
            let w=max(b.width*0.54,0.12),h=max(0.13,b.height*0.34)
            let x=min(frame.maxX-w,max(frame.minX,focus.x-w/2))
            let y=max(chin+0.005,min(frame.maxY-h,focus.y-h/2))
            let r=CGRect(x:x,y:y,width:w,height:h).intersection(frame)
            if !r.isNull && r.height>=0.059 {
                areas.append(Area(rect:r,label:"Zona elegida"))
                for d in [0.0,0.48] {
                    let half=CGRect(x:r.minX+d*r.width,y:r.minY,width:r.width*0.52,height:r.height)
                    areas.append(Area(rect:half,label:"Zona elegida"))
                }
            }
        } else {
            add(0,0.035,0.67,0.43,"Cuello de la camiseta")
            for sign in [-1.0,1.0] {
                add(0.43*sign,0.035,0.43,0.44,"Parte alta del pecho")
                add(0.84*sign,-0.13,0.41,0.57,"Hombro")
                add(1.23*sign,0.01,0.39,0.58,"Hombro")
            }
            for i in -1...1 {add(0.56*Double(i),0.47,0.54,0.50,"Pecho")}
        }
        if !areas.isEmpty {
            // Estas referencias solo sirven para vetar un balanceo conjunto de la cámara o del cuerpo.
            for x in [0.02,0.83] {
                let r=CGRect(x:x,y:0.09,width:0.15,height:0.23)
                if !b.intersects(r) {areas.append(Area(rect:r,label:"Fondo",control:true))}
            }
            let eyes=CGRect(x:b.minX+b.width*0.1,y:b.minY+b.height*0.21,width:b.width*0.80,height:b.height*0.30)
            areas.append(Area(rect:eyes,label:"Referencia",control:true))
        }
        return areas
    }

    // Promediar la velocidad en intervalos de 0,7 s limita la deriva de una integración acumulada.
    static func smooth(_ samples:[Point]) -> [Point] {
        var result=[Point]()
        var start=0, sum=0.0, n=0
        for (i,p) in samples.enumerated() {
            if let v=p.v {sum+=v;n+=1}
            while start<i && samples[start].t<p.t-0.7 {
                if let v=samples[start].v {sum-=v;n-=1}
                start+=1
            }
            let ok = p.v != nil && n>=3 && n*3 >= 2*(i-start+1)
            result.append(Point(t:p.t,v:ok ? sum/Double(n):nil))
        }
        return result
    }
    static func estimate(_ samples:[Point]) -> Estimate? {
        let valid=samples.filter{$0.v != nil}
        guard let t0=valid.first?.t,let t1=valid.last?.t,t1-t0>=19.4,
              valid.count>=82, valid.count*4>=samples.count*3 else{return nil}
        let span=t1-t0
        let x=valid.map{ $0.t-t1 }
        let raw=valid.compactMap(\.v)
        let med=raw.sorted()[raw.count/2]
        let absDev=raw.map{abs($0-med)}.sorted()
        let limit=max(0.18,4.2*absDev[absDev.count/2])
        let trimmed=raw.map{max(-limit,min(limit,$0-med))}
        let meanX=Pulse.mean(x),meanY=Pulse.mean(trimmed)
        var xx=0.0,xy=0.0
        for i in x.indices {
            xx += (x[i]-meanX)*(x[i]-meanX)
            xy += (x[i]-meanX)*(trimmed[i]-meanY)
        }
        let slope=xy/max(1e-10,xx)
        let y=trimmed.indices.map{trimmed[$0]-meanY-slope*(x[$0]-meanX)}
        let rms=Pulse.rms(y)
        guard rms>0.07,rms<16 else{return nil}
        let newest=zip(x,trimmed).compactMap { $0.0 >= -5 ? $0.1+med : nil }
        guard newest.count>=16,Pulse.rms(newest)>max(0.052,rms*0.16) else{return nil}
        let weight=x.map{0.65+0.35*cos(2 * Double.pi*($0/span+0.5))}
        let wy=zip(weight,y).map(*)
        let total=weight.reduce(0,+)
        var best=0.0, peak=0.0, next=0.0, phase=0.0
        var scores=[Double]()
        for bin in 4...84 {
            let omega=Double(bin)*Double.pi/60
            var c=0.0,s=0.0
            for i in x.indices {
                let theta=x[i]*omega
                c+=wy[i]*cos(theta);s+=wy[i]*sin(theta)
            }
            let strength=2*(c*c+s*s)/(total*total*rms*rms)
            scores.append(strength)
            if strength>peak {peak=strength;best=Double(bin)*0.5;phase=atan2(s,c)}
        }
        for (offset,q) in scores.enumerated() where abs(Double(offset+4)*0.5-best)>max(2.6,72/span) {next=max(next,q)}
        guard best>=6 && best<=32, best*span/60>=2.45,peak>=0.24,peak>1.55*next else{return nil}
        // Pedir evidencia en ambas mitades de la ventana.
        var left=0.0,right=0.0,le=0.0,re=0.0
        for i in x.indices {
            let fitted=cos(x[i]*best*Double.pi/30-phase)
            if x[i] < -0.5*span { left+=fitted*y[i];le+=y[i]*y[i] }
            else {right+=fitted*y[i];re+=y[i]*y[i]}
        }
        let quarter=Double(y.count)*0.25
        guard left>0.27*sqrt(quarter*le),right>0.27*sqrt(quarter*re),
              min(le,re)>0.045*max(le,re) else{return nil}
        return Estimate(rate:best,score:peak,amplitude:rms,phase:phase)
    }
    private var tracks=[Track]()
    private var anchor:Face?
    private var driftStart:Double?
    private var lastTime:Double?
    private var analyzed = -Double.infinity
    private var lastSize = CGSize.zero
    private var lastGood:Double?
    private var interrupted=false
    private var winner:Int?
    private var preview:Int?
    private var switched = -Double.infinity
    private var rejected=false
    private(set) var focus:CGPoint?
    private(set) var result=BreathState()
    var retained: Int {tracks.map{ $0.data.count }.max() ?? 0}
    mutating func clear(keepingFocus:Bool=true) {
        let point=focus
        self=Breathing()
        if keepingFocus {focus=point;result.manual=point != nil}
    }
    mutating func target(_ point:CGPoint?) {
        clear(keepingFocus:false)
        focus=point;result.manual=point != nil
    }
    mutating func pause(time:Double,hard:Bool=false,reason:BreathState.Phase = .waiting) {
        if hard || time-(lastTime ?? time)>0.85 {clear(keepingFocus:!hard)}
        interrupted=true;winner=nil;analyzed = -Double.infinity
        result=BreathState(phase:reason,manual:focus != nil)
    }

    private mutating func select() {
        winner=nil;rejected=false
        let choices=tracks.indices.filter{!tracks[$0].area.control && tracks[$0].estimate != nil}
        let controls=tracks.filter{$0.area.control}.compactMap(\.estimate)
        var order=[(Int,Double)]()
        for i in choices {
            guard let a=tracks[i].estimate else{continue}
            // Movimiento rígido del fondo o la cara a igual velocidad y fase.
            if controls.contains(where:{ b in
                abs(a.rate-b.rate)<=1.2 && cos(a.phase-b.phase)>0.82 &&
                b.amplitude>0.57*a.amplitude && b.amplitude<1.85*a.amplitude && b.score>0.32
            }) {rejected=true;continue}
            var support=0
            for j in choices where j != i {
                guard let b=tracks[j].estimate else{continue}
                if abs(a.rate-b.rate)<=1.5 && cos(a.phase-b.phase)>0.42 {support+=1}
            }
            guard a.score>=0.51 || support>0 else{continue}
            order.append((i,a.score+min(3,Double(support))*0.16))
        }
        order.sort{$0.1>$1.1}
        guard let top=order.first,let a=tracks[top.0].estimate else{return}
        if order.dropFirst().contains(where:{ item in
            guard let b=tracks[item.0].estimate else{return false}
            return abs(b.rate-a.rate)>2.5 && item.1>top.1*0.82
        }) {return}
        winner=top.0
    }
    // No mezclar una región de ropa con el espacio que ocupa otra persona.
    static func belongs(_ r:CGRect, to face:CGRect, excluding others:[CGRect]) -> Bool {
        others.allSatisfy{ other in
            if other.intersects(r) {return false}
            if other.maxY>r.maxY+0.25*other.height {return true}
            let boundary=(other.midX+face.midX)/2
            return other.midX<face.midX ? r.minX>boundary : r.maxX<boundary
        }
    }
    mutating func observe(_ pixel:CVPixelBuffer,time:Double,face:Face,excluding others:[CGRect] = []) {
        let w=CVPixelBufferGetWidth(pixel),h=CVPixelBufferGetHeight(pixel)
        let size=CGSize(width:w,height:h)
        if let prev=lastTime {
            // Un gesto de cabeza puede no desplazar el tórax. Mantener la referencia
            // del tejido durante un gesto corto y renovarla si cambia la postura.
            let drift=anchor?.distance(face) ?? 0
            if drift>0.21 {if driftStart==nil {driftStart=time}} else {driftStart=nil}
            let sustained=driftStart.map{time-$0>1.3} ?? false
            if time<=prev || time-prev>0.85 || size != lastSize || drift>0.40 || sustained {
                clear()
            } else if time-prev < 0.088 {return}
        }
        if anchor==nil {
            let plan=Self.plan(face,focus:focus)
            guard !plan.isEmpty else {result=BreathState(phase:.framing,manual:focus != nil);return}
            tracks=plan.map{Track(area:$0)}
            anchor=face
        }
        guard CVPixelBufferGetPixelFormatType(pixel)==kCVPixelFormatType_32BGRA,
              CVPixelBufferLockBaseAddress(pixel,.readOnly)==kCVReturnSuccess else{pause(time:time);return}
        let row=CVPixelBufferGetBytesPerRow(pixel)
        var tiles=[Tile?]()
        if let address=CVPixelBufferGetBaseAddress(pixel) {
            let base=address.assumingMemoryBound(to:UInt8.self)
            tiles=tracks.indices.map{ i in
                let area=tracks[i].area
                let safe=area.control ? !others.contains{ $0.intersects(area.rect) }
                    : Self.belongs(area.rect,to:face.box,excluding:others)
                if !safe {
                    tracks[i]=Track(area:area)
                    if winner==i {winner=nil}
                    if preview==i {preview=nil}
                    return nil
                }
                return Tile.read(area.rect,base,w,h,row)
            }
        }
        CVPixelBufferUnlockBaseAddress(pixel,.readOnly)
        guard tiles.count==tracks.count else{pause(time:time);return}
        let dt=time-(lastTime ?? time)
        let consecutive = !interrupted && dt>0 && dt<0.37
        lastTime=time;lastSize=size;interrupted=false
        let evaluate=time-analyzed>=0.97
        var valid=0,fast=0,primary:Int?,best = -1.0,elapsed=0.0
        for i in tracks.indices {
            let previous=tracks[i].last
            tracks[i].last=tiles[i]
            var speed:Double?
            tracks[i].tooFast=false
            if consecutive,let tile=tiles[i],let previous,let dy=tile.motion(from:previous) {
                if abs(dy/dt)<=42 {speed=dy/dt} else {tracks[i].tooFast=true}
            }
            if let last=tracks[i].data.last(where:{$0.v != nil}),time-last.t>0.85 {
                tracks[i].data.removeAll(keepingCapacity:true)
                tracks[i].estimate=nil
                if winner==i {winner=nil}
            }
            if speed != nil || !tracks[i].data.isEmpty {tracks[i].data.append(Point(t:time,v:speed))}
            while let first=tracks[i].data.first,first.t<time-30.01 {tracks[i].data.removeFirst()}
            tracks[i].seen=min(30,time-(tracks[i].data.first?.t ?? time))
            if evaluate {
                tracks[i].estimate = tracks[i].seen>=19.95 && speed != nil ? Self.estimate(Self.smooth(tracks[i].data)) : nil
            }
            guard !tracks[i].area.control else{continue}
            if tracks[i].tooFast {fast+=1}
            if speed != nil {
                valid+=1;elapsed=max(elapsed,tracks[i].seen)
                let active=Self.smooth(Array(tracks[i].data.suffix(38))).compactMap(\.v)
                let quality = min(3,Pulse.rms(active))+min(1,tracks[i].seen*0.05)
                if quality>best {best=quality;primary=i}
            }
        }
        if evaluate {select();analyzed=time}
        if valid>0 {lastGood=time}
        var out=BreathState(phase:.gathering,seconds:elapsed,areas:valid,manual:focus != nil)
        if let i=winner,tracks[i].data.last?.v != nil,let estimate=tracks[i].estimate {
            primary=i
            out.phase = .live;out.rpm=Int(estimate.rate.rounded());out.seconds=tracks[i].seen
        } else if fast>0 && fast>=valid || rejected {
            out.phase = .movement
        } else if valid==0 {
            out.phase = time-(lastGood ?? time)<0.48 && (lastGood != nil || dt==0) ? .gathering : .contrast
        } else if elapsed>=4 && best<=min(1,elapsed*0.05)+0.19 {
            out.phase = .weak
        } else if elapsed>=25 {
            out.phase = .unclear
        }
        if let i=primary, out.rpm != nil || time-switched>2.8 || preview == nil || tracks[preview ?? i].last == nil {
            if preview != i {switched=time}
            preview=i
        }
        if let i=preview ?? tracks.firstIndex(where:{!$0.area.control && Self.belongs($0.area.rect,to:face.box,excluding:others)}) {
            out.zone=tracks[i].area.rect
            out.label=tracks[i].area.label
            out.trace=Self.smooth(Array(tracks[i].data.suffix(133))).filter{time-$0.t<=12}.map(\.v)
        }
        result=out
    }
}
