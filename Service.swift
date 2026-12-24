import SwiftUI


final class ToolsModel:ObservableObject {
    static let shared=ToolsModel()
    @Published var message=""

    static let keys:Set<String> = ["gestureSpaces","tileAlpha","tileOpacity","tileHints","tileButtons","tileBadges","sideBadges","trackpadTicks","tileSizing","customDelay","customOpacity","customSideOpacity","aliases","actions","altClassic","altMode","badges","bottomEmpty","bottomHidden","bottomMini","buttons","cols","customKeys","customSize","delayMS","disableHover","disableLocal","disableScroll","disableSearch","display","edgeGesture","excludeApps","excludeTitles","extraRules","fnSearch","gestureSide","groupCount","hints","instant","language","learn","localKey","manual","modal","noFull","numberCommand","numbers","panelOpacity","panelStyle","pauseApps","pinned","searchCode","sideDisplay","sideFit","sideGroups","sideIdle","sideLeft","sideNumbers","sideOpacity","sideSpaces","sideVertical","sideWidth","skipEmpty","skipHidden","skipMinimized","smart","tabKey","theme","tileSize","tiles","typo","visibleOnly","zoomTile"]
    static func valid(_ key:String,_ v:Any)->Bool {
        if key=="hapticStrength" {return (0...2).contains(v as? Int ?? -1)}
        if key.hasPrefix("group.") {return (1...9).contains(v as? Int ?? 0)}
        if key=="language" {return DeckLanguages.codes.contains(v as? String ?? "")}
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
        Picker(loc("Язык","Language","Limbă"),selection:$language) {
            ForEach(DeckLanguages.codes,id:\.self) { code in
                Text(verbatim: DeckLanguages.names[code] ?? code).tag(code)
            }
        }.pickerStyle(.menu)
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
"Версия":["Version","Versiunea"],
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
    guard let values = dictionary[s] else { return s }
    return loc(s,values[0],values[1])
}

enum DeckLanguages {
    static let names = ["en": "English", "de": "Deutsch", "es": "Español", "fr": "Français", "it": "Italiano", "pt-BR": "Português (Brasil)", "pl": "Polski", "tr": "Türkçe", "zh-Hans": "简体中文", "ja": "日本語", "ko": "한국어", "ro": "Română", "ru": "Русский"]
    static let codes = ["en", "de", "es", "fr", "it", "pt-BR", "pl", "tr", "zh-Hans", "ja", "ko", "ro", "ru"]
    static func preferred(_ identifiers:[String]) -> String {
        for id in identifiers {
            let language = id.replacingOccurrences(of:"_",with:"-").lowercased().split(separator:"-")
            guard let base = language.first else { continue }
            if base == "zh" { return "zh-Hans" }
            if base == "pt" { return "pt-BR" }
            if codes.contains(String(base)) { return String(base) }
        }
        return "en"
    }

