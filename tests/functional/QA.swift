import Cocoa
func spin(_ sec:Double){let until=Date().addingTimeInterval(sec); while Date()<until {if let e=NSApp.nextEvent(matching:.any,until:until,inMode:.default,dequeue:true){NSApp.sendEvent(e)}}}
func bench(_ p:Pilot){
    let pos=CGEvent(source:nil)!.location
    defer {CGWarpMouseCursorPosition(pos)}
    p.sidebar.start()
    let bar=SidePanel(NSScreen.screens[0])
    bar.update((1...12).map{SideRow(text:"Test",entry:Entry(app:.current,window:nil,title:"Test",minimized:false),number:$0)})
    let high=NSScreen.screens[0].frame.maxY-bar.frame.maxY+12
    var last:Int?, changes=0
    let t=Date()
    for i in 0..<100 {
        let point=CGPoint(x:bar.monitor.frame.maxX-1,y:high+CGFloat(i%12)*26)
        CGEvent(mouseEventSource:nil,mouseType:.mouseMoved,mouseCursorPosition:point,mouseButton:.left)?.post(tap:.cghidEventTap)
        spin(0.016)
        if last != bar.canvas.hover {last=bar.canvas.hover;changes+=1}
    }
    print("Hover transitions",changes,"of 100 in",Date().timeIntervalSince(t))
    bar.orderOut(nil)
}
func runQA(_ p:Pilot) {
    NSApp.finishLaunching()
    defaults.removePersistentDomain(forName:"org.deckwindow.tests")
    defaults.register(defaults:["tabKey":48,"localKey":50,"searchCode":49,"groupCount":3,"sideFit":false])
    let fixture=NSRunningApplication.runningApplications(withBundleIdentifier:"org.deckwindow.QAFixture").first!
    defer {fixture.terminate();p.sidebar.shutdown();defaults.removePersistentDomain(forName:"org.deckwindow.tests")}
    let ax=AXUIElementCreateApplication(fixture.processIdentifier)
    func load()->[Entry] {
        let ws:[AXUIElement]=read(ax,"AXWindows") ?? []
        return ws.compactMap { w in
            let t:String=read(w,"AXTitle") ?? ""
            guard t.hasPrefix("PilotQA ") else {return nil}
            return Entry(app:fixture,window:w,title:t,minimized:read(w,"AXMinimized") ?? false)
        }.sorted{$0.title<$1.title}
    }
    let entries=load()
    guard entries.count==4 else {print("Bad fixture",entries.count);return}
    var failures=0
    func expect(_ ok:Bool,_ name:String) {if !ok {failures+=1}; print(ok ? "PASS":"FAIL",name)}
    @discardableResult func key(_ k:CGKeyCode,_ f:CGEventFlags = .maskCommand)->Bool {
        let e=CGEvent(keyboardEventSource:nil,virtualKey:k,keyDown:true)!
        e.flags=f
        return p.handle(.keyDown,e)
    }
    func releaseKey() {
        let e=CGEvent(keyboardEventSource:nil,virtualKey:55,keyDown:false)!
        e.flags=[]
        _=p.handle(.flagsChanged,e)
        spin(0.3)
    }
    func text(_ s:String,_ f:CGEventFlags = .maskCommand) {
        let codes=[0,11,8,2,14,3,5,4,34,38,40,37,46,45,31,35,12,15,1,17,32,9,13,7,16,6]
        for c in s.utf8 {key(CGKeyCode(codes[Int(c)-97]),f)}
    }
    func focused(_ entry:Entry)->Bool {
        let w:AXUIElement?=read(ax,"AXFocusedWindow")
        return w==entry.window
    }
    func begin(_ mode:String) {
        p.finish(false)
        defaults.removePersistentDomain(forName:"org.deckwindow.tests")
        defaults.set(true,forKey:mode)
        p.catalog.entries=entries
    }
    let panel=ClassicPanel()
    p.panels=[panel]
    panel.list.choose={n,_ in p.index=n}
    panel.list.step={let old=p.index;p.move($0);return p.index != old}
    @discardableResult func scroll(_ units:CGScrollEventUnit,_ delta:Int32,_ momentum:Int64=0)->Bool {
        let e=CGEvent(scrollWheelEvent2Source:nil,units:units,wheelCount:1,wheel1:delta,wheel2:0,wheel3:0)!
        e.flags = .maskCommand
        e.setIntegerValueField(.scrollWheelEventMomentumPhase,value:momentum)
        return p.handle(.scrollWheel,e)
    }
    let pad=CGEvent(scrollWheelEvent2Source:nil,units:.pixel,wheelCount:1,wheel1:24,wheel2:0,wheel3:0)!
    pad.setIntegerValueField(.scrollWheelEventScrollPhase,value:2)
    let input=NSEvent(cgEvent:pad)!
    expect(!ScrollFeedback.tick(input,changed:true),"Haptics off by default")
    expect(ScrollFeedback.pattern == .alignment,"Keep default feedback")
    let patterns:[NSHapticFeedbackManager.FeedbackPattern]=[.alignment,.generic,.levelChange]
    for (i,pattern) in patterns.enumerated() {
        defaults.set(i,forKey:"hapticStrength")
        expect(ScrollFeedback.pattern == pattern && ToolsModel.valid("hapticStrength",i),"Feedback pattern "+String(i))
        ScrollFeedback.sample()
        spin(0.13)
    }
    expect(!ToolsModel.valid("hapticStrength",3),"Reject invalid feedback")
    defaults.set(true,forKey:"trackpadTicks")
    let wheel=CGEvent(scrollWheelEvent2Source:nil,units:.line,wheelCount:1,wheel1:1,wheel2:0,wheel3:0)!
    expect(!ScrollFeedback.tick(NSEvent(cgEvent:wheel)!,changed:true),"No tick for wheel")
    expect(!ScrollFeedback.tick(input,changed:false),"No tick without movement")
    expect(ScrollFeedback.tick(input,changed:true),"Trackpad tick requested")
    expect(!ScrollFeedback.tick(input,changed:true),"Throttle ticks")
    defaults.set(false,forKey:"trackpadTicks")
    defaults.set(true,forKey:"customSize")
    defaults.set(false,forKey:"tileSizing")
    expect(!customized("tileSizing") && customized("customDelay"),"Independent size and legacy delay")
    defaults.removeObject(forKey:"tileSizing")
    defaults.removeObject(forKey:"customSize")
    for tiles in [false,true] {
        p.items=entries
        p.index=0
        if tiles {p.snapshots=Snapshots(allowed:false)}
        p.draw()
        let mode=tiles ? "Tiles" : "Classic"
        expect(scroll(.line,-1) && p.index==1,mode+" wheel")
        scroll(.line,1)
        for _ in 0..<23 {scroll(.pixel,-1)}
        expect(p.index==0,mode+" small deltas")
        scroll(.pixel,-1)
        expect(p.index==1 && (tiles ? panel.tiles.selection==1 : (panel.list.subviews[1] as? SwitchRow)?.selected==true),mode+" accumulated movement")
        scroll(.pixel,-20)
        scroll(.pixel,24)
        expect(p.index==0,mode+" reversal")
        scroll(.pixel,-48,1)
        expect(p.index==0 && panel.isVisible,mode+" ignore momentum")
        defaults.set(true,forKey:"disableScroll")
        expect(!scroll(.line,-1) && p.index==0,mode+" disabled")
        defaults.set(false,forKey:"disableScroll")
        p.finish(false)
    }
    begin("altMode")
    defaults.set(true,forKey:"altClassic")
    key(48,.maskAlternate);spin(0.25)
    let target=p.items[p.index]
    let opened=panel.isVisible
    releaseKey()
    expect(opened && focused(target),"01 Option Tab switches to fixture window")
    begin("fnSearch")
    text("quar",.maskSecondaryFn)
    let match=p.items.count==1
    releaseKey()
    expect(match && focused(entries[2]),"04 Fn Quartz")
    begin("modal")
    key(49,.maskControl);text("lind",[]);key(36,[]);spin(0.3)
    expect(focused(entries[1]),"05 Ctrl Space Linden Enter")
    begin("smart")
    key(48);text("zbr")
    expect(p.items.first?.title=="PilotQA Zebra","06 smart search title")
    begin("typo")
    key(48);text("zexbra")
    expect(p.items.first?.title=="PilotQA Zebra","07 independent typo")
    begin("learn")
    let other=Entry(app:.current,window:nil,title:"PilotQA",minimized:false)
    p.catalog.entries=[other,entries[2]]
    defaults.set(true,forKey:"modal")
    key(49,.maskControl);text("pi",[])
    if let n=p.items.firstIndex(where:{$0.app==fixture}) {p.index=n;key(36,[]);spin(0.25)}
    p.catalog.entries=[other,entries[2]]
    key(49,.maskControl);text("pi",[])
    expect(p.items.first?.app==fixture && p.items.count==2 && ["pi","зш"].contains(p.query) && defaults.string(forKey:"learn."+p.query)==fixture.bundleIdentifier,"08 remembered selection after reordering")
    defaults.set(false,forKey:"modal")
    p.finish(false)
    p.catalog.entries=[other,entries[2]]
    key(48);text("pi")
    expect(p.items.first?.app==fixture && p.items.count==2,"08 remembered in Classic with smart and modal disabled")
    begin("customKeys")
    defaults.set(120,forKey:"tabKey")
    let old=key(48)
    key(120);spin(0.25)
    expect(!old && panel.isVisible && p.switching,"09 custom Cmd F2")
    begin("extraRules")
    defaults.set("Quartz|Linden",forKey:"excludeTitles")
    key(48)
    expect(p.items.map{$0.title}.sorted()==["PilotQA Amber","PilotQA Zebra"],"10 regex filter")
    begin("manual")
    p.sidebar.start()
    entries[0].place(3)
    p.sidebar.refresh(entries+[other])
    let bar=p.sidebar.bars[0]
    expect(bar.canvas.rows.contains{$0.text=="Группа 3"} && bar.canvas.rows.last?.entry?.app==fixture,"11 actual Sidebar group")
    var complete=false
    p.catalog.scan {complete=true}
    for _ in 0..<40 where !complete {spin(0.05)}
    expect(complete && p.catalog.entries.filter{$0.app==fixture}.count==4,"Async window scan finds four real windows")
    begin("numbers")
    p.sidebar.refresh(entries)
    let numbered=p.ordered()[1]
    key(19,.maskAlternate);releaseKey()
    expect(focused(numbered),"12 Option 2 matches Sidebar order")
    begin("edgeGesture")
    Trackpad.shared.sync(p,enabled:true)
    expect(Trackpad.shared.running,"Built-in trackpad stream opens")
    Trackpad.shared.sync(p,enabled:false)
    expect(!Trackpad.shared.running,"Trackpad stream stops")
    func fingers(_ x:CGFloat,_ y:CGFloat,_ other:CGPoint?=nil) {
        let second=other ?? CGPoint(x:x<0.5 ? 0.03:0.97,y:y)
        var packet=[UInt32](repeating:0,count:48)
        for n in 0..<2 {
            packet[n*24+4]=UInt32(n+1)
            packet[n*24+5]=4
            packet[n*24+8]=Float(n==0 ? x:second.x).bitPattern
            packet[n*24+9]=Float(n==0 ? y:second.y).bitPattern
        }
        packet.withUnsafeBytes { p.contacts(decodeContacts($0.baseAddress,2)!) }
    }
    defaults.set(12,forKey:"cornerWidth")
    defaults.set(5,forKey:"cornerDepth")
    fingers(0.2,0.97)
    expect(!p.gesturing,"13 narrow zone rejects wide touch")
    p.contacts([:])
    fingers(0.06,0.91)
    expect(!p.gesturing,"13 shallow zone rejects deep touch")
    p.contacts([:])
    for outside in [CGPoint(x:0.121,y:0.98),CGPoint(x:0.04,y:0.949),CGPoint(x:0.96,y:0.98)] {
        fingers(0.1,0.98,outside)
        expect(!p.gesturing,"13 reject second contact outside same zone "+String(describing:outside))
        fingers(0.1,0.98)
        expect(!p.gesturing,"13 cannot arm by sliding into zone")
        p.contacts([:])
    }
    defaults.set(8,forKey:"fingerSpan")
    fingers(0.12,0.98)
    expect(!p.gesturing,"13 finger spacing limit")
    p.contacts([:])
    defaults.set(100,forKey:"fingerSpan")
    defaults.set(18,forKey:"gesturePitch")
    fingers(0.12,0.95)
    expect(p.gesturing,"13 exact activation boundary")
    fingers(0.12,0.87)
    expect(p.index==0,"13 long travel")
    fingers(0.12,0.75)
    expect(p.index==1,"13 single step")
    key(53,[]);p.contacts([:])
    defaults.set(45,forKey:"cornerWidth")
    defaults.set(35,forKey:"cornerDepth")
    defaults.set(4,forKey:"gesturePitch")
    fingers(0.62,0.69)
    fingers(0.62,0.61)
    expect(p.gesturing && p.index==2,"13 enlarged zone and short step")
    key(53,[]);p.contacts([:])
    for (k,r) in GestureRange.bounds {
        expect(ToolsModel.valid(k,r.upperBound) && !ToolsModel.valid(k,r.lowerBound-1),"13 import "+k)
        defaults.removeObject(forKey:k)
    }
    fingers(0.5,0.93)
    fingers(0.95,0.95)
    expect(!p.gesturing && !scroll(.pixel,-35),"13 ordinary scrolling stays in app")
    p.contacts([:])
    fingers(0.95,0.95)
    expect(panel.isVisible && p.gesturing && scroll(.pixel,-35) && p.index==0,"13 right corner opens before scroll")
    fingers(0.95,0.75)
    expect(p.index==2,"13 slide down")
    fingers(0.95,0.85)
    expect(p.index==1,"13 reverse")
    let sidebarOrder=p.ordered().map{$0.title}
    let previous=p.items[0]
    let goal=p.items[p.index]
    p.contacts([1:CGPoint(x:0.95,y:0.85)])
    expect(p.gesturing,"13 first finger release")
    p.contacts([:]);spin(0.3)
    expect(!p.gesturing && focused(goal),"13 both fingers released")
    fingers(0.95,0.95)
    expect(p.index==0 && p.items.first?.matches(goal)==true && p.items.dropFirst().first?.matches(previous)==true,"13 reopen with chosen window first and previous second")
    fingers(0.95,0.85)
    p.contacts([:]);spin(0.3)
    expect(focused(previous),"13 same gesture switches back to previous window")
    p.catalog.track()
    p.sidebar.refresh(p.catalog.entries)
    fingers(0.05,0.95)
    expect(p.items.first?.matches(previous)==true && p.items.dropFirst().first?.matches(goal)==true,"13 other corner uses recent order after refresh")
    fingers(0.05,0.76)
    key(53,[]);p.contacts([:])
    fingers(0.05,0.95)
    expect(p.items.first?.matches(previous)==true,"13 cancel preserves order")
    key(53,[]);p.contacts([:])
    expect(p.ordered().map{$0.title}==sidebarOrder,"13 Sidebar and number order stable")
    defaults.set(true,forKey:"gestureSide")
    fingers(0.05,0.96)
    fingers(0.06,0.77)
    expect(p.gestureBar===bar && bar.menuOpen && p.index==2,"13 left corner Sidebar")
    key(53,[])
    fingers(0.03,0.98)
    expect(!p.gesturing && !bar.menuOpen,"13 Escape blocks restart")
    p.contacts([:])
    fingers(0.05,0.96)
    p.contacts([1:.zero,2:.zero,3:.zero])
    expect(!p.gesturing,"13 extra finger cancels")
    p.contacts([:])
    begin("zoomTile")
    let session=Snapshots(allowed:false)
    let id=Snapshots.Key(pid:fixture.processIdentifier,id:1)
    session.keys[entries[0].window!]=id
    session.images[id]=fixture.icon
    panel.show(entries,0,on:bar.monitor,session:session)
    func pixels()->Data? {
        let v=panel.tiles
        let b=v.bitmapImageRepForCachingDisplay(in:v.bounds)!
        v.cacheDisplay(in:v.bounds,to:b)
        return b.representation(using:.png,properties:[:])
    }
    let zoom=pixels()
    defaults.set(false,forKey:"zoomTile")
    expect(zoom != nil && zoom != pixels(),"14 zoom changes drawn pixels")
    panel.orderOut(nil)
    begin("badges")
    Badges.refresh()
    expect(entries[0].badgeName.contains("37"),"15 Dock badge 37")
    begin("customSize")
    defaults.set(205,forKey:"tileSize")
    defaults.set(2,forKey:"cols")
    defaults.set(0.76,forKey:"panelOpacity")
    defaults.set(0.88,forKey:"tileOpacity")
    defaults.set(280,forKey:"delayMS")
    key(48);spin(0.11)
    let delayed = !panel.isVisible
    spin(0.3)
    panel.show(entries,0,on:bar.monitor,session:session)
    expect(delayed && panel.tiles.width==205 && panel.tiles.columns==2 && abs(panel.alphaValue-0.88)<0.01,"16 size columns delay opacity")
    panel.show(entries,0,on:bar.monitor)
    expect(abs(panel.alphaValue-0.76)<0.01,"Independent Classic opacity")
    begin("buttons")
    func click(_ minimize:Bool) {
        p.items=load()
        p.index=0
        p.draw()
        let v=panel.list
        let pt=v.convert(CGPoint(x:v.bounds.width-(minimize ? 40:12),y:v.inset+10),to:nil)
        v.mouseDown(with:NSEvent.mouseEvent(with:.leftMouseDown,location:pt,modifierFlags:[],timestamp:0,windowNumber:panel.windowNumber,context:nil,eventNumber:1,clickCount:1,pressure:1)!)
        spin(0.5)
    }
    click(true)
    expect(load().first?.minimized==true,"03 mouse minus minimizes")
    expect(panel.isVisible && p.switching && p.items.first?.minimized==true,"Hold after mouse minimize")
    releaseKey()
    expect(!panel.isVisible && load().first?.minimized==true,"Release keeps minimized")
    click(false)
    expect(load().count==3,"03 mouse X closes")
    expect(panel.isVisible && p.items.count==3,"Hold after mouse close")
    begin("actions")
    func act(_ k:CGKeyCode) {
        p.items=load()
        p.index=0
        key(k);spin(0.55)
    }
    act(46);expect(load().first?.minimized==true,"02 M minimize")
    expect(panel.isVisible && p.switching,"Hold after M")
    key(46);spin(0.55);expect(load().first?.minimized==false,"02 M restore")
    act(4);expect(fixture.isHidden,"02 H hide")
    expect(panel.isVisible && p.switching,"Hold after H")
    fixture.unhide();spin(0.4)
    act(1);expect(p.forceSearch,"02 S search")
    p.finish(false)
    act(13);expect(load().count==2,"02 W close")
    expect(panel.isVisible && p.items.count==2,"Hold after W")
    key(13);spin(0.55)
    expect(panel.isVisible && p.items.count==1 && load().count==1,"Second W without another Tab")
    key(48)
    releaseKey()
    expect(!panel.isVisible && !p.switching,"Release closes switcher")
    act(12);expect(fixture.isTerminated,"02 Q quit")
    print("Failures",failures);fflush(stdout);if failures>0 {defaults.removePersistentDomain(forName:"org.deckwindow.tests");exit(1)}
}
