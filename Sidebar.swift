import Cocoa
import SwiftUI
import ServiceManagement

let defaults = CommandLine.arguments.contains("--test") ? UserDefaults(suiteName:"org.deckwindow.tests")! : UserDefaults.standard
final class Login: ObservableObject {
    static let shared = Login()
    @Published var enabled = SMAppService.mainApp.status == .enabled
    @Published var message = ""
    func update(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
            message = ""
        } catch { message = error.localizedDescription }
        enabled = SMAppService.mainApp.status == .enabled
        if SMAppService.mainApp.status == .requiresApproval { message = tr("Подтвердите запуск в системных настройках объектов входа.") }
    }
}
struct LoginView: View {
    @ObservedObject var login = Login.shared
    var body: some View {
        Toggle(tr("Запускать Deck при входе в систему"),isOn:Binding(get:{login.enabled},set:login.update))
            .onAppear { login.enabled = SMAppService.mainApp.status == .enabled }
            .onReceive(NotificationCenter.default.publisher(for:NSApplication.didBecomeActiveNotification)) { _ in login.enabled = SMAppService.mainApp.status == .enabled }
        if !login.message.isEmpty { Text(login.message).foregroundStyle(.secondary) }
        Button(tr("Объекты входа macOS…")) { SMAppService.openSystemSettingsLoginItems() }
        Divider()
    }
}

struct SideOptions: View {
    var appearance=false
    @AppStorage("sideBadges") var sideBadges=false
    @AppStorage("sideDisplay") var display = 1
    @AppStorage("sideSpaces") var scope = 0
    @AppStorage("sideLeft") var left = false
    @AppStorage("sideVertical") var vertical = 1
    @AppStorage("sideIdle") var idle = 0
    @AppStorage("sideWidth") var width = 173.0
    @AppStorage("sideFit") var fit = true
    @AppStorage("sideNumbers") var numbers = false
    @AppStorage("sideGroups") var groups = true
    var body: some View {
        VStack(alignment:.leading,spacing:13) {
            if appearance {
            Picker(tr("Край"),selection:$left) { Text(tr("Слева")).tag(true); Text(tr("Справа")).tag(false) }.pickerStyle(.segmented)
            Picker(tr("Положение"),selection:$vertical) {
                Text(tr("Сверху")).tag(0); Text(tr("По центру")).tag(1); Text(tr("Снизу")).tag(2)
            }.pickerStyle(.segmented)
            HStack { Slider(value:$width,in:120...480,step:1) { Text(tr("Ширина при наведении")) }; Text("\(Int(width)) pt").monospacedDigit() }
            Toggle(tr("Показывать номера окон"),isOn:$numbers)
                Toggle(tr("Значки уведомлений из Dock"),isOn:$sideBadges)
                DetailOptions(page:9)
            } else {
            Picker(tr("Окна"),selection:$scope) {
                ForEach(Array([tr("Все рабочие столы"),tr("Видимые и полноэкранные"),tr("Только видимые"),tr("Все столы этого дисплея"),tr("Видимый стол этого дисплея")].enumerated()),id:\.offset) { Text($0.element).tag($0.offset) }
            }
            Picker(tr("Дисплеи"),selection:$display) {
                Text(tr("Все")).tag(0); Text(tr("Основной")).tag(1); Text(tr("Выключено")).tag(2)
            }.pickerStyle(.segmented)
            Picker(tr("Без наведения"),selection:$idle) {
                Text(tr("Скрывать")).tag(0); Text(tr("Только значки")).tag(1)
                Text(tr("Значки и начало заголовка")).tag(2); Text(tr("Оставлять раскрытой")).tag(3)
            }.pickerStyle(.radioGroup)
            Toggle(tr("Группировать окна по рабочим столам"),isOn:$groups)
            Toggle(tr("Подгонять ширину окон под видимую часть Sidebar"),isOn:$fit)
            Text(tr("Смахните к краю для временного скрытия. Верните панель через меню Deck или повторным наведением на край.")).font(.callout).foregroundStyle(.secondary)
            }
        }
    }
}

