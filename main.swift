import Cocoa
import Carbon.HIToolbox
import ApplicationServices

func read<T>(_ e: AXUIElement, _ key: String) -> T? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(e,key as CFString,&value) == .success else { return nil }
    return value as? T
}

struct Entry {
    let app: NSRunningApplication
    let window: AXUIElement?
    let title: String
    let minimized: Bool
    var name: String { app.localizedName ?? "—" }
    func matches(_ other: Entry) -> Bool {
        app.processIdentifier == other.app.processIdentifier && window == other.window
    }
    private(set) var isPreferences = false
    static func settings(_ window:NSWindow) -> Entry {
        Entry(app:.current, window:nil, title:tr("Настройки"), minimized:window.isMiniaturized, isPreferences:true)
    }
    func focus() {
        if isPreferences { pilot.preferences(); return }
        if app.isHidden { app.unhide() }
        if let window { AXUIElementSetMessagingTimeout(window, 0.12) }
        if let window, minimized {
            AXUIElementSetAttributeValue(window,kAXMinimizedAttribute as CFString,kCFBooleanFalse)
        }
        app.activate(options: [])
        if let window {
            AXUIElementSetAttributeValue(window,kAXMainAttribute as CFString,kCFBooleanTrue)
            AXUIElementPerformAction(window,kAXRaiseAction as CFString)
        } else if let url = app.bundleURL {
            NSWorkspace.shared.openApplication(at:url, configuration:.init())
        }
    }
}

final class Catalog {
    var entries = [Entry]()
    weak var settingsWindow: NSWindow?
    func syncPreferences(active: Bool = false) {
        let old = entries.firstIndex(where: { $0.isPreferences })
        if let old { entries.remove(at:old) }
        guard let w = settingsWindow, w.isVisible || w.isMiniaturized else { return }
        let entry = Entry.settings(w)
        entries.insert(entry,at:active ? 0 : min(old ?? entries.count,entries.count))
    }
    private var scanning=false
    func scan(_ completion:@escaping ()->Void) {
        guard !scanning else {return}
        scanning=true
        let apps=NSWorkspace.shared.runningApplications.filter{$0.activationPolicy == .regular && $0 != .current}
        DispatchQueue.global(qos:.userInitiated).async {
            let result=Self.collect(apps)
            DispatchQueue.main.async {
                self.scanning=false
                guard AXIsProcessTrusted() else {return}
                self.apply(result)
                completion()
            }
        }
    }
    private static func collect(_ apps:[NSRunningApplication])->[Entry] {
        var result = [Entry]()
        for app in apps {
            let ax = AXUIElementCreateApplication(app.processIdentifier)
            AXUIElementSetMessagingTimeout(ax,0.08)
            let windows: [AXUIElement] = read(ax,kAXWindowsAttribute) ?? []
            let before = result.count
            for w in windows {
                let role: String = read(w,kAXSubroleAttribute) ?? ""
                if role == kAXFloatingWindowSubrole || role == "AXDesktop" { continue }
                result.append(Entry(app:app, window:w, title:read(w,kAXTitleAttribute) ?? "",
                                    minimized:read(w,kAXMinimizedAttribute) ?? false))
            }
            if result.count == before && app.bundleIdentifier != "com.apple.finder" {
                result.append(Entry(app:app,window:nil,title:"",minimized:false))
            }
        }
        return result
    }
    private func apply(_ fresh:[Entry]) {
        var result=fresh.filter{!$0.app.isTerminated}
        if let w=settingsWindow, w.isVisible || w.isMiniaturized {
            result.append(Entry.settings(w))
        }
        let previous = entries
        entries = result.sorted { a,b in
            (previous.firstIndex(where:a.matches) ?? Int.max) < (previous.firstIndex(where:b.matches) ?? Int.max)
        }
        track()
    }
    func track() {
        if settingsWindow?.isKeyWindow == true { syncPreferences(active:true); return }
        guard let app = NSWorkspace.shared.frontmostApplication else { return }
        let ax = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(ax,0.05)
        let focused: AXUIElement? = read(ax,kAXFocusedWindowAttribute)
        if let i = entries.firstIndex(where: { $0.app == app && $0.window == focused }), i > 0 {
            let item = entries.remove(at:i)
            entries.insert(item, at:0)
        }
    }
}

