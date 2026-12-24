import Cocoa
import SwiftUI
import ScreenCaptureKit

struct PreviewSettings: View {
    @AppStorage("tiles") var enabled = false
    private func option(_ tiles:Bool)->some View {
        let active=enabled==tiles
        let title=tiles ? tr("Миниатюры") : tr("Список Classic")
        return Button { enabled=tiles } label:{
            VStack(spacing:10) {
                Image(systemName:tiles ? "rectangle.grid.2x2.fill":"list.bullet.rectangle.fill")
                    .font(.system(size:36)).foregroundStyle(active ? Color.accentColor : .secondary)
                HStack {
                    Image(systemName:active ? "checkmark.circle.fill":"circle").foregroundStyle(active ? Color.accentColor : .secondary)
                    Text(title).font(.headline)
                }
            }.frame(maxWidth:.infinity).padding(.vertical,16)
            .background(active ? Color.accentColor.opacity(0.09) : Color.secondary.opacity(0.05),in:RoundedRectangle(cornerRadius:12))
            .overlay(RoundedRectangle(cornerRadius:12).stroke(active ? Color.accentColor:Color.secondary.opacity(0.25),lineWidth:active ? 2:1))
            .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(title).accessibilityAddTraits(active ? .isSelected:[])
    }
    var body: some View {
        HStack(spacing:14) {option(false);option(true)}
        if enabled {
            TimelineView(.periodic(from:.now,by:2)) { _ in
                if CGPreflightScreenCaptureAccess() {
                    Text(tr("Снимки обновляются при открытии панели.")).foregroundStyle(.secondary)
                } else {
                    HStack {
                        Text(tr("Без доступа к записи экрана видны только значки.")).font(.callout)
                        Button(tr("Настроить доступ…")) {
                            if !CGRequestScreenCaptureAccess() {
                                NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!)
                            }
                        }
                    }
                }
            }
        }
    }
}

// One session per invocation, shared across displays. Callbacks never retain a closed session.
final class Snapshots {
    struct Key: Hashable {
        let pid: pid_t
        let id: CGWindowID
    }
    var keys = [AXUIElement:Key]()
    var images = [Key:NSImage]()
    var queue = [Key]()
    var seen = Set<Key>()
    var windows: [Key:SCWindow]?
    var running = 0
    var changed: ()->Void = {}
    let allowed: Bool
    init(allowed:Bool) {
        self.allowed=allowed
        guard allowed else {return}
        SCShareableContent.getExcludingDesktopWindows(true,onScreenWindowsOnly:false) { [weak self] content,_ in
            DispatchQueue.main.async {
                guard let self else {return}
                var map = [Key:SCWindow]()
                for w in content?.windows ?? [] {
                    if let app=w.owningApplication {
                        map[Key(pid:app.processID,id:w.windowID)]=w
                    }
                }
                self.windows=map
                self.pump()
            }
        }
    }
    func request(_ entry:Entry) {
        guard allowed,let ax=entry.window,keys[ax]==nil else {return}
        var id:CGWindowID=0
        guard Spaces.windowID?(ax,&id)==0,id != 0 else {return}
        let key=Key(pid:entry.app.processIdentifier,id:id)
        keys[ax]=key
        if seen.insert(key).inserted {queue.append(key)}
    }
    func pump() {
        guard let windows else {return}
        while running < 3 && !queue.isEmpty {
            let key=queue.removeFirst()
            guard let w=windows[key],w.frame.width>1,w.frame.height>1 else {continue}
            let config=SCStreamConfiguration()
            let factor=min(480/w.frame.width,300/w.frame.height)
            config.width=max(2,Int(w.frame.width*factor))
            config.height=max(2,Int(w.frame.height*factor))
            config.showsCursor=false
            config.ignoreShadowsSingleWindow=true
            running+=1
            SCScreenshotManager.captureImage(contentFilter:SCContentFilter(desktopIndependentWindow:w),configuration:config) { [weak self] image,_ in
                DispatchQueue.main.async {
                    guard let self else {return}
                    self.running-=1
                    if let image {
                        self.images[key]=NSImage(cgImage:image,size:.zero)
                        self.changed()
                    }
                    self.pump()
                }
            }
        }
    }
}