// The public AX API does not report Space membership. Fall back to window geometry.
struct Desktop {
    let id: UInt64
    let label: String
    let visible: Bool
    let full: Bool
    let display: String
}
struct Spaces {
    static let handle = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight",RTLD_LAZY)
    static func symbol<T>(_ name:String,_ type:T.Type) -> T? {
        guard handle != nil,let p = dlsym(UnsafeMutableRawPointer(bitPattern:-2),name) else { return nil }
        return unsafeBitCast(p,to:type)
    }
    static let connection = symbol("CGSMainConnectionID",(@convention(c)()->UInt32).self)
    static let desktops = symbol("CGSCopyManagedDisplaySpaces",(@convention(c)(UInt32)->Unmanaged<CFArray>?).self)
    static let windowID = symbol("_AXUIElementGetWindow",(@convention(c)(AXUIElement,UnsafeMutablePointer<UInt32>)->Int32).self)
    static let membership = symbol("CGSCopySpacesForWindows",(@convention(c)(UInt32,Int32,CFArray)->Unmanaged<CFArray>?).self)
    var all = [Desktop]()
    init() {
        guard let c=Self.connection?(),let displays=Self.desktops?(c)?.takeRetainedValue() as? [[String:Any]] else {return}
        var n=0
        for display in displays {
            let active = (display["Current Space"] as? [String:Any])?["ManagedSpaceID"] as? UInt64
            for s in display["Spaces"] as? [[String:Any]] ?? [] {
                guard let id=s["ManagedSpaceID"] as? UInt64 else { continue }
                let full = (s["type"] as? Int) == 4
                if !full { n += 1 }
                all.append(Desktop(id:id,label:full ? tr("Полный экран"):loc("Рабочий стол","Desktop","Desktop") + " " + String(n),visible:id==active,full:full,display:display["Display Identifier"] as? String ?? ""))
            }
        }
    }
    func locations(_ w:AXUIElement) -> [Desktop] {
        var id: UInt32 = 0
        guard Self.windowID?(w,&id)==0,let c=Self.connection?(),
              let ids=Self.membership?(c,7,[NSNumber(value:id)] as CFArray)?.takeRetainedValue() as? [UInt64] else {return []}
        return all.filter {ids.contains($0.id)}
    }
}

func axRect(_ w:AXUIElement) -> CGRect? {
    var p=CGPoint.zero,s=CGSize.zero
    guard let a: AXValue=read(w,kAXPositionAttribute),let b: AXValue=read(w,kAXSizeAttribute),
          AXValueGetValue(a,.cgPoint,&p),AXValueGetValue(b,.cgSize,&s) else {return nil}
    return CGRect(origin:p,size:s)
}
func axScreen(_ screen:NSScreen) -> CGRect {
    let f=screen.frame
    return CGRect(x:f.minX,y:(NSScreen.screens.first?.frame.maxY ?? f.maxY)-f.maxY,width:f.width,height:f.height)
}
struct SideRow {
    let text:String
    let entry:Entry?
    let number:Int
    var height:CGFloat {entry == nil ? 33:26}
}

