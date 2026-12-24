import Cocoa
func runQA(_ p:Pilot) {
 NSApp.finishLaunching()
 p.ensureKeyboardTap()
 guard let first=p.tap else {print("No test permission");exit(1)}
 CGEvent.tapEnable(tap:first,enable:false)
 precondition(!CGEvent.tapIsEnabled(tap:first))
 p.ensureKeyboardTap()
 precondition(CGEvent.tapIsEnabled(tap:first))
 print("PASS disabled tap")
 CFMachPortInvalidate(first)
 p.ensureKeyboardTap()
 precondition(p.tap != nil && CGEvent.tapIsEnabled(tap:p.tap!))
 CFMachPortInvalidate(p.tap!)
 print("PASS invalid tap")
 let entry=Entry(app:.current,window:nil,title:"Test",minimized:false)
 p.catalog.entries=[entry]
 for mode in 0...2 {
    p.items=[entry]
    p.modalSearch=mode==0
    p.gesturing=mode==1
    p.digits=mode==2 ? "1":""
    let e=CGEvent(keyboardEventSource:nil,virtualKey:48,keyDown:true)!
    e.flags = .maskCommand
    precondition(p.handle(.keyDown,e) && !p.modalSearch && !p.gesturing && p.digits.isEmpty)
    p.finish(false)
 }
 print("PASS Cmd Tab during search, gesture and numbers")
}
