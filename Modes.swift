import SwiftUI
import Cocoa

func on(_ key:String)->Bool {defaults.bool(forKey:key)}
func loc(_ ru:String,_ en:String,_ ro:String)->String {
    let code = defaults.string(forKey:"language") ?? "en"
    if code == "ru" { return ru }
    if code == "ro" { return ro }
    guard code != "en", let index = DeckLanguages.codes.firstIndex(of:code),
          let row = DeckLanguages.translations[en] else { return en }
    return row[index]
}
func flag(_ key:String)->Binding<Bool> {
    Binding(get:{on(key)},set:{defaults.set($0,forKey:key)})
}
enum ScrollFeedback {
    private static var last = -Double.infinity
    static var pattern:NSHapticFeedbackManager.FeedbackPattern {
        switch defaults.integer(forKey:"hapticStrength") {
        case 1: return .generic
        case 2: return .levelChange
        default: return .alignment
        }
    }
    static func sample() {
        NSHapticFeedbackManager.defaultPerformer.perform(pattern,performanceTime:.now)
    }
    @discardableResult static func tick(_ event:NSEvent, changed:Bool)->Bool {
        guard changed, event.hasPreciseScrollingDeltas, !event.phase.isEmpty,
              event.momentumPhase.isEmpty, !event.phase.contains(.cancelled),
              on("trackpadTicks") else {return false}
        return pulse()
    }
    @discardableResult static func pulse()->Bool {
        guard on("trackpadTicks") else {return false}
        let time=ProcessInfo.processInfo.systemUptime
        guard time-last>=0.045 else {return false}
        last=time
        sample()
        return true
    }
}