struct Style: Codable {
    var width: CGFloat = 681, rowHeight: CGFloat = 26, maxRows = 15
    var topPadding: CGFloat = 14, bottomPadding: CGFloat = 10
    var screenTopFraction: CGFloat = 0.196, cornerRadius: CGFloat = 8
    var textOpacity: CGFloat = 0.847059, hintOpacity: CGFloat = 0.258824
    static func load() -> Style {
        if CommandLine.arguments.contains("--test") {return Style()}
        let url = Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("Classic.json")
        guard let data = defaults.data(forKey:"panelStyle") ?? (try? Data(contentsOf:url)),
              let v = try? JSONDecoder().decode(Style.self,from:data),
              (340...1400).contains(v.width), (24...48).contains(v.rowHeight),
              (1...50).contains(v.maxRows), (0...60).contains(v.topPadding),
              (0...60).contains(v.bottomPadding), (0...0.5).contains(v.screenTopFraction),
              (0...30).contains(v.cornerRadius), (0...1).contains(v.textOpacity),
              (0...1).contains(v.hintOpacity) else { return Style() }
        return v
    }
}

enum PanelInk {
    // Event callbacks can run with a different appearance than the panel.
    // Resolve at paint time, including when the window is reused after a theme change.
    static func text(_ brightness: CGFloat = 1) -> NSColor {
        let alpha = 0.64 + 0.36 * min(1, max(0, brightness))
        return NSColor(name: nil) { appearance in
            let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return NSColor(srgbRed: dark ? 1 : 0.035, green: dark ? 1 : 0.045,
                           blue: dark ? 1 : 0.065, alpha: alpha)
        }
    }
    static let title = text()
    static let detail = text(0.55)
    static let highlight = NSColor(srgbRed:0.055,green:0.33,blue:0.76,alpha:1)
}

final class SwitchRow: NSView {
    var item = 0
    var labels = [(NSTextField, NSColor)]()
    var selected = false {
        didSet {
            guard selected != oldValue else {return}
            layer?.backgroundColor = selected ? PanelInk.highlight.cgColor : nil
            for (label,color) in labels {label.textColor = selected ? .white : color}
        }
    }
}

class ListView: NSView {
    override var isFlipped: Bool { true }
    var choose: (Int,Bool)->Void = {_,_ in}
    var step: (Int)->Bool = {_ in false}
    var start = 0
    var style = Style()
    var inset: CGFloat { style.topPadding }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect:bounds,options:[.activeAlways,.mouseMoved,.inVisibleRect],owner:self))
    }
    func point(_ e:NSEvent, click:Bool) {
        let y = convert(e.locationInWindow,from:nil).y-inset
        if y >= 0 && y < bounds.height-inset-style.bottomPadding { let n=start+Int(y/style.rowHeight)
            let x=convert(e.locationInWindow,from:nil).x
            if click && on("buttons") && x>bounds.width-52 {pilot.command(x>bounds.width-26 ? 13:46,n);return}
            choose(n,click) }
    }
    private var remainder:CGFloat = 0
    private var lastScroll:TimeInterval = 0
    private var scrollOrigin:NSPoint?
    func resetScroll() {
        remainder=0
        scrollOrigin=nil
    }
    override func mouseMoved(with e:NSEvent) {
        if let origin=scrollOrigin {
            let p=NSEvent.mouseLocation
            if hypot(p.x-origin.x,p.y-origin.y)<4 {return}
            scrollOrigin=nil
        }
        if !defaults.bool(forKey:"disableHover") { point(e,click:false) }
    }
    override func mouseDown(with e:NSEvent) { point(e,click:true) }
    override func scrollWheel(with e:NSEvent) {
        guard !defaults.bool(forKey:"disableScroll") else {return}
        guard e.momentumPhase.isEmpty, !e.phase.contains(.cancelled) else {remainder=0;return}
        defer {if e.phase.contains(.ended) {remainder=0}}
        let dy = -e.scrollingDeltaY
        guard dy.isFinite, dy != 0 else {return}
        scrollOrigin=NSEvent.mouseLocation
        guard e.hasPreciseScrollingDeltas else {
            remainder=0
            _ = step(dy>0 ? 1 : -1)
            return
        }
        if e.phase.contains(.began) || e.timestamp-lastScroll>0.2 || dy*remainder<0 {remainder=0}
        lastScroll=e.timestamp
        let stride:CGFloat = 24
        remainder += dy
        let steps=Int(max(-3,min(3,remainder/stride)))
        if steps != 0 {
            remainder.formTruncatingRemainder(dividingBy:stride)
            ScrollFeedback.tick(e,changed:step(steps))
        }
    }
    func render(_ items:[Entry],_ index:Int, selectionOnly:Bool=false) {
        let count = min(items.count, max(1, Int(((bounds.height-inset-style.bottomPadding)/style.rowHeight).rounded())))
        start = max(0,min(start,items.count-count))
        if index < start { start = index }
        if index >= start+count { start = index-count+1 }
        let visible=start..<(start+count)
        var retained=Set<Int>()
        func rowFrame(_ i:Int)->NSRect {
            NSRect(x:0,y:inset+style.rowHeight*CGFloat(i-start),width:bounds.width,height:style.rowHeight)
        }
        for case let row as SwitchRow in subviews {
            guard selectionOnly && visible.contains(row.item) else {row.removeFromSuperview();continue}
            retained.insert(row.item)
            let frame=rowFrame(row.item)
            if row.frame != frame {row.frame=frame}
            row.selected = row.item == index
        }
        for i in visible where !retained.contains(i) {
            let entry = items[i]
            let row = SwitchRow(frame:rowFrame(i))
            row.item=i
            row.wantsLayer=true
            addSubview(row)
            let icon = NSImageView(frame:NSRect(x:204,y:floor((style.rowHeight-24)/2),width:24,height:24))
            icon.image = entry.app.icon
            icon.alphaValue = entry.minimized || entry.app.isHidden ? 0.45:1
            row.addSubview(icon)
            func label(_ s:String,_ x:CGFloat,_ width:CGFloat,_ alignment:NSTextAlignment,_ opacity:CGFloat) {
                let l = NSTextField(labelWithString:s)
                l.font = .systemFont(ofSize:13)
                l.alignment = alignment
                let color=PanelInk.text(opacity)
                row.labels.append((l,color))
                l.textColor=color
                l.lineBreakMode = .byTruncatingTail
                l.frame = NSRect(x:x,y:floor((style.rowHeight-17)/2),width:width,height:17)
                row.addSubview(l)
            }
            if on("buttons") {
                label("−",row.bounds.width-52,26,.center,0.9)
                label("×",row.bounds.width-26,26,.center,0.9)
            }
            let hint = entry.hint
            let hintMode = !pilot.digits.isEmpty ? 1 : defaults.integer(forKey:"hints")
            label(hintMode == 0 ? hint : (hintMode == 1 ? String(i+1) : ""),15,23,.left,style.hintOpacity)
            label(entry.badgeName,46,152,.right,style.textOpacity)
            label(entry.title == entry.name ? "" : entry.title,234,max(1,row.bounds.width-249-(on("buttons") ? 50:0)),.left,style.textOpacity)
            row.selected = i == index
        }
    }
    override func hitTest(_ point:NSPoint)->NSView? { !isHidden && frame.contains(point) ? self : nil }
}

