import Cocoa

// MultitouchSupport is private. Resolve it only on demand and leave normal
// scrolling alone if the device or any required function is unavailable.
private typealias Device = UnsafeRawPointer
private typealias Frame = @convention(c) (Device,UnsafeRawPointer?,Int32,Double,Int32)->Void
private let receiveFrame:Frame = { device, buffer, count, _, _ in
    guard let points=decodeContacts(buffer,count) else {return}
    let id=UInt(bitPattern:device)
    DispatchQueue.main.async {Trackpad.shared.deliver(id,points)}
}

func decodeContacts(_ buffer:UnsafeRawPointer?,_ count:Int32)->[Int32:CGPoint]? {
    guard (0...32).contains(count),count==0 || buffer != nil else {return nil}
    var points=[Int32:CGPoint]()
    // 64-bit MTTouch records, copy only active contact ids and coordinates.
    if let buffer {
        for i in 0..<Int(count) {
            let p=buffer.advanced(by:i*96)
            guard (3...4).contains(p.load(fromByteOffset:20,as:Int32.self)) else {continue}
            let x=p.load(fromByteOffset:32,as:Float.self)
            let y=p.load(fromByteOffset:36,as:Float.self)
            guard (0...1).contains(x),(0...1).contains(y) else {continue}
            points[p.load(fromByteOffset:16,as:Int32.self)]=CGPoint(x:CGFloat(x),y:CGFloat(y))
        }
    }
    return points
}

final class Trackpad:ObservableObject {
    static let shared=Trackpad()
    @Published private(set) var running=false
    private weak var owner:Pilot?
    private var devices:CFArray?
    private var device:Device?
    private var retry=Date.distantPast
    private lazy var handle=dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport",RTLD_NOW)
    private func symbol<T>(_ name:String,_ type:T.Type)->T? {
        guard let handle,let p=dlsym(handle,name) else {return nil}
        return unsafeBitCast(p,to:type)
    }
    private typealias Register = @convention(c)(Device,Frame)->Void
    private typealias Stop = @convention(c)(Device)->Int32
    func sync(_ pilot:Pilot,enabled:Bool) {
        if !enabled {
            if let d=device {
                device=nil
                _=symbol("MTDeviceStop",Stop.self)?(d)
                symbol("MTUnregisterContactFrameCallback",Register.self)?(d,receiveFrame)
                devices=nil
                ContactPreview.shared.clear()
                running=false
                pilot.touchState=TouchState()
                if pilot.gesturing {pilot.finish(false)}
            }
            return
        }
        guard device==nil,Date()>=retry else {return}
        retry=Date().addingTimeInterval(3)
        guard let list=symbol("MTDeviceCreateList",(@convention(c)()->Unmanaged<CFArray>?).self)?()?.takeRetainedValue(),
              let builtin=symbol("MTDeviceIsBuiltIn",(@convention(c)(Device)->Bool).self),
              let register=symbol("MTRegisterContactFrameCallback",Register.self),
              let unregister=symbol("MTUnregisterContactFrameCallback",Register.self),
              symbol("MTDeviceStop",Stop.self) != nil,
              let start=symbol("MTDeviceStart",(@convention(c)(Device,Int32)->Int32).self),
              let active=symbol("MTDeviceIsRunning",(@convention(c)(Device)->Bool).self)
        else {return}
        let available=(0..<CFArrayGetCount(list)).compactMap{CFArrayGetValueAtIndex(list,$0)}
        guard let d=available.first(where:{builtin($0)}) else {return}
        register(d,receiveFrame)
        _=start(d,0)
        guard active(d) else {unregister(d,receiveFrame);return}
        devices=list
        device=d
        owner=pilot
        running=true
        retry = .distantPast
    }
    fileprivate func deliver(_ id:UInt,_ points:[Int32:CGPoint]) {
        guard let device,UInt(bitPattern:device)==id else {return}
        if owner?.prefs?.isKeyWindow==true {ContactPreview.shared.show(points)}
        owner?.contacts(points)
    }
}

struct TouchState {
    var blocked=false
    var pair=Set<Int32>()
    var anchor:Int32?
    var origin:CGFloat=0
    var pitch:CGFloat=0.09
    var releasing=false
    var swallowUntil:TimeInterval=0
}