struct KeyboardOptions:View {
    @AppStorage("altMode") var alt=false
    @AppStorage("altClassic") var classic=false
    @AppStorage("actions") var actions=false
    var body:some View {
                Toggle(tr("Отдельный переключатель ⌥ Tab"),isOn:$alt)
                Text(loc("Удерживайте ⌥ и нажимайте Tab. Вид этого списка не зависит от ⌘ Tab.","Hold ⌥ and press Tab. This layout is independent of ⌘ Tab.","Ține ⌥ și apasă Tab. Aspectul este independent de ⌘ Tab.")).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true).padding(.leading,20).padding(.top,-7)
                if alt { Picker(tr("Вид ⌥ Tab"),selection:$classic) {
                    Text(tr("Миниатюры")).tag(false);Text("Classic").tag(true)
                }.pickerStyle(.segmented) }
                Toggle(tr("Команды W, Q, M, H и S в переключателе"),isOn:$actions)
                Text(loc("При открытой панели удерживайте модификатор. W закрывает окно, Q завершает приложение, M сворачивает или восстанавливает, H скрывает или показывает. S начинает поиск.","While switching, W closes, Q quits, M minimizes or restores, H hides or shows and S starts search.","În comutator W închide, Q oprește aplicația, M minimizează sau restaurează, H ascunde sau arată, S caută.")).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true).padding(.leading,20).padding(.top,-7)
    }
}
struct SearchOptions:View {
    @AppStorage("fnSearch") var fn=false
    @AppStorage("modal") var modal=false
    @AppStorage("smart") var smart=false
    @AppStorage("learn") var learn=false
    @AppStorage("aliases") var aliases=""
    @AppStorage("typo") var typo=false
    var body:some View {
                Toggle(tr("Поиск через Fn + буквы"),isOn:$fn)
                Text(loc("Удерживайте Fn, наберите часть названия и отпустите для перехода. Esc отменяет.","Hold Fn, type part of a title, then release. Esc cancels.","Ține Fn, scrie o parte din titlu și eliberează. Esc anulează.")).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true).padding(.leading,20).padding(.top,-7)
                Toggle(tr("Поиск через Control + пробел, Enter для выбора"),isOn:$modal)
                Text(loc("Открывает поиск без удержания клавиш. Enter выбирает, Esc отменяет. Возможен конфликт со сменой раскладки.","Search without holding keys. Enter selects, Esc cancels. May conflict with input switching.","Caută fără a ține tastele. Enter selectează, Esc anulează. Poate coincide cu schimbarea limbii.")).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true).padding(.leading,20).padding(.top,-7)
                Toggle(tr("Расширенный поиск в переключателе"),isOn:$smart)
                Text(loc("Ищет по заголовку, инициалам и буквам по порядку. Можно задать сокращения для приложений.","Match titles, initials or letters in order. You can add app aliases.","Caută titluri, inițiale sau litere în ordine. Poți adăuga prescurtări.")).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true).padding(.leading,20).padding(.top,-7)
                Toggle(tr("Допускать одну ошибку"),isOn:$typo)
                Text(loc("В запросе от трёх букв можно ошибиться одной буквой. Точные совпадения будут выше.","From three letters, one extra or wrong letter is allowed. Exact results rank higher.","De la trei litere se permite o eroare. Rezultatele exacte apar primele.")).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true).padding(.leading,20).padding(.top,-7)
                Toggle(tr("Запоминать приложение для запросов до 3 букв"),isOn:$learn)
                Text(loc("После выбора приложение поднимется на первое место при повторе запроса. История хранится на этом Mac.","Repeat a short search to see the last chosen app first. Saved locally.","La repetarea căutării, aplicația aleasă apare prima. Istoricul rămâne pe Mac.")).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true).padding(.leading,20).padding(.top,-7)
                if smart || fn || modal {
                    TextField(loc("Сокращения: f=Finder, s=Safari","Aliases: f=Finder, s=Safari","Prescurtări: f=Finder, s=Safari"),text:$aliases)
                }
    }
}
extension Pilot {
    var useTiles:Bool { modifier == .maskAlternate ? !on("altClassic") : on("tiles") }
    // Only reconcile the affected application. Preserve the order of the open switcher.
    func refreshAfterAction(_ target:Entry) {
        let selected=items.indices.contains(index) ? items[index]:nil
        let app=target.app
        let ax=AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(ax,0.06)
        let windows:[AXUIElement]? = target.isPreferences || app.isTerminated ? nil : read(ax,kAXWindowsAttribute)
        func updated(_ entry:Entry)->Entry? {
            guard entry.app==app else {return entry}
            if app.isTerminated {return nil}
            if entry.isPreferences {
                guard let w=prefs,w.isVisible || w.isMiniaturized else {return nil}
                return Entry(app:app,window:nil,title:entry.title,minimized:w.isMiniaturized)
            }
            guard let w=entry.window else {return entry}
            if let windows,!windows.contains(w) {return nil}
            let value=Entry(app:app,window:w,title:entry.title,minimized:read(w,kAXMinimizedAttribute) ?? entry.minimized)
            return included(value) ? value:nil
        }
        items=items.compactMap(updated)
        unfiltered=unfiltered.compactMap(updated)
        if items.isEmpty && query.isEmpty {finish(false);return}
        index=selected.flatMap{items.firstIndex(where:$0.matches)} ?? max(0,min(index,items.count-1))
        draw()
    }
    func command(_ key:Int64,_ n:Int) {
        guard !preview,items.indices.contains(n) else {return}
        let e=items[n]
        let session=sessionID
        index=n
        actionOnly=true
        draw()
        DispatchQueue.main.async {
            defer {
                self.ticks=0
                for delay in [0.06,0.28,0.75] {
                    DispatchQueue.main.asyncAfter(deadline:.now()+delay) {
                        guard self.sessionID==session,self.switching else {return}
                        self.refreshAfterAction(e)
                    }
                }
            }
            if e.isPreferences {
                if key==13 {self.prefs?.performClose(nil)}
                else if key==46 {self.prefs?.miniaturize(nil)}
                return
            }
            switch key {
            case 12:e.app.terminate()
            case 4: if e.app.isHidden {e.app.unhide()} else {e.app.hide()}
            case 46: if let w=e.window {AXUIElementSetAttributeValue(w,kAXMinimizedAttribute as CFString,((read(w,kAXMinimizedAttribute) as Bool?) ?? e.minimized) ? kCFBooleanFalse:kCFBooleanTrue)}
            case 13: if let w=e.window,let b:AXUIElement=read(w,kAXCloseButtonAttribute) {AXUIElementPerformAction(b,kAXPressAction as CFString)}
            default:break
            }
        }
    }
}
func modeTests(_ p:Pilot) {
    func key(_ k:CGKeyCode,_ f:CGEventFlags)->Bool {
        let e=CGEvent(keyboardEventSource:nil,virtualKey:k,keyDown:true)!
        e.flags=f
        return p.handle(.keyDown,e)
    }
    precondition(!key(48,.maskAlternate))
    defaults.set(true,forKey:"altMode")
    precondition(key(48,.maskAlternate) && p.useTiles)
    precondition(key(53,[]) && !p.switching)
    defaults.removeObject(forKey:"altMode")
    print("PASS: independent Option switcher")
    precondition(Smart.score("gb","Gift Box")==90 && Smart.score("notes","My Notes")==80)
    defaults.set(true,forKey:"modal")
    precondition(key(49,.maskControl) && p.modalSearch && key(53,[]))
    defaults.removeObject(forKey:"modal")
    print("PASS: modal search and ranking")
    defaults.set("Example, Calendar",forKey:"excludeApps")
    defaults.set(true,forKey:"extraRules")
    precondition(skipApp("excludeApps","calendar") && !skipApp("excludeApps","Cal"))
    defaults.removeObject(forKey:"extraRules")
    defaults.set(true,forKey:"customKeys")
    defaults.set(120,forKey:"tabKey")
    precondition(key(120,.maskCommand) && key(53,[]))
    defaults.removeObject(forKey:"customKeys")
    print("PASS: hotkey and exclusion")
    defaults.set(true,forKey:"numbers")
    precondition(key(19,.maskAlternate) && p.index==1)
    precondition(key(20,.maskAlternate) && p.invalidNumber)
    precondition(key(53,[]))
    defaults.removeObject(forKey:"numbers")
    print("PASS: numbering, invalid selection")
    precondition(p.beginGesture())
    p.move(1)
    precondition(p.index==1)
    p.finish(false)
    precondition(!p.gesturing)
    print("PASS: gesture selection and cancel")
    defaults.set(true,forKey:"customSize")
    defaults.set(190,forKey:"tileSize")
    let grid=TileView()
    _=grid.layoutTiles(12,screen:NSScreen.screens[0].visibleFrame,query:"",allowed:true)
    precondition(grid.width<=190 && grid.capacity>0)
    defaults.removeObject(forKey:"customSize")
    print("PASS: tile sizing")
    precondition(ToolsModel.valid("tileSize",260) && !ToolsModel.valid("tileSize",0) && !ToolsModel.valid("updatePath","bad"))
    precondition(dictionary.count>140)
    print("PASS: settings validation and translations")
    defaults.set(true,forKey:"fnSearch")
    let fn=CGEvent(keyboardEventSource:nil,virtualKey:0,keyDown:true)!
    fn.flags = .maskSecondaryFn
    precondition(p.handle(.keyDown,fn) && p.forceSearch && !p.query.isEmpty)
    p.finish(false)
    defaults.removeObject(forKey:"fnSearch")
    precondition(Smart.ranked(p.catalog.entries,"щту").first?.title=="One")
    precondition(!on("altMode") && !on("manual") && !on("actions") && !on("edgeGesture"))
    print("PASS: layout fallback and defaults")
}