    // Each row starts with the English lookup key. Column order matches codes.
    static let translations: [String:[String]] = {
        let rows = """
        General|Allgemein|General|Général|Generali|Geral|Ogólne|Genel|通用|一般|일반
        Appearance|Darstellung|Apariencia|Apparence|Aspetto|Aparência|Wygląd|Görünüm|外观|外観|모양
        Panel|Panel|Panel|Panneau|Pannello|Painel|Panel|Panel|面板|パネル|패널
        Rules|Regeln|Reglas|Règles|Regole|Regras|Reguły|Kurallar|规则|ルール|규칙
        Search|Suche|Buscar|Recherche|Ricerca|Busca|Szukaj|Ara|搜索|検索|검색
        Modes|Modi|Modos|Modes|Modalità|Modos|Tryby|Modlar|模式|モード|모드
        About|Über Deck|Acerca de|À propos|Informazioni|Sobre|O Deck|Hakkında|关于|Deckについて|정보
        Features|Funktionen|Funciones|Fonctions|Funzioni|Recursos|Funkcje|Özellikler|功能|機能|기능
        Window control|Fenstersteuerung|Control de ventanas|Gestion des fenêtres|Controllo finestre|Controle de janelas|Sterowanie oknami|Pencere denetimi|窗口控制|ウインドウ操作|윈도우 제어
        Accessibility granted|Bedienungshilfen erlaubt|Accesibilidad permitida|Accessibilité autorisée|Accessibilità consentita|Acessibilidade permitida|Przyznano dostęp|Erişilebilirlik izni verildi|已允许辅助功能|アクセシビリティ許可済み|손쉬운 사용 허용됨
        Accessibility required|Bedienungshilfen erforderlich|Se requiere accesibilidad|Accessibilité requise|Accessibilità richiesta|Permita a acessibilidade|Wymagany dostęp|Erişilebilirlik izni gerekli|需要辅助功能权限|アクセシビリティの許可が必要です|손쉬운 사용 권한 필요
        Open System Settings…|Systemeinstellungen öffnen…|Abrir Ajustes del Sistema…|Ouvrir les Réglages Système…|Apri Impostazioni di Sistema…|Abrir Ajustes do Sistema…|Otwórz ustawienia systemowe…|Sistem Ayarları’nı aç…|打开系统设置…|システム設定を開く…|시스템 설정 열기…
        Allow window control. Preview works without permission.|Erlaube die Fenstersteuerung. Die Vorschau funktioniert auch ohne Zugriff.|Permite controlar ventanas. La vista previa funciona sin permiso.|Autorisez la gestion des fenêtres. L’aperçu fonctionne sans autorisation.|Consenti il controllo delle finestre. L’anteprima funziona anche senza permesso.|Permita o controle de janelas. A prévia funciona sem permissão.|Zezwól na sterowanie oknami. Podgląd działa bez uprawnień.|Pencere denetimine izin verin. Önizleme izin olmadan çalışır.|请允许控制窗口。预览无需授权。|ウインドウの操作を許可してください。プレビューには許可は不要です。|윈도우 제어를 허용하세요. 미리보기는 권한 없이도 작동합니다.
        Theme|Design|Tema|Thème|Tema|Tema|Motyw|Tema|主题|テーマ|테마
        System|System|Sistema|Système|Sistema|Sistema|System|Sistem|跟随系统|システム|시스템
        Light|Hell|Claro|Clair|Chiaro|Claro|Jasny|Açık|浅色|ライト|라이트
        Dark|Dunkel|Oscuro|Sombre|Scuro|Escuro|Ciemny|Koyu|深色|ダーク|다크
        Row height|Zeilenhöhe|Altura de fila|Hauteur de ligne|Altezza riga|Altura da linha|Wysokość wiersza|Satır yüksekliği|行高|行の高さ|행 높이
        Corner radius|Eckenradius|Radio de esquina|Rayon des coins|Raggio angoli|Raio dos cantos|Promień narożników|Köşe yarıçapı|圆角半径|角の丸み|모서리 반경
        Text opacity|Textdeckkraft|Opacidad del texto|Opacité du texte|Opacità testo|Opacidade do texto|Krycie tekstu|Metin opaklığı|文字不透明度|文字の不透明度|텍스트 불투명도
        Hint opacity|Deckkraft der Hinweise|Opacidad de pistas|Opacité des indices|Opacità suggerimenti|Opacidade das dicas|Krycie wskazówek|İpucu opaklığı|提示不透明度|ヒントの不透明度|힌트 불투명도
        Show on|Anzeigen auf|Mostrar en|Afficher sur|Mostra su|Mostrar em|Pokaż na|Gösterilecek ekran|显示位置|表示先|표시 위치
        All displays|Allen Displays|Todas las pantallas|Tous les écrans|Tutti gli schermi|Todas as telas|Wszystkie ekrany|Tüm ekranlar|所有显示器|すべてのディスプレイ|모든 디스플레이
        Primary|Hauptdisplay|Principal|Principal|Principale|Principal|Główny|Ana|主显示器|メイン|주 디스플레이
        Active|Aktiv|Activa|Actif|Attivo|Ativa|Aktywny|Etkin|当前显示器|アクティブ|활성
        Panel width|Panelbreite|Ancho del panel|Largeur du panneau|Larghezza pannello|Largura do painel|Szerokość panelu|Panel genişliği|面板宽度|パネルの幅|패널 너비
        Top position|Abstand von oben|Posición vertical|Position verticale|Posizione verticale|Posição vertical|Pozycja w pionie|Üst konum|距顶部位置|上端からの位置|위쪽 위치
        Top inset|Innenabstand oben|Margen superior|Marge supérieure|Margine superiore|Margem superior|Górny margines|Üst boşluk|上边距|上の余白|위쪽 여백
        Bottom inset|Innenabstand unten|Margen inferior|Marge inférieure|Margine inferiore|Margem inferior|Dolny margines|Alt boşluk|下边距|下の余白|아래쪽 여백
        Select on hover|Durch Zeigen auswählen|Seleccionar al pasar el puntero|Sélection au survol|Seleziona al passaggio del puntatore|Selecionar ao passar o cursor|Wybieraj po wskazaniu|Üzerine gelince seç|悬停选择|ポインタを重ねて選択|포인터를 올려 선택
        Select by scrolling|Durch Scrollen auswählen|Seleccionar al desplazarse|Sélection par défilement|Seleziona scorrendo|Selecionar ao rolar|Wybieraj przez przewijanie|Kaydırarak seç|滚动选择|スクロールで選択|스크롤로 선택
        ⌘ Tab    All apps|⌘ Tab    Alle Apps|⌘ Tab    Todas las apps|⌘ Tab    Toutes les apps|⌘ Tab    Tutte le app|⌘ Tab    Todos os apps|⌘ Tab    Wszystkie aplikacje|⌘ Tab    Tüm uygulamalar|⌘ Tab    所有应用|⌘ Tab    すべてのアプリ|⌘ Tab    모든 앱
        ⌘ `    Active app windows|⌘ `    Fenster der aktiven App|⌘ `    Ventanas de la app activa|⌘ `    Fenêtres de l’app active|⌘ `    Finestre dell’app attiva|⌘ `    Janelas do app ativo|⌘ `    Okna aktywnej aplikacji|⌘ `    Etkin uygulama pencereleri|⌘ `    当前应用窗口|⌘ `    現在のアプリのウインドウ|⌘ `    활성 앱 윈도우
        Delay panel appearance|Panel verzögert anzeigen|Retrasar el panel|Retarder l’affichage|Ritarda il pannello|Atrasar exibição do painel|Opóźnij wyświetlanie panelu|Paneli gecikmeli göster|延迟显示面板|パネルの表示を遅らせる|패널 표시 지연
        Show beside title|Neben dem Titel|Junto al título|À côté du titre|Accanto al titolo|Ao lado do título|Obok tytułu|Başlığın yanında|标题旁显示|タイトルの横|제목 옆에 표시
        Initial|Initiale|Inicial|Initiale|Iniziale|Inicial|Inicjał|İlk harf|首字母|頭文字|첫 글자
        Window number|Fensternummer|Número de ventana|Numéro de fenêtre|Numero finestra|Número da janela|Numer okna|Pencere numarası|窗口编号|ウインドウ番号|윈도우 번호
        Nothing|Nichts|Nada|Rien|Niente|Nada|Brak|Hiçbiri|无|なし|없음
        Shift + Tab — back • Arrows — select • Esc — cancel • ⌘ , — settings|⇧ Tab Zurück • ↑↓ auswählen • Esc abbrechen • ⌘ , Einstellungen|⇧ Tab Atrás • ↑↓ seleccionar • Esc cancelar • ⌘ , Ajustes|⇧ Tab Retour • ↑↓ sélectionner • Esc annuler • ⌘ , Réglages|⇧ Tab Indietro • ↑↓ seleziona • Esc annulla • ⌘ , Impostazioni|⇧ Tab Voltar • ↑↓ selecionar • Esc cancelar • ⌘ , Ajustes|⇧ Tab Wstecz • ↑↓ wybierz • Esc anuluj • ⌘ , Ustawienia|⇧ Tab Geri • ↑↓ seç • Esc iptal • ⌘ , Ayarlar|⇧ Tab 后退 • ↑↓ 选择 • Esc 取消 • ⌘ , 设置|⇧ Tab 戻る • ↑↓ 選択 • Esc キャンセル • ⌘ , 設定|⇧ Tab 뒤로 • ↑↓ 선택 • Esc 취소 • ⌘ , 설정
        Include|Einbeziehen|Incluir|Inclure|Includi|Incluir|Uwzględnij|Dahil et|包含|対象|포함
        Minimized windows|Minimierte Fenster|Ventanas minimizadas|Fenêtres réduites|Finestre ridotte|Janelas minimizadas|Zminimalizowane okna|Küçültülmüş pencereler|最小化的窗口|最小化したウインドウ|최소화된 윈도우
        Hidden apps|Ausgeblendete Apps|Apps ocultas|Apps masquées|App nascoste|Apps ocultos|Ukryte aplikacje|Gizli uygulamalar|隐藏的应用|非表示のアプリ|숨긴 앱
        Apps without windows|Apps ohne Fenster|Apps sin ventanas|Apps sans fenêtre|App senza finestre|Apps sem janelas|Aplikacje bez okien|Penceresiz uygulamalar|无窗口应用|ウインドウのないアプリ|윈도우 없는 앱
        Type to search while switching|Beim Wechseln tippen und suchen|Escribir para buscar al cambiar|Taper pour chercher pendant la sélection|Digita per cercare durante il passaggio|Digitar para buscar ao alternar|Pisz, aby szukać podczas przełączania|Geçiş sırasında yazarak ara|切换时输入搜索|切り替え中に入力して検索|전환 중 입력하여 검색
        Tab or arrows select. Delete erases. Release ⌘ to switch, Esc to cancel.|Tab oder Pfeile wählen aus. Delete löscht. ⌘ loslassen zum Wechseln, Esc zum Abbrechen.|Tab o flechas para elegir. Delete borra. Suelta ⌘ para cambiar, Esc para cancelar.|Tab ou flèches pour choisir. Delete efface. Relâchez ⌘ pour basculer, Échap pour annuler.|Tab o frecce per scegliere. Delete cancella. Rilascia ⌘ per passare, Esc per annullare.|Tab ou setas para escolher. Delete apaga. Solte ⌘ para alternar, Esc para cancelar.|Tab lub strzałki wybierają. Delete usuwa. Puść ⌘, aby przełączyć. Esc anuluje.|Tab veya oklarla seçin. Delete siler. Geçmek için ⌘ tuşunu bırakın. Esc iptal eder.|Tab 或方向键选择，Delete 删除，松开 ⌘ 切换，Esc 取消。|Tabか矢印で選択。Deleteで削除。⌘を放すと切り替え、Escでキャンセル。|Tab 또는 화살표로 선택하고 Delete로 지웁니다. ⌘를 놓으면 전환하고 Esc로 취소합니다.
        Show initials|Initialen anzeigen|Mostrar iniciales|Afficher les initiales|Mostra iniziali|Mostrar iniciais|Pokaż inicjały|İlk harfleri göster|显示首字母|頭文字を表示|첫 글자 표시
        Version|Version|Versión|Version|Versione|Versão|Wersja|Sürüm|版本|バージョン|버전
        Show Sidebar|Seitenleiste anzeigen|Mostrar barra lateral|Afficher la barre latérale|Mostra barra laterale|Mostrar barra lateral|Pokaż pasek boczny|Kenar çubuğunu göster|显示侧边栏|サイドバーを表示|사이드바 보기
        Preview panel|Panelvorschau|Vista previa del panel|Aperçu du panneau|Anteprima pannello|Prévia do painel|Podgląd panelu|Panel önizlemesi|预览面板|パネルのプレビュー|패널 미리보기
        Reset size and contrast|Größe und Kontrast zurücksetzen|Restablecer tamaño y contraste|Réinitialiser taille et contraste|Ripristina dimensioni e contrasto|Redefinir tamanho e contraste|Przywróć rozmiar i kontrast|Boyut ve kontrastı sıfırla|重置大小和对比度|サイズとコントラストをリセット|크기 및 대비 재설정
        Deck — Settings|Deck — Einstellungen|Deck — Ajustes|Deck — Réglages|Deck — Impostazioni|Deck — Ajustes|Deck — Ustawienia|Deck — Ayarlar|Deck — 设置|Deck — 設定|Deck — 설정
        Separate ⌥ Tab switcher|Eigener Umschalter für ⌥ Tab|Selector independiente con ⌥ Tab|Sélecteur distinct pour ⌥ Tab|Selettore separato per ⌥ Tab|Alternador separado com ⌥ Tab|Osobny przełącznik ⌥ Tab|Ayrı ⌥ Tab değiştiricisi|独立的 ⌥ Tab 切换器|⌥ Tab専用の切替画面|별도의 ⌥ Tab 전환기
        ⌥ Tab style|Darstellung ⌥ Tab|Estilo de ⌥ Tab|Style de ⌥ Tab|Stile ⌥ Tab|Estilo de ⌥ Tab|Styl ⌥ Tab|⌥ Tab stili|⌥ Tab 样式|⌥ Tabのスタイル|⌥ Tab 스타일
        Thumbnails|Miniaturen|Miniaturas|Vignettes|Miniature|Miniaturas|Miniatury|Küçük resimler|缩略图|サムネイル|축소판
        Switcher commands W, Q, M, H and S|Befehle W, Q, M, H und S|Comandos W, Q, M, H y S|Commandes W, Q, M, H et S|Comandi W, Q, M, H e S|Comandos W, Q, M, H e S|Polecenia W, Q, M, H i S|W, Q, M, H ve S komutları|切换器命令 W、Q、M、H、S|切替中のコマンド W、Q、M、H、S|전환 명령 W, Q, M, H, S
        W closes, Q quits, M minimizes, H hides. Press S to search.|W schließt, Q beendet, M minimiert oder stellt wieder her, H blendet ein oder aus, S sucht.|W cierra, Q sale, M minimiza o restaura, H oculta o muestra y S busca.|W ferme, Q quitte, M réduit ou restaure, H masque ou affiche, S recherche.|W chiude, Q esce, M riduce o ripristina, H nasconde o mostra, S cerca.|W fecha, Q encerra, M minimiza ou restaura, H oculta ou mostra e S busca.|W zamyka, Q kończy, M minimalizuje lub przywraca, H ukrywa lub pokazuje, S szuka.|W kapatır, Q çıkar, M küçültür veya geri yükler, H gizler veya gösterir, S arar.|W 关闭，Q 退出，M 最小化或恢复，H 隐藏或显示，S 搜索。|Wで閉じる、Qで終了、Mで最小化と復元、Hで表示と非表示、Sで検索。|W 닫기, Q 종료, M 최소화 또는 복원, H 가리기 또는 보기, S 검색.
        Minimize and close buttons|Tasten für Minimieren und Schließen|Botones para minimizar y cerrar|Boutons de réduction et fermeture|Pulsanti per ridurre e chiudere|Botões de minimizar e fechar|Przyciski minimalizacji i zamknięcia|Küçültme ve kapatma düğmeleri|最小化和关闭按钮|最小化と閉じるボタン|최소화 및 닫기 버튼
        Search with Fn + letters|Suche mit Fn + Buchstaben|Buscar con Fn + letras|Rechercher avec Fn + lettres|Cerca con Fn + lettere|Buscar com Fn + letras|Szukaj przez Fn + litery|Fn + harflerle ara|Fn + 字母搜索|Fn＋文字で検索|Fn + 문자로 검색
        Control + Space search, Enter to select|Control + Leertaste sucht, Enter wählt|Control + espacio para buscar, Intro para elegir|Ctrl + espace pour chercher, Entrée pour choisir|Ctrl + spazio per cercare, Invio per scegliere|Control + espaço para buscar, Enter para escolher|Control + spacja szuka, Enter wybiera|Control + boşluk ile ara, Enter ile seç|Control + 空格搜索，回车选择|Control＋スペースで検索、Enterで選択|Control + 스페이스로 검색, Enter로 선택
        Advanced switcher search|Erweiterte Suche|Búsqueda avanzada|Recherche avancée|Ricerca avanzata|Busca avançada|Wyszukiwanie zaawansowane|Gelişmiş arama|高级搜索|詳細検索|고급 검색
        Allow one typo|Einen Tippfehler erlauben|Permitir un error tipográfico|Tolérer une faute de frappe|Consenti un refuso|Permitir um erro de digitação|Dopuść jedną literówkę|Bir yazım hatasına izin ver|允许一个错字|入力ミスを1文字許可|오타 한 글자 허용
        Remember choices for up to 3 letters|Auswahl bei bis zu 3 Buchstaben merken|Recordar elecciones de hasta 3 letras|Mémoriser les choix jusqu’à 3 lettres|Ricorda le scelte fino a 3 lettere|Lembrar escolhas de até 3 letras|Zapamiętuj wybór dla maks. 3 liter|3 harfe kadar seçimleri hatırla|记住不超过 3 个字母的搜索选择|3文字までの検索結果の選択を記憶|세 글자 이하 검색의 선택 기억
        Custom shortcuts|Eigene Kurzbefehle|Atajos personalizados|Raccourcis personnalisés|Abbreviazioni personalizzate|Atalhos personalizados|Własne skróty|Özel kestirmeler|自定义快捷键|カスタムショートカット|사용자 설정 단축키
        All windows ⌘ / ⌥|Alle Fenster ⌘ / ⌥|Todas las ventanas ⌘ / ⌥|Toutes les fenêtres ⌘ / ⌥|Tutte le finestre ⌘ / ⌥|Todas as janelas ⌘ / ⌥|Wszystkie okna ⌘ / ⌥|Tüm pencereler ⌘ / ⌥|所有窗口 ⌘ / ⌥|すべてのウインドウ ⌘ / ⌥|모든 윈도우 ⌘ / ⌥
        App windows ⌘|App-Fenster ⌘|Ventanas de la app ⌘|Fenêtres de l’app ⌘|Finestre app ⌘|Janelas do app ⌘|Okna aplikacji ⌘|Uygulama pencereleri ⌘|应用窗口 ⌘|アプリのウインドウ ⌘|앱 윈도우 ⌘
        Control search|Suche mit Control|Buscar con Control|Recherche avec Ctrl|Ricerca con Ctrl|Busca com Control|Szukaj z Control|Control ile ara|Control 搜索|Controlで検索|Control 검색
        Duplicate keys. Using Tab and `.|Doppelte Tasten → Tab, `|Teclas repetidas → Tab, `|Touches en double → Tab, `|Tasti duplicati → Tab, `|Teclas repetidas → Tab, `|Powtórzone klawisze → Tab, `|Yinelenen tuşlar → Tab, `|按键重复 → Tab, `|キーが重複しています → Tab, `|키 중복 → Tab, `
        Advanced rules|Erweiterte Regeln|Reglas avanzadas|Règles avancées|Regole avanzate|Regras avançadas|Zaawansowane reguły|Gelişmiş kurallar|高级规则|詳細ルール|고급 규칙
        Exclude apps, comma separated|Apps ausschließen (mit Kommas trennen)|Excluir apps separadas por comas|Apps à exclure, séparées par des virgules|App da escludere, separate da virgole|Excluir apps separados por vírgulas|Pomiń aplikacje rozdzielone przecinkami|Hariç tutulacak uygulamalar (virgülle ayırın)|排除应用，用逗号分隔|除外するアプリ（カンマ区切り）|제외할 앱 (쉼표로 구분)
        Pause in apps, comma separated|In Apps pausieren (mit Kommas trennen)|Pausar en apps separadas por comas|Apps où suspendre, séparées par des virgules|App in cui sospendere, separate da virgole|Pausar em apps separados por vírgulas|Wstrzymaj w aplikacjach rozdzielonych przecinkami|Duraklatılacak uygulamalar (virgülle ayırın)|在这些应用中暂停，用逗号分隔|一時停止するアプリ（カンマ区切り）|일시 정지할 앱 (쉼표로 구분)
        Exclude titles by regular expression|Titel per regulärem Ausdruck ausschließen|Excluir títulos por expresión regular|Exclure les titres par expression régulière|Escludi titoli con espressione regolare|Excluir títulos por expressão regular|Wyklucz tytuły przez wyrażenie regularne|Başlıkları düzenli ifadeyle hariç tut|用正则表达式排除标题|正規表現でタイトルを除外|정규 표현식으로 제목 제외
        Invalid expression|Ungültiger Ausdruck|Expresión no válida|Expression incorrecte|Espressione non valida|Expressão inválida|Nieprawidłowe wyrażenie|Geçersiz ifade|表达式无效|無効な式|잘못된 표현식
        Visible Spaces only|Nur sichtbare Spaces|Solo Spaces visibles|Espaces visibles uniquement|Solo spazi visibili|Apenas Spaces visíveis|Tylko widoczne biurka|Yalnızca görünür alanlar|仅可见空间|表示中の操作スペースのみ|보이는 데스크탑만
        Exclude full screen|Vollbild ausschließen|Excluir pantalla completa|Exclure le plein écran|Escludi schermo intero|Excluir tela cheia|Pomiń pełny ekran|Tam ekranı hariç tut|排除全屏窗口|フルスクリーンを除外|전체 화면 제외
        Minimized last|Minimierte zuletzt|Minimizadas al final|Fenêtres réduites à la fin|Ridotte in fondo|Minimizadas no fim|Zminimalizowane na końcu|Küçültülenler sonda|最小化的排最后|最小化したものを最後に|최소화된 항목은 마지막에
        Hidden last|Ausgeblendete zuletzt|Ocultas al final|Apps masquées à la fin|Nascoste in fondo|Ocultos no fim|Ukryte na końcu|Gizliler sonda|隐藏的排最后|非表示のものを最後に|숨긴 항목은 마지막에
        Windowless last|Ohne Fenster zuletzt|Sin ventanas al final|Apps sans fenêtre à la fin|Senza finestre in fondo|Sem janelas no fim|Bez okien na końcu|Penceresizler sonda|无窗口的排最后|ウインドウなしを最後に|윈도우 없는 앱은 마지막에
        Sidebar groups and pins|Gruppen und Pins in der Seitenleiste|Grupos y anclajes en la barra lateral|Groupes et épingles de la barre latérale|Gruppi e app fissate nella barra laterale|Grupos e itens fixados na barra lateral|Grupy i przypięcia paska bocznego|Kenar çubuğu grupları ve sabitleme|侧边栏分组和固定|サイドバーのグループと固定|사이드바 그룹 및 고정
        Drag a row or right-click to group. App order is saved.|Rechtsklick zum Anheften an eine Gruppe. Zeilen ziehen, um Apps zu sortieren.|Clic derecho para anclar a un grupo. Arrastra las filas para ordenar apps.|Clic droit pour épingler à un groupe. Faites glisser les lignes pour trier les apps.|Clic destro per fissare a un gruppo. Trascina le righe per riordinare le app.|Clique com o botão direito para fixar em um grupo. Arraste as linhas para reordenar.|Kliknij prawym przyciskiem, by przypiąć do grupy. Przeciągnij wiersz, aby zmienić kolejność.|Gruba sabitlemek için sağ tıklayın. Sıralamak için satırları sürükleyin.|右键固定到分组。拖动行可调整应用顺序。|右クリックでグループに固定。行をドラッグして並べ替えます。|우클릭하여 그룹에 고정하고 행을 드래그해 순서를 바꿉니다.
        Switch by Sidebar number|Per Nummer in der Seitenleiste wechseln|Cambiar por número de la barra lateral|Basculer par numéro dans la barre latérale|Cambia per numero nella barra laterale|Alternar por número na barra lateral|Przełączaj numerem z paska bocznego|Kenar çubuğu numarasıyla geç|按侧边栏编号切换|サイドバーの番号で切替|사이드바 번호로 전환
        Modifier|Sondertaste|Modificador|Touche de modification|Modificatore|Modificador|Modyfikator|Niteleme tuşu|修饰键|修飾キー|보조 키
        Overrides number shortcuts. Hold until the last digit.|⌥ oder ⌘ halten, Nummer eingeben und loslassen. Ersetzt Zahlenkurzbefehle.|Mantén ⌥ o ⌘, escribe el número y suelta. Sustituye los atajos numéricos.|Maintenez ⌥ ou ⌘, tapez un numéro et relâchez. Remplace les raccourcis numériques.|Tieni ⌥ o ⌘, digita un numero e rilascia. Sostituisce le scorciatoie numeriche.|Segure ⌥ ou ⌘, digite o número e solte. Substitui atalhos numéricos.|Przytrzymaj ⌥ lub ⌘, wpisz numer i puść. Zastępuje skróty z cyframi.|⌥ veya ⌘ basılıyken numara yazıp bırakın. Sayı kestirmelerini geçersiz kılar.|按住 ⌥ 或 ⌘，输入编号后松开。会覆盖数字快捷键。|⌥または⌘を押しながら番号を入力して放します。数字のショートカットを上書きします。|⌥ 또는 ⌘를 누른 채 번호를 입력하고 놓으세요. 숫자 단축키보다 우선합니다.
        Two-finger screen edge gesture|Zwei Finger am Bildschirmrand|Dos dedos en el borde de la pantalla|Deux doigts au bord de l’écran|Due dita sul bordo dello schermo|Dois dedos na borda da tela|Dwa palce na krawędzi ekranu|Ekran kenarında iki parmak|屏幕边缘双指手势|画面端の2本指操作|화면 가장자리 두 손가락 제스처
        Move to either top corner. Scroll with two fingers and lift to select. Esc cancels.|Beide Finger in dieselbe blaue Zone legen. Nach unten herausgleiten zum Auswählen, zurück nach oben zum Zurückkehren. Beide anheben zum Wechseln. Esc bricht ab.|Pon ambos dedos en la misma zona azul. Desliza hacia abajo para salir y elegir o hacia arriba para volver. Levanta ambos para cambiar. Esc cancela.|Posez les deux doigts dans la même zone bleue. Glissez vers le bas pour en sortir et sélectionner, remontez pour revenir. Levez les doigts pour basculer. Échap annule.|Parti con due dita nella stessa zona blu. Scorri oltre il bordo inferiore per scegliere o risali per tornare. Solleva entrambe per passare. Esc annulla.|Coloque os dois dedos na mesma zona azul. Deslize para fora dela para baixo para selecionar ou suba para voltar. Levante ambos para alternar. Esc cancela.|Połóż oba palce w tym samym niebieskim polu. Przesuń w dół poza pole, by wybrać, lub w górę, by wrócić. Unieś oba palce, aby przełączyć. Esc anuluje.|İki parmağı aynı mavi alana koyun. Seçmek için alanın dışına doğru aşağı, dönmek için yukarı kaydırın. Geçmek için ikisini de kaldırın. Esc iptal eder.|双指放在同一蓝色区域。向下滑出区域选择，上滑返回。抬起双指切换，Esc 取消。|同じ青い領域に2本の指を置きます。下に滑らせて領域を出ると選択、上に戻すと戻ります。両指を離して切替、Escでキャンセル。|두 손가락을 같은 파란 영역에 놓으세요. 아래로 벗어나면 선택하고 위로 밀면 돌아갑니다. 두 손가락을 떼면 전환하고 Esc로 취소합니다.
        Select in Sidebar|In der Seitenleiste auswählen|Elegir en la barra lateral|Choisir dans la barre latérale|Scegli nella barra laterale|Selecionar na barra lateral|Wybierz na pasku bocznym|Kenar çubuğunda seç|在侧边栏选择|サイドバーで選択|사이드바에서 선택
        Enlarge selected preview|Ausgewählte Vorschau vergrößern|Ampliar la vista seleccionada|Agrandir l’aperçu choisi|Ingrandisci anteprima selezionata|Ampliar prévia selecionada|Powiększ wybrany podgląd|Seçili önizlemeyi büyüt|放大选中的预览|選択したプレビューを拡大|선택한 미리보기 확대
        Dock badges|Dock-Kennzeichen|Insignias del Dock|Pastilles du Dock|Badge del Dock|Avisos do Dock|Plakietki Docka|Dock işaretleri|程序坞角标|Dockのバッジ|Dock 배지
        Custom size, opacity and delay|Größe, Deckkraft und Verzögerung anpassen|Ajustar tamaño, opacidad y demora|Régler taille, opacité et délai|Personalizza dimensioni, opacità e ritardo|Ajustar tamanho, opacidade e atraso|Dostosuj rozmiar, krycie i opóźnienie|Boyut, opaklık ve gecikmeyi ayarla|自定义大小、不透明度和延迟|サイズ、不透明度、遅延を調整|크기, 불투명도 및 지연 설정
        Panel opacity|Paneldeckkraft|Opacidad del panel|Opacité du panneau|Opacità pannello|Opacidade do painel|Krycie panelu|Panel opaklığı|面板不透明度|パネルの不透明度|패널 불투명도
        Sidebar opacity|Deckkraft der Seitenleiste|Opacidad de la barra lateral|Opacité de la barre latérale|Opacità barra laterale|Opacidade da barra lateral|Krycie paska bocznego|Kenar çubuğu opaklığı|侧边栏不透明度|サイドバーの不透明度|사이드바 불투명도
        Switcher style|Umschalterstil|Estilo del selector|Style du sélecteur|Stile selettore|Estilo do alternador|Styl przełącznika|Değiştirici stili|切换器样式|切替スタイル|전환기 스타일
        Classic list|Classic-Liste|Lista Classic|Liste Classic|Elenco Classic|Lista Classic|Lista Classic|Classic listesi|经典列表|Classicリスト|Classic 목록
        Snapshots refresh when opening the panel.|Beim Öffnen werden die Vorschaubilder aktualisiert.|Las imágenes se actualizan al abrir el panel.|Les aperçus sont actualisés à l’ouverture du panneau.|Le anteprime si aggiornano all’apertura.|As prévias são atualizadas ao abrir o painel.|Podglądy odświeżają się po otwarciu panelu.|Panel açıldığında önizlemeler yenilenir.|打开面板时刷新预览。|パネルを開くとプレビューを更新します。|패널을 열 때 미리보기를 갱신합니다.
        Only icons without screen recording permission.|Ohne Bildschirmaufnahme sind nur Symbole sichtbar.|Sin permiso para grabar la pantalla solo se ven iconos.|Sans autorisation de capture, seules les icônes apparaissent.|Senza accesso alla registrazione schermo vedi solo icone.|Sem permissão de gravação da tela, só aparecem ícones.|Bez dostępu do nagrywania ekranu widać tylko ikony.|Ekran kaydı izni olmadan yalnızca simgeler görünür.|无录屏权限时仅显示图标。|画面収録の許可がない場合はアイコンのみ表示します。|화면 기록 권한이 없으면 아이콘만 표시됩니다.
        Set up access…|Zugriff einrichten…|Configurar acceso…|Configurer l’accès…|Configura accesso…|Configurar acesso…|Skonfiguruj dostęp…|Erişimi ayarla…|设置权限…|アクセス設定…|권한 설정…
        Search   |Suche   |Buscar   |Recherche   |Ricerca   |Busca   |Szukaj   |Ara   |搜索   |検索   |검색\u{20}\u{20}\u{20}
        No matches|Keine Treffer|Sin resultados|Aucun résultat|Nessun risultato|Nenhum resultado|Brak wyników|Sonuç yok|无匹配项|該当なし|결과 없음
        Enable screen recording for previews|Bildschirmaufnahme für Vorschauen erlauben|Permitir grabación de pantalla para las vistas previas|Autoriser la capture d’écran pour les aperçus|Consenti la registrazione schermo per le anteprime|Permitir gravação da tela para prévias|Włącz nagrywanie ekranu dla podglądów|Önizleme için ekran kaydına izin ver|允许录屏以显示预览|プレビュー用に画面収録を許可|미리보기를 위해 화면 기록 허용
        Approve in Login Items.|In den Anmeldeobjekten erlauben.|Autoriza en Ítems de inicio.|Autorisez dans Ouverture.|Autorizza in Elementi login.|Autorize em Itens de Início.|Zatwierdź w rzeczach otwieranych podczas logowania.|Giriş öğelerinden onaylayın.|请在登录项中批准。|ログイン項目で許可してください。|로그인 항목에서 승인하세요.
        Launch Deck at login|Deck bei Anmeldung starten|Abrir Deck al iniciar sesión|Ouvrir Deck à la connexion|Apri Deck al login|Abrir Deck ao iniciar sessão|Uruchom Deck po zalogowaniu|Girişte Deck’i aç|登录时启动 Deck|ログイン時にDeckを起動|로그인 시 Deck 실행
        Login Items…|Anmeldeobjekte…|Ítems de inicio…|Ouverture…|Elementi login…|Itens de Início…|Rzeczy logowania…|Giriş öğeleri…|登录项…|ログイン項目…|로그인 항목…
        Windows|Fenster|Ventanas|Fenêtres|Finestre|Janelas|Okna|Pencereler|窗口|ウインドウ|윈도우
        All Spaces|Alle Spaces|Todos los Spaces|Tous les espaces|Tutti gli spazi|Todos os Spaces|Wszystkie biurka|Tüm alanlar|所有空间|すべての操作スペース|모든 데스크탑
        Visible and full screen|Sichtbar und Vollbild|Visibles y pantalla completa|Visibles et plein écran|Visibili e a tutto schermo|Visíveis e tela cheia|Widoczne i pełnoekranowe|Görünür ve tam ekran|可见及全屏|表示中とフルスクリーン|보이는 항목 및 전체 화면
        Visible only|Nur sichtbare|Solo visibles|Visibles uniquement|Solo visibili|Apenas visíveis|Tylko widoczne|Yalnızca görünür|仅可见|表示中のみ|보이는 항목만
        All Spaces on this display|Alle Spaces dieses Displays|Todos los Spaces de esta pantalla|Tous les espaces de cet écran|Tutti gli spazi di questo schermo|Todos os Spaces desta tela|Wszystkie biurka tego ekranu|Bu ekrandaki tüm alanlar|本显示器的所有空间|この画面の全操作スペース|이 화면의 모든 데스크탑
        Visible Space on this display|Sichtbarer Space dieses Displays|Space visible de esta pantalla|Espace visible sur cet écran|Spazio visibile su questo schermo|Space visível nesta tela|Widoczne biurko tego ekranu|Bu ekrandaki görünür alan|本显示器的可见空间|この画面の表示中の操作スペース|이 화면의 현재 데스크탑
        Displays|Displays|Pantallas|Écrans|Schermi|Telas|Ekrany|Ekranlar|显示器|ディスプレイ|디스플레이
        All|Alle|Todas|Tous|Tutti|Todas|Wszystkie|Tümü|全部|すべて|모두
        Off|Aus|Desactivado|Désactivé|No|Desativado|Wył.|Kapalı|关闭|オフ|끔
        Edge|Rand|Borde|Bord|Bordo|Borda|Krawędź|Kenar|边缘|端|가장자리
        Left|Links|Izquierda|Gauche|Sinistra|Esquerda|Lewa|Sol|左侧|左|왼쪽
        Right|Rechts|Derecha|Droite|Destra|Direita|Prawa|Sağ|右侧|右|오른쪽
        Position|Position|Posición|Position|Posizione|Posição|Położenie|Konum|位置|位置|위치
        Top|Oben|Arriba|Haut|In alto|Topo|Góra|Üst|顶部|上|위
        Center|Mitte|Centro|Centre|Centro|Centro|Środek|Orta|居中|中央|가운데
        Bottom|Unten|Abajo|Bas|In basso|Base|Dół|Alt|底部|下|아래
        When idle|Bei Inaktivität|En reposo|Au repos|A riposo|Em repouso|W spoczynku|Boştayken|空闲时|待機時|대기 중
        Hide|Ausblenden|Ocultar|Masquer|Nascondi|Ocultar|Ukryj|Gizle|隐藏|隠す|가리기
        Icons only|Nur Symbole|Solo iconos|Icônes seules|Solo icone|Só ícones|Tylko ikony|Yalnız simgeler|仅图标|アイコンのみ|아이콘만
        Icons and short titles|Symbole und Kurztitel|Iconos y títulos cortos|Icônes et titres courts|Icone e titoli brevi|Ícones e títulos curtos|Ikony i krótkie tytuły|Simgeler ve kısa başlıklar|图标和短标题|アイコンと短いタイトル|아이콘과 짧은 제목
        Keep expanded|Ausgeklappt lassen|Mantener abierta|Garder déployée|Mantieni espansa|Manter expandida|Pozostaw rozwinięty|Açık tut|保持展开|展開したまま|펼친 상태 유지
        Expanded width|Breite ausgeklappt|Ancho al expandir|Largeur déployée|Larghezza estesa|Largura expandida|Szerokość po rozwinięciu|Açık genişlik|展开宽度|展開時の幅|펼친 너비
        Group by Space|Nach Space gruppieren|Agrupar por Space|Grouper par espace|Raggruppa per spazio|Agrupar por Space|Grupuj według biurka|Alana göre grupla|按空间分组|操作スペース別にまとめる|데스크탑별 그룹화
        Show window numbers|Fensternummern anzeigen|Mostrar números de ventana|Afficher les numéros de fenêtre|Mostra numeri finestre|Mostrar números das janelas|Pokaż numery okien|Pencere numaralarını göster|显示窗口编号|ウインドウ番号を表示|윈도우 번호 보기
        Adjust windows to fit Sidebar|Fenster an Seitenleiste anpassen|Ajustar ventanas a la barra lateral|Adapter les fenêtres à la barre latérale|Adatta le finestre alla barra laterale|Ajustar janelas à barra lateral|Dopasuj okna do paska bocznego|Pencereleri kenar çubuğuna uydur|调整窗口以避开侧边栏|サイドバーに合わせて窓を調整|사이드바에 맞춰 윈도우 조정
        Swipe toward the edge to hide temporarily. Hover at the edge to restore.|Zum Ausblenden zum Rand wischen. Zum Einblenden auf den Rand zeigen.|Desliza al borde para ocultar. Acerca el puntero al borde para volver a mostrar.|Balayez vers le bord pour masquer. Survolez le bord pour réafficher.|Scorri verso il bordo per nascondere. Punta al bordo per ripristinare.|Deslize até a borda para ocultar. Passe o cursor na borda para restaurar.|Przesuń do krawędzi, aby ukryć. Wskaż krawędź, aby przywrócić.|Gizlemek için kenara kaydırın. Göstermek için imleci kenara getirin.|滑向边缘暂时隐藏。指针移至边缘即可恢复。|端にスワイプして一時的に隠し、端にポインタを置くと再表示します。|가장자리로 쓸어 숨깁니다. 가장자리에 포인터를 놓으면 다시 나타납니다.
        Full screen|Vollbild|Pantalla completa|Plein écran|Schermo intero|Tela cheia|Pełny ekran|Tam ekran|全屏|フルスクリーン|전체 화면
        Group |Gruppe |Grupo |Groupe |Gruppo |Grupo |Grupa |Grup |分组 |グループ |그룹\u{20}
        No windows|Keine Fenster|Sin ventanas|Aucune fenêtre|Nessuna finestra|Sem janelas|Brak okien|Pencere yok|无窗口|ウインドウなし|윈도우 없음
        Pin to group |Anheften an Gruppe |Anclar al grupo |Épingler au groupe |Fissa al gruppo |Fixar no grupo |Przypnij do grupy |Gruba sabitle |固定到分组 |グループに固定 |그룹에 고정\u{20}
        Unpin|Loslösen|Desanclar|Détacher|Rimuovi dai fissati|Desafixar|Odepnij|Sabitlemeyi kaldır|取消固定|固定を解除|고정 해제
        Close settings|Einstellungen schließen|Cerrar ajustes|Fermer les réglages|Chiudi impostazioni|Fechar ajustes|Zamknij ustawienia|Ayarları kapat|关闭设置|設定を閉じる|설정 닫기
        Restore window|Fenster wiederherstellen|Restaurar ventana|Restaurer la fenêtre|Ripristina finestra|Restaurar janela|Przywróć okno|Pencereyi geri yükle|恢复窗口|ウインドウを戻す|윈도우 복원
        Minimize window|Fenster minimieren|Minimizar ventana|Réduire la fenêtre|Riduci finestra|Minimizar janela|Minimalizuj okno|Pencereyi küçült|最小化窗口|ウインドウを最小化|윈도우 최소화
        Close window|Fenster schließen|Cerrar ventana|Fermer la fenêtre|Chiudi finestra|Fechar janela|Zamknij okno|Pencereyi kapat|关闭窗口|ウインドウを閉じる|윈도우 닫기
        Show app|App einblenden|Mostrar app|Afficher l’app|Mostra app|Mostrar app|Pokaż aplikację|Uygulamayı göster|显示应用|アプリを表示|앱 보기
        Hide app|App ausblenden|Ocultar app|Masquer l’app|Nascondi app|Ocultar app|Ukryj aplikację|Uygulamayı gizle|隐藏应用|アプリを隠す|앱 가리기
        Quit |Beenden |Salir de |Quitter |Esci da |Encerrar |Zakończ |Çıkış |退出 |終了 |종료\u{20}
        Hide temporarily|Vorübergehend ausblenden|Ocultar temporalmente|Masquer temporairement|Nascondi temporaneamente|Ocultar temporariamente|Ukryj tymczasowo|Geçici olarak gizle|暂时隐藏|一時的に隠す|일시적으로 가리기
        Sidebar settings…|Einstellungen der Seitenleiste…|Ajustes de la barra lateral…|Réglages de la barre latérale…|Impostazioni barra laterale…|Ajustes da barra lateral…|Ustawienia paska bocznego…|Kenar çubuğu ayarları…|侧边栏设置…|サイドバー設定…|사이드바 설정…
        Settings|Einstellungen|Ajustes|Réglages|Impostazioni|Ajustes|Ustawienia|Ayarlar|设置|設定|설정
        Settings…|Einstellungen…|Ajustes…|Réglages…|Impostazioni…|Ajustes…|Ustawienia…|Ayarlar…|设置…|設定…|설정…
        Show Classic|Classic anzeigen|Mostrar Classic|Afficher Classic|Mostra Classic|Mostrar Classic|Pokaż Classic|Classic’i göster|显示经典列表|Classicを表示|Classic 보기
        Accessibility…|Bedienungshilfen…|Accesibilidad…|Accessibilité…|Accessibilità…|Acessibilidade…|Dostępność…|Erişilebilirlik…|辅助功能…|アクセシビリティ…|손쉬운 사용…
        Pause ⌘ Tab|⌘ Tab pausieren|Pausar ⌘ Tab|Suspendre ⌘ Tab|Sospendi ⌘ Tab|Pausar ⌘ Tab|Wstrzymaj ⌘ Tab|⌘ Tab’i duraklat|暂停 ⌘ Tab|⌘ Tabを一時停止|⌘ Tab 일시 정지
        Quit Deck|Deck beenden|Salir de Deck|Quitter Deck|Esci da Deck|Encerrar Deck|Zakończ Deck|Deck’ten çık|退出 Deck|Deckを終了|Deck 종료
        Deck · Permission needed|Deck · Zugriff erforderlich|Deck · Permiso necesario|Deck · Autorisation requise|Deck · Permesso richiesto|Deck · Permissão necessária|Deck · Wymagane uprawnienia|Deck · İzin gerekli|Deck · 需要权限|Deck · 許可が必要です|Deck · 권한 필요
        Restart Deck|Deck neu starten|Reiniciar Deck|Relancer Deck|Riavvia Deck|Reiniciar Deck|Uruchom Deck ponownie|Deck’i yeniden başlat|重启 Deck|Deckを再起動|Deck 재시동
        Export…|Exportieren…|Exportar…|Exporter…|Esporta…|Exportar…|Eksportuj…|Dışa aktar…|导出…|書き出す…|내보내기…
        Import…|Importieren…|Importar…|Importer…|Importa…|Importar…|Importuj…|İçe aktar…|导入…|読み込む…|가져오기…
        Settings saved|Einstellungen gespeichert|Ajustes guardados|Réglages enregistrés|Impostazioni salvate|Ajustes salvos|Zapisano ustawienia|Ayarlar kaydedildi|设置已保存|設定を保存しました|설정 저장됨
        Settings imported|Einstellungen importiert|Ajustes importados|Réglages importés|Impostazioni importate|Ajustes importados|Zaimportowano ustawienia|Ayarlar içe aktarıldı|设置已导入|設定を読み込みました|설정 가져옴
        Hold ⌥ and press Tab. This layout is independent of ⌘ Tab.|⌥ halten und Tab drücken. Eigenes Layout unabhängig von ⌘ Tab.|Mantén ⌥ y pulsa Tab. La vista es independiente de ⌘ Tab.|Maintenez ⌥ et appuyez sur Tab. Affichage indépendant de ⌘ Tab.|Tieni premuto ⌥ e premi Tab. La vista è indipendente da ⌘ Tab.|Segure ⌥ e pressione Tab. A visualização independe de ⌘ Tab.|Przytrzymaj ⌥ i naciśnij Tab. Widok jest niezależny od ⌘ Tab.|⌥ basılıyken Tab’a basın. Düzen ⌘ Tab’den bağımsızdır.|按住 ⌥ 并按 Tab。布局独立于 ⌘ Tab。|⌥を押しながらTab。⌘ Tabとは別の表示設定です。|⌥를 누른 채 Tab을 누르세요. 레이아웃은 ⌘ Tab과 별개입니다.
        While switching, W closes, Q quits, M minimizes or restores, H hides or shows and S starts search.|W schließt, Q beendet, M minimiert oder stellt wieder her, H blendet ein oder aus, S sucht.|W cierra, Q sale, M minimiza o restaura, H oculta o muestra y S busca.|W ferme, Q quitte, M réduit ou restaure, H masque ou affiche, S recherche.|W chiude, Q esce, M riduce o ripristina, H nasconde o mostra, S cerca.|W fecha, Q encerra, M minimiza ou restaura, H oculta ou mostra e S busca.|W zamyka, Q kończy, M minimalizuje lub przywraca, H ukrywa lub pokazuje, S szuka.|W kapatır, Q çıkar, M küçültür veya geri yükler, H gizler veya gösterir, S arar.|W 关闭，Q 退出，M 最小化或恢复，H 隐藏或显示，S 搜索。|Wで閉じる、Qで終了、Mで最小化と復元、Hで表示と非表示、Sで検索。|W 닫기, Q 종료, M 최소화 또는 복원, H 가리기 또는 보기, S 검색.
        Hold Fn, type part of a title, then release. Esc cancels.|Fn halten, Titelteil eingeben und loslassen. Esc bricht ab.|Mantén Fn, escribe parte del título y suelta. Esc cancela.|Maintenez Fn, tapez une partie du titre et relâchez. Échap annule.|Tieni premuto Fn, scrivi parte del titolo e rilascia. Esc annulla.|Segure Fn, digite parte do título e solte. Esc cancela.|Przytrzymaj Fn, wpisz część tytułu i puść. Esc anuluje.|Fn tuşunu basılı tutup başlığın bir kısmını yazın ve bırakın. Esc iptal eder.|按住 Fn，输入部分标题后松开。Esc 取消。|Fnを押しながらタイトルの一部を入力し、放します。Escでキャンセル。|Fn을 누른 채 제목 일부를 입력한 후 놓으세요. Esc로 취소합니다.
        Search without holding keys. Enter selects, Esc cancels. May conflict with input switching.|Ohne Halten suchen. Enter wählt, Esc bricht ab. Kann mit dem Tastaturwechsel kollidieren.|Busca sin mantener teclas. Intro selecciona y Esc cancela. Puede coincidir con el cambio de idioma.|Recherchez sans maintenir de touche. Entrée valide, Échap annule. Conflit possible avec le changement de clavier.|Cerca senza tenere premuti i tasti. Invio seleziona, Esc annulla. Possibile conflitto con il cambio tastiera.|Busque sem segurar teclas. Enter seleciona e Esc cancela. Pode conflitar com a troca de teclado.|Szukaj bez przytrzymywania. Enter wybiera, Esc anuluje. Możliwy konflikt ze zmianą klawiatury.|Tuş tutmadan arayın. Enter seçer, Esc iptal eder. Giriş kaynağı değişimiyle çakışabilir.|无需按住按键。回车选择，Esc 取消。可能与切换输入法冲突。|キーを押し続けずに検索。Enterで選択、Escでキャンセル。入力切替と競合する場合があります。|키를 누르고 있지 않아도 됩니다. Enter로 선택하고 Esc로 취소합니다. 입력 소스 전환과 충돌할 수 있습니다.
        Match titles, initials or letters in order. You can add app aliases.|Nach Titel, Initialen oder Buchstabenfolge suchen. App-Kürzel sind möglich.|Busca títulos, iniciales o letras en orden. Admite alias de apps.|Cherchez par titre, initiales ou lettres dans l’ordre. Ajoutez des alias d’apps.|Cerca titoli, iniziali o lettere in ordine. Puoi aggiungere alias.|Busque títulos, iniciais ou letras em ordem. Adicione apelidos aos apps.|Szukaj po tytule, inicjałach lub kolejnych literach. Możesz dodać aliasy.|Başlık, ilk harfler veya sıralı harflerle arayın. Uygulama takma adları ekleyebilirsiniz.|按标题、首字母或有序字母搜索。可添加应用别名。|タイトル、頭文字、文字の並びで検索。アプリに別名を付けられます。|제목, 첫 글자 또는 순서대로 입력한 문자로 검색합니다. 앱 별칭을 추가할 수 있습니다.
        From three letters, one extra or wrong letter is allowed. Exact results rank higher.|Ab drei Zeichen ist ein Tippfehler erlaubt. Exakte Treffer zuerst.|Desde tres letras se admite un error. Primero se muestran las coincidencias exactas.|Dès trois lettres, une erreur est admise. Les résultats exacts passent en tête.|Da tre lettere è ammesso un errore. Prima i risultati esatti.|A partir de três letras, aceita um erro. Resultados exatos primeiro.|Od trzech liter można popełnić jeden błąd. Najpierw dokładne wyniki.|Üç harften itibaren bir hata kabul edilir. Tam eşleşmeler önce gelir.|至少三个字母时允许一处错误，精确结果优先。|3文字以上で1文字の誤りを許容。完全一致を優先します。|세 글자부터 오타 하나를 허용합니다. 정확한 결과가 먼저 표시됩니다.
        Repeat a short search to see the last chosen app first. Saved locally.|Bei erneuter Kurzsuche steht die zuletzt gewählte App oben. Lokal gespeichert.|Al repetir una búsqueda corta, la última app elegida aparece primero. Se guarda en el Mac.|Répétez une recherche courte pour retrouver en tête la dernière app choisie. Stockage local.|Ripeti una ricerca breve per vedere prima l’ultima app scelta. Dati salvati sul Mac.|Ao repetir uma busca curta, o último app escolhido aparece primeiro. Salvo no Mac.|Powtórz krótkie zapytanie, aby zobaczyć wybraną aplikację na początku. Zapis lokalny.|Kısa aramayı tekrarlayınca son seçilen uygulama ilk sırada çıkar. Yerel olarak kaydedilir.|重复短搜索时上次选择的应用排在首位。记录保存在本机。|短い検索を繰り返すと前回選んだアプリが先頭に表示されます。履歴はMacに保存されます。|짧은 검색을 반복하면 마지막으로 고른 앱이 먼저 나옵니다. 기록은 Mac에 저장됩니다.
        Aliases: f=Finder, s=Safari|Kürzel  f=Finder, s=Safari|Alias  f=Finder, s=Safari|Alias  f=Finder, s=Safari|Alias  f=Finder, s=Safari|Apelidos  f=Finder, s=Safari|Aliasy  f=Finder, s=Safari|Takma adlar  f=Finder, s=Safari|别名  f=Finder, s=Safari|別名  f=Finder, s=Safari|별칭  f=Finder, s=Safari
        Filter titles and apps, pause shortcuts in games or move items to the bottom.|Titel und Apps filtern, Kurzbefehle in Spielen pausieren oder Einträge ans Ende setzen.|Filtra títulos y apps, pausa atajos en juegos o mueve elementos al final.|Filtrez les titres et apps, suspendez les raccourcis dans les jeux ou déplacez des éléments en bas.|Filtra titoli e app, sospendi le scorciatoie nei giochi o sposta elementi in fondo.|Filtre títulos e apps, pause atalhos em jogos ou mova itens para o fim.|Filtruj tytuły i aplikacje, wyłącz skróty w grach lub przenieś pozycje na koniec.|Başlık ve uygulamaları filtreleyin, oyunlarda kestirmeleri duraklatın veya öğeleri sona taşıyın.|筛选标题和应用，在游戏中暂停快捷键或将项目移到末尾。|タイトルやアプリを絞り込み、ゲーム中のショートカットを停止したり項目を末尾に移せます。|제목과 앱을 필터링하거나 게임에서 단축키를 끄고 항목을 아래로 보냅니다.
        Change Tab, the app key or search key. Modifiers stay the same.|Tab, App- oder Suchtaste ändern. Sondertasten bleiben gleich.|Cambia Tab, la tecla de app o de búsqueda. Los modificadores se mantienen.|Changez Tab, la touche d’app ou de recherche. Les modificateurs restent identiques.|Cambia Tab, il tasto app o ricerca. I modificatori restano invariati.|Mude Tab, a tecla do app ou de busca. As teclas modificadoras não mudam.|Zmień Tab, klawisz aplikacji lub wyszukiwania. Modyfikatory pozostają bez zmian.|Tab, uygulama veya arama tuşunu değiştirin. Niteleme tuşları aynı kalır.|更改 Tab、应用键或搜索键。修饰键不变。|Tab、アプリ、検索のキーを変更できます。修飾キーは変わりません。|Tab, 앱 또는 검색 키를 바꿉니다. 보조 키는 유지됩니다.
        Right-click to pin to a group. Drag onto a row to reorder apps.|Rechtsklick zum Anheften an eine Gruppe. Zeilen ziehen, um Apps zu sortieren.|Clic derecho para anclar a un grupo. Arrastra las filas para ordenar apps.|Clic droit pour épingler à un groupe. Faites glisser les lignes pour trier les apps.|Clic destro per fissare a un gruppo. Trascina le righe per riordinare le app.|Clique com o botão direito para fixar em um grupo. Arraste as linhas para reordenar.|Kliknij prawym przyciskiem, by przypiąć do grupy. Przeciągnij wiersz, aby zmienić kolejność.|Gruba sabitlemek için sağ tıklayın. Sıralamak için satırları sürükleyin.|右键固定到分组。拖动行可调整应用顺序。|右クリックでグループに固定。行をドラッグして並べ替えます。|우클릭하여 그룹에 고정하고 행을 드래그해 순서를 바꿉니다.
        Groups|Gruppen|Grupos|Groupes|Gruppi|Grupos|Grupy|Gruplar|分组|グループ|그룹
        Hold ⌥ or ⌘, type a number and release. Overrides number shortcuts.|⌥ oder ⌘ halten, Nummer eingeben und loslassen. Ersetzt Zahlenkurzbefehle.|Mantén ⌥ o ⌘, escribe el número y suelta. Sustituye los atajos numéricos.|Maintenez ⌥ ou ⌘, tapez un numéro et relâchez. Remplace les raccourcis numériques.|Tieni ⌥ o ⌘, digita un numero e rilascia. Sostituisce le scorciatoie numeriche.|Segure ⌥ ou ⌘, digite o número e solte. Substitui atalhos numéricos.|Przytrzymaj ⌥ lub ⌘, wpisz numer i puść. Zastępuje skróty z cyframi.|⌥ veya ⌘ basılıyken numara yazıp bırakın. Sayı kestirmelerini geçersiz kılar.|按住 ⌥ 或 ⌘，输入编号后松开。会覆盖数字快捷键。|⌥または⌘を押しながら番号を入力して放します。数字のショートカットを上書きします。|⌥ 또는 ⌘를 누른 채 번호를 입력하고 놓으세요. 숫자 단축키보다 우선합니다.
        Two fingers from the top edge|Zwei Finger vom oberen Rand|Dos dedos desde el borde superior|Deux doigts depuis le bord supérieur|Due dita dal bordo superiore|Dois dedos a partir da borda superior|Dwa palce od górnej krawędzi|Üst kenardan iki parmak|从顶部边缘双指滑动|上端から2本指で操作|위쪽 가장자리에서 두 손가락으로 쓸기
        Start with both fingers in the same blue zone. Slide down beyond it to select, or back up to return. Lift both to switch. Esc cancels.|Beide Finger in dieselbe blaue Zone legen. Nach unten herausgleiten zum Auswählen, zurück nach oben zum Zurückkehren. Beide anheben zum Wechseln. Esc bricht ab.|Pon ambos dedos en la misma zona azul. Desliza hacia abajo para salir y elegir o hacia arriba para volver. Levanta ambos para cambiar. Esc cancela.|Posez les deux doigts dans la même zone bleue. Glissez vers le bas pour en sortir et sélectionner, remontez pour revenir. Levez les doigts pour basculer. Échap annule.|Parti con due dita nella stessa zona blu. Scorri oltre il bordo inferiore per scegliere o risali per tornare. Solleva entrambe per passare. Esc annulla.|Coloque os dois dedos na mesma zona azul. Deslize para fora dela para baixo para selecionar ou suba para voltar. Levante ambos para alternar. Esc cancela.|Połóż oba palce w tym samym niebieskim polu. Przesuń w dół poza pole, by wybrać, lub w górę, by wrócić. Unieś oba palce, aby przełączyć. Esc anuluje.|İki parmağı aynı mavi alana koyun. Seçmek için alanın dışına doğru aşağı, dönmek için yukarı kaydırın. Geçmek için ikisini de kaldırın. Esc iptal eder.|双指放在同一蓝色区域。向下滑出区域选择，上滑返回。抬起双指切换，Esc 取消。|同じ青い領域に2本の指を置きます。下に滑らせて領域を出ると選択、上に戻すと戻ります。両指を離して切替、Escでキャンセル。|두 손가락을 같은 파란 영역에 놓으세요. 아래로 벗어나면 선택하고 위로 밀면 돌아갑니다. 두 손가락을 떼면 전환하고 Esc로 취소합니다.
        Built-in trackpad unavailable|Integriertes Trackpad nicht verfügbar|Trackpad integrado no disponible|Trackpad intégré indisponible|Trackpad integrato non disponibile|Trackpad integrado indisponível|Wbudowany gładzik niedostępny|Yerleşik izleme dörtgeni kullanılamıyor|内置触控板不可用|内蔵トラックパッドが利用できません|내장 트랙패드 사용 불가
        Customize thumbnail size|Miniaturgröße anpassen|Ajustar tamaño de miniaturas|Régler la taille des vignettes|Regola dimensioni miniature|Ajustar tamanho das miniaturas|Dostosuj rozmiar miniatur|Küçük resim boyutunu ayarla|调整缩略图大小|サムネイルのサイズを変更|축소판 크기 조절
        Card|Karte|Tarjeta|Carte|Scheda|Cartão|Karta|Kart|卡片|カード|카드
        Columns|Spalten|Columnas|Colonnes|Colonne|Colunas|Kolumny|Sütunlar|列数|列数|열 수
        Enlarge the selected thumbnail. Requires screen capture access.|Ausgewählte Miniatur vergrößern. Bildschirmaufnahme erforderlich.|Amplía la miniatura elegida. Requiere permiso de grabación de pantalla.|Agrandit la vignette choisie. Autorisation de capture requise.|Ingrandisce la miniatura scelta. Richiede accesso alla registrazione schermo.|Amplia a miniatura selecionada. Requer permissão de gravação da tela.|Powiększa wybraną miniaturę. Wymaga zgody na nagrywanie ekranu.|Seçilen küçük resmi büyütür. Ekran kaydı izni gerekir.|放大所选缩略图。需要录屏权限。|選択したサムネイルを拡大。画面収録の許可が必要です。|선택한 축소판을 확대합니다. 화면 기록 권한이 필요합니다.
        Custom delay|Eigene Verzögerung|Demora personalizada|Délai personnalisé|Ritardo personalizzato|Atraso personalizado|Własne opóźnienie|Özel gecikme|自定义延迟|遅延を指定|사용자 설정 지연
        Delay|Verzögerung|Demora|Délai|Ritardo|Atraso|Opóźnienie|Gecikme|延迟|遅延|지연
        Keyboard|Tastatur|Teclado|Clavier|Tastiera|Teclado|Klawiatura|Klavye|键盘|キーボード|키보드
        Mouse & trackpad|Maus & Trackpad|Ratón y trackpad|Souris et trackpad|Mouse e trackpad|Mouse e trackpad|Mysz i gładzik|Fare ve trackpad|鼠标与触控板|マウスとトラックパッド|마우스 및 트랙패드
        Panels|Panels|Paneles|Panneaux|Pannelli|Painéis|Panele|Paneller|面板|パネル|패널
        Behavior|Verhalten|Comportamiento|Comportement|Comportamento|Comportamento|Zachowanie|Davranış|行为|動作|동작
        Maximum rows|Maximale Zeilenzahl|Máximo de filas|Nombre maximal de lignes|Righe massime|Máximo de linhas|Maksimum wierszy|En fazla satır|最大行数|最大行数|최대 행 수
        Trackpad haptics|Haptisches Feedback am Trackpad|Respuesta háptica del trackpad|Retour haptique du trackpad|Feedback aptico del trackpad|Resposta tátil do trackpad|Reakcja haptyczna gładzika|Trackpad dokunsal geri bildirimi|触控板触感反馈|トラックパッドの触覚フィードバック|트랙패드 햅틱 피드백
        Test|Testen|Probar|Tester|Prova|Testar|Testuj|Dene|测试|テスト|테스트
        Haptic strength|Feedbackstärke|Intensidad de respuesta|Intensité du retour|Intensità feedback|Intensidade da resposta|Siła reakcji|Geri bildirim şiddeti|反馈强度|フィードバックの強さ|피드백 강도
        Medium|Mittel|Media|Moyen|Medio|Média|Średnia|Orta|中|中|중간
        Strong|Stark|Fuerte|Fort|Forte|Forte|Silna|Güçlü|强|強|강함
        Three Force Touch patterns for window switching. Rest a finger on the trackpad and press Test. The feel depends on your model.|Drei Force Touch-Muster. Zum Testen einen Finger auf das Trackpad legen. Das Gefühl hängt vom Modell ab.|Tres patrones Force Touch. Apoya un dedo en el trackpad y pulsa Probar. La sensación depende del modelo.|Trois motifs Force Touch. Posez un doigt sur le trackpad et cliquez sur Tester. Le ressenti varie selon le modèle.|Tre impulsi Force Touch. Appoggia un dito sul trackpad e premi Prova. La sensazione varia in base al modello.|Três padrões Force Touch. Apoie um dedo no trackpad e clique em Testar. A sensação varia conforme o modelo.|Trzy wzory Force Touch. Połóż palec na gładziku i kliknij Testuj. Efekt zależy od modelu.|Üç Force Touch deseni. Parmağınızı trackpad’e koyup Dene’ye basın. His modele göre değişir.|三种力度触控反馈。将手指放在触控板上并点按“测试”。触感因机型而异。|3種類の感圧タッチ。トラックパッドに指を置いて「テスト」を押します。感触は機種により異なります。|세 가지 Force Touch 패턴입니다. 트랙패드에 손가락을 대고 테스트를 누르세요. 느낌은 모델에 따라 다릅니다.
        Hold ⌘ after ⌘ Tab and type an initial followed by part of the title.|Nach ⌘ Tab die ⌘-Taste halten, Initiale und einen Teil des Titels eingeben.|Tras ⌘ Tab mantén ⌘ y escribe la inicial y parte del título.|Après ⌘ Tab, gardez ⌘ enfoncée et tapez l’initiale puis une partie du titre.|Dopo ⌘ Tab tieni premuto ⌘ e digita l’iniziale seguita da parte del titolo.|Após ⌘ Tab, segure ⌘ e digite a inicial e parte do título.|Po ⌘ Tab przytrzymaj ⌘, wpisz inicjał i część tytułu.|⌘ Tab’den sonra ⌘ basılıyken ilk harfi ve başlığın bir kısmını yazın.|按 ⌘ Tab 后继续按住 ⌘，输入首字母和部分标题。|⌘ Tabの後に⌘を押したまま、頭文字とタイトルの一部を入力します。|⌘ Tab 후 ⌘를 누른 채 첫 글자와 제목 일부를 입력하세요.
        Visibility and behavior|Sichtbarkeit und Verhalten|Visibilidad y comportamiento|Visibilité et comportement|Visibilità e comportamento|Visibilidade e comportamento|Widoczność i zachowanie|Görünürlük ve davranış|显示与行为|表示と動作|표시 및 동작
        Groups and switching|Gruppen und Wechsel|Grupos y cambio de ventanas|Groupes et navigation|Gruppi e passaggio tra finestre|Grupos e alternância|Grupy i przełączanie|Gruplar ve geçiş|分组与切换|グループと切替|그룹 및 전환
        Hints|Hinweise|Pistas|Indices|Suggerimenti|Dicas|Wskazówki|İpuçları|提示|ヒント|힌트
        Corner width|Eckbreite|Ancho de esquina|Largeur du coin|Larghezza angolo|Largura do canto|Szerokość rogu|Köşe genişliği|角区宽度|コーナーの幅|모서리 너비
        Depth from edge|Tiefe ab Rand|Profundidad desde el borde|Profondeur depuis le bord|Profondità dal bordo|Profundidade da borda|Głębokość od krawędzi|Kenardan derinlik|边缘深度|端からの深さ|가장자리 깊이
        Window step|Schritt pro Fenster|Paso entre ventanas|Pas entre fenêtres|Passo tra finestre|Passo entre janelas|Skok między oknami|Pencere adımı|切换步长|切替間隔|윈도우 전환 간격
        Finger spacing limit|Max. Fingerabstand|Distancia máxima entre dedos|Écart maximal des doigts|Distanza massima dita|Distância máxima dos dedos|Maks. odstęp palców|Parmak aralığı sınırı|指间距上限|指の間隔の上限|손가락 간격 제한
        Drag the blue handles to resize. Step uses pad height, finger spacing uses width. ∞ removes the limit.|Blaue Punkte ziehen. Schritt in % der Höhe, Fingerabstand in % der Breite. ∞ hebt das Limit auf.|Arrastra los puntos azules. Paso en % de la altura y distancia en % del ancho. ∞ elimina el límite.|Faites glisser les points bleus. Pas en % de la hauteur, écart en % de la largeur. ∞ supprime la limite.|Trascina i punti blu. Passo in % dell’altezza, distanza in % della larghezza. ∞ elimina il limite.|Arraste os pontos azuis. Passo em % da altura e distância em % da largura. ∞ remove o limite.|Przeciągnij niebieskie punkty. Skok w % wysokości, odstęp w % szerokości. ∞ usuwa limit.|Mavi noktaları sürükleyin. Adım yükseklik, aralık genişlik yüzdesidir. ∞ sınırı kaldırır.|拖动蓝点调整大小。步长按高度百分比，指距按宽度百分比。∞ 表示不限。|青い点をドラッグして調整。間隔は高さ、指の距離は幅に対する割合です。∞で制限なし。|파란 점을 드래그하세요. 전환 간격은 높이, 손가락 간격은 너비 기준 백분율입니다. ∞는 제한 없음입니다.
        Reset|Zurücksetzen|Restablecer|Réinitialiser|Ripristina|Redefinir|Wyzeruj|Sıfırla|重置|リセット|재설정
        Deck · Secure Input|Deck · Sichere Eingabe|Deck · Entrada segura|Deck · Saisie sécurisée|Deck · Inserimento sicuro|Deck · Entrada segura|Deck · Bezpieczne wprowadzanie|Deck · Güvenli giriş|Deck · 安全输入|Deck · セキュア入力|Deck · 보안 입력
        Language|Sprache|Idioma|Langue|Lingua|Idioma|Język|Dil|语言|言語|언어
        Gentle|Leicht|Suave|Léger|Leggero|Leve|Lekka|Hafif|轻|弱|약함
        Sidebar|Seitenleiste|Barra lateral|Barre latérale|Barra laterale|Barra lateral|Pasek boczny|Kenar çubuğu|侧边栏|サイドバー|사이드바
        Sample window|Beispielfenster|Ventana de ejemplo|Fenêtre exemple|Finestra di esempio|Janela de exemplo|Przykładowe okno|Örnek pencere|示例窗口|サンプルウインドウ|예시 윈도우
        Desktop|Schreibtisch|Escritorio|Bureau|Scrivania|Mesa|Biurko|Masaüstü|桌面|デスクトップ|데스크탑

        """
        var table = [String:[String]]()
        for row in rows.split(separator:"\n") {
            let cells = row.components(separatedBy:"|")
            precondition(cells.count == codes.count - 2 && table[cells[0]] == nil)
            table[cells[0]] = cells
        }
        return table
    }()
}
