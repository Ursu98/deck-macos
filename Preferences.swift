import SwiftUI
import ApplicationServices

final class Options: ObservableObject {
    static let shared = Options()
    @Published var style = Style.load() {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(style),forKey:"panelStyle") }
    }
    func applyTheme() {
        let theme = UserDefaults.standard.integer(forKey:"theme")
        NSApp.appearance = theme == 0 ? nil : NSAppearance(named:theme == 1 ? .aqua : .darkAqua)
    }
}

private struct DeckSwitch:ToggleStyle {
    func makeBody(configuration:Configuration)->some View {
        HStack(spacing:12) {
            configuration.label.fixedSize(horizontal:false,vertical:true)
            Spacer(minLength:0)
            Toggle(isOn:configuration.$isOn) {configuration.label}.labelsHidden().toggleStyle(.switch)
        }.frame(minHeight:26)
    }
}

struct Preferences: View {
    @Environment(\.colorScheme) private var scheme
    private var light: Bool { scheme == .light }
    private var canvas: Color { light ? Color(red:0.946,green:0.955,blue:0.973) : Color(nsColor:.windowBackgroundColor) }
    private var selection: Color { light ? Color(red:0.12,green:0.34,blue:0.78) : Color.primary.opacity(0.095) }
    private var captionColor: Color { light ? Color(red:0.31,green:0.35,blue:0.42) : .secondary }
    let pilot: Pilot
    @ObservedObject var model = Options.shared
    @AppStorage("preferencesPage") var page = 2
    @AppStorage("theme") var theme = 0
    @AppStorage("display") var display = 0
    @AppStorage("hints") var hints = 0
    @AppStorage("tiles") var tiles=false
    @AppStorage("disableHover") var disableHover = false
    @AppStorage("disableScroll") var disableScroll = false
    @AppStorage("instant") var instant = false
    @AppStorage("skipHidden") var hidden = false
    @AppStorage("skipMinimized") var minimized = false
    @AppStorage("skipEmpty") var empty = false
    @AppStorage("disableLocal") var local = false
    @AppStorage("disableSearch") var disableSearch = false
    @AppStorage("language") var language="ru"
    @AppStorage("trackpadTicks") var ticks=false
    @AppStorage("hapticStrength") var strength=0
    var sections:[(String,String)] { [
        (tr("Общие"),"gearshape"),
        (tr("Список Classic"),"list.bullet.rectangle"),
        ("⌘ Tab","rectangle.grid.2x2"),
        (loc("Клавиатура","Keyboard","Tastatură"),"keyboard"),
        (tr("Правила"),"line.3.horizontal.decrease.circle"),
        (tr("Поиск"),"magnifyingglass"),
        (loc("Боковая панель","Sidebar","Bară laterală"),"sidebar.right"),
        (loc("Мышь и трекпад","Mouse & trackpad","Mouse și trackpad"),"computermouse"),
        (tr("О программе"),"info.circle"),
    ] }
    func heading(_ title:String)->some View {
        Text(title).font(.caption.bold()).foregroundStyle(captionColor).padding(.top,12).padding(.leading,9)
    }
    func slider(_ name:String,_ v:Binding<CGFloat>,_ range:ClosedRange<CGFloat>,_ step:CGFloat = 1) -> some View {
        HStack {
            Text(name).lineLimit(2).minimumScaleFactor(0.85).frame(width:165,alignment:.leading)
            Slider(value:v,in:range,step:step).labelsHidden()
            Text(step < 1 ? "\(Int((v.wrappedValue*100).rounded())) %" : "\(Int(v.wrappedValue)) pt")
                .monospacedDigit().frame(width:62,alignment:.trailing)
        }
    }
    private func badge(_ i:Int)->some View {
        let colors:[Color] = [.gray,.cyan,.blue,.indigo,.orange,.pink,.teal,.purple,.gray]
        return Image(systemName:sections[i].1).font(.system(size:13,weight:.semibold))
            .foregroundStyle(.white).frame(width:23,height:23)
            .background(colors[i].gradient,in:RoundedRectangle(cornerRadius:7))
    }
    private func card<C:View>(@ViewBuilder _ children:()->C)->some View {
        VStack(alignment:.leading,spacing:12) {children()}
            .frame(maxWidth:.infinity,alignment:.leading).padding(14)
            .background(light ? Color.white : Color.primary.opacity(0.045),in:RoundedRectangle(cornerRadius:14))
            .overlay(RoundedRectangle(cornerRadius:14).strokeBorder(Color.primary.opacity(light ? 0.105 : 0.09)))
            .shadow(color:Color.black.opacity(light ? 0.045 : 0),radius:3,y:1)
    }
    var body: some View {
        HStack(spacing:0) {
            VStack(alignment:.leading,spacing:4) {
                ForEach([0,2,6,3,7,5,4,8],id:\.self) { i in
                    if i == 2 {heading(loc("Панели","Panels","Panouri"))}
                    if i == 3 {heading(loc("Поведение","Behavior","Comportament"))}
                    if i == 8 {heading("Deck")}
                    Button {page=i} label:{
                        HStack(spacing:9) {
                            badge(i)
                            Text(sections[i].0).lineLimit(2).minimumScaleFactor(0.85).fontWeight(page==i ? .medium : .regular)
                            Spacer()
                        }.padding(.horizontal,10).frame(height:37)
                        .foregroundStyle(page==i && light ? Color.white : Color.primary)
                        .background(page==i ? selection:.clear,in:RoundedRectangle(cornerRadius:11))
                        .contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel(sections[i].0)
                }
                Spacer()
            }.padding(.horizontal,12).padding(.top,48).frame(width:202).background(light ? Color(red:0.89,green:0.91,blue:0.945):.clear).background(.regularMaterial)
            Divider()
            VStack(spacing:0) {
                HStack(spacing:9) {
                    let i=sections.indices.contains(page) ? page:2
                    badge(i)
                    Text(sections[i].0).font(.system(size:light ? 18 : 15,weight:.semibold))
                    Spacer()
                    if page==6 {
                        Button(tr("Показать Sidebar")) {pilot.showSide()}
                    } else if page != 8 {
                        Button(tr("Предпросмотр панели")) {pilot.demo()}
                    }
                }.frame(height:54).padding(.horizontal,18)
                ScrollView {
                    VStack(alignment:.leading,spacing:13) {content}
                        .frame(maxWidth:.infinity,alignment:.leading).padding(.horizontal,18).padding(.bottom,22)
                }.id("\(page)-\(language)")
            }
        }.toggleStyle(DeckSwitch()).tint(Color.accentColor)
        .frame(width:820,height:640).background(canvas)
        .onChange(of:language) { pilot.refreshLanguage() }
    }

    @ViewBuilder var content:some View {
        switch page {
        case 2:
            card { PreviewSettings() }
            Text(tiles ? tr("Миниатюры") : tr("Список Classic")).font(.headline)
            card {
            if tiles {
                DetailOptions(page:2)
            } else {
                    slider(tr("Высота строки"),$model.style.rowHeight,24...48)
                    slider(tr("Скругление"),$model.style.cornerRadius,0...30)
                    slider(tr("Яркость текста"),$model.style.textOpacity,0.2...1,0.01)
                    slider(tr("Яркость подсказок"),$model.style.hintOpacity,0...1,0.01)
                    slider(tr("Ширина панели"),$model.style.width,340...1400)
                    slider(tr("Положение сверху"),$model.style.screenTopFraction,0...0.5,0.001)
                    slider(tr("Верхний отступ"),$model.style.topPadding,0...60)
                    slider(tr("Нижний отступ"),$model.style.bottomPadding,0...60)
                    Stepper(loc("Максимум строк","Maximum rows","Număr maxim de rânduri")+" — \(model.style.maxRows)",value:$model.style.maxRows,in:1...50)
            }
            }
            card { LayoutControls(tiles:tiles).id(tiles) }
            if !tiles { Button(tr("Сбросить размеры и контраст")) {model.style=Style()} }
        case 7:
            card {GestureOptions()}
            card {
            HStack {
                Toggle(loc("Тактильный отклик трекпада","Trackpad haptics","Feedback haptic pe trackpad"),isOn:$ticks)
                Spacer()
                Button(loc("Проверить","Test","Testează")) {ScrollFeedback.sample()}
            }
            Picker(loc("Сила отклика","Haptic strength","Intensitate"),selection:$strength) {
                Text(loc("Лёгкий","Gentle","Ușor")).tag(0)
                Text(loc("Средний","Medium","Mediu")).tag(1)
                Text(loc("Сильный","Strong","Puternic")).tag(2)
            }.pickerStyle(.segmented)
            Text(loc("Три варианта импульса Force Touch для переключения окон. Нажмите «Проверить», удерживая палец на трекпаде. Ощущение зависит от модели.","Three Force Touch patterns for window switching. Rest a finger on the trackpad and press Test. The feel depends on your model.","Trei tipuri de impuls Force Touch. Apasă Testează cu un deget pe trackpad. Senzația depinde de model.")).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            }
            card {
                    Toggle(tr("Менять выбор при движении указателя"),isOn:$disableHover.inverted)
                    Toggle(tr("Менять выбор при прокрутке"),isOn:$disableScroll.inverted)
            }
        case 3:
            card {
                    Text(tr("⌘ Tab    Все приложения")).font(.headline)
                    Toggle(tr("⌘ `    Окна активного приложения"),isOn:$local.inverted)
                    Toggle(tr("Показывать панель с небольшой задержкой"),isOn:$instant.inverted)
            if !instant { DetailOptions(page:3) }
            }
            card {KeyboardOptions()}
            card {KeyOptions()}
                    Text(tr("Shift + Tab — назад     •     Стрелки — выбор окна\nEsc — отмена     •     ⌘ , — настройки")).lineSpacing(7)
        case 4:
            card {
                    Text(tr("Включать в список")).font(.headline)
                    Toggle(tr("Свёрнутые окна"),isOn:$minimized.inverted)
                    Toggle(tr("Скрытые приложения"),isOn:$hidden.inverted)
                    Toggle(tr("Приложения без окон"),isOn:$empty.inverted)
            Divider()
                    Picker(tr("Показывать на"),selection:$display) {
                        Text(tr("Всех дисплеях")).tag(0); Text(tr("Основном")).tag(1); Text(tr("Активном")).tag(2)
                    }.pickerStyle(.radioGroup)
            }
            card {RulesView()}
        case 5:
            card {
                    Toggle(tr("Искать по буквам при переключении окон"),isOn:$disableSearch.inverted)
                    Text(loc("Удерживайте ⌘ после ⌘ Tab и введите букву, затем часть заголовка.","Hold ⌘ after ⌘ Tab and type an initial followed by part of the title.","Ține apăsat ⌘ după ⌘ Tab și tastează inițiala, apoi o parte din titlu."))
                    Text(tr("Tab и стрелки меняют выбор. Delete стирает букву. Отпустите ⌘ для перехода или нажмите Esc для отмены.")).foregroundStyle(.secondary)
                    if !tiles && hints != 0 { Button(tr("Показывать буквы слева")) { hints = 0 } }
            }
            card {SearchOptions()}
        case 6:
            Text(loc("Показ и поведение","Visibility and behavior","Afișare și comportament")).font(.headline)
            card {SideOptions()}
            Text(tr("Оформление")).font(.headline)
            card {SideOptions(appearance:true)}
            Text(loc("Группы и переключение","Groups and switching","Grupuri și comutare")).font(.headline)
            card {GroupOptions()}
        case 0:
            card {
                    Picker(tr("Тема"),selection:$theme) {
                        Text(tr("Системная")).tag(0); Text(tr("Светлая")).tag(1); Text(tr("Тёмная")).tag(2)
                    }.pickerStyle(.segmented).onChange(of:theme) { Options.shared.applyTheme() }
                    LoginView()
            }
            card {Transfer()}
            card {
                    Text(tr("Управление окнами")).font(.headline)
                    TimelineView(.periodic(from:.now,by:1)) { _ in
                        Label(AXIsProcessTrusted() ? tr("Универсальный доступ разрешён") : tr("Нужен универсальный доступ"),systemImage: AXIsProcessTrusted() ? "checkmark.circle.fill":"exclamationmark.triangle")
                    }
                    Button(tr("Открыть системные настройки…")) { pilot.settings() }
                    Text(tr("Разрешите Deck управлять окнами других приложений. Для предпросмотра панели разрешение не требуется.")).foregroundStyle(.secondary)
            }
        default:
            card {
                VStack(spacing:8) {
                    Image(nsImage:NSApp.applicationIconImage).resizable().frame(width:96,height:96)
                    Text("Deck").font(.title)
                    Text(tr("Версия") + " " + (Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String ?? "1.0.15")).foregroundStyle(.secondary)
                }.frame(maxWidth:.infinity).padding(.vertical,40)
            }
                }
    }
}

struct LayoutControls:View {
    @AppStorage var buttons:Bool
    @AppStorage var badges:Bool
    @AppStorage var hints:Int
    @AppStorage var alpha:Bool
    @AppStorage var opacity:Double
    init(tiles:Bool) {
        _buttons=AppStorage(wrappedValue:false,tiles ? "tileButtons":"buttons")
        _badges=AppStorage(wrappedValue:false,tiles ? "tileBadges":"badges")
        _hints=AppStorage(wrappedValue:0,tiles ? "tileHints":"hints")
        _alpha=AppStorage(wrappedValue:on("customSize"),tiles ? "tileAlpha":"customOpacity")
        _opacity=AppStorage(wrappedValue:1.0,tiles ? "tileOpacity":"panelOpacity")
    }
    var body:some View {
        Picker(loc("Подсказки","Hints","Indicii"),selection:$hints) {
            Text(tr("Первая буква")).tag(0)
            Text(tr("Номер окна")).tag(1)
            Text(tr("Ничего")).tag(2)
        }.pickerStyle(.segmented)
        Toggle(tr("Непрозрачность панели"),isOn:$alpha)
        if alpha {
            HStack {
                Slider(value:$opacity,in:0.5...1)
                Text("\(Int((opacity*100).rounded())) %").monospacedDigit()
            }
        }
        Toggle(tr("Кнопки сворачивания и закрытия"),isOn:$buttons)
        Toggle(tr("Значки уведомлений из Dock"),isOn:$badges)
    }
}

extension Binding where Value == Bool {
    var inverted: Binding<Bool> { Binding(get:{ !wrappedValue },set:{ wrappedValue = !$0 }) }
}

extension Pilot: NSWindowDelegate {
    func windowWillClose(_ notification:Notification) {
        catalog.settingsWindow=nil
        catalog.syncPreferences()
        sidebar.changed=true
    }
    func windowDidBecomeKey(_ notification:Notification) {
        catalog.syncPreferences(active:true)
        sidebar.changed=true
    }
    func windowDidMiniaturize(_ notification:Notification) {
        catalog.syncPreferences()
        sidebar.changed=true
    }
    @objc func preferences() {
        finish(false)
        if prefs == nil {
            let w = NSWindow(contentRect:NSRect(x:0,y:0,width:820,height:640),styleMask:[.titled,.closable,.miniaturizable,.fullSizeContentView],backing:.buffered,defer:false)
            switch defaults.integer(forKey:"preferencesPage") {
            case 1: defaults.set(2,forKey:"preferencesPage")
            case 9: defaults.set(6,forKey:"preferencesPage")
            default: break
            }
            w.title = tr("Deck — Настройки")
            w.titlebarAppearsTransparent=true
            w.titleVisibility = .hidden
            w.isMovableByWindowBackground=true
            w.isReleasedWhenClosed = false
            w.hidesOnDeactivate = false
            w.delegate = self
            w.contentView = NSHostingView(rootView:Preferences(pilot:self))
            w.center()
            prefs = w
        }
        catalog.settingsWindow=prefs
        if NSApp.isHidden { NSApp.unhide(nil) }
        if prefs?.isMiniaturized == true { prefs?.deminiaturize(nil) }
        NSApp.activate(ignoringOtherApps:true)
        prefs?.makeKeyAndOrderFront(nil)
        catalog.syncPreferences(active:true)
        sidebar.changed=true
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool {
        preferences()
        return true
    }
}