enum Smart {
    static func score(_ q:String,_ title:String)->Int {
        if q.isEmpty {return 0}
        let t=title.lowercased()
        if t.hasPrefix(q) {return 100}
        if t.contains(q) {return 80}
        let caps=title.split(whereSeparator:{!$0.isLetter && !$0.isNumber}).compactMap{$0.first}
        if String(caps).lowercased().hasPrefix(q) {return 90}
        func sequence(_ s:String)->Bool {
            var rest=s[...]
            for c in t where rest.first==c {rest.removeFirst()}
            return rest.isEmpty
        }
        if sequence(q) {return 60}
        if q.count>=3 && q.count<24 && on("typo") {
            for i in q.indices {
                var v=q;v.remove(at:i)
                if sequence(v) {return 20}
            }
        }
        return -1
    }
    static func alternateLayout(_ q:String)->String {
        let latin=Array("qwertyuiop[]asdfghjkl;’zxcvbnm,.")
        let russian=Array("йцукенгшщзхъфывапролджэячсмитьбю")
        return String(q.map{ c in
            if let i=latin.firstIndex(of:c) {return russian[i]}
            if let i=russian.firstIndex(of:c) {return latin[i]}
            return c
        })
    }
    static func ranked(_ source:[Entry],_ q:String)->[Entry] {
        let pairs=(defaults.string(forKey:"aliases") ?? "").lowercased().split(separator:",").map{$0.split(separator:"=").map{$0.trimmingCharacters(in:.whitespaces)}}
        let alias=pairs.first{$0.count==2 && $0[0]==q}?.last
        let swap=alternateLayout(q)
        let saved=on("learn") ? defaults.string(forKey:"learn."+q):nil
        let rows:[(Int,Int,Entry)] = source.enumerated().map { i,e -> (Int,Int,Entry) in
            let id=e.app.bundleIdentifier ?? e.name
            let score=max(Self.score(q,e.name),Self.score(q,e.title),Self.score(q,e.name+" "+e.title),Self.score(swap,e.name+" "+e.title))
            let rank:Int = alias == e.name.lowercased() ? 200 : (saved == id && score>=0 ? 150 : score)
            return (rank,i,e)
        }
        return rows.filter{$0.0>=0}.sorted{ $0.0 == $1.0 ? $0.1<$1.1:$0.0>$1.0 }.map{$0.2}
    }
}
extension Pilot {
    func startSearch(_ modal:Bool) -> Bool {
        items=rankedList(catalog.entries.filter(included))
        guard !items.isEmpty else {return false}
        forceSearch=true
        modalSearch=modal
        modifier = modal ? []:.maskSecondaryFn
        index=0
        if modal {draw()}
        return true
    }
}

