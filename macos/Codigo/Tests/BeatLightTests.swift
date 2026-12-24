import Foundation

@main struct BeatLightTests {
    static func sample(_ t:Double,_ b:Int) -> Frame {
        let q=sin(2*Double.pi*t*Double(b)/60)
        let rgb=RGB(135+0.05*q,104+0.42*q,88+0.04*q)
        return Frame(time:t,colors:[rgb,rgb,rgb],background:nil)
    }
    static func main() {
        var cases=0
        for fps in [12,15,25,30] {
            for b in [44,59,72,96,115,157,175] {
                for contrast in [false,true] {
                    var light=BeatLight()
                    let r=Reading(bpm:b,fps:Double(fps),agreement:3,contrast:contrast)
                    var count=0
                    for i in 0..<(fps*16) {
                        let t=Double(i)/Double(fps)
                        light.observe(sample(t,b),r)
                        precondition((0...1).contains(light.level))
                        if light.flash==t && t>=1 { count+=1 }
                    }
                    precondition(abs(Double(count)-Double(b)/4)<=1,"\(fps) fps, \(b) ppm, \(count) picos")
                    cases+=1
                }
            }
        }
        let r=Reading(bpm:72,fps:25,agreement:3)
        var light=BeatLight()
        for i in 0..<100 {light.observe(sample(Double(i)/25,0),r)}
        precondition(light.flash == -Double.infinity && light.level==0)
        for i in 100..<250 {
            light.observe(sample(Double(i)/25,72),r)
            if light.level==1 {break}
        }
        precondition(light.level==1)
        var bad=sample(light.flash+0.04,72)
        bad.mask=3
        var excluded=light
        excluded.observe(bad,r)
        precondition(excluded.level==0 && !excluded.flash.isFinite)
        var gap=light
        gap.observe(sample(light.flash+0.45,72),r)
        precondition(gap.level==0 && !gap.flash.isFinite)
        light.observe(bad,nil)
        precondition(light.level==0 && !light.flash.isFinite)
        print("Pruebas de iluminación correctas: \(cases+5). Fallos: 0.")
    }
}
