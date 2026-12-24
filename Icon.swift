import Cocoa
let _ = NSApplication.shared
func color(_ rgb:Int,_ a:CGFloat=1)->NSColor {
 NSColor(srgbRed:CGFloat(rgb>>16)/255,green:CGFloat((rgb>>8)&255)/255,blue:CGFloat(rgb&255)/255,alpha:a)
}
func rect(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ r:CGFloat)->NSBezierPath {
 NSBezierPath(roundedRect:NSRect(x:x,y:y,width:w,height:h),xRadius:r,yRadius:r)
}
func grad(_ p:NSBezierPath,_ colors:[NSColor],_ angle:CGFloat = -65) {
 NSGradient(colors:colors)!.draw(in:p,angle:angle)
}
func group(_ body:()->Void){NSGraphicsContext.saveGraphicsState();body();NSGraphicsContext.restoreGraphicsState()}
func shade(_ p:NSBezierPath,_ blur:CGFloat,_ y:CGFloat,_ c:NSColor){
 group{let sh=NSShadow();sh.shadowBlurRadius=blur;sh.shadowOffset=NSSize(width:0,height:y);sh.shadowColor=c;sh.set();c.setFill();p.fill()}
}
func outline(_ p:NSBezierPath,_ w:CGFloat,_ c:NSColor){p.lineWidth=w;c.setStroke();p.stroke()}
func icon() {
 let base=rect(100,100,824,824,188)
 shade(base,21,-14,color(0x000000,0.4))
 let bg=[0x364769,0x192438,0x0b1427]
 grad(base,bg.map{color($0)})
 outline(base,4,color(0xffffff,0.28))
 func card(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ colors:[NSColor],_ rotate:CGFloat=0,_ line:Bool=false){
 group {
 let t=NSAffineTransform();t.translateX(by:x,yBy:y);t.rotate(byDegrees:rotate);t.concat()
 let body=rect(-w/2,-h/2,w,h,58)
 shade(body,22,-14,color(0x000522,0.32))
 grad(body,colors,-70)
 outline(body,5,color(0xffffff,0.58))
 if line {
  color(0xffffff,0.86).setFill()
  rect(-w/2+35,h/2-55,w*0.38,21,10).fill()
 }
 }
 }
 card(463,570,452,344,[color(0xffd75c),color(0xff7025)],18)
 card(507,513,452,344,[color(0xff8ea0),color(0xf52c62)],6)
 card(553,446,452,344,[color(0x90f8ff),color(0x16adff),color(0x2862f7)],-7,true)
}
func canvas(_ w:Int,_ h:Int,_ name:String,_ draw:()->Void) throws {
 let b=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:w,pixelsHigh:h,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
 group{NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:b)!;draw()}
 try b.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:name))
}
try FileManager.default.createDirectory(atPath:"Deck.iconset",withIntermediateDirectories:true)
for size in [16,32,128,256,512] {
 for scale in [1,2] {
  let pixels=size*scale
  let path="Deck.iconset/icon_\(size)x\(size)"+(scale==2 ? "@2x":"")+".png"
  try canvas(pixels,pixels,path) {
   let t=NSAffineTransform()
   t.scale(by:CGFloat(pixels)/1024)
   t.concat()
   icon()
  }
 }
}
try canvas(76,76,"Menu.png") {
 for i in 0..<3 {
  let p=rect(CGFloat(6+i*6),CGFloat(27-i*10),52,36,8)
  NSColor.clear.setFill()
  group {NSGraphicsContext.current?.cgContext.setBlendMode(.clear);p.fill()}
  outline(p,5,.black)
 }
 NSColor.black.setFill()
 rect(25,30,14,4,2).fill()
}
