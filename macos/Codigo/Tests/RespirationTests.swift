import Foundation
import CoreVideo

@main struct RespirationTests {
    enum Scene { case chest, left, neckline, empty, blank, shake, flicker, random, mixed }
    struct Video {
        let w:Int,h:Int,buf:CVPixelBuffer
        let face=Face(box:CGRect(x:0.38,y:0.14,width:0.24,height:0.47))
        init(_ width:Int=320,_ height:Int=240) {
            var buffer:CVPixelBuffer?
            precondition(CVPixelBufferCreate(nil,width,height,kCVPixelFormatType_32BGRA,nil,&buffer)==kCVReturnSuccess)
            w=width;h=height;buf=buffer!
        }
        func paint(time:Double,rate:Double,scene:Scene,amplitude:Double=1.6,noise:Int=0) {
            let wave=sin(time*2*Double.pi*rate/60)
            let dy=amplitude*wave
            let flicker=scene == .flicker ? 18*wave : 4*sin(time*1.6)
            CVPixelBufferLockBaseAddress(buf,[])
            defer {CVPixelBufferUnlockBaseAddress(buf,[])}
            let ptr=CVPixelBufferGetBaseAddress(buf)!.assumingMemoryBound(to:UInt8.self)
            let row=CVPixelBufferGetBytesPerRow(buf)
            let start=Int(Double(h)*0.63)
            let col0=Int(Double(w)*0.38),col1=Int(Double(w)*0.62)
            var random=UInt32(time*191.0+89)
            for y in 0..<h {
                let yy=Double(y)*240/Double(h)
                let offset=(scene == .flicker || scene == .empty || scene == .random) ? 0.0:dy
                let fl=Int(120+flicker)
                let flat=Int(120+flicker+26*sin(yy*0.23)+12*sin(yy*0.5))
                let u=yy-offset
                let moving=Int(120+flicker+26*sin(u*0.23)+12*sin(u*0.5))
                let edge=Int(120+flicker+30*tanh((u-184)/2))
                let mixed=Int(120+flicker+26*sin((yy-1.6*sin(time*2*Double.pi*24/60))*0.23))
                if y<start || scene == .blank {
                    memset(ptr+y*row,Int32(scene == .blank ? fl : scene == .shake ? moving : flat),row)
                    continue
                }
                for x in 0..<w {
                    var value:Int
                    switch scene {
                    case .left: value = x<col0 ? moving:fl
                    case .neckline: value = x>=col0 && x<col1 ? edge:fl
                    case .mixed: value = x<w/2 ? moving:mixed
                    default: value=moving
                    }
                    if noise>0 {
                        random=1664525 &* random &+ 1013904223
                        value += Int(random >> 24) % (2*noise+1)-noise
                    }
                    let k=y*row+x*4
                    ptr[k]=UInt8(value);ptr[k+1]=UInt8(value);ptr[k+2]=UInt8(value);ptr[k+3]=255
                }
            }
        }
    }
    // Tejido oblicuo y escote curvo, sin movimiento en los hombros.
    // Ritmo irregular, deriva, luz cambiante y ruido de cuantificación.
    static func simulateFabric() -> [Int?] {
        let v=Video(416,288)
        var engine=Breathing(),trace=[Int?]()
        var seed:UInt32=932
        CVPixelBufferLockBaseAddress(v.buf,[])
        let stride=CVPixelBufferGetBytesPerRow(v.buf)
        memset(CVPixelBufferGetBaseAddress(v.buf)!,123,stride*v.h)
        CVPixelBufferUnlockBaseAddress(v.buf,[])
        var phase=0.0,t=0.0
        for i in 0...650 {
            let dt=0.109+0.013*cos(Double(i)*0.43)
            t+=dt
            let rate=t<33 ? 13.0 : 20.0
            phase+=dt*(rate+1.1*cos(t*0.49))*Double.pi/30
            let yMotion=0.77*(sin(phase)+0.23*sin(2*phase+0.5))*(1+0.16*cos(t*0.6))+0.031*t
            let xMotion=0.13*sin(3.2*t)+0.046*t
            let light=0.92+0.08*cos(1.34*t)
            CVPixelBufferLockBaseAddress(v.buf,[])
            let ptr=CVPixelBufferGetBaseAddress(v.buf)!.assumingMemoryBound(to:UInt8.self)
            for y in 177..<v.h {
                let yy=Double(y)-yMotion
                for x in 145...270 {
                    let xx=Double(x)-208-xMotion
                    let line=212-0.007*xx*xx
                    let pattern=11*sin(0.13*yy+0.075*xx)+6*cos(0.39*xx-0.057*yy)
                    let base=105+pattern-27*tanh((yy-line)*0.32)
                    seed=1664525 &* seed &+ 1013904223
                    let intensity=UInt8(base*light+Double(Int(seed>>24)%7-3))
                    let idx=y*stride+4*x
                    ptr[idx]=intensity;ptr[idx+1]=intensity;ptr[idx+2]=intensity;ptr[idx+3]=255
                }
            }
            CVPixelBufferUnlockBaseAddress(v.buf,[])
            engine.observe(v.buf,time:t,face:v.face)
            trace.append(engine.result.rpm)
        }
        return trace
    }
    static func main() {
        var passed=0,failed=0
        func test(_ ok:Bool,_ what:String) {
            if ok {passed+=1} else {failed+=1;print("FALLO",what)}
        }
        func run(_ r:Double,_ scene:Scene,_ amplitude:Double=1.6,_ noise:Int=0,_ video:Video=Video(),focus:CGPoint?=nil,interval:Double=0.1,steps:Int=285) -> BreathState {
            var engine=Breathing()
            engine.target(focus)
            var first:Double?
            var rates=[Int]()
            for i in 0...steps {
                let t=Double(i)*interval
                video.paint(time:t,rate:r,scene:scene,amplitude:amplitude,noise:noise)
                engine.observe(video.buf,time:t,face:video.face)
                if let rate=engine.result.rpm {
                    if first==nil {first=t}
                    rates.append(rate)
                }
            }
            print("Escena",scene,"objetivo",r,"amplitud",amplitude,"ruido",noise,"primera",first ?? -1,"final",engine.result.rpm ?? -1,engine.result.phase, "rango",rates.min() ?? -1,rates.max() ?? -1)
            if let first {test(first>=19.95,"sin lectura anticipada")}
            if r==0 || scene == .empty || scene == .blank || scene == .random || scene == .shake || scene == .flicker || r>33 || r<6 {
                test(rates.isEmpty,"sin falsos positivos en \(scene), \(r)")
            }
            return engine.result
        }
        for r in [6.0,8,11,14,16,19,24,30,32] {
            let res=run(r,.chest)
            test(abs(Double(res.rpm ?? -99)-r)<=1,"ritmo \(r)")
        }
        for scene in [Scene.left,.neckline] {
            let res=run(15,scene,0.65,2)
            test(res.rpm==15,"zona única \(scene)")
            test(res.zone != nil && !res.trace.isEmpty,"guía de imagen y curva")
        }
        let target=CGPoint(x:0.5,y:0.77)
        let focused=run(18,.neckline,0.42,3,focus:target)
        test(focused.rpm==18 && focused.manual,"selección del cuello")
        let small=run(13,.chest,0.18,4,Video(640,360))
        test(small.rpm==13,"movimiento pequeño con ruido")
        let hd=run(17,.left,0.6,2,Video(1280,720),interval:0.15,steps:154)
        test(hd.rpm==17,"imagen panorámica HD")
        let flat=run(14,.blank)
        test(flat.phase == .contrast,"indicar falta de contraste")
        let still=run(0,.empty)
        test(still.phase == .weak,"indicar ausencia de movimiento")
        _=run(15,.flicker)
        _=run(18,.shake)
        _=run(0,.random,0,9)
        _=run(38,.chest)
        _=run(4,.chest)
        let ambiguous=run(13,.mixed)
        test(ambiguous.rpm==nil,"zonas incompatibles")
        let v=Video()
        var e=Breathing()
        let low=Face(box:CGRect(x:0.4,y:0.61,width:0.2,height:0.37))
        test(Breathing.plan(low,focus:target).isEmpty,"sin pecho en imagen")
        let auto=Breathing.plan(v.face,focus:nil)
        test(auto.filter{!$0.control}.count==10,"diez zonas de búsqueda")
        for i in 0...710 {
            let t=Double(i)*0.1
            if (i%64)==26 || (i>=215 && i<218) {
                e.pause(time:t)
                continue
            }
            let rate=12.0
            v.paint(time:t,rate:rate,scene:.chest,amplitude:i>333 ? 0:1.0,noise:2)
            e.observe(v.buf,time:t,face:v.face)
            if i==240 {test(e.result.rpm==12 && e.result.seconds>22,"recuperación con microcortes")}
            if i==320 {test(e.result.rpm==12,"mantener lectura")}
            if i==425 {test(e.result.rpm==nil,"retirar cifra al cesar el movimiento")}
        }
        test(e.retained<310,"ventana acotada")
        e.target(target)
        test(e.retained==0 && e.result.manual && e.result.rpm==nil,"nueva zona sin arrastre")
        e.target(nil)
        test(e.focus==nil && !e.result.manual,"volver a automático")
        e.observe(v.buf,time:84,face:v.face)
        e.pause(time:84.1,hard:true)
        test(e.result.rpm==nil && e.retained==0 && e.result.zone==nil,"borrado completo")
        let series=simulateFabric()
        let early=series[232...290].compactMap{$0}
        let late=series.suffix(70).compactMap{$0}
        print("Tejido simulado a 13 y 20 resp/min:",early.count,early.min() ?? -1,early.max() ?? -1,late.count,late.min() ?? -1,late.max() ?? -1)
        test(early.count>40 && early.allSatisfy{abs($0-13)<=1},"tejido, 13 resp/min")
        test(late.count>50 && late.allSatisfy{abs($0-20)<=1},"tejido, transición a 20 resp/min")
        print("Pruebas de respiración correctas: \(passed). Fallos: \(failed).")
        if failed>0 {exit(1)}
    }
}
