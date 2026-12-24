import Foundation
import CoreVideo

@main struct RobustnessTests {
    static func main() {
        var passed=0, failed=0
        func check(_ ok:Bool,_ what:String) {
            if ok {passed+=1} else {failed+=1;print("FALLO",what)}
        }
        let base=Face(box:CGRect(x:0.36,y:0.18,width:0.28,height:0.6))
        var tracker=FaceTracker()
        _=tracker.update(base,at:0)
        let slide=base.translated(0.013,0.008)
        check(tracker.update(slide,at:0.16) == .following,"seguir traslación suave")
        check(tracker.due(0.23) && tracker.predict(0.21)!.distance(slide)<0.02,"anticipar desplazamiento")
        check(tracker.update(slide.translated(0.03,0),at:0.24) == .settle && tracker.predict(0.25)==nil,"saltar imagen inestable")
        check(tracker.update(base.translated(0.14,0),at:0.32) == .lost,"salto grande")
        check(base.translated(-0.2,0).fits && base.translated(-0.31,0).fits && !base.translated(-0.39,0).fits,"bordes")
        let turned=Face(box:base.box,roll:0.2,yaw:0.26)
        check(turned.fits && turned.zones[1].midY>turned.zones[0].midY,"rotar zonas")
        check(!Face(box:base.box,roll:0.8).fits,"rechazo inclinado")
        func frames(_ hz:Double,_ n:Int,_ f:Double,_ mask:UInt8,_ motion:Double) -> [Frame] {
            var out=[Frame]()
            for i in 0...Int(hz*Double(n)) {
                let t=Double(i)/hz
                let beat=sin(2 * .pi*t*f/60)
                let dx=0.024*cos(2 * .pi*t*motion/60)
                let c=RGB(151.0,98,81)+RGB(0.048,0.275,0.022)*beat
                let rgb=(0...2).map{k in mask & (1<<k) != 0 ? c*Double(10+k)/10.0 : RGB(232,232,232)}
                out.append(Frame(time:t,colors:rgb,background:nil,position:SIMD4(0.5+dx,0.4,-0.5,0.02),mask:mask))
            }
            return out
        }
        for f in [58.0,87,121] {
            for hz in [15.0,24,30] {
                let stable=frames(hz,12,f,7,17)
                let result=Pulse.assess(stable).result
                check(result?.bpm==Int(f),"pulso con desplazamiento lento a \(hz) fps")
                let conflict=frames(hz,12,f,7,f)
                check(Pulse.assess(conflict).result==nil,"conflicto espectral a \(hz) fps")
            }
        }
        for mask:UInt8 in [3,5,6] {
            let pair=frames(30,12,71,mask,19)
            check(Pulse.assess(pair).result?.mask==mask,"selección de dos regiones \(mask)")
            let long=frames(30,30,71,mask,19)
            check(PulseVariation.estimate(long,bpm:71,mask:mask) != nil,"PRV en pareja \(mask)")
        }
        check(Pulse.assess(frames(30,12,77,2,20)).result==nil,"una sola región no basta")
        let smooth=frames(30,12,77,7,12)
        let sparse=smooth.enumerated().filter{$0.offset%40>4 || $0.offset==0 || $0.offset==360}.map(\.element)
        check(Pulse.assess(sparse).result==nil,"exceso de huecos breves")
        var buf:CVPixelBuffer?
        CVPixelBufferCreate(nil,480,300,kCVPixelFormatType_32BGRA,nil,&buf)
        let pixel=buf!
        func paint(_ t:Double) {
            CVPixelBufferLockBaseAddress(pixel,[])
            defer{CVPixelBufferUnlockBaseAddress(pixel,[])}
            let data=CVPixelBufferGetBaseAddress(pixel)!.assumingMemoryBound(to:UInt8.self)
            let stride=CVPixelBufferGetBytesPerRow(pixel)
            let v=sin(t*2*Double.pi*73/60)
            for y in 0..<300 {
                let edge=UInt8(118+30*tanh((Double(y)-266-1.6*sin(t*2*Double.pi*14/60))/2))
                memset(data+y*stride,106,stride)
                if y>=30 && y<222 {
                    for x in 106..<375 {
                        let j=y*stride+4*x
                        data[j]=90
                        data[j+1]=UInt8(120.0+v*0.49+Double((x*17+y*67)%103)/103)
                        data[j+2]=169
                    }
                } else if y>=245 {
                    memset(data+y*stride,Int32(edge),stride)
                }
            }
        }
        let scan=Acquisition()
        var before=0,returned=false,sawGap=false
        var last=Snapshot()
        for j in 0...990 {
            let t=Double(j)/30
            paint(t)
            let dx=0.039*cos(0.4*t*2*Double.pi)
            let moved=base.translated(dx,0)
            last=scan.ingest(pixel,time:t,detect:{ _ in
                if (18.0...18.10).contains(t) {return []}
                return [moved]
            })
            if t<18 && last.reading != nil {before+=1}
            if (18.0...18.16).contains(t) && !last.face && last.reading==nil {sawGap=true}
            if t>=19 && t<20 && last.reading?.bpm==73 {returned=true}
        }
        check(before>80,"pulso continuo durante el gesto")
        check(sawGap,"retirar lectura al perder cara")
        check(returned,"recuperación sin esperar doce segundos")
        check(last.breath.rpm==14,"gesto lateral con tórax estable")
        check(last.reading?.bpm==73,"pulso y respiración simultáneos")
        for j in 991...1002 {
            last=scan.ingest(pixel,time:Double(j)/30,detect:{_ in [base,base]})
        }
        check(!last.face && last.reading==nil && scan.retainedFrames==0 && last.breath.rpm==nil,"dos recuadros superpuestos interrumpen inmediatamente")
        print("Pruebas de robustez correctas: \(passed). Fallos: \(failed).")
        if failed>0 {exit(1)}
    }
}
