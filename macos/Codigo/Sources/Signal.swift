import Foundation

typealias RGB = SIMD3<Double>
struct Frame {
    var time: Double
    var colors: [RGB]   // mejilla izquierda y derecha, frente
    var background: RGB?
    var position: SIMD4<Double>? = nil
    var mask: UInt8 = 7
}
struct Reading {
    let bpm: Int
    let fps: Double
    let agreement: Int
    var mask: UInt8 = 7
    var recent: Bool = false
    var needsConfirmation: Bool = false
    var overlap: Bool = false
    var contrast = false
    var extended = false
    var recovered = false
    var resumed = false
}
struct Assessment {
    var result: Reading?
    var reason: String
    var veto = false
    var title = "Señal insuficiente"
    init(_ reason: String, veto:Bool = false, title:String = "Señal insuficiente") {
        self.reason=reason; self.veto=veto; self.title=title
    }
    init(_ result: Reading) { self.result = result; reason = "" }
}

enum Pulse {
    static let rate = 25.0
    static let seconds = 12.0
    static let step = 1.0
    static let band = 42...180
    static func mean(_ x: [Double]) -> Double { x.reduce(0, +) / Double(max(1, x.count)) }
    static func rms(_ x: [Double]) -> Double {
        sqrt(x.reduce(0) { $0 + $1*$1 } / Double(max(1, x.count)))
    }
    static func uniform(_ frames: [Frame]) -> [Frame] {
        guard let a = frames.first, let b = frames.last, b.time > a.time else { return [] }
        let n = Int(((b.time-a.time)*rate).rounded(.down))+1
        var j = 1
        var out: [Frame] = []
        for i in 0..<n {
            let t = a.time + Double(i)/rate
            while j < frames.count-1 && frames[j].time < t { j += 1 }
            let l = frames[j-1], r = frames[j]
            let f = (t-l.time)/max(1e-8, r.time-l.time)
            func mix(_ v: RGB, _ w: RGB) -> RGB { v + (w-v)*f }
            var back: RGB?
            if let v = l.background, let w = r.background { back = mix(v,w) }
            var point:SIMD4<Double>?
            if let u=l.position,let v=r.position { point=u+(v-u)*f }
            out.append(Frame(time:t-a.time,colors:zip(l.colors,r.colors).map(mix),background:back,
                             position:point,mask:l.mask & r.mask))
        }
        return out
    }
    // Proyección POS, normalización por canal en ventanas solapadas de 1,6 s.
    static func pos(_ samples: [RGB]) -> [Double] {
        let w = 40, n = samples.count
        guard n >= w else { return [] }
        var signal = [Double](repeating: 0, count: n)
        var weights = signal
        let hann = (0..<w).map { 0.5 - 0.5*cos(2 * .pi*(Double($0)+0.5)/Double(w)) }
        for start in stride(from: 0, through: n-w, by: 2) {
            let chunk = samples[start..<(start+w)]
            let dc = chunk.reduce(RGB.zero,+) / Double(w)
            guard min(dc.x, dc.y, dc.z) > 1 else { continue }
            var a: [Double] = [], b: [Double] = []
            for color in chunk {
                let v = color / dc
                a.append(v.y-v.z)
                b.append(-2*v.x+v.y+v.z)
            }
            let gain = min(8.0, rms(a)/max(1e-9, rms(b)))
            for i in 0..<w {
                signal[i+start] += (a[i]+gain*b[i])*hann[i]
                weights[i+start] += hann[i]
            }
        }
        for i in signal.indices { signal[i] /= max(1e-6,weights[i]) }
        return Array(signal.dropFirst(12).dropLast(12))
    }
    static func filtered(_ x: [Double]) -> [Double] {
        guard x.count >= 25 else { return [] }
        var out = [Double]()
        for j in 10..<(x.count-10) {
            let slow = x[(j-10)...(j+10)].reduce(0,+)/21
            let fast = (x[j-2]+2*x[j-1]+3*x[j]+2*x[j+1]+x[j+2])/9
            out.append(fast-slow)
        }
        return out
    }
    static func composite(_ colors:[RGB],mask:UInt8=7) -> RGB {
        switch mask {
        case 3: return (colors[0]+colors[1])*0.5
        case 5: return (colors[0]+colors[2])*0.5
        case 6: return (colors[1]+colors[2])*0.5
        default:return (colors[0]+colors[1])*0.4 + colors[2]*0.2
        }
    }
    // El cociente cancela cambios multiplicativos de iluminación comunes
    // al verde y al rojo. No depende del canal azul de la cámara.
    static func trace(_ colors:[RGB], contrast:Bool) -> [Double] {
        if !contrast {return filtered(pos(colors))}
        let ratio=colors.dropFirst(12).dropLast(12).map { log(max(1,$0.y)/max(1,$0.x)) }
        return filtered(ratio)
    }
    // Interpolar solo fallos ópticos interiores muy breves de una zona.
    // Se exigen las otras dos zonas y extremos de exposición comparable.
    // No se modifican los fotogramas originales ni la PRV.
    static func bridging(_ input:[Frame]) -> [Frame] {
        guard input.contains(where:{$0.mask != 7}) else{return input}
        var frames=input
        for k in 0..<3 {
            let bit=UInt8(1<<k)
            var gaps=[Range<Int>](), spent=0.0, i=0
            while i<input.count {
                if input[i].mask & bit != 0 {i+=1; continue}
                let start=i
                while i<input.count && input[i].mask & bit == 0 {i+=1}
                if start==0 || i==input.count {continue}
                let a=input[start-1], b=input[i], span=b.time-a.time
                guard span>0,span<=0.165,
                      input[start..<i].allSatisfy({$0.mask.nonzeroBitCount==2}),
                      (0...2).allSatisfy({abs(a.colors[k][$0]-b.colors[k][$0])<max(3,a.colors[k][$0]*0.06)}) else{continue}
                spent+=span*Double(i-start)/Double(i-start+1)
                gaps.append(start..<i)
            }
            guard spent<=0.24 else{continue}
            for gap in gaps {
                let a=input[gap.lowerBound-1], b=input[gap.upperBound]
                for j in gap {
                    let fraction=(input[j].time-a.time)/(b.time-a.time)
                    frames[j].colors[k]=a.colors[k]+(b.colors[k]-a.colors[k])*fraction
                    frames[j].mask |= bit
                }
            }
        }
        return frames
    }
    static func preview(_ frames: [Frame],mask:UInt8=7,contrast:Bool=false) -> [Double] {
        let s = uniform(bridging(Array(frames.suffix(360))))
        return Array(trace(s.map { composite($0.colors,mask:mask) },contrast:contrast).suffix(150))
    }
    struct Peak {
        var bpm: Int
        var fraction: Double
        var advantage: Double
        var powers: [Double]
        func share(near bpm: Int, radius: Int = 4) -> Double {
            (max(Pulse.band.lowerBound,bpm-radius)...min(Pulse.band.upperBound,bpm+radius))
                .reduce(0) { $0 + powers[$1] } / max(1e-20,powers.reduce(0,+))
        }
    }
    static func peak(_ x: [Double]) -> Peak {
        let n = x.count
        let mu = mean(x)
        let y = x.enumerated().map { j, v in
            (v-mu) * (0.5 - 0.5*cos(2 * .pi*Double(j)/Double(max(1,n-1))))
        }
        var p = [Double](repeating:0, count:band.upperBound+1)
        var best = band.lowerBound
        for bpm in band {
            let angle = 2 * Double.pi * Double(bpm) / (60*rate)
            let c = cos(angle), s = sin(angle)
            var re = 0.0, im = 0.0, a = 1.0, b = 0.0
            for v in y {
                re += v*a
                im += v*b
                (a,b) = (a*c-b*s, a*s+b*c)
            }
            p[bpm] = re*re + im*im
            if p[bpm] > p[best] { best = bpm }
        }
        let next = band.filter { abs($0-best)>8 }.map { p[$0] }.max() ?? 0
        var result = Peak(bpm: best, fraction: 0, advantage:p[best]/max(1e-20,next),powers:p)
        result.fraction = result.share(near: best)
        return result
    }
    // La fase en una banda estrecha permite comprobar si dos regiones comparten
    // el mismo ritmo aunque el resto del espectro tenga ruido independiente.
    private static func phase(_ values:[Double], _ bpm:Int, _ range:Range<Int>) -> Double {
        let angle=2*Double.pi*Double(bpm)/(60*rate)
        let mean=values[range].reduce(0,+)/Double(range.count)
        let step=2*Double.pi/Double(range.count-1)
        var x=0.0, y=0.0
        for i in range {
            let w=(values[i]-mean)*(1-cos(step*Double(i-range.lowerBound)))
            x += w*cos(angle*Double(i))
            y += w*sin(angle*Double(i))
        }
        return atan2(y,x)
    }
    private static func wrap(_ angle:Double) -> Double { atan2(sin(angle),cos(angle)) }
    private static func drift(_ x:[Double], _ bpm:Int) -> Double {
        let m=x.count/2
        return wrap(phase(x,bpm,m..<x.count)-phase(x,bpm,0..<m))
    }
    // El control de PRV y la vía rápida siguen siendo conservadores. En la
    // ventana larga solo se separan dos ritmos si hay deriva de fase clara
    // frente a la geometría y estable entre las regiones ópticas.
    static func motionConflict(_ samples:[Frame],bpm:Int, optical:[[Double]] = []) -> Bool {
        let coords=samples.compactMap(\.position)
        guard coords.count==samples.count,coords.count>=50 else {return false}
        let n=coords.count
        let means=coords.reduce(.zero,+)/Double(n)
        let freq=2.0*Double.pi*Double(bpm)/(60*rate)
        let step=2.0*Double.pi/Double(n-1)
        var re=SIMD4<Double>.zero,im=re,energy=re
        let h=exp(means.z)
        let limits=SIMD4(0.005*h,0.008*h,0.008,0.006)
        for i in coords.indices {
            let v=coords[i]-means
            let a=Double(i)*freq
            let w=0.5-0.5*cos(step*Double(i))
            re += v*(w*cos(a)); im += v*(w*sin(a)); energy += v*v
        }
        let amplitude2=(re*re+im*im)*(16.0/Double(n*n))
        for i in 0..<4 {
            guard amplitude2[i]>limits[i]*limits[i], amplitude2[i]>0.48*energy[i]/Double(n) else {continue}
            guard optical.count>=2, let count=optical.first?.count, count>=240, count<=n,
                  energy[i]/Double(n) < pow(3.2*limits[i],2) else {return true}
            let start=(n-count)/2
            let motion=coords[start..<(start+count)].map{$0[i]}
            let geometry=peak(motion)
            let gap=abs(geometry.bpm-bpm)
            guard (2...6).contains(gap), geometry.fraction>0.48, geometry.advantage>3 else{return true}
            let movement=drift(motion,bpm)
            let separated=optical.allSatisfy{ values in
                let color=drift(values,bpm)
                return abs(color)<0.48 && abs(wrap(movement-color))>1.10
            }
            if !separated {return true}
        }
        return false
    }