extension Pilot {
    func contacts(_ points:[Int32:CGPoint]) {
        guard !paused,on("edgeGesture") else {return}
        if gesturing && !points.isEmpty {
            lastContact=ProcessInfo.processInfo.systemUptime
        }
        if points.isEmpty {
            if gesturing {
                touchState.swallowUntil=ProcessInfo.processInfo.systemUptime+0.45
                finish(true)
            }
            touchState=TouchState(swallowUntil:touchState.swallowUntil)
            return
        }
        if !gesturing {
            guard !touchState.blocked else {return}
            if points.count==1 {touchState.swallowUntil=0;return}
            // Decide once, when the second finger lands. Moving into a corner
            // during ordinary scrolling must never start a switch.
            touchState.blocked=true
            guard !switching,points.count==2,
                  !skipApp("pauseApps",NSWorkspace.shared.frontmostApplication?.localizedName ?? ""),
                  let corner=GestureRange.anchor(points),
                  beginGesture() else {return}
            touchState.pair=Set(points.keys)
            touchState.anchor=corner.key
            touchState.origin=corner.value.y
            touchState.pitch=min(GestureRange.fraction("gesturePitch",9),min(0.82,corner.value.y-0.02)/CGFloat(max(1,items.count-1)))
            return
        }
        guard Set(points.keys).isSubset(of:touchState.pair) else {finish(false);return}
        if points.count==1 {touchState.releasing=true;return}
        guard !touchState.releasing,let id=touchState.anchor,let pos=points[id] else {finish(false);return}
        let travel=max(0,touchState.origin-pos.y)
        let pitch=touchState.pitch
        let next=min(items.count-1,Int(travel/pitch+0.5))
        guard next != index,abs(travel/pitch-CGFloat(index))>0.58 else {return}
        index=next
        renderGesture()
        ScrollFeedback.pulse()
    }
}

import SwiftUI

enum GestureRange {
    static let bounds:[String:ClosedRange<Double>]=[
        "cornerWidth":5...50, "cornerDepth":3...40, "gesturePitch":3...20, "fingerSpan":8...100
    ]
    static func fraction(_ key:String,_ fallback:Double)->CGFloat {
        guard let value=defaults.object(forKey:key) as? Double,
              bounds[key]?.contains(value)==true else {return fallback/100}
        return value/100
    }
    static func anchor(_ points:[Int32:CGPoint])->(key:Int32,value:CGPoint)? {
        guard points.count==2 else {return nil}
        let width=fraction("cornerWidth",24),depth=fraction("cornerDepth",10)
        let span=fraction("fingerSpan",100)
        if span<1 {
            let pair=Array(points.values)
            let dx=pair[0].x-pair[1].x,dy=pair[0].y-pair[1].y
            guard hypot(dx,dy/1.55)<=span+0.000001 else {return nil}
        }
        // Both contacts must start inside the same rectangle. Once armed,
        // keep tracking the original pair as it leaves the activation zone.
        let epsilon:CGFloat=0.000001
        let pair=points.values
        guard pair.allSatisfy({$0.y >= 1-depth-epsilon}),
              pair.allSatisfy({$0.x <= width+epsilon}) ||
              pair.allSatisfy({$0.x >= 1-width-epsilon}) else {return nil}
        return points.max(by:{$0.value.y<$1.value.y})
    }
}

// Keep only the current frame, while the gesture editor is visible.
final class ContactPreview:ObservableObject {
    static let shared=ContactPreview()
    @Published var points=[CGPoint]()
    var visible=false
    private var last:TimeInterval=0
    func show(_ frame:[Int32:CGPoint]) {
        guard visible else {return}
        let now=ProcessInfo.processInfo.systemUptime
        if frame.isEmpty {clear();return}
        guard now-last>1.0/40 else {return}
        last=now
        points=Array(frame.values.prefix(2))
    }
    func clear() {if !points.isEmpty {points=[]}}
}

