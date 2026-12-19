import Foundation

/// 일본어 이름의 읽기(후리가나)와 행(あ행~わ행) 분류. 한자 이름을 かな 기준으로 정렬·검색하기 위한 도우미.
enum JapaneseReading {
    /// 일본 사용자인지: 기기 지역이 일본이거나 앱·시스템 언어가 일본어
    static var isJapaneseUser: Bool {
        if PhoneDisplay.isJapan { return true }
        let app = UserDefaults.standard.string(forKey: "appLanguage") ?? ""
        let first = app.isEmpty ? (Locale.preferredLanguages.first ?? "") : app
        return first.hasPrefix("ja")
    }

    static func hasHan(_ s: String) -> Bool {
        s.unicodeScalars.contains { (0x4E00...0x9FFF).contains($0.value) || (0x3400...0x4DBF).contains($0.value) }
    }

    static func hasKana(_ s: String) -> Bool {
        s.unicodeScalars.contains { (0x3040...0x30FF).contains($0.value) }
    }

    /// 카타카나를 히라가나로, 반각 카나는 전각으로 바꾼다.
    static func hiragana(_ s: String) -> String {
        let full = s.applyingTransform(.fullwidthToHalfwidth, reverse: true) ?? s
        return full.applyingTransform(.hiraganaToKatakana, reverse: true) ?? full
    }

    /// 이름에서 한자의 일본어 읽기를 구한다(CFStringTokenizer, ja). 한자가 없으면 빈 문자열.
    static func guess(_ name: String) -> String {
        guard hasHan(name) else { return "" }
        let cf = name as CFString
        let range = CFRangeMake(0, CFStringGetLength(cf))
        let tokenizer = CFStringTokenizerCreate(nil, cf, range, kCFStringTokenizerUnitWord, Locale(identifier: "ja") as CFLocale)
        var out = ""
        while !CFStringTokenizerAdvanceToNextToken(tokenizer).isEmpty {
            let r = CFStringTokenizerGetCurrentTokenRange(tokenizer)
            let piece = CFStringCreateWithSubstring(nil, cf, r) as String? ?? ""
            if hasHan(piece),
               let latin = CFStringTokenizerCopyCurrentTokenAttribute(tokenizer, kCFStringTokenizerAttributeLatinTranscription) as? String,
               let kana = latin.applyingTransform(.latinToHiragana, reverse: false) {
                out += kana
            } else {
                out += piece
            }
        }
        return hiragana(out).filter { !$0.isWhitespace }
    }

    /// 연락처의 읽기: 입력된 후리가나가 있으면 그것, 없고 일본어 사용자면 추정값
    static func reading(name: String, phoneticFamily: String, phoneticGiven: String) -> String {
        let phonetic = [phoneticFamily, phoneticGiven].filter { !$0.isEmpty }
        if !phonetic.isEmpty {
            let cjk = hasHan(name) || hasKana(name)
            return hiragana((cjk ? phonetic : phonetic.reversed()).joined(separator: cjk ? "" : " ")).filter { !$0.isWhitespace || !cjk }
        }
        guard isJapaneseUser, hasHan(name) else { return "" }
        return guess(name)
    }

    /// 읽기의 첫 글자로 정한 행 이름(あ か さ た な は ま や ら わ). 가나가 아니면 nil.
    static func row(of reading: String) -> String? {
        guard let first = hiragana(reading.trimmingCharacters(in: .whitespaces)).decomposedStringWithCanonicalMapping.unicodeScalars.first,
              (0x3041...0x3093).contains(first.value) else { return nil }
        let ch = Character(first)
        for (title, set) in rows where set.contains(ch) { return title }
        return nil
    }

    static let rowTitles = ["あ", "か", "さ", "た", "な", "は", "ま", "や", "ら", "わ"]
    private static let rows: [(String, Set<Character>)] = [
        ("あ", Set("ぁあぃいぅうぇえぉおゔ")), ("か", Set("かきくけこゕゖ")), ("さ", Set("さしすせそ")),
        ("た", Set("たちつってとっ")), ("な", Set("なにぬねの")), ("は", Set("はひふへほ")),
        ("ま", Set("まみむめも")), ("や", Set("ゃやゅゆょよ")), ("ら", Set("らりるれろ")), ("わ", Set("ゎわゐゑをん"))
    ]

    /// 가나 읽기를 로마자로(검색용)
    static func latin(_ reading: String) -> String {
        reading.applyingTransform(.toLatin, reverse: false)?
            .applyingTransform(.stripDiacritics, reverse: false)?.lowercased() ?? ""
    }
}
