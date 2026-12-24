import Foundation
import CoreVideo

@main struct ExposureTests {
    enum Scene:String, CaseIterable {
        case clean, darkRoom, hotSpots, briefFlashes, colorBalance, parallelChannels, noisyBlue, subtle, variable, allWhite, onlyNoise, flicker, sway, incompatible, onlyRed
        var target: Int {
            switch self {
            case .allWhite,.onlyNoise,.flicker,.sway,.incompatible,.onlyRed:return 0
            case .noisyBlue:return 97
            case .colorBalance:return 68
            case .subtle:return 79
            default:return 83
            }
        }
    }
    static let width=400,height=240
    static let center=Face(box:CGRect(x:0.33,y:0.16,width:0.34,height:0.61))
    // Se modula el color dentro de los tres óvalos. No se usa la cámara.
    static func fill(_ px:CVPixelBuffer,scene:Scene,frame:Int,t:Double,seed:UInt32) -> Face {
        let w=2*Double.pi*t
        let frequency=scene.target==0 ? 88:scene.target
        let pulse=sin(w*Double(frequency)/60)+0.13*sin(2*w*Double(frequency)/60+0.3)
        let face=scene == .sway ? center.translated(0.026*sin(w*88/60),0):center
        CVPixelBufferLockBaseAddress(px,[])
        defer {CVPixelBufferUnlockBaseAddress(px,[])}
        let ptr=CVPixelBufferGetBaseAddress(px)!.assumingMemoryBound(to:UInt8.self)
        let row=CVPixelBufferGetBytesPerRow(px)
        let bg=scene == .flicker ? Int32(113+7*pulse):7
        memset(ptr,bg,row*height)
        var state=seed &+ (UInt32(frame) &* 2246822519)
        func random()->Double {
            state = 1664525 &* state &+ 1013904223
            return Double(state>>8)/16777216.0-0.5
        }
        let lamp=1.0+0.023*sin(w*0.17)
        let blueNoise=scene == .noisyBlue ? random()*1.9:0
        for (k,zone) in face.zones.enumerated() {
            let z=Double(k)
            let wave=scene == .incompatible ? sin(w*(60+z*28)/60):pulse
            let strength=scene == .subtle ? 0.32 : 1.0
            let beat=scene == .onlyNoise ? 0 : strength*wave
            let green=scene == .onlyRed ? 0:0.0026*beat
            let red=scene == .onlyRed ? 0.004*beat:0.00055*beat
            let blue=scene == .onlyRed ? 0 : scene == .parallelChannels ? green : (scene == .colorBalance ? 0.0032:0.00038)*beat
            let shade=lamp*(scene == .darkRoom ? [0.65,1.22,0.82][k]:1.0)
            let n=scene == .subtle || scene == .onlyNoise ? 0.29:0.044
            let base=RGB(173*(1+red),122*(1+green),89*(1+blue))*shade +
                RGB(random()*n,random()*n,random()*n+blueNoise)
            let intermittent=scene == .briefFlashes && ((frame+60*k)%180)<2
            let x0=Int(zone.minX*Double(width))-2,x1=Int(zone.maxX*Double(width))+2
            let y0=Int(zone.minY*Double(height))-2,y1=Int(zone.maxY*Double(height))+2
            for y in y0...y1 { for x in x0...x1 {
                let j=y*row+x*4
                let hot=scene == .hotSpots && Double(x)<zone.midX*Double(width)-2
                if hot || intermittent || scene == .allWhite {
                    ptr[j]=255;ptr[j+1]=255;ptr[j+2]=255
                } else {
                    ptr[j]=UInt8(base.z+random()*3.5)
                    ptr[j+1]=UInt8(base.y+random()*3.5)
                    ptr[j+2]=UInt8(base.x+random()*3.5)
                }
                ptr[j+3]=255
            }}
        }
        return face
    }
    static func main() {
        var p:CVPixelBuffer?
        precondition(CVPixelBufferCreate(nil,width,height,kCVPixelFormatType_32BGRA,nil,&p)==kCVReturnSuccess)
        let px=p!
        var passed=0, failed=0
        for scene in Scene.allCases {
            var statusOK=true
            var good=0,bad=0,values=[Int](),reasons=[String:Int]()
            for seed:UInt32 in [819,1589,7231] {
                let a=Acquisition()
                var prev:Double?
                for frame in 0..<900 {
                    let t=Double(frame)/30
                    if scene == .variable && frame%45==16 {continue}
                    let f=fill(px,scene:scene,frame:frame,t:t,seed:seed)
                    let snap=a.ingest(px,time:t,detect:{_ in [f]})
                    if let at=snap.readingAt,at != prev,let r=snap.reading {
                        prev=at;values.append(r.bpm)
                        if scene.target>0 && abs(r.bpm-scene.target)<=3 {good+=1} else {bad+=1}
                    }
                    if frame==899 {
                        let report=snap.diagnostic
                        statusOK = statusOK && !report.isEmpty && !report.contains("ppm") && !report.contains("resp/min") && !report.contains("PRV")
                        if scene == .allWhite {
                            statusOK = statusOK && !snap.light && snap.title.contains("reflejos")
                        } else {
                            statusOK = statusOK && report.contains("fps") && report.contains("Zonas útiles")
                        }
                        if scene == .incompatible || scene == .onlyNoise {
                            statusOK = statusOK && snap.progress==1 && snap.reading==nil && report.contains(snap.title)
                        }
                    }
                    if frame>410 && frame%30==15 && snap.reading==nil {reasons[snap.hint,default:0]+=1}
                }
            }
            print(scene.rawValue,good,bad,values.min() ?? 0,values.max() ?? 0,reasons)
            if !statusOK {print("FALLO diagnóstico",scene.rawValue)}
            if statusOK && bad==0 && (scene.target==0 || good>=25) {passed+=1} else {failed+=1}
        }
        print("Pruebas de exposición correctas: \(passed). Fallos: \(failed).")
        if failed>0 {exit(1)}
    }
}