final class ClassicPanel: NSPanel {
    let list = ListView()
    init() {
        super.init(contentRect:.zero,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle]
        acceptsMouseMovedEvents = true
        hidesOnDeactivate = false
        let blur = NSVisualEffectView()
        blur.material = .popover
        blur.state = .active
        blur.wantsLayer = true
        blur.layer?.cornerRadius = 8
        blur.layer?.masksToBounds = true
        contentView = blur
        blur.addSubview(list)
    }
    let tiles = TileView()
    let searchLabel = NSTextField(labelWithString:"")
    func show(_ items:[Entry],_ index:Int,on screen:NSScreen, query:String = "", session:Snapshots? = nil) {
        alphaValue=detail(session == nil ? "panelOpacity":"tileOpacity",1)
        let f = screen.visibleFrame
        if !isVisible { list.style = Options.shared.style; list.resetScroll(); tiles.resetScroll() }
        list.isHidden = session != nil
        tiles.isHidden = session == nil
        if let session {
            contentView?.layer?.cornerRadius=8
            searchLabel.isHidden=true
            if tiles.superview == nil { contentView!.addSubview(tiles) }
            title = "Deck — " + tr("Миниатюры") + " (" + String(session.images.count) + ")"
            tiles.choose=list.choose
            tiles.step=list.step
            tiles.selection=index
            tiles.entries=items
            tiles.session=session
            let size=tiles.layoutTiles(items.count,screen:f,query:query,allowed:session.allowed)
            tiles.start=(index/tiles.capacity)*tiles.capacity
            setFrame(NSRect(x:floor(f.midX-size.width/2),y:floor(f.midY-size.height/2),width:size.width,height:size.height),display:false)
            tiles.frame=contentView!.bounds
            tiles.needsDisplay=true
            for entry in items.dropFirst(tiles.start).prefix(tiles.capacity) {session.request(entry)}
            session.pump()
            orderFrontRegardless()
            return
        }
        title = "Deck — Classic"
        let style = list.style
        contentView?.layer?.cornerRadius = style.cornerRadius
        let w = min(style.width,f.width-24)
        let header: CGFloat = query.isEmpty ? 0 : 38
        let padding = style.topPadding + style.bottomPadding + header
        let limit = max(1,Int((f.height*0.75-padding)/style.rowHeight))
        let h = CGFloat(min(items.count,style.maxRows,limit))*style.rowHeight+padding
        let top = min(f.maxY,screen.frame.maxY-round(screen.frame.height*style.screenTopFraction))
        let origin = NSPoint(x:floor(f.midX-w/2),y:max(f.minY,top-h))
        setFrame(NSRect(origin:origin,size:NSSize(width:w,height:h)),display:false)
        if !isVisible { list.start = 0 }
        list.frame = NSRect(x:0,y:0,width:w,height:h-header)
        if searchLabel.superview == nil { contentView!.addSubview(searchLabel) }
        searchLabel.isHidden = query.isEmpty
        searchLabel.frame = NSRect(x:16,y:h-31,width:w-32,height:21)
        searchLabel.textColor = PanelInk.title
        searchLabel.font = .systemFont(ofSize:14,weight:.medium)
        searchLabel.lineBreakMode = .byTruncatingMiddle
        searchLabel.stringValue = tr("Поиск   ") + query + "     ·     " + (items.isEmpty ? tr("Нет совпадений") : String(items.count))
        if items.isEmpty { list.subviews.forEach { $0.removeFromSuperview() } }
        else { list.render(items,index) }
        orderFrontRegardless()
    }
}

