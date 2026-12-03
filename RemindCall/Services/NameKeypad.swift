import Foundation

/// 키패드 숫자로 이름 찾기. 로마자는 키의 ABC, 한글은 초성(천지인 자음 배열).
enum NameKeypad {
    private static let map: [Character: Character] = {
        let groups: [Character: String] = [
            "2": "abc", "3": "def", "4": "ghiㄱㅋㄲ", "5": "jklㄴㄹ", "6": "mnoㄷㅌㄸ",
            "7": "pqrsㅂㅍㅃ", "8": "tuvㅅㅎㅆ", "9": "wxyzㅈㅊㅉ", "0": "ㅇㅁ",
        ]
        return Dictionary(groups.flatMap { key, letters in letters.map { ($0, key) } }, uniquingKeysWith: { first, _ in first })
    }()

    @MainActor private static var cache: [String: [String]] = [:]

    private static func isHangul(_ word: Substring) -> Bool {
        word.unicodeScalars.contains { (0xAC00...0xD7A3).contains($0.value) || (0x3131...0x314E).contains($0.value) }
    }

    /// 이름 전체와 각 단어의 숫자열
    @MainActor private static func codes(for name: String) -> [String] {
        if let cached = cache[name] { return cached }
        let words = name.split(separator: " ").map { word -> String in
            // 한글은 초성, 그 밖의 글자(가나·한자 포함)는 로마자로 바꾼다.
            let text = isHangul(word) ? String(word).choseong
                : (String(word).applyingTransform(.toLatin, reverse: false)?
                    .applyingTransform(.stripDiacritics, reverse: false) ?? String(word))
            return String(text.lowercased().compactMap { map[$0] })
        }
        let result = ([words.joined()] + words).filter { !$0.isEmpty }
        cache[name] = result
        return result
    }

    @MainActor static func matches(_ name: String, digits: String) -> Bool {
        codes(for: name).contains { $0.hasPrefix(digits) }
    }
}