final class Sidebar {
    var bars = [SidePanel]()
    var order = [Entry]()
    var changed = true
    var fitted = [(AXUIElement,CGRect,CGRect)]()
    var lastFit = ""
    func start() {
        defaults.register(defaults:["sideDisplay":1,"sideVertical":1,"sideWidth":173.0,"sideGroups":true,"sideFit":true])
        for name in [UserDefaults.didChangeNotification,NSApplication.didChangeScreenParametersNotification] {
            NotificationCenter.default.addObserver(forName:name,object:nil,queue:.main) { [weak self] _ in self?.changed=true }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName:NSWorkspace.activeSpaceDidChangeNotification,object:nil,queue:.main) { [weak self] _ in self?.changed=true }
    }
    func shutdown() {
        bars.forEach{$0.orderOut(nil)}
        bars=[]
        restore()
        lastFit=""
        changed=true
    }
    func refresh(_ entries:[Entry]) {
        changed=false
        let mode=defaults.integer(forKey:"sideDisplay")
        let screens=Array(NSScreen.screens.prefix(mode==2 ? 0 : mode==1 ? 1 : Int.max))
        if bars.map({$0.monitor}) != screens {
            bars.forEach{$0.orderOut(nil)}
            bars=screens.map(SidePanel.init)
        }
        if screens.isEmpty { restore(); lastFit=""; return }
        let previous=order
        order=entries.sorted { a,b in
            (previous.firstIndex(where:a.matches) ?? Int.max) < (previous.firstIndex(where:b.matches) ?? Int.max)
        }
        let spaces=Spaces()
        let scope=defaults.integer(forKey:"sideSpaces")
        let grouped=defaults.bool(forKey:"sideGroups")
        let needRect=scope>=3 || (idleWidth>1 && on("sideFit"))
        let data=order.map { entry in (entry,entry.window.map(spaces.locations) ?? [],needRect ? entry.window.flatMap(axRect) : nil) }
        let signature="\(screens.map{$0.frame})-\(defaults.bool(forKey:"sideLeft"))-\(idleWidth)-\(defaults.bool(forKey:"sideFit"))"
        if signature != lastFit {restore();lastFit=signature}
        fitted.removeAll { axRect($0.0) == nil }
        for bar in bars {
            let display=axScreen(bar.monitor)
            var groups=[UInt64:[Entry]]()
            for (entry,locations,rect) in data {
                if scope >= 3,let rect,!display.contains(CGPoint(x:rect.midX,y:rect.midY)) { continue }
                let eligible=locations.filter { d in
                    switch scope {
                    case 1: return d.visible || d.full
                    case 2,4: return d.visible
                    default: return true
                    }
                }
                if !locations.isEmpty && eligible.isEmpty {continue}
                let desk=eligible.first(where:{$0.visible}) ?? eligible.first
                let id:UInt64 = !grouped ? 0 : entry.isPreferences ? (spaces.all.first(where:{$0.visible})?.id ?? 0) : entry.window == nil ? UInt64.max : desk?.id ?? 0
                groups[on("manual") ? UInt64(entry.group):id,default:[]].append(entry)
                if let rect,let w=entry.window,desk?.full != true,desk?.visible != false,!entry.minimized,!entry.app.isHidden {
                    fit(w,rect,display)
                }
            }
            var rows=[SideRow](),i=0
            let ids = on("manual") ? (1...9).map{UInt64($0)} : spaces.all.map({$0.id})+[0,UInt64.max]
            for id in ids {
                guard let group=groups[id] else {continue}
                let name=on("manual") ? tr("Группа ")+String(id) : spaces.all.first(where:{$0.id==id})?.label ?? (id==UInt64.max ? tr("Без окон"):tr("Окна"))
                rows.append(SideRow(text:name,entry:nil,number:0))
                for e in (on("manual") ? group.sorted{$0.pinRank<$1.pinRank}:group) {
                    i+=1
                    rows.append(SideRow(text:e.title.isEmpty ? e.name:e.title,entry:e,number:i))
                }
            }
            if rows.isEmpty { rows=[SideRow(text:tr("Нет окон"),entry:nil,number:0)] }
            bar.update(rows)
        }
    }
    func resize(_ w:AXUIElement,_ r:CGRect) {
        var p=r.origin,s=r.size
        if let value=AXValueCreate(.cgSize,&s) {AXUIElementSetAttributeValue(w,kAXSizeAttribute as CFString,value)}
        if let value=AXValueCreate(.cgPoint,&p) {AXUIElementSetAttributeValue(w,kAXPositionAttribute as CFString,value)}
    }
    func restore() {
        for (w,old,new) in fitted where axRect(w)==new { resize(w,old) }
        fitted=[]
    }
    func fit(_ w:AXUIElement,_ r:CGRect,_ d:CGRect) {
        guard defaults.bool(forKey:"sideFit"),idleWidth>1,!fitted.contains(where:{$0.0==w}),
              d.contains(CGPoint(x:r.midX,y:r.midY)),r.width>350,
              (read(w,"AXFullScreen") as Bool?) != true else {return}
        let left=defaults.bool(forKey:"sideLeft")
        let delta=left ? d.minX+idleWidth-r.minX:r.maxX-d.maxX+idleWidth
        guard delta>0,delta<=idleWidth+1,r.width-delta>=320 else {return}
        var new=r
        new.size.width-=delta
        if left {new.origin.x+=delta}
        resize(w,new)
        if let actual=axRect(w) { fitted.append((w,r,actual)) }
    }
}
var expandedWidth:CGFloat { max(120,min(480,defaults.double(forKey:"sideWidth"))) }
var idleWidth:CGFloat {
    switch defaults.integer(forKey:"sideIdle") {
    case 1:return 34
    case 2:return 100
    case 3:return expandedWidth
    default:return 1
    }
}