struct RulesView:View {
    @AppStorage("extraRules") var enabled=false
    @AppStorage("excludeApps") var apps=""
    @AppStorage("excludeTitles") var titles=""
    @AppStorage("pauseApps") var pause=""
    @AppStorage("bottomHidden") var hidden=false
    @AppStorage("bottomMini") var mini=false
    @AppStorage("bottomEmpty") var empty=false
    @AppStorage("visibleOnly") var visible=false
    @AppStorage("noFull") var full=false
    var body:some View {
        Toggle(tr("Дополнительные правила"),isOn:$enabled)
                Text(loc("Скрывайте приложения и отдельные заголовки, приостанавливайте сочетания в играх или переносите окна вниз.","Filter titles and apps, pause shortcuts in games or move items to the bottom.","Filtrează aplicații, suspendă tastele în jocuri sau mută ferestre la sfârșit.")).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true).padding(.leading,20).padding(.top,-7)
        if enabled {
            TextField(tr("Исключить приложения через запятую"),text:$apps)
            TextField(tr("Отключать переключатель в приложениях через запятую"),text:$pause)
            TextField(tr("Исключить заголовки по регулярному выражению"),text:$titles)
            if !titles.isEmpty && (try? NSRegularExpression(pattern:titles)) == nil {Text(tr("Неверное выражение")).foregroundStyle(.orange)}
            Toggle(tr("Только видимые рабочие столы"),isOn:$visible)
            Toggle(tr("Исключить полноэкранные окна"),isOn:$full)
            Toggle(tr("Свёрнутые внизу"),isOn:$mini)
            Toggle(tr("Скрытые внизу"),isOn:$hidden)
            Toggle(tr("Без окон внизу"),isOn:$empty)
        }
    }
}
struct KeyOptions:View {
    @AppStorage("customKeys") var keys=false
    @AppStorage("tabKey") var tab=48
    @AppStorage("localKey") var local=50
    @AppStorage("searchCode") var code=49
    func shortcut(_ label:String,_ b:Binding<Int>)->some View {
        Picker(label,selection:b) {
            ForEach([48,50,49,120,99,118,96,97,98,100],id:\.self) { k in
                Text([48:"Tab",50:"`",49:"Space",120:"F2",99:"F3",118:"F4",96:"F5",97:"F6",98:"F7",100:"F8"][k] ?? "").tag(k)
            }
        }
    }
    var body:some View {
        Toggle(tr("Свои сочетания клавиш"),isOn:$keys)
                Text(loc("Замените Tab, клавишу окна или пробел для поиска. Модификаторы сохраняются.","Change Tab, the app key or search key. Modifiers stay the same.","Schimbă tasta de comutare sau căutare. Modificatorii rămân aceiași.")).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true).padding(.leading,20).padding(.top,-7)
        if keys {
            shortcut(tr("Все окна ⌘ / ⌥"),$tab)
            shortcut(tr("Окна приложения ⌘"),$local)
            shortcut(tr("Поиск Control"),$code)
            if tab==local {Text(tr("Совпадение клавиш. Останутся Tab и `.")).foregroundStyle(.orange)}
        }
    }
}
func skipApp(_ key:String,_ name:String)->Bool {
    on("extraRules") && (defaults.string(forKey:key) ?? "").split(separator:",").contains{$0.trimmingCharacters(in:.whitespaces).lowercased()==name.lowercased()}
}
extension Pilot {
    func rankedList(_ source:[Entry])->[Entry] {
        guard on("extraRules") else {return source}
        var top=[Entry](),tail=[Entry]()
        let spaces=Spaces()
        for e in source {
            if let w=e.window {
                if on("noFull"),(read(w,"AXFullScreen") as Bool?)==true {continue}
                if on("visibleOnly") {
                    let ds=spaces.locations(w)
                    if !ds.isEmpty && !ds.contains(where:{$0.visible}) {continue}
                }
            }
            if (on("bottomMini") && e.minimized) || (on("bottomHidden") && e.app.isHidden) || (on("bottomEmpty") && e.window==nil) {tail.append(e)} else {top.append(e)}
        }
        return top+tail
    }
}

