import AppKit
import CoreGraphics
import Foundation

let out = URL(fileURLWithPath:CommandLine.arguments[1])
func block(_ code:String,_ data:Data) -> Data {
    var length = UInt32(data.count+8).bigEndian
    return Data(code.utf8) + Data(bytes:&length,count:4) + data
}
let types = [16:["icp4","ic11"],32:["icp5","ic12"],128:["ic07","ic13"],256:["ic08","ic14"],512:["ic09","ic10"]]
var data = Data()
for size in [16,32,128,256,512] {
    for zoom in [1,2] {
        let n = size*zoom
        let c = CGContext(data:nil,width:n,height:n,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.scaleBy(x:Double(n)/1024,y:Double(n)/1024)
        let box = CGPath(roundedRect:CGRect(x:92,y:92,width:840,height:840),cornerWidth:187,cornerHeight:187,transform:nil)
        c.addPath(box)
        c.clip()
        let bg = CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:[CGColor(red:0.045,green:0.15,blue:0.18,alpha:1),CGColor(red:0.05,green:0.36,blue:0.32,alpha:1)] as CFArray, locations:[0,1])!
        c.drawLinearGradient(bg,start:CGPoint(x:412,y:92),end:CGPoint(x:702,y:932),options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
        c.setStrokeColor(CGColor(red:0.38,green:0.97,blue:0.77,alpha:1))
        c.setLineWidth(57)
        c.setLineCap(.round); c.setLineJoin(.round)
        c.move(to:CGPoint(x:230,y:507))
        for (x,y) in [(365,507),(438,745),(548,288),(642,630),(693,507),(794,507)] { c.addLine(to:CGPoint(x:x,y:y)) }
        c.strokePath()
        let png = NSBitmapImageRep(cgImage:c.makeImage()!).representation(using:.png,properties:[:])!
        data.append(block(types[size]![zoom-1],png))
    }
}
try block("icns",data).write(to:out)
