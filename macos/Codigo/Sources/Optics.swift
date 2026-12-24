import Foundation
import CoreVideo
import Vision
import CoreImage
import Metal

// Coordenadas normalizadas, origen en la esquina superior izquierda de la imagen sin reflejar.
struct Face {
    let box: CGRect
    let zones: [CGRect]
    let poseOK: Bool
    init(box: CGRect, roll: Double = 0, yaw: Double = 0, eyes: CGPoint? = nil, lip: CGFloat? = nil, eyeSlope: Double? = nil) {
        self.box = box
        self.poseOK = abs(roll) < 0.35 && abs(yaw) < 0.39
        let cx = eyes?.x ?? 0.5
        let ey = eyes?.y ?? 0.38
        let cy = ey + ((lip ?? 0.76)-ey)*0.55
        // Desplazar el centro de cada óvalo de acuerdo con la línea entre los ojos.
        let slope=max(-0.43,min(0.43,eyeSlope ?? roll))
        func region(_ x: CGFloat, _ y: CGFloat,_ w: CGFloat,_ h: CGFloat) -> CGRect {
            let px=x-(y-ey)*slope
            let py=y+(x-cx)*slope
            return CGRect(x:box.minX+(px-w/2)*box.width, y:box.minY+(py-h/2)*box.height,
                   width:w*box.width,height:h*box.height)
        }
        zones = [region(cx-0.236,cy,0.222,0.159), region(cx+0.236,cy,0.222,0.159),
                 region(cx,ey-0.258,0.345,0.124)]
    }
    func blended(with other: Face, weight: Double) -> Face {
        func mix(_ a: CGRect, _ b: CGRect) -> CGRect {
            CGRect(x:a.minX+(b.minX-a.minX)*weight,y:a.minY+(b.minY-a.minY)*weight,
                   width:a.width+(b.width-a.width)*weight,height:a.height+(b.height-a.height)*weight)
        }
        return Face(box:mix(box,other.box),zones:zip(zones, other.zones).map(mix),poseOK:other.poseOK)
    }
    private init(box: CGRect, zones: [CGRect], poseOK: Bool) {
        self.box=box; self.zones=zones; self.poseOK=poseOK
    }
    func distance(_ other: Face) -> Double {
        let w = max(0.01, box.width), h = max(0.01, box.height)
        return hypot((box.midX-other.box.midX)/w,(box.midY-other.box.midY)/h)
            + 0.32*abs(other.box.height/h-1)
    }
    func translated(_ dx:Double,_ dy:Double) -> Face {
        Face(box:box.offsetBy(dx:dx,dy:dy),zones:zones.map{$0.offsetBy(dx:dx,dy:dy)},poseOK:poseOK)
    }
    var motionVector: SIMD4<Double> {
        SIMD4(Double(box.midX),Double(box.midY),log(Double(box.height)),Double((zones[1].midY-zones[0].midY)/box.height))
    }
    var fits: Bool {
        poseOK && box.height >= 0.28 && box.height < 0.89 && box.width > 0.105 &&
        box.minX >= 0.005 && box.maxX <= 0.995 && abs(box.midY-0.50) <= 0.255 &&
        box.maxY < 0.99 && zones.allSatisfy { $0.minX > 0 && $0.maxX < 1 && $0.minY > 0.01 && $0.maxY < 1 }
    }
}

