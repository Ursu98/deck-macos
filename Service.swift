import SwiftUI


final class ToolsModel:ObservableObject {
    static let shared=ToolsModel()
    @Published var message=""

    static let keys:Set<String> = ["gestureSpaces","tileAlpha","tileOpacity","tileHints","tileButtons","tileBadges","sideBadges","trackpadTicks","tileSizing","customDelay","customOpacity","customSideOpacity","aliases","actions","altClassic","altMode","badges","bottomEmpty","bottomHidden","bottomMini","buttons","cols","customKeys","customSize","delayMS","disableHover","disableLocal","disableScroll","disableSearch","display","edgeGesture","excludeApps","excludeTitles","extraRules","fnSearch","gestureSide","groupCount","hints","instant","language","learn","localKey","manual","modal","noFull","numberCommand","numbers","panelOpacity","panelStyle","pauseApps","pinned","searchCode","sideDisplay","sideFit","sideGroups","sideIdle","sideLeft","sideNumbers","sideOpacity","sideSpaces","sideVertical","sideWidth","skipEmpty","skipHidden","skipMinimized","smart","tabKey","theme","tileSize","tiles","typo","visibleOnly","zoomTile"]
    static func valid(_ key:String,_ v:Any)->Bool {
        if key=="hapticStrength" {return (0...2).contains(v as? Int ?? -1)}
        if key.hasPrefix("group.") {return (1...9).contains(v as? Int ?? 0)}
        if key=="language" {return ["ru","ro","en"].contains(v as? String ?? "")}
        if let range=GestureRange.bounds[key] {return (v as? NSNumber).map{range.contains($0.doubleValue)} ?? false}
        guard keys.contains(key) else {return false}
        if key=="panelStyle" {
            guard let d=v as? Data,let s=try? JSONDecoder().decode(Style.self,from:d) else {return false}
            return (24...48).contains(s.rowHeight) && (1...50).contains(s.maxRows) && (340...1400).contains(s.width)
        }
        if key=="pinned" {return v is [String]}
        if ["aliases","excludeApps","excludeTitles","pauseApps","language"].contains(key) {return v is String}
        guard let num=v as? NSNumber,num.doubleValue.isFinite else {return false}
        let bounds:[String:ClosedRange<Double>]=["tileOpacity":0.5...1,"tileSize":170...420,"delayMS":0...500,"cols":0...10,"panelOpacity":0.5...1,"sideOpacity":0.5...1,"sideWidth":120...480,"groupCount":1...9]
        return (bounds[key] ?? 0...127).contains(num.doubleValue)
    }
    func transfer(_ write:Bool) {
        let p:NSSavePanel=write ? NSSavePanel():NSOpenPanel()
        p.allowedContentTypes=[.propertyList]
        p.nameFieldStringValue="Deck.plist"
        guard p.runModal() == .OK,let url=p.url else {return}
        do {
            if write {
                let map=defaults.dictionaryRepresentation().filter {Self.valid($0.key,$0.value)}
                try PropertyListSerialization.data(fromPropertyList:map,format:.xml,options:0).write(to:url,options:.atomic)
            } else {
                let data=try Data(contentsOf:url)
                guard data.count<1000000,let map=try PropertyListSerialization.propertyList(from:data,format:nil) as? [String:Any],!map.isEmpty,map.allSatisfy({Self.valid($0.key,$0.value)}) else {throw CocoaError(.fileReadCorruptFile)}
                for (k,v) in map {defaults.set(v,forKey:k)}
                Options.shared.style=Style.load()
                Options.shared.applyTheme()
            }
            message=write ? tr("Настройки сохранены"):tr("Настройки импортированы")
        } catch {message=error.localizedDescription}
    }
}
struct Transfer:View {
    @ObservedObject var tools=ToolsModel.shared
    @AppStorage("language") var language="ru"

    var body:some View {
        Picker("Language",selection:$language) {
            Text("Русский").tag("ru");Text("English").tag("en");Text("Română").tag("ro")
        }.pickerStyle(.segmented)
        HStack {Button(tr("Экспорт…")){tools.transfer(true)};Button(tr("Импорт…")){tools.transfer(false)}}
        Text(tools.message).foregroundStyle(.secondary)
    }
}

