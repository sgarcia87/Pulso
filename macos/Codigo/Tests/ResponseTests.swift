import Foundation

// Comprobaciones independientes del generador de píxeles. La fase común del
// color se mantiene continua al cambiar el ritmo. Ningún dato usa la cámara.
@main struct ResponseTests {
    static func main() {
        var passed=0, failed=0
        func check(_ ok:Bool,_ what:String) {
            if ok {passed+=1} else {failed+=1;print("FALLO",what)}
        }
        func frames(_ bpm:Double, _ fps:Int, motion:Double=0, start:Double?=nil,
                    background:Bool=false, flat:Bool=false, axis:Int=0) -> [Frame] {
            var out=[Frame]()
            for i in 0...12*fps {
                let t=Double(i)/Double(fps)
                let cycles=((start ?? bpm)*min(6,t)+bpm*max(0,t-6))/60
                let beat=sin(2*Double.pi*cycles+0.29)
                let base=RGB(155.0,99.0,77.0)
                let v=base+RGB(0.055,0.31,0.025)*(flat ? 0:beat)
                let colors=[v*0.86,v,v*1.1]
                var geom=SIMD4(0.46,0.49,-0.75,0.0)
                geom[axis]+=0.009*sin(t*motion*Double.pi/30+0.82)
                out.append(Frame(time:t,colors:colors,background:background ? v:nil,position:geom))
            }
            return out
        }
        for fps in [20,25,30] {
            for bpm in [63.0,93,123] {
                let old=Int(bpm)-18
                let step=frames(bpm,fps,start:Double(old))
                let rapid=Pulse.assess(step,previous:old).result
                check(rapid?.recent==true && abs((rapid?.bpm ?? 0)-Int(bpm))<=1,"subida \(bpm) a \(fps) fps")
                check(Pulse.assess(step).result==nil,"no adelantar inicio")
                let fall=frames(bpm,fps,start:bpm+18)
                let down=Pulse.assess(fall,previous:Int(bpm)+18).result
                check(down?.recent==true && abs((down?.bpm ?? 0)-Int(bpm))<=1,"bajada \(bpm) a \(fps) fps")
                let a=frames(bpm,fps,motion:bpm+3.5)
                let b=frames(bpm,fps,motion:bpm-3.5)
                check(Pulse.assess(a).result?.bpm==Int(bpm),"balanceo más rápido")
                check(Pulse.assess(b).result?.bpm==Int(bpm),"balanceo más lento")
                for axis in 0...3 {
                    let same=frames(bpm,fps,motion:bpm,axis:axis)
                    check(Pulse.assess(same,previous:old).result==nil,"veto por movimiento en eje \(axis)")
                }
                check(Pulse.assess(frames(bpm,fps,start:Double(old),background:true),previous:old).result==nil,"veto por fondo")
                check(Pulse.assess(frames(bpm,fps,flat:true),previous:old).result==nil,"no repetir estimaciones antiguas")
                check(Pulse.assess(Array(step.suffix(8*fps)),previous:old).result==nil,"sin ventana inicial completa")
                check(Pulse.assess(step,previous:old-20).result==nil,"salto grande requiere más datos")
            }
        }
        print("Pruebas de respuesta correctas: \(passed). Fallos: \(failed).")
        if failed>0 {exit(1)}
    }
}