struct Optics {
    final class Detector {
        private var fallback = MTLCreateSystemDefaultDevice() == nil
        private lazy var cpu = CIDetector(ofType:CIDetectorTypeFace,
                                         context:CIContext(options:[.useSoftwareRenderer:true]),
                                         options:[CIDetectorAccuracy:CIDetectorAccuracyLow])
        func locate(_ pixel: CVPixelBuffer) throws -> [Face] {
            if !fallback {
                do { return try Optics.vision(pixel) }
                catch { fallback = true }
            }
            guard let cpu else { throw NSError(domain:"Pulso", code:1) }
            let image = CIImage(cvPixelBuffer:pixel)
            let w = image.extent.width, h = image.extent.height
            return cpu.features(in:image).compactMap { result -> Face? in
                guard let f = result as? CIFaceFeature else { return nil }
                let rect = f.bounds
                let box = CGRect(x:rect.minX/w,y:1-rect.maxY/h,width:rect.width/w,height:rect.height/h)
                var eye: CGPoint?
                var roll = 0.0
                if f.hasLeftEyePosition && f.hasRightEyePosition {
                    let a = f.leftEyePosition, b = f.rightEyePosition
                    eye = CGPoint(x:((a.x+b.x)*0.5-rect.minX)/rect.width,y:(rect.maxY-(a.y+b.y)*0.5)/rect.height)
                    roll = atan2(abs(b.y-a.y),abs(b.x-a.x))
                }
                let lip = f.hasMouthPosition ? (rect.maxY-f.mouthPosition.y)/rect.height : nil
                return Face(box:box,roll:roll,eyes:eye,lip:lip)
            }
        }
    }
    static func vision(_ pixel: CVPixelBuffer) throws -> [Face] {
        let request = VNDetectFaceLandmarksRequest()
        try VNImageRequestHandler(cvPixelBuffer:pixel,orientation:.up).perform([request])
        return (request.results ?? []).map { observation in
            let b = observation.boundingBox
            let rect = CGRect(x:b.minX,y:1-b.maxY,width:b.width,height:b.height)
            func center(_ region: VNFaceLandmarkRegion2D?) -> CGPoint? {
                guard let points = region?.normalizedPoints, points.count > 0 else { return nil }
                let x = points.reduce(0) { $0+$1.x } / CGFloat(points.count)
                let y = points.reduce(0) { $0+$1.y } / CGFloat(points.count)
                return CGPoint(x:x,y:1-y)
            }
            var eye: CGPoint?
            var slope: Double?
            if let a = center(observation.landmarks?.leftEye), let b = center(observation.landmarks?.rightEye) {
                eye = CGPoint(x:(a.x+b.x)*0.5,y:(a.y+b.y)*0.5)
                if abs(a.x-b.x)>0.1 { slope=Double((b.y-a.y)/(b.x-a.x)) }
            }
            return Face(box:rect,roll:observation.roll?.doubleValue ?? 0,yaw:observation.yaw?.doubleValue ?? 0,
                        eyes:eye,lip:center(observation.landmarks?.outerLips)?.y,eyeSlope:slope)
        }
    }
    struct Sample {
        let frame: Frame
        let brightness: Double
        let reliable: Bool
        let highlights: Double
    }
    static func sample(_ pixel: CVPixelBuffer, _ face: Face, _ time: Double, excluding others:[CGRect] = []) -> Sample? {
        guard CVPixelBufferGetPixelFormatType(pixel) == kCVPixelFormatType_32BGRA,
              CVPixelBufferLockBaseAddress(pixel,.readOnly) == kCVReturnSuccess else { return nil }
        defer { CVPixelBufferUnlockBaseAddress(pixel,.readOnly) }
        guard let pointer = CVPixelBufferGetBaseAddress(pixel) else { return nil }
        let bytes = pointer.assumingMemoryBound(to: UInt8.self)
        let width = Double(CVPixelBufferGetWidth(pixel))
        let height = Double(CVPixelBufferGetHeight(pixel))
        let row = CVPixelBufferGetBytesPerRow(pixel)
        func average(_ area: CGRect, skin:Bool = false) -> (RGB,Double,Double) {
            let mx = width*area.midX, my = height*area.midY
            let rx = max(1,width*area.width*0.5), ry = max(1,height*area.height*0.5)
            var sum = RGB.zero, count = 0.0, clipped = 0.0, white = 0.0, total = 0.0
            let x0 = max(0,Int(mx-rx)), x1 = min(Int(width),Int(mx+rx)+1)
            let y0 = max(0,Int(my-ry)), y1 = min(Int(height),Int(my+ry)+1)
            guard x1>x0, y1>y0 else { return (.zero, 1, 0) }
            for y in y0..<y1 {
                let v = (Double(y)-my)/ry
                for x in x0..<x1 {
                    let u = (Double(x)-mx)/rx
                    let d=u*u+v*v
                    if d >= 1 {continue}
                    // Bordes graduales para evitar saltos al cruzar el límite de un píxel.
                    let weight=min(1,(1-d)*2.8)
                    let offset = y*row+4*x
                    let r = Double(bytes[offset+2]), g = Double(bytes[offset+1]), b = Double(bytes[offset])
                    total += weight
                    if max(r,g,b)>249 || g<10 {
                        clipped += weight
                        if max(r,g,b)>249 {white += weight}
                        // Un brillo sin detalle no debe entrar en la media de la piel.
                        if skin {continue}
                    }
                    sum += RGB(r,g,b)*weight
                    count += weight
                }
            }
            let highlights=white/max(1,total)
            return count > 60 ? (sum/count,clipped/total,highlights) : (.zero, 1, highlights)
        }
        let values = face.zones.map{average($0,skin:true)}
        let colors = values.map { $0.0 }
        let intensities=colors.map{$0.x*0.21+$0.y*0.72+$0.z*0.07}
        let brightness=intensities.sorted()[1]
        var mask:UInt8=0
        for k in 0...2 where values[k].1 < 0.50 && colors[k].y>23 &&
            intensities[k]>0.46*brightness && intensities[k]<1.9*brightness {
            mask |= UInt8(1<<k)
        }
        let ok=brightness>=36 && brightness<=231 && mask.nonzeroBitCount>=2
        let left = average(CGRect(x:0.03,y:0.14,width:0.10,height:0.14))
        let right = average(CGRect(x:0.87,y:0.14,width:0.10,height:0.14))
        let back = (left.0 + right.0) * 0.5
        let clearBackground = face.box.minX>0.13 && face.box.maxX<0.87 &&
            !others.contains{ $0.minX<0.13 || $0.maxX>0.87 }
        let background = clearBackground && min(back.x,back.y,back.z) > 20 && max(left.1,right.1) < 0.65 ? back : nil
        return Sample(frame:Frame(time:time,colors:colors,background:background,position:face.motionVector,mask:mask),brightness:brightness,reliable:ok,highlights:values.map{$0.2}.sorted()[1])
    }
}

