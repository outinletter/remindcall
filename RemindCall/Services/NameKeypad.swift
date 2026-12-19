import Foundation

/// 키패드 숫자로 이름 찾기. 로마자는 키의 ABC, 한글은 초성(천지인 자음 배열), 일본어는 가나 행(あ1 か2 …).
enum NameKeypad {
    private static let map: [Character: Character] = {
        let groups: [Character: String] = [
            "2": "abc", "3": "def", "4": "ghiㄱㅋㄲ", "5": "jklㄴㄹ", "6": "mnoㄷㅌㄸ",
            "7": "pqrsㅂㅍㅃ", "8": "tuvㅅㅎㅆ", "9": "wxyzㅈㅊㅉ", "0": "ㅇㅁ",
        ]
        return Dictionary(groups.flatMap { key, letters in letters.map { ($0, key) } }, uniquingKeysWith: { first, _ in first })
    }()

    /// 일본 휴대폰 키패드의 행 배열: あ1 か2 さ3 た4 な5 は6 ま7 や8 ら9 わ0
    private static let kanaDigit: [String: Character] = [
        "あ": "1", "か": "2", "さ": "3", "た": "4", "な": "5", "は": "6", "ま": "7", "や": "8", "ら": "9", "わ": "0",
    ]

    @MainActor private static var cache: [String: [String]] = [:]

    /// 읽기(히라가나)를 행 숫자열로. 가나가 아닌 글자는 건너뛴다.
    private static func kanaCode(_ reading: String) -> String {
        String(reading.compactMap { ch in JapaneseReading.row(of: String(ch)).flatMap { kanaDigit[$0] } })
    }

    private static func isHangul(_ word: Substring) -> Bool {
        word.unicodeScalars.contains { (0xAC00...0xD7A3).contains($0.value) || (0x3131...0x314E).contains($0.value) }
    }

    /// 이름 전체와 각 단어의 숫자열
    @MainActor private static func codes(for name: String, reading: String) -> [String] {
        let cacheKey = reading.isEmpty ? name : name + "\u{0}" + reading
        if let cached = cache[cacheKey] { return cached }
        let words = name.split(separator: " ").map { word -> String in
            // 한글은 초성, 그 밖의 글자(가나·한자 포함)는 로마자로 바꾼다.
            let text = isHangul(word) ? String(word).choseong
                : (String(word).applyingTransform(.toLatin, reverse: false)?
                    .applyingTransform(.stripDiacritics, reverse: false) ?? String(word))
            return String(text.lowercased().compactMap { map[$0] })
        }
        // 가나 읽기가 있으면(또는 이름 자체가 가나면) 일본식 행 숫자열도 허용한다.
        let kana = reading.isEmpty ? (JapaneseReading.hasKana(name) ? JapaneseReading.hiragana(name) : "") : reading
        let kanaCodes = kana.isEmpty ? [] : [kanaCode(kana)]
        let result = ([words.joined()] + words + kanaCodes).filter { !$0.isEmpty }
        cache[cacheKey] = result
        return result
    }

    @MainActor static func matches(_ name: String, reading: String = "", digits: String) -> Bool {
        codes(for: name, reading: reading).contains { $0.hasPrefix(digits) }
    }
}