final class Pilot: NSObject, NSApplicationDelegate {
    var prefs: NSWindow?
    let sidebar = Sidebar()
    let catalog = Catalog()
    let status = NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
    var snapshots:Snapshots?
    var panels = [ClassicPanel]()
    var tap: CFMachPort?
    var items = [Entry]()
    var unfiltered = [Entry]()
    var query = ""
    var sessionID=UUID()
    var actionOnly=false
    var switching: Bool { !items.isEmpty || !query.isEmpty }
    var index = 0
    var pending: DispatchWorkItem?
    var preview = false
    var paused = false
    var ticks = 0
    let state = NSMenuItem()
    func makeStatusMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(state)
        func add(_ key:String, _ action:Selector, shortcut:String = "") {
            let item = menu.addItem(withTitle:tr(key),action:action,keyEquivalent:shortcut)
            item.target = self
            item.representedObject = key
        }
        add("Настройки…",#selector(preferences),shortcut:",")
        add("Показать Sidebar",#selector(showSide))
        add("Настройки Sidebar…",#selector(sideSettings))
        add("Показать Classic",#selector(demo))
        add("Универсальный доступ…",#selector(settings))
        add("Приостановить ⌘ Tab",#selector(toggle(_:)))
        menu.addItem(.separator())
        add("Завершить Deck",#selector(quit))
        return menu
    }

    func refreshLanguage() {
        for item in status.menu?.items ?? [] {
            if let key = item.representedObject as? String { item.title = tr(key) }
        }
        prefs?.title = tr("Deck — Настройки")
        catalog.syncPreferences()
        sidebar.changed = true
    }

    func applicationDidFinishLaunching(_ notification:Notification) {
        let preferred = DeckLanguages.preferred(Locale.preferredLanguages)
        defaults.register(defaults:["language": preferred,"groupCount":3,"tabKey":48,"localKey":50,"searchCode":49])
        sidebar.start()
        for (key,old) in [("tileAlpha","customOpacity"),("tileOpacity","panelOpacity"),("tileHints","hints"),("tileButtons","buttons"),("tileBadges","badges"),("sideBadges","badges")] where defaults.object(forKey:key)==nil {
            defaults.set(defaults.object(forKey:old) ?? (old=="panelOpacity" ? 1 : old=="customOpacity" && on("customSize") ? 1:0),forKey:key)
        }

        Options.shared.applyTheme()
        if let url = Bundle.main.url(forResource:"Menu",withExtension:"png"), let image = NSImage(contentsOf:url) {
            image.size = NSSize(width:19,height:19)
            image.isTemplate = true
            status.button?.image = image
            status.button?.setAccessibilityLabel("Deck")
        }
        status.menu = makeStatusMenu()
        tick()
        Timer.scheduledTimer(withTimeInterval:0.25,repeats:true) { _ in self.tick() }
        if CommandLine.arguments.contains("--preview") { demo() }
        else if !AXIsProcessTrusted() || CommandLine.arguments.contains("--settings") { preferences() }
    }
    @objc func settings() {
        NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
    @objc func toggle(_ sender:NSMenuItem) {
        paused.toggle()
        sender.state = paused ? .on:.off
        finish(false)
    }
    @objc func quit() { NSApp.terminate(nil) }
    @objc func demo() {
        finish(false)
        items = catalog.entries.filter(included)
        if catalog.entries.isEmpty {
            items = NSWorkspace.shared.runningApplications.filter{$0.activationPolicy == .regular}.map {
                Entry(app:$0,window:nil,title:"",minimized:false)
            }
        }
        guard !items.isEmpty else { return }
        preview = true
        index = 0
        draw()
        let work = DispatchWorkItem { self.finish(false) }
        pending = work
        DispatchQueue.main.asyncAfter(deadline:.now()+5,execute:work)
    }
    func tick() {
        if gesturing && ProcessInfo.processInfo.systemUptime-lastContact>8 {finish(false)}
        Trackpad.shared.sync(self,enabled:on("edgeGesture") && !paused && AXIsProcessTrusted())
        guard AXIsProcessTrusted() else {
            if !sidebar.bars.isEmpty { sidebar.shutdown() }
            state.title = tr("Deck · Нужен доступ")
            if let tap { CFMachPortInvalidate(tap); self.tap = nil; finish(false) }
            return
        }
        if IsSecureEventInputEnabled() {
            if switching && !gesturing && !preview { finish(false) }
            state.title = loc("Deck · Защищённый ввод macOS","Deck · Secure Input","Deck · Introducere securizată")
        } else {
            ensureKeyboardTap()
            state.title = tap == nil ? tr("Перезапустите Deck") : "Deck · Classic"
        }
        if !switching {
            if ticks % 8 == 0 {
                catalog.scan { [weak self] in
                    guard let self else {return}
                    self.sidebar.changed=true
                    Badges.refresh()
                    if !self.switching { self.sidebar.refresh(self.catalog.entries.filter(self.included)) }
                }
            } else { catalog.track() }
            if sidebar.changed {sidebar.refresh(catalog.entries.filter(included))}
            ticks += 1
        }
    }
    func ensureKeyboardTap() {
        if let port = tap {
            if CFMachPortIsValid(port) && CGEvent.tapIsEnabled(tap:port) { return }
            if switching { finish(false) }
            if CFMachPortIsValid(port) {
                CGEvent.tapEnable(tap:port,enable:true)
                if CGEvent.tapIsEnabled(tap:port) { return }
                CFMachPortInvalidate(port)
            }
            tap = nil
        }
        install()
    }
    func install() {
        let mask = (1 << CGEventType.leftMouseDown.rawValue) | (1 << CGEventType.rightMouseDown.rawValue) | (1 << CGEventType.scrollWheel.rawValue) | (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.flagsChanged.rawValue)
        tap = CGEvent.tapCreate(tap:.cgSessionEventTap,place:.headInsertEventTap,options:.defaultTap,
            eventsOfInterest:CGEventMask(mask), callback:{ _,type,event,ptr in
                let pilot = Unmanaged<Pilot>.fromOpaque(ptr!).takeUnretainedValue()
                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    pilot.finish(false)
                    if !IsSecureEventInputEnabled(), let port = pilot.tap, CFMachPortIsValid(port) { CGEvent.tapEnable(tap:port,enable:true) }
                } else if pilot.handle(type,event) { return nil }
                return Unmanaged.passUnretained(event)
            },userInfo:Unmanaged.passUnretained(self).toOpaque())
        if let tap {
            CFRunLoopAddSource(CFRunLoopGetMain(),CFMachPortCreateRunLoopSource(nil,tap,0),.commonModes)
        }
    }
    func included(_ e:Entry) -> Bool {
        if e.isPreferences { return !e.minimized || !defaults.bool(forKey:"skipMinimized") }
        if skipApp("excludeApps",e.name) {return false}
        if on("extraRules"),let pattern=defaults.string(forKey:"excludeTitles"),!pattern.isEmpty,
            e.title.range(of:pattern,options:[.regularExpression,.caseInsensitive]) != nil {return false}
        let d = defaults
        return !(e.minimized && d.bool(forKey:"skipMinimized") ||
                 e.app.isHidden && d.bool(forKey:"skipHidden") ||
                 e.window == nil && d.bool(forKey:"skipEmpty"))
    }
    var modifier:CGEventFlags = .maskCommand
    var modalSearch=false
    var gesturing=false
    var touchState=TouchState()
    var lastContact:TimeInterval=0
    weak var gestureBar:SidePanel?
    var digits=""
    var invalidNumber=false
    var forceSearch=false
    var suppressedKey:Int64?
    var sameApp = false
    func handle(_ type:CGEventType,_ event:CGEvent)->Bool {
        if type == .scrollWheel {
            guard switching, !preview, !paused, !gesturing, !defaults.bool(forKey:"disableScroll"),
                  let panel=panels.first(where:{$0.isVisible}), let e=NSEvent(cgEvent:event)
            else {return gesture(event)}
            let view=panel.list.isHidden ? panel.tiles : panel.list
            view.scrollWheel(with:e)
            return true
        }
        if type == .leftMouseDown || type == .rightMouseDown {
            if (modalSearch || gesturing) && !panels.contains(where:{$0.isVisible && $0.frame.contains(NSEvent.mouseLocation)}) {finish(false)}
            return false
        }
        if paused { return false }
        let flags = event.flags
        let cmd = flags.contains(.maskCommand)
        if type == .flagsChanged {
            if !gesturing && !modalSearch && !flags.contains(modifier) && !preview && switching { finish(!actionOnly) }
            return false
        }
        var key = event.getIntegerValueField(.keyboardEventKeycode)
        if suppressedKey==key && event.getIntegerValueField(.keyboardEventAutorepeat) != 0 {return true}
        suppressedKey=nil
        if !switching && on("extraRules") && (cmd || !flags.intersection([.maskControl,.maskAlternate,.maskSecondaryFn]).isEmpty),
           skipApp("pauseApps",NSWorkspace.shared.frontmostApplication?.localizedName ?? "") {return false}
        if on("customKeys") {
            let a=Int64(defaults.integer(forKey:"tabKey")),b=Int64(defaults.integer(forKey:"localKey"))
            if !switching && on("modal") && flags.contains(.maskControl) {
                if key==defaults.integer(forKey:"searchCode") {key=49} else if key==49 {return false}
            } else if a != b && (cmd || flags.contains(.maskAlternate)) {
                if key==a {key=48} else if key==b {key=50} else if !switching && (key==48 || key==50) {return false}
            }
        }
        if key == 53 && switching { finish(false); return true }
        // A keyboard switch takes precedence over a pending trackpad gesture or search.
        if key == 48 && cmd && !flags.contains(.maskAlternate) && !flags.contains(.maskControl)
            && (gesturing || modalSearch || !digits.isEmpty || (switching && modifier != .maskCommand)) {
            finish(false)
        }
        if gesturing {finish(false);return false}
        if on("numbers") && (!switching || !digits.isEmpty) && flags.intersection([.maskCommand,.maskAlternate,.maskControl,.maskShift]) == (on("numberCommand") ? .maskCommand:.maskAlternate),
           let digit=[18:"1",19:"2",20:"3",21:"4",23:"5",22:"6",26:"7",28:"8",25:"9",29:"0"][Int(key)] {return number(digit)}
        if !digits.isEmpty {finish(false);return false}
        if !switching && !preview {
            if key==49 && on("modal") && flags.intersection([.maskControl,.maskCommand,.maskAlternate]) == .maskControl {return startSearch(true)}
            if on("fnSearch") && flags.contains(.maskSecondaryFn) && !cmd && flags.intersection([.maskAlternate,.maskControl]).isEmpty,
               NSEvent(cgEvent:event)?.charactersIgnoringModifiers?.first?.isLetter == true, startSearch(false) {
                if searchKey(key,event) {return true}
                finish(false); return false
            }
        }
        if modalSearch {
            if cmd || flags.contains(.maskAlternate) {finish(false);return false}
            if key==36 || key==76 {finish(true);return true}
            if key==48 || key==125 || key==126 {move(key==126 || flags.contains(.maskShift) ? -1:1);return true}
            _=searchKey(key,event);return true
        }
        let alt=flags.contains(.maskAlternate)
        if modifier != .maskSecondaryFn { guard !flags.contains(.maskControl),cmd != alt else {return false} }
        if !switching || preview {
            if alt && !(on("altMode") && key==48) {return false}
        } else if !flags.contains(modifier) {return false}
        if key == 43 && (switching || NSApp.isActive) {
            finish(false)
            DispatchQueue.main.async { self.preferences() }
            return true
        }
        if preview { finish(false) }
        let shift = flags.contains(.maskShift)
        if !switching {
            guard key == 48 || key == 50 else { return false }
            modifier=alt ? .maskAlternate:.maskCommand
            sameApp = key == 50
            if sameApp && defaults.bool(forKey:"disableLocal") { return false }
            let front: NSRunningApplication? = prefs?.isKeyWindow == true ? .current : NSWorkspace.shared.frontmostApplication
            items = catalog.entries.filter { included($0) && !$0.app.isTerminated && (!sameApp || $0.app == front) }
            items=rankedList(items)
            guard !items.isEmpty else { return false }
            index = items.first?.app == front ? (shift ? items.count-1 : 1 % items.count) : 0
            let work = DispatchWorkItem { self.draw() }
            pending = work
            DispatchQueue.main.asyncAfter(deadline:.now()+(defaults.bool(forKey:"instant") ? 0 : detail("delayMS",130)/1000),execute:work)
            return true
        }
        if on("actions") && !preview && !forceSearch && query.isEmpty {
            if key==1 {forceSearch=true;draw();return true}
            if [13,12,46,4].contains(key) {if event.getIntegerValueField(.keyboardEventAutorepeat)==0 {suppressedKey=key;command(key,index)};return true}
        }
        if searchKey(key,event) { actionOnly=false; return true }
        if snapshots != nil || useTiles {
            if key==123 || key==124 {move(key==123 ? -1:1);return true}
            if key==125 || key==126 {
                guard !items.isEmpty else {return true}
                if snapshots==nil {draw()}
                actionOnly=false
                let cols=panels.first?.tiles.columns ?? 1
                let column=index%cols
                if key==125 {index = index+cols < items.count ? index+cols : column}
                else {index = index>=cols ? index-cols : column+((items.count-1-column)/cols)*cols}
                redrawSelection()
                return true
            }
        }
        switch key {
        case 48: move(shift ? -1:1)
        case 50: move(sameApp && !shift ? 1:-1)
        case 125,38,45: move(1)
        case 126,40,35: move(-1)
        case 36: finish(true)
        case 13,12,46,4,1,43: NSSound.beep()
        default: return true
        }
        return true
    }
    func move(_ delta:Int) {
        guard !items.isEmpty else { return }
        actionOnly=false
        index = (index + delta % items.count + items.count) % items.count
        redrawSelection()
    }
    func redrawSelection() {
        let active=panels.filter { $0.isVisible }
        guard !active.isEmpty, active.allSatisfy({ panel in
            panel.tiles.isHidden || index / panel.tiles.capacity == panel.tiles.start / panel.tiles.capacity
        }) else {draw();return}
        for panel in active {
            let tiles=panel.tiles
            if tiles.isHidden {
                panel.list.render(items,index,selectionOnly:true)
            } else {
                let old=tiles.selection
                tiles.selection=index
                if on("zoomTile") {tiles.needsDisplay=true}
                else {
                    tiles.setNeedsDisplay(tiles.tile(old))
                    tiles.setNeedsDisplay(tiles.tile(index))
                }
            }
        }
    }
    func draw() {
        guard switching else { return }
        if snapshots == nil && useTiles && !CommandLine.arguments.contains("--test") {
            let session=Snapshots(allowed:CGPreflightScreenCaptureAccess())
            session.changed = { [weak self,weak session] in
                guard let session else {return}
                self?.panels.forEach {
                    $0.title = "Deck — " + tr("Миниатюры") + " (" + String(session.images.count) + ")"
                    $0.tiles.needsDisplay=true
                }
            }
            snapshots=session
        }
        let mode = defaults.integer(forKey:"display")
        let screens = NSScreen.screens
        let active = screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        let targets = mode == 0 ? screens : [mode == 1 ? screens.first : active].compactMap { $0 }
        for panel in panels.dropFirst(targets.count) { panel.orderOut(nil) }
        for (i,screen) in targets.enumerated() {
            if i == panels.count {
                let panel = ClassicPanel()
                panel.list.step = { delta in
                    let limit=max(1,self.items.count-1)
                    let old=self.index
                    self.move(max(-limit,min(limit,delta)))
                    return old != self.index
                }
                panel.list.choose = { n,click in
                    guard !self.gesturing,self.items.indices.contains(n) else { return }
                    if self.index != n { self.index = n; self.redrawSelection() }
                    if click {
                        self.actionOnly=false
                        if self.preview || self.modalSearch || self.gesturing { self.finish(!self.preview) }
                    }
                }
                panels.append(panel)
            }
            panels[i].show(items,index,on:screen,query:!digits.isEmpty ? ("№ "+digits+(invalidNumber ? " — " + tr("Нет совпадений"):"")) : forceSearch && query.isEmpty ? "…" : query,session:snapshots)
        }
    }
    func finish(_ commit:Bool) {
        pending?.cancel()
        pending = nil
        let target = commit && !invalidNumber && items.indices.contains(index) ? items[index]:nil
        if let target,on("learn"),!query.isEmpty,query.count<=3 {
            defaults.set(target.app.bundleIdentifier ?? target.name,forKey:"learn."+query)
        }
        sessionID=UUID();actionOnly=false
        if let bar=gestureBar {
            bar.menuOpen=false
            bar.canvas.hover=nil
            bar.poll()
        }
        gestureBar=nil
        gesturing=false
        digits="";invalidNumber=false
        modalSearch=false
        modifier = .maskCommand
        forceSearch=false
        items = []
        query = ""
        unfiltered = []
        preview = false
        snapshots=nil
        panels.forEach { $0.tiles.entries=[]; $0.orderOut(nil) }
        if let target {
            if let i = catalog.entries.firstIndex(where:target.matches) {
                let selected = catalog.entries.remove(at:i)
                catalog.entries.insert(selected,at:0)
            }
            DispatchQueue.main.async { target.focus() }
        }
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let pilot = Pilot()
if CommandLine.arguments.contains("--sample") {
    let apps = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }
    guard !apps.isEmpty else { exit(1) }
    let entries = apps.prefix(15).enumerated().map {
        Entry(app:$0.element,window:nil,title:loc("Пример окна","Sample window","Exemplu de fereastră") + " " + String($0.offset+1),minimized:false)
    }
    let panel = ClassicPanel()
    panel.show(entries,min(1,entries.count-1),on:NSScreen.screens[0])
    print("Preview:", panel.frame, "AX:", AXIsProcessTrusted())
    RunLoop.main.run(until:Date().addingTimeInterval(2))
    panel.orderOut(nil)
    exit(0)
}
if CommandLine.arguments.contains("--test") {
    let a = NSRunningApplication.current
    pilot.catalog.entries = ["One","Two","Three"].map { Entry(app:a,window:nil,title:$0,minimized:false) }
    func send(_ key: CGKeyCode) {
        let e = CGEvent(keyboardEventSource:nil, virtualKey:key,keyDown:true)!
        e.flags = .maskCommand
        precondition(pilot.handle(.keyDown,e))
    }
    send(48)
    let first = pilot.index
    send(48)
    precondition(pilot.index == (first+1)%3 && !pilot.panels.isEmpty)
    send(50)
    precondition(pilot.index == first)
    send(53)
    precondition(pilot.items.isEmpty && pilot.panels.allSatisfy { !$0.isVisible })
    let panel = pilot.panels[0]
    let screen = NSScreen.screens[0]
    let fixtures = (1...21).map { Entry(app:a,window:nil,title:"Window "+String($0),minimized:false) }
    panel.show([fixtures[0]],0,on:screen)
    precondition(panel.frame.height == 50)
    panel.show(fixtures,20,on:screen)
    precondition(panel.list.start == 6 && panel.frame.height == 414)
    panel.show(fixtures,0,on:screen)
    precondition(panel.list.start == 0 && panel.list.subviews.first?.frame.minY == 14)
    print("Geometry:",panel.frame, "rows:",panel.list.subviews.count)
    panel.orderOut(nil)
    precondition(Search.matches("s",name:"Safari",title:"News",hint:"s"))
    precondition(Search.matches("sgh",name:"Safari",title:"GitHub",hint:"s"))
    precondition(!Search.matches("g",name:"Safari",title:"GitHub",hint:"s"))
    precondition(Search.matches("зм",name:"Заметки",title:"",hint:"з"))
    pilot.items = fixtures
    let letter = CGEvent(keyboardEventSource:nil, virtualKey:0, keyDown:true)!
    letter.flags = .maskCommand
    precondition(pilot.searchKey(0,letter) && !pilot.query.isEmpty)
    precondition(pilot.searchKey(51,letter) && pilot.items.count == 21)
    pilot.finish(false)
    let fallback=Snapshots(allowed:false)
    panel.show(fixtures,20,on:screen,session:fallback)
    precondition(panel.tiles.start<=20 && panel.tiles.start+panel.tiles.capacity>20 && panel.list.isHidden)
    panel.show([],0,on:screen,query:"zzz",session:fallback)
    precondition(panel.tiles.notice.contains(tr("Нет совпадений")))
    panel.show(fixtures,0,on:screen)
    precondition(panel.tiles.isHidden && !panel.list.isHidden)
    panel.orderOut(nil)
    print("PASS: grid, fallback, empty search, classic")
    modeTests(pilot)
    print("PASS: search, Cyrillic, delete")
    print("PASS: cycle, reverse, render, cancel")
    exit(0)
}

app.delegate = pilot
app.run()