// Actualización rápida con movimiento y amortiguación del ruido en reposo.
// Entre detecciones solo se extrapola una distancia pequeña y durante unos milisegundos.
struct FaceTracker {
    enum Change { case stable, following, settle, lost }
    private var measured:Face?
    private var smooth:Face?
    private var stamp = -Double.infinity
    private var velocity=SIMD2<Double>.zero
    private var followUntil = -Double.infinity
    private var settling=false
    func due(_ time:Double) -> Bool {
        time-stamp >= (time<followUntil ? 0.061:0.15)
    }
    func nearby(_ found:Face) -> Bool {
        guard let last=measured else{return false}
        return last.distance(found)<0.075 && abs(last.motionVector.w-found.motionVector.w)<0.055
    }
    func following(_ time:Double) -> Bool {time<followUntil}
    mutating func update(_ found:Face,at time:Double) -> Change {
        let dt=time-stamp
        stamp=time
        defer {measured=found}
        guard let last=measured,let old=smooth,dt>0 && dt<=0.30 else {
            smooth=found;velocity = .zero;settling=false
            return .stable
        }
        let delta=last.distance(found)
        let offset=old.distance(found)
        let turn=abs(last.motionVector.w-found.motionVector.w)
        if delta>0.185 || offset>0.25 || turn>0.17 {
            velocity = .zero;smooth=found;settling=false
            followUntil=time+0.8
            return .lost
        }
        if delta>0.085 || turn>0.088 {
            velocity = .zero;smooth=found;settling=true
            followUntil=time+0.8
            return .settle
        }
        let moving=max(delta,offset)>0.014 || turn>0.014
        if moving {followUntil=time+0.65}
        let gain=min(0.97,0.31+max(delta,offset)*14+turn*3)
        smooth=old.blended(with:found,weight:gain)
        let v=SIMD2(Double(found.box.midX-last.box.midX),Double(found.box.midY-last.box.midY))/dt
        velocity=delta>0.006 ? velocity*0.25+v*0.75 : velocity*0.30
        settling=false
        return following(time) ? .following:.stable
    }
    func predict(_ time:Double) -> Face? {
        guard let smooth,!settling else{return nil}
        let dt=max(0,min(time-stamp,0.075))
        let dx=min(0.04*smooth.box.width,max(-0.04*smooth.box.width,velocity.x*dt))
        let dy=min(0.04*smooth.box.height,max(-0.04*smooth.box.height,velocity.y*dt))
        let adjusted=smooth.translated(dx,dy)
        return adjusted.fits ? adjusted:smooth
    }
}
