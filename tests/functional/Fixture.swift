import Cocoa
let a=NSApplication.shared
a.setActivationPolicy(.regular)
let windows=["Amber","Quartz","Zebra","Linden"].enumerated().map { i,t -> NSWindow in
    let w=NSWindow(contentRect:NSRect(x:200+i*24,y:180+i*35,width:410,height:240),styleMask:[.titled,.closable,.miniaturizable],backing:.buffered,defer:false)
    w.isReleasedWhenClosed=false
    w.title="PilotQA "+t
    w.backgroundColor=[NSColor.orange,.purple,.green,.cyan][i]
    w.makeKeyAndOrderFront(nil)
    return w
}
a.dockTile.badgeLabel="37"
a.run()