let dictionary:[String:[String]]=[
"Общие":["General","General"],
"Оформление":["Appearance","Aspect"],
"Панель":["Panel","Panou"],
"Правила":["Rules","Reguli"],
"Поиск":["Search","Căutare"],
"Режимы":["Modes","Moduri"],
"О программе":["About","Despre"],
"Функции":["Features","Funcții"],
"Управление окнами":["Window control","Controlul ferestrelor"],
"Универсальный доступ разрешён":["Accessibility granted","Acces permis"],
"Нужен универсальный доступ":["Accessibility required","Permisiune necesară"],
"Открыть системные настройки…":["Open System Settings…","Configurări sistem…"],
"Разрешите Deck управлять окнами других приложений. Для предпросмотра панели разрешение не требуется.":["Allow window control. Preview works without permission.","Permite controlul ferestrelor. Previzualizarea funcționează fără acces."],
"Тема":["Theme","Temă"],
"Системная":["System","Sistem"],
"Светлая":["Light","Luminoasă"],
"Тёмная":["Dark","Întunecată"],
"Высота строки":["Row height","Înălțime rând"],
"Скругление":["Corner radius","Rotunjire"],
"Яркость текста":["Text opacity","Opacitate text"],
"Яркость подсказок":["Hint opacity","Opacitate indicii"],
"Показывать на":["Show on","Afișare pe"],
"Всех дисплеях":["All displays","Toate ecranele"],
"Основном":["Primary","Principal"],
"Активном":["Active","Activ"],
"Ширина панели":["Panel width","Lățime panou"],
"Положение сверху":["Top position","Poziție verticală"],
"Верхний отступ":["Top inset","Spațiu sus"],
"Нижний отступ":["Bottom inset","Spațiu jos"],
"Менять выбор при движении указателя":["Select on hover","Selectare la trecerea cursorului"],
"Менять выбор при прокрутке":["Select by scrolling","Selectare prin derulare"],
"⌘ Tab    Все приложения":["⌘ Tab    All apps","⌘ Tab    Toate aplicațiile"],
"⌘ `    Окна активного приложения":["⌘ `    Active app windows","⌘ `    Ferestrele aplicației active"],
"Показывать панель с небольшой задержкой":["Delay panel appearance","Întârzie afișarea panoului"],
"Слева от названия":["Show beside title","Lângă titlu"],
"Первая буква":["Initial","Inițiala"],
"Номер окна":["Window number","Număr fereastră"],
"Ничего":["Nothing","Nimic"],
"Shift + Tab — назад     •     Стрелки — выбор окна\nEsc — отмена     •     ⌘ , — настройки":["Shift + Tab — back • Arrows — select • Esc — cancel • ⌘ , — settings","Shift + Tab — înapoi • Săgeți — selectare • Esc — anulare • ⌘ , — configurări"],
"Включать в список":["Include","Include"],
"Свёрнутые окна":["Minimized windows","Ferestre minimizate"],
"Скрытые приложения":["Hidden apps","Aplicații ascunse"],
"Приложения без окон":["Apps without windows","Aplicații fără ferestre"],
"Искать по буквам при переключении окон":["Type to search while switching","Tastează pentru a căuta"],
"Tab и стрелки меняют выбор. Delete стирает букву. Отпустите ⌘ для перехода или нажмите Esc для отмены.":["Tab or arrows select. Delete erases. Release ⌘ to switch, Esc to cancel.","Tab sau săgeți pentru selectare. Delete șterge. Eliberează ⌘ pentru a comuta, Esc pentru anulare."],
"Показывать буквы слева":["Show initials","Arată inițiale"],
"Версия 0.7":["Version 1.0.14","Versiunea 1.0.14"],
"Показать Sidebar":["Show Sidebar","Arată Sidebar"],
"Предпросмотр панели":["Preview panel","Previzualizare"],
"Сбросить размеры и контраст":["Reset size and contrast","Restabilește dimensiunea și contrastul"],
"Deck — Настройки":["Deck — Settings","Deck — Configurări"],
"Отдельный переключатель ⌥ Tab":["Separate ⌥ Tab switcher","Comutator separat ⌥ Tab"],
"Вид ⌥ Tab":["⌥ Tab style","Aspect ⌥ Tab"],
"Миниатюры":["Thumbnails","Miniaturi"],
"Команды W, Q, M, H и S в переключателе":["Switcher commands W, Q, M, H and S","Comenzi W, Q, M, H și S"],
"W закрывает окно, Q завершает приложение, M сворачивает, H скрывает. Для поиска сначала нажмите S.":["W closes, Q quits, M minimizes, H hides. Press S to search.","W închide, Q oprește, M minimizează, H ascunde. S pentru căutare."],
"Кнопки сворачивания и закрытия":["Minimize and close buttons","Butoane de minimizare și închidere"],
"Поиск через Fn + буквы":["Search with Fn + letters","Caută cu Fn + litere"],
"Поиск через Control + пробел, Enter для выбора":["Control + Space search, Enter to select","Control + Spațiu pentru căutare, Enter pentru selectare"],
"Расширенный поиск в переключателе":["Advanced switcher search","Căutare avansată"],
"Допускать одну ошибку":["Allow one typo","Permite o greșeală"],
"Запоминать приложение для запросов до 3 букв":["Remember choices for up to 3 letters","Memorează alegerile pentru maximum 3 litere"],
"Свои сочетания клавиш":["Custom shortcuts","Scurtături personalizate"],
"Все окна ⌘ / ⌥":["All windows ⌘ / ⌥","Toate ferestrele ⌘ / ⌥"],
"Окна приложения ⌘":["App windows ⌘","Ferestre aplicație ⌘"],
"Поиск Control":["Control search","Căutare Control"],
"Совпадение клавиш. Останутся Tab и `.":["Duplicate keys. Using Tab and `.","Taste identice. Se folosesc Tab și `."],
"Дополнительные правила":["Advanced rules","Reguli avansate"],
"Исключить приложения через запятую":["Exclude apps, comma separated","Exclude aplicații separate prin virgulă"],
"Отключать переключатель в приложениях через запятую":["Pause in apps, comma separated","Pauză în aplicații separate prin virgulă"],
"Исключить заголовки по регулярному выражению":["Exclude titles by regular expression","Exclude titluri prin expresie regulată"],
"Неверное выражение":["Invalid expression","Expresie invalidă"],
"Только видимые рабочие столы":["Visible Spaces only","Doar spațiile vizibile"],
"Исключить полноэкранные окна":["Exclude full screen","Exclude ferestre pe tot ecranul"],
"Свёрнутые внизу":["Minimized last","Minimizate la sfârșit"],
"Скрытые внизу":["Hidden last","Ascunse la sfârșit"],
"Без окон внизу":["Windowless last","Fără ferestre la sfârșit"],
"Группы и закрепление в Sidebar":["Sidebar groups and pins","Grupuri și fixare în Sidebar"],
"Перетащите строку или выберите группу правой кнопкой. Порядок сохраняется для приложений.":["Drag a row or right-click to group. App order is saved.","Trage un rând sau alege grupul prin clic dreapta. Ordinea aplicațiilor se salvează."],
"Переключать по номеру в Sidebar":["Switch by Sidebar number","Comută după număr"],
"Модификатор":["Modifier","Modificator"],
"Заменяет сочетания с цифрами. Удерживайте клавишу до ввода последней цифры.":["Overrides number shortcuts. Hold until the last digit.","Înlocuiește scurtăturile numerice. Ține apăsat până la ultima cifră."],
"Жест двумя пальцами у края экрана":["Two-finger screen edge gesture","Gest cu două degete la marginea ecranului"],
"Поместите курсор в верхний левый или правый угол экрана. Прокрутите двумя пальцами и отпустите для выбора. Esc отменяет.":["Move to either top corner. Scroll with two fingers and lift to select. Esc cancels.","Mută cursorul într-un colț de sus. Derulează cu două degete și ridică pentru selectare. Esc anulează."],
"Показывать выбор в Sidebar":["Select in Sidebar","Selecție în Sidebar"],
"Увеличивать превью выбранного окна":["Enlarge selected preview","Mărește previzualizarea selectată"],
"Значки уведомлений из Dock":["Dock badges","Insigne din Dock"],
"Свои размеры, прозрачность и задержка":["Custom size, opacity and delay","Dimensiune, opacitate și întârziere"],
"Непрозрачность панели":["Panel opacity","Opacitate panou"],
"Непрозрачность Sidebar":["Sidebar opacity","Opacitate Sidebar"],
"Вид переключателя":["Switcher style","Aspect comutator"],
"Список Classic":["Classic list","Listă Classic"],
"Снимки обновляются при открытии панели.":["Snapshots refresh when opening the panel.","Imaginile se actualizează la deschiderea panoului."],
"Без доступа к записи экрана видны только значки.":["Only icons without screen recording permission.","Fără acces la ecran apar doar pictograme."],
"Настроить доступ…":["Set up access…","Permisiuni…"],
"Поиск   ":["Search   ","Căutare   "],
"Нет совпадений":["No matches","Niciun rezultat"],
"Для превью разрешите запись экрана":["Enable screen recording for previews","Permite înregistrarea ecranului"],
"Подтвердите запуск в системных настройках объектов входа.":["Approve in Login Items.","Confirmă în articolele de login."],
"Запускать Deck при входе в систему":["Launch Deck at login","Pornește Deck la autentificare"],
"Объекты входа macOS…":["Login Items…","Articole de login…"],
"Окна":["Windows","Ferestre"],
"Все рабочие столы":["All Spaces","Toate spațiile"],
"Видимые и полноэкранные":["Visible and full screen","Vizibile și pe tot ecranul"],
"Только видимые":["Visible only","Doar vizibile"],
"Все столы этого дисплея":["All Spaces on this display","Toate spațiile acestui ecran"],
"Видимый стол этого дисплея":["Visible Space on this display","Spațiul vizibil al ecranului"],
"Дисплеи":["Displays","Ecrane"],
"Все":["All","Toate"],
"Основной":["Primary","Principal"],
"Выключено":["Off","Oprit"],
"Край":["Edge","Margine"],
"Слева":["Left","Stânga"],
"Справа":["Right","Dreapta"],
"Положение":["Position","Poziție"],
"Сверху":["Top","Sus"],
"По центру":["Center","Centru"],
"Снизу":["Bottom","Jos"],
"Без наведения":["When idle","În repaus"],
"Скрывать":["Hide","Ascunde"],
"Только значки":["Icons only","Doar pictograme"],
"Значки и начало заголовка":["Icons and short titles","Pictograme și titluri scurte"],
"Оставлять раскрытой":["Keep expanded","Menține extins"],
"Ширина при наведении":["Expanded width","Lățime extinsă"],
"Группировать окна по рабочим столам":["Group by Space","Grupează după spațiu"],
"Показывать номера окон":["Show window numbers","Arată numerele ferestrelor"],
"Подгонять ширину окон под видимую часть Sidebar":["Adjust windows to fit Sidebar","Adaptează ferestrele la Sidebar"],
"Смахните к краю для временного скрытия. Верните панель через меню Deck или повторным наведением на край.":["Swipe toward the edge to hide temporarily. Hover at the edge to restore.","Glisează spre margine pentru ascundere. Revino la margine pentru afișare."],
"Полный экран":["Full screen","Tot ecranul"],
"Группа ":["Group ","Grup "],
"Без окон":["No windows","Fără ferestre"],
"Нет окон":["No windows","Nicio fereastră"],
"Закрепить в группе ":["Pin to group ","Fixează în grupul "],
"Открепить":["Unpin","Anulează fixarea"],
"Закрыть настройки":["Close settings","Închide configurările"],
"Развернуть окно":["Restore window","Restabilește fereastra"],
"Свернуть окно":["Minimize window","Minimizează fereastra"],
"Закрыть окно":["Close window","Închide fereastra"],
"Показать приложение":["Show app","Arată aplicația"],
"Скрыть приложение":["Hide app","Ascunde aplicația"],
"Завершить ":["Quit ","Închide "],
"Временно скрыть":["Hide temporarily","Ascunde temporar"],
"Настройки Sidebar…":["Sidebar settings…","Configurări Sidebar…"],
"Настройки":["Settings","Configurări"],
"Настройки…":["Settings…","Configurări…"],
"Показать Classic":["Show Classic","Arată Classic"],
"Универсальный доступ…":["Accessibility…","Accesibilitate…"],
"Приостановить ⌘ Tab":["Pause ⌘ Tab","Pauză ⌘ Tab"],
"Завершить Deck":["Quit Deck","Închide Deck"],
"Deck · Нужен доступ":["Deck · Permission needed","Deck · Acces necesar"],
"Перезапустите Deck":["Restart Deck","Repornește Deck"],
"Экспорт…":["Export…","Export…"],
"Импорт…":["Import…","Import…"],
"Настройки сохранены":["Settings saved","Configurări salvate"],
"Настройки импортированы":["Settings imported","Configurări importate"],
]
func tr(_ s:String)->String {
    let l=defaults.string(forKey:"language")
    if s=="Версия 0.7" && l != "en" && l != "ro" {return "Версия 1.0.14"}
    if let a=dictionary[s],l=="en" || l=="ro" {return a[l=="en" ? 0:1]}
    return s
}