final class SidePanel:NSPanel {
    let monitor:NSScreen
    let canvas=SideCanvas()
    var expanded=false, suppressed=false, waitingForExit=false
    var menuOpen=false
    var previewUntil=Date.distantPast
    var timer:Timer?
    var globalMove:Any?
    var localMove:Any?
    init(_ screen:NSScreen) {
        monitor=screen
        super.init(contentRect:.zero,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        title="Sidebar"
        isReleasedWhenClosed=false
        hidesOnDeactivate=false
        isOpaque=false
        backgroundColor = .clear
        level = .floating
        collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle,.stationary]
        acceptsMouseMovedEvents=true
        let blur=NSVisualEffectView()
        blur.material = .popover
        blur.state = .active
        blur.wantsLayer=true
        blur.layer?.cornerRadius=7
        blur.layer?.masksToBounds=true
        contentView=blur
        blur.addSubview(canvas)
        canvas.owner=self
        canvas.setAccessibilityElement(true)
        canvas.setAccessibilityRole(.group)
        canvas.setAccessibilityLabel("Sidebar")
        globalMove=NSEvent.addGlobalMonitorForEvents(matching:.mouseMoved) { [weak self] _ in self?.poll() }
        localMove=NSEvent.addLocalMonitorForEvents(matching:.mouseMoved) { [weak self] event in
            self?.poll()
            return event
        }
        // Recover after a display change or preview timeout even without mouse movement.
        let fallback=Timer(timeInterval:0.25,repeats:true) { [weak self] _ in self?.poll() }
        RunLoop.main.add(fallback,forMode:.common)
        timer=fallback
    }
    deinit {
        timer?.invalidate()
        if let globalMove {NSEvent.removeMonitor(globalMove)}
        if let localMove {NSEvent.removeMonitor(localMove)}
    }
    func update(_ rows:[SideRow]) {
        if !menuOpen && canvas.dragging == nil {
            canvas.rows=rows
            layoutBar()
        }
    }
    func layoutBar() {
        let f=monitor.frame,v=monitor.visibleFrame
        let width=suppressed ? 1 : expanded ? expandedWidth:idleWidth
        let height=min(v.height,canvas.total+4)
        let top=defaults.integer(forKey:"sideVertical")
        let y=top==0 ? v.maxY-height : top==2 ? v.minY : min(v.maxY-height,max(v.minY,round((v.maxY+f.minY-height)/2)))
        let x=defaults.bool(forKey:"sideLeft") ? f.minX:f.maxX-width
        let r=NSRect(x:x,y:y,width:width,height:height)
        if frame != r {setFrame(r,display:false)}
        hasShadow=width>1
        ignoresMouseEvents=width<=1
        alphaValue=width<=1 ? 0.01:detail("sideOpacity",1)
        canvas.frame=contentView!.bounds
        canvas.limit()
        canvas.buttons()
        canvas.needsDisplay=true
        if !isVisible {orderFrontRegardless()}
    }
    func poll() {
        guard !menuOpen,canvas.dragging==nil,isVisible,Date() >= previewUntil else {return}
        let point=NSEvent.mouseLocation
        let inside=frame.contains(point)
        if waitingForExit {
            if !frame.insetBy(dx:-8,dy:0).contains(point) {waitingForExit=false}
            return
        }
        if inside != expanded {
            expanded=inside
            if inside {suppressed=false}
            else {canvas.hover=nil}
            layoutBar()
        }
        if inside {canvas.highlight(canvas.convert(convertPoint(fromScreen:point),from:nil))}
    }
    func hideForNow() {
        suppressed=true
        expanded=false
        waitingForExit=true
        layoutBar()
    }
}

