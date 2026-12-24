import Foundation

@main struct PulseVariationTests {
    static func main() {
        var passed=0, failed=0
        func test(_ ok:Bool,_ what:String) {
            if ok {passed+=1} else {failed+=1;print("FALLO",what)}
        }
        for hz in [25.0,30,60] {
            var phase=0.0, trace=[Double]()
            for i in 0..<Int(hz*32) {
                let t=Double(i)/hz
                phase += 2 * .pi*(1.2+0.058*sin(2 * .pi*0.2*t))/hz
                trace.append(0.003*sin(phase))
            }
            let v=PulseVariation.rmssd(trace:trace,hz:hz,bpm:72) ?? -1
            test(v>22 && v<34,"variación de intervalos \(v) ms a \(hz) Hz")
        }
        test(PulseVariation.rmssd(trace:Array(repeating:0,count:1000),hz:30,bpm:70)==nil,"rechazo sin onda")
        func optical(fps:Double) -> [Frame] {
            var data=[Frame](), phi=0.0
            for i in 0...Int(30*fps) {
                let t=Double(i)/fps
                phi += 2 * .pi*(1.2+0.058*sin(2 * .pi*0.2*t))/fps
                let base=RGB(162,122,98)+RGB(0.09,0.39,0.06)*sin(phi)
                data.append(Frame(time:t,colors:[base,base*0.65,base*1.12],background:nil))
            }
            return data
        }
        let opt=optical(fps:30)
        let prv=PulseVariation.estimate(opt,bpm:72)
        print("PRV con modulación conocida:",prv ?? -1,"ms")
        test((20...38).contains(prv ?? -1),"cadena óptica PRV")
        test(PulseVariation.estimate(optical(fps:15),bpm:72)==nil,"pocos fps")
        test(PulseVariation.estimate(Array(opt.prefix(590)),bpm:72)==nil,"señal corta")
        test(PulseVariation.estimate(opt,bpm:120)==nil,"frecuencia incompatible")
        test(PulseVariation.estimate(Array(opt.prefix(150))+Array(opt.dropFirst(165)),bpm:72)==nil,"hueco en PRV")

        print("Pruebas de variabilidad correctas: \(passed). Fallos: \(failed).")
        if failed>0 {exit(1)}
    }
}
