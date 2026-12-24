import Cocoa
func runQA(_ p:Pilot) {
 NSApp.finishLaunching()
 let s=NSScreen.main!, panel=ClassicPanel(), side=SidePanel(s)
 side.timer?.invalidate()
 let entries=NSWorkspace.shared.runningApplications.filter{$0.activationPolicy == .regular}.prefix(5).enumerated().map{Entry(app:$0.element,window:nil,title:"Sample window \($0.offset)",minimized:false)}
 func snap(_ w:NSWindow,_ name:String){
 RunLoop.main.run(until:Date().addingTimeInterval(0.28))
 let task=Process();task.executableURL=URL(fileURLWithPath:"/usr/sbin/screencapture")
 task.arguments=["-x","-o","-l",String(w.windowNumber),name+".png"];try! task.run();task.waitUntilExit()
 }
 for t in ["dark","light","again"] {
 NSApp.appearance=NSAppearance(named:t=="light" ? .aqua:.darkAqua)
 NSAppearance(named:t=="light" ? .darkAqua:.aqua)!.performAsCurrentDrawingAppearance { panel.show(entries,1,on:s,query:"Sample") }
 snap(panel,t)
 panel.show(entries,2,on:s,query:"Sample",session:Snapshots(allowed:false))
 snap(panel,t+"T")
 panel.orderOut(nil)
 side.canvas.rows=entries.enumerated().map{SideRow(text:$0.element.name,entry:$0.element,number:$0.offset+1)}
 side.setFrame(NSRect(x:200,y:300,width:240,height:140),display:true)
 side.canvas.frame=side.contentView!.bounds
 side.orderFrontRegardless();snap(side,t+"S");side.orderOut(nil)
 }
}