    private static func still(_ frames:[Frame]) -> Bool {
        guard let origin=frames.first?.position else{return false}
        let h=exp(origin.z)
        return frames.allSatisfy{ frame in
            guard let p=frame.position else{return false}
            let d=p-origin
            return abs(d.x)<0.014*h && abs(d.y)<0.020*h && abs(d.z)<0.024 && abs(d.w)<0.021
        }
    }
    static func coherence(_ a:[Double],_ b:[Double]) -> Double {
        guard a.count==b.count,!a.isEmpty else{return 0}
        var product=0.0,p=0.0,q=0.0
        for i in a.indices {
            product+=a[i]*b[i]
            p+=a[i]*a[i]
            q+=b[i]*b[i]
        }
        return product/max(1e-20,sqrt(p*q))
    }
    static func assess(_ frames: [Frame], previous:Int? = nil, history:[Frame] = [], tracking:Bool=false, recovering:Bool=false) -> Assessment {
        guard let last = frames.last, let first = frames.first,
              last.time-first.time >= seconds-0.01,
              last.time-first.time < seconds+2, frames.count >= 2 else {
            return Assessment("Esperando un tramo continuo de señal.")
        }
        let fps = Double(frames.count-1)/(last.time-first.time)
        guard fps >= 12, zip(frames,frames.dropFirst()).allSatisfy({ $1.time > $0.time && $1.time-$0.time <= 0.30 }) else {
            return Assessment("Cierra otras aplicaciones de vídeo y mejora la luz ambiental.",title:"La cámara entrega pocas imágenes")
        }
        let typical=1/fps
        let missing=zip(frames,frames.dropFirst()).reduce(0.0){result,pair in
            let gap=pair.1.time-pair.0.time
            return result+(gap>max(0.085,1.9*typical) ? gap-typical:0)
        }
        guard missing<0.45 else{return Assessment("Mantén la cara a la vista y cierra otras apps de vídeo.",title:"Cortes en la imagen")}
        let s = uniform(bridging(frames))
        var base=evaluate(s,fps:fps,short:false,previous:previous)
        if base.result==nil && !base.veto {
            let alt=evaluate(s,fps:fps,short:false,previous:previous,contrast:true)
            if alt.result != nil || alt.veto {base=alt}
        }
        // Solo cuando fallan las dos vías y no hay un veto. La ventana
        // extensa siempre termina en la última muestra de la ventana normal.
        if base.result==nil && !base.veto, missing<0.10,
           history.last?.time==last.time, let extra=integrate(history,recent:s) {
            base=Assessment(extra)
        }
        // No se acorta la espera inicial ni se eluden vetos por calidad.
        // La última cifra sirve únicamente de referencia para validar el salto.
        guard !base.veto, missing<0.10, fps>=15, previous != nil || tracking else{return base}
        let tail=Array(s.suffix(Int(7*rate)+1))
        let fast=evaluate(tail,fps:fps,short:true)
        if tracking,let r=base.result,fast.result==nil,!r.extended,!r.overlap,
           !recentSupport(s,reading:r) {
            base=Assessment("Comprobando si vuelve a coincidir el color de la piel.",title:"La señal reciente ha cambiado")
        }
        // Al recuperarse de una pausa prevalece el tramo reciente si
        // las tres zonas y dos métodos confirman el mismo ritmo.
        if recovering,!fast.veto,let clean=resume(s,fps:fps),
           previous.map({abs($0-clean.bpm)<=32}) ?? true {return Assessment(clean)}
        // Cuando caduca la referencia, exigir tres regiones y dos lecturas
        // concordantes antes de retomar el cálculo con el tramo corto.
        guard let previous else {
            guard base.result==nil,var fresh=fast.result,fresh.agreement==3,
                  !motionConflict(s,bpm:fresh.bpm),
                  !backgroundConflict(s,bpm:fresh.bpm,amplitude:0.00014,contrast:false) else{return base}
            fresh.needsConfirmation=true
            return Assessment(fresh)
        }
        if base.result==nil,fast.result==nil,!fast.veto,
           let reading=follow(s,fps:fps,previous:previous) {return Assessment(reading)}
        guard let current=fast.result, abs(current.bpm-previous)<=32,
              !motionConflict(s,bpm:current.bpm) else{return base}
        if let stable=base.result {
            guard abs(stable.bpm-current.bpm)>=2 else{return base}
        }
        return fast
    }
    private static func resume(_ s:[Frame],fps:Double) -> Reading? {
        let tail=Array(s.suffix(Int(6*rate)+1))
        guard tail.allSatisfy({$0.mask==7}) else{return nil}
        let colors=tail.map{composite($0.colors)}
        let posTrace=trace(colors,contrast:false)
        let ratio=trace(colors,contrast:true)
        let p=peak(posTrace), q=peak(ratio), b=p.bpm
        let strength=rms(posTrace)
        guard (band.lowerBound+1..<band.upperBound).contains(b), strength>0.00016,strength<0.014,
              p.fraction>0.35, p.advantage>1.55,
              abs(q.bpm-b)<=2,q.fraction>0.33,coherence(posTrace,ratio)>0.67,
              !motionConflict(s,bpm:b), !motionConflict(tail,bpm:b),
              !backgroundConflict(s,bpm:b,amplitude:strength,contrast:true),
              !backgroundConflict(tail,bpm:b,amplitude:strength,contrast:true) else{return nil}
        for k in 0...2 {
            let input=tail.map{$0.colors[k]}
            let optical=trace(input,contrast:false)
            let green=filtered(input.map{log(max(1,$0.y))})
            let a=peak(optical),g=peak(green)
            guard abs(a.bpm-b)<=2, a.fraction>0.30,
                  abs(g.bpm-b)<=3,g.fraction>0.29,
                  coherence(optical,posTrace)>0.65,
                  abs(drift(optical,b))<0.75 else{return nil}
        }
        return Reading(bpm:b,fps:fps,agreement:3,resumed:true)
    }
    // Si la ventana larga está dominada por el pasado, evitar publicarla
    // al desaparecer el componente periódico en la parte más reciente.
    private static func recentSupport(_ s:[Frame],reading:Reading) -> Bool {
        let recent=Array(s.suffix(Int(5*rate)+1))
        var votes=0
        for k in 0...2 where reading.mask & (1<<k) != 0 {
            let raw=trace(recent.map{$0.colors[k]},contrast:reading.contrast)
            let p=peak(raw)
            if rms(raw)>0.00004 && p.share(near:reading.bpm,radius:6)>0.135 {votes+=1}
        }
        if votes>=2 {return true}
        let green=filtered(recent.map{log(max(1,composite($0.colors,mask:reading.mask).y))})
        let global=peak(green)
        guard abs(global.bpm-reading.bpm)<=6,global.fraction>=0.15 else{return false}
        let aligned=(0..<3).filter{ k in
            guard reading.mask & (1<<k) != 0 else{return false}
            let zone=filtered(recent.map{log(max(1,$0.colors[k].y))})
            return rms(zone)>0.00004 && peak(zone).share(near:reading.bpm,radius:6)>=0.12
        }
        return aligned.count>=2
    }
    // Recuperación tras una lectura firme. Se estima de nuevo el máximo
    // en toda la banda. La referencia solo valida el salto, nunca fija el
    // valor ni se renueva con esta vía. La señal reciente debe coincidir.
    private static func follow(_ s:[Frame],fps:Double,previous:Int) -> Reading? {
        let tail=Array(s.suffix(Int(9*rate)+1))
        let allowed=tail.reduce(UInt8(7)){$0 & $1.mask}
        guard allowed.nonzeroBitCount>=2 else{return nil}
        // Se compara el pico de cada pareja con el canal verde del
        // conjunto de regiones útiles, sin limitar la banda de búsqueda.
        let channel=filtered(tail.map{log(max(1,composite($0.colors,mask:allowed).y))})
        let g=peak(channel)
        guard g.fraction>0.17 else{return nil}
        var best:Reading?, quality=0.0
        for contrast in [false,true] {
            let zones=(0..<3).map{ k in trace(tail.map{$0.colors[k]},contrast:contrast) }
            let spectra=zones.map(peak)
            for pair:UInt8 in [3,5,6] where pair & allowed == pair {
                let indices=(0...2).filter{pair & (1<<$0) != 0}
                let colors=tail.map{composite($0.colors,mask:pair)}
                let signal=trace(colors,contrast:contrast)
                let strength=rms(signal)
                guard strength>0.00007,strength<0.025 else{continue}
                let p=peak(signal),b=p.bpm
                guard abs(b-previous)<=4,b>band.lowerBound,b<band.upperBound,
                      p.fraction>=0.265,p.advantage>=1.9 else{continue}
                let recent=Array(signal.suffix(112))
                let current=peak(recent)
                guard rms(recent)>0.00006,abs(current.bpm-b)<=5,current.fraction>=0.18 else{continue}
                let angle=phase(signal,b,signal.indices)
                let last=(signal.count-recent.count)..<signal.count
                let lastAngle=phase(signal,b,last)
                guard abs(wrap(angle-lastAngle))<0.66 else{continue}
                let valid=indices.allSatisfy{ k in
                    let z=zones[k], a=rms(z)
                    return a>0.00005 && a<0.032 && spectra[k].share(near:b)>=0.145 &&
                        abs(wrap(phase(z,b,z.indices)-angle))<0.60 &&
                        abs(wrap(phase(z,b,last)-lastAngle))<0.73 &&
                        peak(Array(z[last])).share(near:b)>=0.11
                }
                guard valid else{continue}
                let green=peak(filtered(colors.map{log(max(1,$0.y))}))
                let red=peak(filtered(colors.map{log(max(1,$0.x))}))
                guard green.share(near:b)>0.125, red.powers[b]<36*green.powers[b],
                      !motionConflict(s,bpm:b), !motionConflict(tail,bpm:b),
                      !backgroundConflict(s,bpm:b,amplitude:strength,contrast:contrast),
                      !backgroundConflict(tail,bpm:b,amplitude:strength,contrast:contrast) else{continue}
                guard abs(g.bpm-b)<=4 else{continue}
                let candidate=Int(((Double(g.bpm)+Double(b))/2).rounded())
                guard abs(candidate-previous)<=3,
                      !motionConflict(s,bpm:candidate),
                      !backgroundConflict(s,bpm:candidate,amplitude:strength,contrast:contrast) else{continue}
                if let other=best,abs(other.bpm-candidate)>3 {return nil}
                if p.fraction>quality {
                    best=Reading(bpm:candidate,fps:fps,agreement:2,mask:pair,overlap:true,contrast:contrast,recovered:true)
                    quality=p.fraction
                }
            }
        }
        return best
    }
    // Más tiempo de observación para señales débiles. La parte reciente
    // tiene que respaldar por sí misma el ritmo y conservar dos zonas útiles.
    static func integrate(_ history:[Frame],recent:[Frame]) -> Reading? {
        guard let last=history.last, let start=history.lastIndex(where:{$0.time<=last.time-18+1e-6}) else{return nil}
        let input=Array(history[start...])
        let span=last.time-input[0].time
        let fps=Double(input.count-1)/span
        guard span<18.12, fps>=12, recent.count>=295,
              zip(input,input.dropFirst()).allSatisfy({$1.time>$0.time && $1.time-$0.time<0.115}) else{return nil}
        let s=uniform(bridging(input))
        var check=evaluate(s,fps:fps,short:false)
        if !check.veto && check.result==nil {check=evaluate(s,fps:fps,short:false,contrast:true)}
        guard var reading=check.result, !motionConflict(recent,bpm:reading.bpm),
              !motionConflict(s,bpm:reading.bpm) else{return nil}
        let tail=Array(recent.suffix(Int(7*rate)+1))
        let mask=reading.mask
        let now=trace(tail.map{composite($0.colors,mask:mask)},contrast:reading.contrast)
        let strength=rms(now), current=peak(now)
        guard strength>0.00007,abs(current.bpm-reading.bpm)<=4,current.fraction>=0.19,
              !backgroundConflict(recent,bpm:reading.bpm,amplitude:strength,contrast:reading.contrast) else{return nil}
        var zones=0
        for k in 0...2 where mask & (1<<k) != 0 {
            let zone=trace(tail.map{$0.colors[k]},contrast:reading.contrast)
            if rms(zone)>0.00005 && peak(zone).share(near:reading.bpm)>=0.11 &&
                abs(wrap(phase(zone,reading.bpm,zone.indices)-phase(now,reading.bpm,now.indices)))<1.0 {
                zones+=1
            }
        }
        guard zones>=2 else{return nil}
        reading.needsConfirmation=true
        reading.extended=true
        return reading
    }
    private static func backgroundConflict(_ s:[Frame],bpm:Int,amplitude:Double,contrast:Bool) -> Bool {
        let back=s.compactMap{$0.background}
        guard !back.isEmpty,back.count==s.count else{return false}
        let bg=filtered(pos(back))
        let light=filtered(back.map{$0.y/max(1.0,back[0].y)})
        let ratio=contrast ? trace(back,contrast:true) : []
        return (contrast && rms(ratio)>amplitude*0.35 && peak(ratio).share(near:bpm)>0.22) ||
            (rms(bg)>amplitude*0.35 && peak(bg).share(near:bpm)>0.22) ||
            (rms(light)>0.001 && peak(light).share(near:bpm)>0.30)
    }
    private static func evaluate(_ s:[Frame],fps:Double,short:Bool,previous:Int? = nil,contrast:Bool=false) -> Assessment {
        let weak = Assessment("Acércate un poco y usa luz suave de frente.",title:"Señal óptica débil")
        let allowed=s.reduce(UInt8(7)){$0 & $1.mask}
        guard allowed.nonzeroBitCount>=2 else {return Assessment("Deja ambas mejillas a la vista y evita los reflejos.",veto:true,title:"Se pierden zonas de la cara")}
        let signals=(0...2).map { k in trace(s.map{$0.colors[k]},contrast:contrast) }
        let resting = !short && still(s)
        let local=signals.map(peak)
        let amplitudes=signals.map(rms)
        var selected:UInt8=0, full:Peak?
        var amplitude=0.0, changed=false, blocked=false, overlap=false, redOnly=false
        // Se exige una pareja de zonas compatibles incluso si una tercera
        // señal muy intensa domina la mezcla ponderada.
        for mask:UInt8 in [7,3,5,6] where mask & allowed == mask {
            let indices=(0...2).filter{mask & (1<<$0) != 0}
            if !indices.allSatisfy({amplitudes[$0]>0.00005 && amplitudes[$0]<0.045 && local[$0].fraction>(short ? 0.32:0.15)}) {continue}
            let colors=s.map{composite($0.colors,mask:mask)}
            let trace=Pulse.trace(colors,contrast:contrast)
            let strength=rms(trace)
            guard strength>(short ? 0.00014:0.00007),strength<0.045 else{continue}
            let candidate=peak(trace)
            guard candidate.fraction>=(short ? 0.395:0.31),candidate.advantage>=(short ? 1.90:1.7),
                  candidate.bpm>band.lowerBound,candidate.bpm<band.upperBound,
                  indices.allSatisfy({abs(local[$0].bpm-candidate.bpm)<=(short ? 2:4)}) else{continue}
            // Evitar que una modulación aislada del rojo se acepte como
            // pulso. La vía de contraste exige además ritmo claro en verde.
            let green=peak(filtered(colors.map{log(max(1,$0.y))}))
            let share=green.share(near:candidate.bpm)
            let red=peak(filtered(colors.map{log(max(1,$0.x))}))
            if red.share(near:candidate.bpm)>0.26 &&
                red.powers[candidate.bpm]>36*green.powers[candidate.bpm] {redOnly=true;continue}
            if contrast {
                guard share>=0.13,candidate.fraction>=0.37,candidate.advantage>=2.6,
                      indices.allSatisfy({i in
                        abs(local[i].bpm-candidate.bpm)<=3 &&
                        abs(wrap(phase(signals[i],candidate.bpm,signals[i].indices) -
                                 phase(trace,candidate.bpm,trace.indices)))<0.75
                      }) else{continue}
            }
            let paired=indices.contains{ i in
                indices.contains { j in
                    guard j>i else{return false}
                    let rho=coherence(signals[i],signals[j])
                    if rho >= (short ? 0.55:0.14) {return true}
                    guard resting, rho>0.02 else{return false}
                    let a=phase(signals[i],candidate.bpm,signals[i].indices)
                    let b=phase(signals[j],candidate.bpm,signals[j].indices)
                    return abs(wrap(a-b))<0.82
                }
            }
            guard paired else{continue}
            let regional=indices.map{local[$0].bpm}
            let spread=(regional.max() ?? 0)-(regional.min() ?? 0)
            if !short && candidate.fraction<0.39 && spread>3 {continue}
            // Dos mitades independientes por defecto. Solo en reposo y cerca
            // de una referencia firme se permite ampliar los tramos si fallan.
            func consistent(_ n:Int) -> Bool {
                let segments=[peak(Array(trace.prefix(n))),peak(Array(trace.suffix(n)))]
                return segments.allSatisfy{ abs($0.bpm-candidate.bpm)<=(short ? 4:6) && $0.fraction>0.19 }
            }
            let extended = !consistent(trace.count/2)
            if extended {
                guard !contrast, resting, let previous, abs(previous-candidate.bpm)<=2, spread<=3,
                      abs(drift(trace,candidate.bpm))<0.55, consistent(2*trace.count/3) else {
                    changed=true
                    continue
                }
            }
            let optical=indices.compactMap{ i in
                local[i].fraction>=0.46 && abs(local[i].bpm-candidate.bpm)<=1 ? signals[i] : nil
            }
            if motionConflict(s,bpm:candidate.bpm,optical:contrast ? []:optical) {
                blocked=true
                continue
            }
            if let prior=full {
                if abs(prior.bpm-candidate.bpm)>4 {return Assessment("Evita cambios de luz y deja las mejillas visibles.",veto:true,title:"Ritmos distintos en la cara")}
                if prior.fraction>=candidate.fraction {continue}
            }
            selected=mask; full=candidate;amplitude=strength; overlap=extended
            if mask==7 {break}
        }
        guard let full else {
            if blocked {return Assessment("Mantén la cabeza quieta unos segundos.",veto:true,title:"El balanceo coincide con la señal")}
            if changed {return Assessment("Espera unos segundos sin cambiar de posición.",title:"El ritmo aún es inestable")}
            if redOnly {return Assessment("Usa luz uniforme y evita cambios de color en la pantalla.",title:"Oscilación aislada en el rojo")}
            let strong=(0...2).filter{allowed & (1<<$0) != 0 && amplitudes[$0]>0.00005 && local[$0].fraction>=0.20}
            if strong.count>=2 {
                return Assessment("Usa luz uniforme en ambas mejillas y evita hablar.",title:"Las zonas no coinciden")
            }
            return weak
        }
        if backgroundConflict(s,bpm:full.bpm,amplitude:amplitude,contrast:contrast) {
            return Assessment("Prueba con luz natural o cambia de lámpara.",veto:true,title:"La luz de fondo también oscila")
        }
        // Dos regiones con poca energía común o un salto aislado requieren
        // otra estimación compatible antes de registrar una cifra nueva.
        let votes=(0...2).filter{ selected & (1<<$0) != 0 }
        let weakPair=votes.count==2 && (full.fraction<0.39 || votes.allSatisfy{local[$0].fraction<0.40})
        let jump=previous.map{ abs($0-full.bpm)>6 } ?? false
        let confirm = contrast || !short && (weakPair || (jump && votes.count==2))
        return Assessment(Reading(bpm:full.bpm,fps:fps,agreement:selected.nonzeroBitCount,
                                  mask:selected,recent:short,needsConfirmation:confirm,overlap:overlap,contrast:contrast))
    }
}