struct GroupOptions:View {
    @AppStorage("manual") var manual=false
    @AppStorage("numbers") var numbers=false
    @AppStorage("groupCount") var count=3
    @AppStorage("numberCommand") var command=false
    var body:some View {
        Toggle(tr("Группы и закрепление в Sidebar"),isOn:$manual)
                Text(loc("Правый клик закрепляет приложение в группе. Перетащите его на другую строку для изменения порядка.","Right-click to pin to a group. Drag onto a row to reorder apps.","Clic dreapta pentru fixare în grup. Trage pe un rând pentru reordonare.")).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true).padding(.leading,20).padding(.top,-7)
        if manual {
            Stepper(loc("Групп","Groups","Grupuri")+": \(count)",value:$count,in:1...9)
        }
        Toggle(tr("Переключать по номеру в Sidebar"),isOn:$numbers)
                Text(loc("Удерживайте ⌥ или ⌘, введите номер, например 12, и отпустите. Перехватывает сочетания с цифрами.","Hold ⌥ or ⌘, type a number and release. Overrides number shortcuts.","Ține ⌥ sau ⌘, scrie numărul și eliberează. Înlocuiește comenzile numerice.")).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true).padding(.leading,20).padding(.top,-7)
        if numbers {
            Picker(tr("Модификатор"),selection:$command) {Text("⌥").tag(false);Text("⌘").tag(true)}.pickerStyle(.segmented)
        }
    }
}
extension Entry {
    var groupKey:String { app.bundleIdentifier ?? name }
    var group:Int {min(max(1,defaults.integer(forKey:"groupCount")),max(1,defaults.integer(forKey:"group."+groupKey)))}
    var pinRank:Int {defaults.stringArray(forKey:"pinned")?.firstIndex(of:groupKey) ?? Int.max}
    func place(_ n:Int,before:String?=nil) {
        defaults.set(n,forKey:"group."+groupKey)
        var pins=defaults.stringArray(forKey:"pinned") ?? []
        pins.removeAll{$0==groupKey}
        if n>0 {pins.insert(groupKey,at:before.flatMap{pins.firstIndex(of:$0)} ?? 0)}
        defaults.set(pins,forKey:"pinned")
        pilot.sidebar.changed=true
    }
}
extension Pilot {
    func ordered()->[Entry] {
        let bars=sidebar.bars
        let bar=bars.first{$0.monitor.frame.contains(NSEvent.mouseLocation)} ?? bars.first
        return bar?.canvas.rows.compactMap{$0.entry} ?? catalog.entries.filter(included)
    }
    func number(_ digit:String)->Bool {
        if digits.isEmpty {
            items=ordered()
            guard !items.isEmpty else {return false}
            modifier=on("numberCommand") ? .maskCommand:.maskAlternate
        }
        if digits.count<4 {digits+=digit}
        index=(Int(digits) ?? 0)-1
        if !items.indices.contains(index) { index=0; invalidNumber=true } else {invalidNumber=false}
        draw()
        return true
    }
}