struct TrackpadDiagram:View {
    @Binding var width:Double
    @Binding var depth:Double
    let step:Double
    let span:Double
    @ObservedObject var preview=ContactPreview.shared
    @Environment(\.colorScheme) var scheme
    private func dot(_ point:CGPoint,_ size:CGSize,_ live:Bool)->some View {
        let diameter:CGFloat = live ? 13 : min(13,size.width*CGFloat(width)/250,size.height*CGFloat(depth)/115)
        return Circle().fill(live ? Color.orange:Color.white)
            .overlay(Circle().stroke(live ? Color.white:Color.accentColor,lineWidth:1.5))
            .frame(width:diameter,height:diameter).shadow(color:.black.opacity(0.24),radius:2,y:1)
            .position(x:point.x*size.width,y:(1-point.y)*size.height)
    }
    var body:some View {
        GeometryReader { geo in
            let size=geo.size
            let w=size.width*CGFloat(width)/100,h=size.height*CGFloat(depth)/100
            let box=RoundedRectangle(cornerRadius:13,style:.continuous)
            ZStack(alignment:.topLeading) {
                box.fill(LinearGradient(colors:scheme == .dark ? [Color(white:0.29),Color(white:0.21)] : [Color(white:0.95),Color(white:0.86)],startPoint:.top,endPoint:.bottom))
                ForEach([false,true],id:\.self) { right in
                    Rectangle().fill(Color.accentColor.opacity(0.37))
                        .overlay(Rectangle().strokeBorder(Color.accentColor,lineWidth:1.5))
                        .frame(width:w,height:h).offset(x:right ? size.width-w:0)
                }
                if preview.points.isEmpty {
                    let center=1-width/200
                    let y=1-depth/200
                    let gap=min(width*0.005,span/110)
                    let x=center+gap/2
                    dot(CGPoint(x:x,y:y),size,false)
                    dot(CGPoint(x:x-gap,y:y),size,false)
                    Path { p in
                        let xx=CGFloat(center)*size.width
                        let top=h/2+11
                        let bottom=top+3*CGFloat(step)*size.height/100
                        p.move(to:CGPoint(x:xx,y:top));p.addLine(to:CGPoint(x:xx,y:bottom))
                        p.addLines([CGPoint(x:xx-4,y:bottom-4),CGPoint(x:xx,y:bottom),CGPoint(x:xx+4,y:bottom-4)])
                    }.stroke(Color.accentColor,style:StrokeStyle(lineWidth:2,lineCap:.round,lineJoin:.round))
                } else {
                    ForEach(preview.points.indices,id:\.self) { i in dot(preview.points[i],size,true) }
                }
                ForEach([false,true],id:\.self) { right in
                    Circle().fill(Color.accentColor).overlay(Circle().stroke(.white,lineWidth:1.5))
                        .frame(width:11,height:11).frame(width:26,height:26).contentShape(Rectangle())
                        .position(x:right ? size.width-w:w,y:h)
                        .gesture(DragGesture(minimumDistance:1,coordinateSpace:.named("pad")).onChanged { drag in
                            let x=Double(drag.location.x/size.width)
                            let y=Double(drag.location.y/size.height)
                            width=min(50,max(5,((right ? 1-x:x)*100).rounded()))
                            depth=min(40,max(3,(y*100).rounded()))
                        })
                }
            }.coordinateSpace(name:"pad").clipShape(box)
                .overlay(box.strokeBorder(.primary.opacity(0.23),lineWidth:1).allowsHitTesting(false))
                .shadow(color:.black.opacity(0.08),radius:3,y:2)
        }.aspectRatio(1.55,contentMode:.fit)
        .onAppear {preview.visible=true}
        .onDisappear {preview.visible=false;preview.clear()}
        .onReceive(NotificationCenter.default.publisher(for:NSWindow.didResignKeyNotification)) {_ in preview.clear()}
    }
}

struct GestureEditor:View {
    @AppStorage("cornerWidth") var width=24.0
    @AppStorage("cornerDepth") var depth=10.0
    @AppStorage("gesturePitch") var step=9.0
    @AppStorage("fingerSpan") var span=100.0
    func control(_ title:String,_ value:Binding<Double>,_ key:String)->some View {
        VStack(spacing:2) {
            HStack {
                Text(title)
                Spacer()
                Text(key=="fingerSpan" && value.wrappedValue==100 ? "∞":"\(Int(value.wrappedValue)) %").monospacedDigit().foregroundStyle(.secondary)
            }.font(.callout)
            Slider(value:Binding(get:{value.wrappedValue},set:{value.wrappedValue=$0.rounded()}),in:GestureRange.bounds[key]!).labelsHidden().accessibilityLabel(title).controlSize(.small)
        }
    }
    var body:some View {
        HStack(alignment:.center,spacing:22) {
            TrackpadDiagram(width:$width,depth:$depth,step:step,span:span).frame(width:247)
            VStack(spacing:8) {
                control(loc("Ширина угла","Corner width","Lățime colț"),$width,"cornerWidth")
                control(loc("Глубина от края","Depth from edge","Adâncime de la margine"),$depth,"cornerDepth")
                control(loc("Шаг между окнами","Window step","Pas între ferestre"),$step,"gesturePitch")
                control(loc("Расстояние между пальцами","Finger spacing limit","Distanța între degete"),$span,"fingerSpan")
            }
        }
        HStack(alignment:.top,spacing:16) {
            Text(loc("Потяните синие точки, чтобы изменить зоны. Шаг измеряется в процентах высоты, расстояние между пальцами — в процентах ширины. ∞ означает без ограничений.","Drag the blue handles to resize. Step uses pad height, finger spacing uses width. ∞ removes the limit.","Trage punctele albastre. Pasul folosește înălțimea, distanța între degete folosește lățimea. ∞ elimină limita.")).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            Spacer()
            Button(loc("Сбросить","Reset","Resetează")) {width=24;depth=10;step=9;span=100}
        }
    }
}
