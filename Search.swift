import Cocoa
extension Entry {
    var hint: String { name.first(where: { $0.isLetter || $0.isNumber }).map { String($0).lowercased() } ?? "" }
}

enum Search {
    static func matches(_ query:String, name:String, title:String, hint:String) -> Bool {
        guard let first = query.first else { return true }
        guard String(first) == hint else { return false }
        var remaining = query.dropFirst()
        for c in (name.lowercased().drop(while: { !$0.isLetter && !$0.isNumber }).dropFirst() + " " + title.lowercased()) {
            if remaining.first == c { remaining = remaining.dropFirst() }
        }
        return remaining.isEmpty
    }
}

extension Pilot {
    func searchKey(_ key:Int64, _ event:CGEvent) -> Bool {
        guard forceSearch || !defaults.bool(forKey:"disableSearch") else { return false }
        if key == 51 {
            if !query.isEmpty { query.removeLast() }
        } else {
            guard let string = NSEvent(cgEvent:event)?.charactersIgnoringModifiers?.lowercased(),
                  string.count == 1, let c = string.first, c.isLetter || c.isNumber else { return false }
            if query.isEmpty { unfiltered = items }
            guard query.count < 64 else { return true }
            var letter = c
            if !forceSearch && !on("smart") && !on("typo") && !on("learn") && query.isEmpty && !unfiltered.contains(where: { $0.hint == string }) {
                let latin:[Int64:Character] = [0:"a",1:"s",2:"d",3:"f",4:"h",5:"g",6:"z",7:"x",8:"c",9:"v",11:"b",12:"q",13:"w",14:"e",15:"r",16:"y",17:"t",31:"o",32:"u",34:"i",35:"p",37:"l",38:"j",40:"k",45:"n",46:"m"]
                letter = latin[key] ?? c
            }
            query.append(letter)
        }
        if !unfiltered.isEmpty {
            if forceSearch || on("smart") || on("typo") {
                items=Smart.ranked(unfiltered,query)
            } else {
                items=unfiltered.filter { Search.matches(query,name:$0.name,title:$0.title,hint:$0.hint) }
                if items.isEmpty && on("learn") {
                    let alternate=Smart.alternateLayout(query)
                    items=unfiltered.filter { Search.matches(alternate,name:$0.name,title:$0.title,hint:$0.hint) }
                }
                if on("learn"), let saved=defaults.string(forKey:"learn."+query),
                   let n=items.firstIndex(where:{ ($0.app.bundleIdentifier ?? $0.name)==saved }) {
                    let chosen=items.remove(at:n)
                    items.insert(chosen,at:0)
                }
            }
        }
        index = 0
        draw()
        return true
    }
}