struct GestureOptions:View {
    @AppStorage("edgeGesture") var active=false
    @AppStorage("gestureSide") var side=false
    @AppStorage("gestureSpaces") var scope=0
    @ObservedObject var trackpad=Trackpad.shared
    var body:some View {
        Toggle(loc("Два пальца от верхнего края трекпада","Two fingers from the top edge","Două degete de la marginea de sus"),isOn:$active)
        GestureEditor()
        Text(loc("Поставьте оба пальца в одну синюю зону. Ведите вниз за её пределы для выбора окна, вверх для возврата. Поднимите оба пальца для перехода. Esc отменяет выбор.","Start with both fingers in the same blue zone. Slide down beyond it to select, or back up to return. Lift both to switch. Esc cancels.","Pune ambele degete în aceeași zonă albastră. Glisează în jos pentru a alege sau în sus pentru a reveni. Ridică ambele degete pentru a comuta. Esc anulează.")).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
        if active {
            if !trackpad.running {
                Text(loc("Нет связи со встроенным трекпадом","Built-in trackpad unavailable","Trackpad integrat indisponibil")).foregroundStyle(.orange)
            }
            Picker(tr("Показывать на"),selection:$side) {
                Text(tr("Панель")).tag(false)
                Text("Sidebar").tag(true)
            }.pickerStyle(.segmented)
            if !side {
                Picker(tr("Окна"),selection:$scope) {
                    Text(tr("Все рабочие столы")).tag(0)
                    Text(tr("Видимые и полноэкранные")).tag(1)
                    Text(tr("Только видимые")).tag(2)
                }
            }
        }
    }
}
extension Pilot {
    func gesture(_ event:CGEvent)->Bool {
        if gesturing {return true}
        guard touchState.swallowUntil>ProcessInfo.processInfo.systemUptime,
              let e=NSEvent(cgEvent:event) else {return false}
        return !e.momentumPhase.isEmpty || e.phase.contains(.ended)
    }
    func beginGesture()->Bool {
        if on("gestureSide") {gestureBar=sidebar.bars.first{$0.monitor.frame.contains(NSEvent.mouseLocation)} ?? sidebar.bars.first}
        if let bar=gestureBar {
            items=bar.canvas.rows.compactMap{$0.entry}
        } else {
            let scope=defaults.integer(forKey:"gestureSpaces")
            // The panel follows focus history. Only Sidebar uses fixed row numbers.
            let spaces = scope == 0 ? nil : Spaces()
            items = catalog.entries.filter { entry in
                guard !entry.app.isTerminated, included(entry) else {return false}
                guard let spaces, let window=entry.window else {return true}
                let desks=spaces.locations(window)
                return desks.isEmpty || desks.contains{$0.visible || (scope==1 && $0.full)}
            }
        }
        guard !items.isEmpty else {gestureBar=nil;return false}
        lastContact=ProcessInfo.processInfo.systemUptime
        gesturing=true
        index=0
        renderGesture()
        return true
    }
    func renderGesture() {
        if let bar=gestureBar,let n=bar.canvas.rows.firstIndex(where:{$0.entry?.matches(items[index])==true}) {
            bar.menuOpen=true
            bar.expanded=true
            bar.suppressed=false
            bar.canvas.hover=n
            let y=bar.canvas.rows.prefix(n).reduce(CGFloat(0)){$0+$1.height}
            bar.canvas.offset=max(0,y-bar.frame.height/2)
            bar.layoutBar()
        } else {redrawSelection()}
    }
}