final class SideCanvas:NSView {
    weak var owner:SidePanel?
    var rows=[SideRow]()
    var hover:Int?
    var offset:CGFloat=0
    var total:CGFloat {rows.reduce(0){$0+$1.height}}
    override var isFlipped:Bool { true }
    func buttons() {
        let pool=subviews.compactMap{$0 as? SidebarItem}
        var used=0
        defer {for button in pool.dropFirst(used) {button.isHidden=true;button.actionHandler=nil}}
        guard bounds.width>1 else {return}
        var y=2-offset

        for row in rows {
            defer {y+=row.height}
            let rect=NSRect(x:0,y:y,width:bounds.width,height:row.height).intersection(bounds)
            guard !rect.isEmpty else {continue}
            let item:SidebarItem
            if used<pool.count {
                item=pool[used]
                item.frame=rect
                item.isHidden=false
            } else {
                item=SidebarItem(frame:rect)
                addSubview(item)
            }
            used+=1
            item.isBordered=false
            item.title=""
            item.target=item
            item.action = #selector(SidebarItem.activateItem)
            item.setAccessibilityElement(true)
            item.setAccessibilityRole(.button)
            if let entry=row.entry {
                item.setAccessibilityLabel(entry.name==row.text ? entry.name : entry.name+" — "+row.text)
                item.actionHandler={entry.focus()}
            } else {
                item.setAccessibilityLabel(row.text)
                item.actionHandler={pilot.sideSettings()}
            }
        }
    }
    override func acceptsFirstMouse(for event:NSEvent?) -> Bool {true}
    func limit() {offset=max(0,min(offset,total+4-bounds.height))}
    func hit(_ p:NSPoint)->Int? {
        var y=2-offset
        for (i,r) in rows.enumerated() {
            if p.y>=y && p.y<y+r.height {return i}
            y+=r.height
        }
        return nil
    }
    func highlight(_ p:NSPoint) {
        let i=hit(p)
        if hover != i {
            var y=2-offset
            for (j,row) in rows.enumerated() {
                if j==hover || j==i {setNeedsDisplay(NSRect(x:0,y:y,width:bounds.width,height:row.height))}
                y+=row.height
            }
            hover=i
        }
    }
    override func draw(_ dirtyRect:NSRect) {
        let paragraph=NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byTruncatingTail
        func text(_ s:String,_ r:NSRect,_ font:NSFont,_ c:NSColor) {
            (s as NSString).draw(in:r,withAttributes:[.font:font,.foregroundColor:c,.paragraphStyle:paragraph])
        }
        var y=2-offset
        for (i,row) in rows.enumerated() {
            defer {y+=row.height}
            if y+row.height<dirtyRect.minY || y>dirtyRect.maxY {continue}
            guard let e=row.entry else {
                if bounds.width>45 {text(row.text,NSRect(x:7,y:y+9,width:bounds.width-35,height:16),.systemFont(ofSize:11,weight:.semibold),PanelInk.detail)}
                text("☰",NSRect(x:bounds.width-22,y:y+6,width:19,height:21),.systemFont(ofSize:15),PanelInk.detail)
                continue
            }
            let selected=i==hover
            if selected {PanelInk.highlight.setFill();NSRect(x:0,y:y,width:bounds.width,height:26).fill()}
            e.app.icon?.draw(in:NSRect(x:5,y:y+1,width:24,height:24),from:.zero,operation:.sourceOver,fraction:e.minimized || e.app.isHidden ? 0.45:1,respectFlipped:true,hints:nil)
            if on("numbers") || defaults.bool(forKey:"sideNumbers") {
                NSColor.windowBackgroundColor.setFill()
                NSBezierPath(roundedRect:NSRect(x:0,y:y+13,width:15,height:12),xRadius:3,yRadius:3).fill()
                text(String(row.number),NSRect(x:1,y:y+13,width:15,height:12),.systemFont(ofSize:9),.labelColor)
            }
            if bounds.width>45 {text((on("sideBadges") ? (Badges.values[e.name].map{"• "+$0+"  "} ?? ""):"")+row.text,NSRect(x:32,y:y+5,width:bounds.width-39,height:18),.systemFont(ofSize:13),selected ? .white:PanelInk.title)}
        }
    }
    override func swipe(with event:NSEvent) {
        if event.deltaX*(defaults.bool(forKey:"sideLeft") ? 1:-1)>0 {owner?.hideForNow()}
    }
    var swipeDistance:CGFloat=0
    override func scrollWheel(with e:NSEvent) {
        if e.phase.contains(.began) {swipeDistance=0}
        if abs(e.scrollingDeltaX)>abs(e.scrollingDeltaY) {
            swipeDistance+=e.scrollingDeltaX*(defaults.bool(forKey:"sideLeft") ? -1:1)
            if swipeDistance>32 {owner?.hideForNow();swipeDistance=0}
            return
        }
        let before=hit(convert(e.locationInWindow,from:nil))
        let oldOffset=offset
        offset-=e.scrollingDeltaY*(e.hasPreciseScrollingDeltas ? 1:26)
        limit()
        if oldOffset==offset {return}
        buttons()
        highlight(convert(e.locationInWindow,from:nil))
        if let hover, rows[hover].entry != nil {
            ScrollFeedback.tick(e,changed:before != hover)
        }
        needsDisplay=true
    }
    var dragging:Entry?
    override func mouseUp(with e:NSEvent) {
        guard let source=dragging else {return}
        dragging=nil
        if let i=hit(convert(e.locationInWindow,from:nil)),let dest=rows[i].entry {
            if source.matches(dest) {source.focus()}
            else {source.place(dest.group,before:dest.groupKey)}
        }
    }
    override func mouseDown(with e:NSEvent) {
        guard let i=hit(convert(e.locationInWindow,from:nil)) else {return}
        if let entry=rows[i].entry,!e.modifierFlags.contains(.control) {if on("manual") {dragging=entry} else {entry.focus()}}
        else {rightMouseDown(with:e)}
    }
    override func rightMouseDown(with e:NSEvent) {
        let menu=NSMenu()
        func add(_ title:String,_ action:@escaping ()->Void) {
            let item=NSMenuItem(title:title,action:#selector(run(_:)),keyEquivalent:"")
            item.representedObject=action
            item.target=self
            menu.addItem(item)
        }
        if let i=hit(convert(e.locationInWindow,from:nil)),let entry=rows[i].entry {
            if on("manual") {
                for n in 1...max(1,min(9,defaults.integer(forKey:"groupCount"))) { add(tr("Закрепить в группе ")+String(n)) {entry.place(n)} }
                add(tr("Открепить")) {entry.place(0)}
            }
            if entry.isPreferences {
                add(tr("Закрыть настройки")) {pilot.prefs?.performClose(nil)}
            } else if let w=entry.window {
                add(entry.minimized ? tr("Развернуть окно"):tr("Свернуть окно")) {
                    AXUIElementSetAttributeValue(w,kAXMinimizedAttribute as CFString,entry.minimized ? kCFBooleanFalse:kCFBooleanTrue)
                }
                if let button:AXUIElement=read(w,kAXCloseButtonAttribute) {
                    add(tr("Закрыть окно")) { AXUIElementPerformAction(button,kAXPressAction as CFString) }
                }
            }
            if !entry.isPreferences {
            add(entry.app.isHidden ? tr("Показать приложение"):tr("Скрыть приложение")) { if entry.app.isHidden {entry.app.unhide()} else {entry.app.hide()} }
            add(tr("Завершить ")+entry.name) {entry.app.terminate()}
            }
            menu.addItem(.separator())
        }
        add(tr("Временно скрыть")) { [weak self] in self?.owner?.hideForNow() }
        add(tr("Настройки Sidebar…")) {pilot.sideSettings()}
        owner?.menuOpen=true
        NSMenu.popUpContextMenu(menu,with:e,for:self)
        owner?.menuOpen=false
    }
    @objc func run(_ item:NSMenuItem) { (item.representedObject as? ()->Void)?() }
}

extension Pilot {
    @objc func sideSettings() {
        defaults.set(6,forKey:"preferencesPage")
        preferences()
    }
    @objc func showSide() {
        if defaults.integer(forKey:"sideDisplay")==2 {defaults.set(1,forKey:"sideDisplay")}
        sidebar.changed=true
        tick()
        for bar in sidebar.bars {
            bar.suppressed=false
            bar.waitingForExit=false
            bar.expanded=true
            bar.previewUntil=Date().addingTimeInterval(3)
            bar.layoutBar()
        }
    }
    func applicationWillTerminate(_ notification:Notification) {Trackpad.shared.sync(self,enabled:false);sidebar.shutdown()}
}

final class SidebarItem: NSButton {
    var actionHandler: (() -> Void)?
    override func hitTest(_ p:NSPoint) -> NSView? {nil}
    override func draw(_ rect:NSRect) {}
    @objc func activateItem() { actionHandler?() }
}
