import Foundation
import CoreVideo

@main struct CaptureTests {
    static func main() throws {
        let w = 640, h = 360
        var px: CVPixelBuffer?
        let status = CVPixelBufferCreate(nil,w,h,kCVPixelFormatType_32BGRA,nil,&px)
        guard status == kCVReturnSuccess, let buffer = px else { fatalError("Sin búfer") }
        let center = Face(box:CGRect(x:0.36,y:0.18,width:0.28,height:0.60))
        func paint(_ t: Double, dark: Bool = false) {
            CVPixelBufferLockBaseAddress(buffer,[])
            defer { CVPixelBufferUnlockBaseAddress(buffer,[]) }
            let p = CVPixelBufferGetBaseAddress(buffer)!.assumingMemoryBound(to: UInt8.self)
            let row = CVPixelBufferGetBytesPerRow(buffer)
            let cycle: Double
            if t < 35 { cycle = t*81 }
            else if t < 72 { cycle = 35*81+(t-35)*102 }
            else { cycle = 35*81+37*102+(t-72)*69 }
            let wave = dark ? 0 : sin(cycle*(2 * .pi/60))
            let collar = 318 + 1.1*sin(t*16*2*Double.pi/60)
            for y in 0..<h {
                let edge = UInt8(120+40*tanh((Double(y)-collar)/2.5))
                for x in 0..<w {
                    let i = y*row+4*x
                    let inside = x>210 && x<430 && y>42 && y<285
                    let dithering = Double((x*33+y*53)%101)/101.0
                    p[i] = dark ? 2 : 90
                    p[i+1] = dark ? 3 : (inside ? UInt8(122.0 + wave*0.42 + dithering) : 114)
                    if !dark && y>284 && x>240 && x<400 {p[i+1]=edge}
                    p[i+2] = dark ? 4 : 161; p[i+3] = 255
                }
            }
        }
        var n = 0
        func check(_ ok: Bool,_ name: String) {
            guard ok else { fatalError("Fallo en "+name) }
            n += 1
        }
        paint(0)
        check(try Optics.Detector().locate(buffer).isEmpty,"Detector sobre fondo sin rostro")
        let scan = Acquisition()
        var estimates: [Int:Int] = [:]
        var prev: Double?
        var bound = 0, variableBound = 0, detections = 0
        var sawLoss = false
        var afterLoss: Double?
        for j in 0..<(30*132) {
            let time = Double(j)/30
            paint(time)
            let lost = (97..<100).contains(time)
            if time==33 {scan.chooseBreathArea(CGPoint(x:0.51,y:0.88))}
            if time==59 {scan.chooseBreathArea(nil)}
            let snap = scan.ingest(buffer,time:time,detect: {_ in detections += 1; return lost ? [] : [center]})
            variableBound = max(variableBound,scan.retainedVariationFrames)
            if time==20 {
                check(snap.variability==nil && snap.variationSeconds>17 && snap.reading != nil,"pulso sin esperar 30 s")
            }
            if time==32 {
                check((0...10).contains(snap.variability ?? -1),"PRV óptica a frecuencia constante")
            }
            if time==32 {check(snap.breath.rpm==16 && !snap.breath.manual,"cuello de camiseta sin hombros")}
            if time==33 {check(snap.breath.manual && snap.breath.rpm==nil && snap.variability != nil && snap.reading?.bpm==81,"ajuste sin interrumpir pulso o PRV")}
            if time==57 {check(snap.breath.manual && snap.breath.rpm==16 && snap.reading?.bpm==102,"región manual")}
            if time==59 {check(!snap.breath.manual && snap.breath.rpm==nil && snap.progress==1,"reset independiente")}
            if time==92 {check(snap.breath.rpm==16 && snap.reading?.bpm==69,"volver a automático")}
            if time==98 {
                check(snap.breath.rpm==nil && snap.breath.zone==nil && snap.breath.seconds==0,"descartar respiración sin cara")
                check(snap.variability==nil && snap.variationSeconds==0 && scan.retainedVariationFrames==0,"reinicio de PRV")
            }
            if time==120 {
                check(snap.reading != nil && snap.variability==nil && snap.variationSeconds>15,"recuperación independiente")
            }
            if time==130 {check(snap.breath.rpm==16 && snap.reading?.bpm==69,"recuperación simultánea")}
            if let t = snap.readingAt, t != prev, let r=snap.reading {
                estimates[Int(t)] = r.bpm
                if t>=100 && afterLoss==nil { afterLoss=t }
                prev=t
            }
            if time==98 { sawLoss = !snap.face && snap.reading == nil }
            bound = max(bound,scan.retainedFrames)
        }
        check(scan.error == nil,"sesión de 132 segundos")
        check(estimates.keys.min()==13,"inicio tras estabilización")
        check(estimates[20] == 81 && estimates[32] == 81,"81 ppm antes y después de 30 segundos")
        check(estimates[55] == 102 && estimates[68] == 102,"subida a 102")
        check(estimates[87] == 69 && estimates[95] == 69,"bajada y continuidad después de 90 segundos")
        check((14...34).allSatisfy{ estimates[$0]==81 },"estimaciones cada segundo")
        check(sawLoss,"señal perdida")
        check(estimates.keys.filter{ (98...111).contains($0) }.isEmpty,"no inventar durante huecos")
        check((afterLoss ?? 0)>=113 && (afterLoss ?? 999)<115 && estimates[130]==69,"recuperación sin pulsar iniciar")
        check(variableBound<=903 && variableBound>=900,"memoria de PRV acotada")
        check(detections<=900 && detections>600,"cadencia de localización facial")
        print("Detecciones faciales en 3960 fotogramas:",detections)
        check(bound<=363,"memoria de señal acotada")
        print("Simulación de 132 s, ppm (20, 55, 95 y 130 s):", [20,55,95,130].map { estimates[$0] ?? 0 },"Fotogramas máximos:",bound)
        let a = Acquisition()
        func step(_ i: Int, _ faces: [Face]) -> Snapshot {
            a.ingest(buffer,time:Double(i)/30.0,detect:{_ in faces})
        }
        func build(_ start: Int) -> Snapshot {
            var snap = Snapshot()
            for j in start...(start+90) { snap=step(j,[center]) }
            return snap
        }
        check(build(0).progress>0,"arranque")
        check(!step(96,[]).face && step(97,[]).progress == 0,"cara perdida")
        check(build(100).steady,"recuperación")
        check(!step(196,[center,center]).face && step(197,[center,center]).progress == 0,"dos caras")
        let again=build(200)
        check(again.choosingFace && !again.face,"esperar confirmación tras un cruce")
        check(again.options.first.map{a.chooseFace($0)} == true,"volver a elegir el rostro")
        paint(1,dark:true)
        let dim = step(291,[center])
        check(!dim.light && dim.progress==0,"oscuridad")
        paint(2)
        _ = build(300)
        let offset = Face(box:CGRect(x:0.45,y:0.18,width:0.28,height:0.60))
        check(step(396,[offset]).progress==0,"movimiento")
        _ = build(400)
        check(step(530,[center]).progress==0,"interrupción de fotogramas")
        check(!Face(box:center.box,yaw:0.6).fits,"ángulo lateral")
        check(!Face(box:CGRect(x:0.4,y:0.4,width:0.08,height:0.12)).fits,"rostro lejano")
        print("Pruebas de captura correctas: \(n). Fallos: 0.")
    }
}