struct DetailOptions:View {
    let page:Int
    @AppStorage("tileSizing") var sizing=on("customSize")
    @AppStorage("customDelay") var timing=on("customSize")
    @AppStorage("customSideOpacity") var sideAlpha=on("customSize")
    @AppStorage("tileSize") var size=260.0
    @AppStorage("cols") var columns=0
    @AppStorage("sideOpacity") var side=1.0
    @AppStorage("delayMS") var delay=130.0
    @AppStorage("zoomTile") var zoom=false
    var body:some View {
        switch page {
        case 2:
            Toggle(loc("Настроить размер миниатюр","Customize thumbnail size","Personalizează miniaturile"),isOn:$sizing)
            if sizing {
            Slider(value:$size,in:170...420,step:10) {Text(loc("Карточка","Card","Card")+" \(Int(size)) pt")}
            Stepper(loc("Колонки","Columns","Coloane")+": \(columns==0 ? "Auto":String(columns))",value:$columns,in:0...10)
            }
        Toggle(tr("Увеличивать превью выбранного окна"),isOn:$zoom)
                Text(loc("В режиме миниатюр увеличивает снимок выбранного окна. Нужен доступ к записи экрана.","Enlarge the selected thumbnail. Requires screen capture access.","Mărește miniatura selectată. Necesită acces la ecran.")).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true).padding(.leading,20).padding(.top,-7)
        case 9:
            Toggle(tr("Непрозрачность Sidebar"),isOn:$sideAlpha)
            if sideAlpha {
            Slider(value:$side,in:0.5...1) {Text(tr("Непрозрачность Sidebar"))}
            }
        default:
            Toggle(loc("Задать задержку","Custom delay","Întârziere personalizată"),isOn:$timing)
            if timing {
            Slider(value:$delay,in:0...500,step:10) {Text(loc("Задержка","Delay","Întârziere")+" \(Int(delay)) ms")}
            }
        }
    }
}
func customized(_ flag:String)->Bool {
    defaults.object(forKey:flag) as? Bool ?? on("customSize")
}
func detail(_ key:String,_ fallback:Double)->Double {
    let flag = ["tileOpacity":"tileAlpha","delayMS":"customDelay","panelOpacity":"customOpacity","sideOpacity":"customSideOpacity"][key] ?? "tileSizing"
    return customized(flag) ? (defaults.object(forKey:key) as? Double ?? fallback):fallback
}
enum Badges {
    static var values=[String:String]()
    static func refresh() {
        values=[:]
        guard on("badges") || on("tileBadges") || on("sideBadges"),let dock=NSRunningApplication.runningApplications(withBundleIdentifier:"com.apple.dock").first else {return}
        let root=AXUIElementCreateApplication(dock.processIdentifier)
        AXUIElementSetMessagingTimeout(root,0.04)
        for list in read(root,"AXChildren") as [AXUIElement]? ?? [] {
            for item in read(list,"AXChildren") as [AXUIElement]? ?? [] {
                if let title:String=read(item,"AXTitle"),let value:String=read(item,"AXStatusLabel"),!value.isEmpty {values[title]=value}
            }
        }
    }
}
extension Entry {
    var tileBadgeName:String { on("tileBadges") ? name+(Badges.values[name].map{"  • "+$0} ?? ""):name }
    var badgeName:String { on("badges") ? name+(Badges.values[name].map{"  • "+$0} ?? ""):name }
}