final class TileView: ListView {
    weak var session:Snapshots?
    var entries=[Entry]()
    var selection=0
    var columns=1
    var capacity=1
    var width:CGFloat=240
    var height:CGFloat=180
    var top:CGFloat=12
    var notice=""
    func layoutTiles(_ count:Int,screen:NSRect,query:String,allowed:Bool) -> NSSize {
        let maxW=screen.width*0.9,maxH=screen.height*0.85
        let requested=on("zoomTile") && count<=2 ? max(380,detail("tileSize",260)) : detail("tileSize",260)
        let maxCols=max(1,Int((maxW-24)/(requested*0.87)))
        columns=min(maxCols,max(1,Int(ceil(sqrt(Double(count)*1.2)))))
        if customized("tileSizing") && defaults.integer(forKey:"cols")>0 {columns=max(1,min(count,defaults.integer(forKey:"cols"),Int((maxW-24)/155)))}
        width=min(requested,floor((maxW-24)/CGFloat(columns)))
        height=min(round(requested*0.708),maxH-70)
        let rows=min(max(1,Int((maxH-64)/height)),(count+columns-1)/columns)
        capacity=max(1,rows*columns)
        var parts=[String]()
        if !query.isEmpty {parts.append(tr("Поиск   ")+query)}
        if count==0 {parts.append(tr("Нет совпадений"))}
        else if !allowed {parts.append(tr("Для превью разрешите запись экрана"))}
        if count>capacity {parts.append("\(selection/capacity+1) / \((count+capacity-1)/capacity)")}
        notice=parts.joined(separator:"   ·   ")
        top=notice.isEmpty ? 12:42
        return NSSize(width:max(min(400,maxW),width*CGFloat(columns)+24),height:top+height*CGFloat(rows)+12)
    }
    func tile(_ i:Int)->NSRect {
        let n=i-start
        let row=n/columns
        let length=min(columns,entries.count-start-row*columns)
        return NSRect(x:(bounds.width-width*CGFloat(length))/2+CGFloat(n%columns)*width,y:top+CGFloat(row)*height,width:width,height:height).insetBy(dx:4,dy:4)
    }
    override func point(_ e:NSEvent,click:Bool) {
        let p=convert(e.locationInWindow,from:nil)
        for i in start..<min(entries.count,start+capacity) where tile(i).contains(p) {
            let r=tile(i)
            if click && on("tileButtons") && p.y<r.minY+32 && p.x>r.maxX-52 {pilot.command(p.x>r.maxX-26 ? 13:46,i);return}
            choose(i,click);return}
    }
    override func draw(_ dirtyRect:NSRect) {
        let para=NSMutableParagraphStyle()
        para.lineBreakMode = .byTruncatingTail
        func label(_ text:String,_ rect:NSRect,_ font:NSFont,_ color:NSColor) {
            (text as NSString).draw(in:rect,withAttributes:[.font:font,.foregroundColor:color,.paragraphStyle:para])
        }
        label(notice,NSRect(x:20,y:15,width:bounds.width-40,height:20),.systemFont(ofSize:13,weight:.medium),PanelInk.detail)
        for i in start..<min(entries.count,start+capacity) {
            guard needsToDraw(tile(i)) else {continue}
            let r=tile(i), e=entries[i], active=i==selection
            (active ? PanelInk.highlight:NSColor.labelColor.withAlphaComponent(0.07)).setFill()
            NSBezierPath(roundedRect:r,xRadius:10,yRadius:10).fill()
            let area=NSRect(x:r.minX+9,y:r.minY+34,width:r.width-18,height:r.height-65)
            let image=e.window.flatMap { session?.keys[$0] }.flatMap {session?.images[$0]}
            if let picture=image ?? e.app.icon {
                var dest=NSRect(x:area.midX-28,y:area.midY-28,width:56,height:56)
                if image != nil {
                    let scale=min(area.width/picture.size.width,area.height/picture.size.height)
                    let w=picture.size.width*scale,h=picture.size.height*scale
                    dest=NSRect(x:area.midX-w/2,y:area.midY-h/2,width:w,height:h)
                }
                picture.draw(in:dest,from:.zero,operation:.sourceOver,fraction:1,respectFlipped:true,hints:nil)
            }
            e.app.icon?.draw(in:NSRect(x:r.minX+10,y:r.minY+6,width:22,height:22),from:.zero,operation:.sourceOver,fraction:1,respectFlipped:true,hints:nil)
            let color:NSColor=active ? .white:PanelInk.title
            label(e.tileBadgeName,NSRect(x:r.minX+38,y:r.minY+9,width:r.width-(on("tileButtons") ? 126:75),height:18),.systemFont(ofSize:13,weight:.semibold),color)
            if on("tileButtons") {
                label("−",NSRect(x:r.maxX-46,y:r.minY+8,width:20,height:18),.systemFont(ofSize:15),color)
                label("×",NSRect(x:r.maxX-20,y:r.minY+8,width:20,height:18),.systemFont(ofSize:15),color)
            }
            let hint=pilot.digits.isEmpty ? defaults.integer(forKey:"tileHints"):1
            label(hint==0 ? e.hint : hint==1 ? String(i+1):"", NSRect(x:r.maxX-(on("tileButtons") ? 78:28),y:r.minY+9,width:26,height:18),.monospacedSystemFont(ofSize:12,weight:.medium),color)
            label(e.title.isEmpty ? e.name:e.title,NSRect(x:r.minX+10,y:r.maxY-24,width:r.width-20,height:18),.systemFont(ofSize:12),active ? .white:PanelInk.detail)
        }
        if on("zoomTile"),entries.indices.contains(selection),let w=entries[selection].window,let k=session?.keys[w],let image=session?.images[k],bounds.width>520 {
            let area=bounds.insetBy(dx:bounds.width*0.19,dy:bounds.height*0.14)
            let factor=min(area.width/image.size.width,area.height/image.size.height)
            let w=image.size.width*factor,h=image.size.height*factor
            let r=NSRect(x:bounds.midX-w/2,y:bounds.midY-h/2,width:w,height:h)
            NSColor.windowBackgroundColor.setFill()
            NSBezierPath(roundedRect:r.insetBy(dx:-6,dy:-6),xRadius:8,yRadius:8).fill()
            image.draw(in:r,from:.zero,operation:.sourceOver,fraction:1,respectFlipped:true,hints:nil)
        }
    }
}