// Capa visual separada del cálculo de las ppm y de la PRV. No extrapola pulsos.
struct BeatLight {
    private var mask: UInt8 = 0
    private var contrast = false
    private var start = 0.0, last = 0.0, changed = 0.0
    private var a = 0.0, c = 0.0, baseA = 0.0, baseC = 0.0
    private var powerA = 0.0, powerB = 0.0, energy = 0.0
    private var fast = 0.0, smooth = 0.0, crest = 0.0
    private var armed = false
    private(set) var flash = -Double.infinity
    private(set) var level = 0.0

    mutating func observe(_ frame: Frame?, _ reading: Reading?) {
        guard let f=frame, let r=reading, r.mask.nonzeroBitCount >= 2,
              f.mask & r.mask == r.mask, Pulse.band.contains(r.bpm) else {
            self=BeatLight(); return
        }
        let rgb=Pulse.composite(f.colors,mask:r.mask)
        guard min(rgb.x,rgb.y,rgb.z)>1 else { self=BeatLight(); return }
        let x=log(rgb.y/rgb.z), y=log(rgb.y/rgb.x)
        let dt=f.time-last, period=60/Double(r.bpm)
        if mask != r.mask || contrast != r.contrast || dt<=0 || dt>0.16 ||
            abs(x-a)>0.04 || abs(y-c)>0.032 {
            self=BeatLight()
            mask=r.mask; contrast=r.contrast; start=f.time; last=f.time; changed=f.time
            baseA=x; a=x; baseC=y; c=y
            return
        }
        let fresh=x != a || y != c
        if fresh { changed=f.time }
        if f.time-changed>0.16 { self=BeatLight(); return }
        last=f.time; a=x; c=y
        func weight(_ k:Double) -> Double { 1-exp(-dt/(period*k)) }
        let u=x-baseA, v=y-baseC, w=2*v-u
        baseA += weight(0.36)*u; baseC += weight(0.36)*v
        let slow=weight(0.85)
        powerA += slow*(u*u-powerA); powerB += slow*(w*w-powerB)
        let gain=min(8,sqrt(powerA/max(1e-14,powerB)))
        let value=contrast ? v : u+gain*w
        let k=weight(0.057)
        fast += k*(value-fast); smooth += k*(fast-smooth)
        energy += slow*(smooth*smooth-energy)
        let scale=max(0.000065,sqrt(energy))
        // Validar el descenso antes de rearmar, incluso si un solo cuadro
        // cruza la cresta y llega al valle siguiente.
        if armed {
            crest=max(crest,smooth)
            if fresh && crest>0.62*scale && crest-smooth>0.105*scale {
                if f.time-start>0.28*period && f.time-flash>0.62*period { flash=f.time }
                armed=false
            }
        }
        if smooth < -0.32*scale { armed=true; crest=0 }
        let progress=max(0,min(1,(f.time-flash-0.055)/min(0.43,0.69*period)))
        level=(1-progress)*(1-progress)*(1+2*progress)
    }
}
