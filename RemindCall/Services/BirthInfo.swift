import Foundation

/// 띠·명리 표시 여부. 고른 적이 없으면 영어·일본어 화면에서는 끈다(별자리만 표시).
@Observable
final class SajuSetting {
    static let shared = SajuSetting()
    private static let key = "showSaju"
    private var chosen = UserDefaults.standard.object(forKey: SajuSetting.key) as? Bool

    var isOn: Bool {
        get { chosen ?? !["en", "ja"].contains(LanguageManager.shared.locale.language.languageCode?.identifier) }
        set {
            chosen = newValue
            UserDefaults.standard.set(newValue, forKey: Self.key)
        }
    }
}

/// 서양 별자리. 월·일만으로 정해진다.
struct StarSign {
    let index: Int // 0 = 양자리

    init?(_ components: DateComponents?) {
        guard let month = components?.month, let day = components?.day, (1...12).contains(month) else { return nil }
        // 1월부터, 그 달에 별자리가 바뀌는 날
        let starts = [20, 19, 21, 20, 21, 22, 23, 23, 23, 23, 23, 22]
        // 1월 20일 이후는 물병자리(10)
        index = (month + (day >= starts[month - 1] ? 9 : 8)) % 12
    }

    var symbol: String { ["♈️", "♉️", "♊️", "♋️", "♌️", "♍️", "♎️", "♏️", "♐️", "♑️", "♒️", "♓️"][index] }
    var name: String {
        [L("양자리"), L("황소자리"), L("쌍둥이자리"), L("게자리"), L("사자자리"), L("처녀자리"),
         L("천칭자리"), L("전갈자리"), L("사수자리"), L("염소자리"), L("물병자리"), L("물고기자리")][index]
    }
}

/// 양력 생년월일로 계산하는 요일·띠·사주(년·월·일 세 기둥). 태어난 시각이 없어 시주는 다루지 않는다.
struct BirthInfo {
    let date: Date
    /// 60갑자 번호(0 = 甲子)
    let year: Pillar
    let month: Pillar
    let day: Pillar
    /// 태어난 날에 절기(12절)가 바뀐다. 시각을 모르면 월·년 기둥이 달라질 수 있다.
    let isSolarTermDay: Bool

    struct Pillar {
        let stem: Int   // 천간 0...9
        let branch: Int // 지지 0...11

        private static let stems = ["甲", "乙", "丙", "丁", "戊", "己", "庚", "辛", "壬", "癸"]
        private static let branches = ["子", "丑", "寅", "卯", "辰", "巳", "午", "未", "申", "酉", "戌", "亥"]
        private static let stemsKo = ["갑", "을", "병", "정", "무", "기", "경", "신", "임", "계"]
        private static let branchesKo = ["자", "축", "인", "묘", "진", "사", "오", "미", "신", "유", "술", "해"]
        private static let stemsEn = ["Jia", "Yi", "Bing", "Ding", "Wu", "Ji", "Geng", "Xin", "Ren", "Gui"]
        private static let branchesEn = ["Zi", "Chou", "Yin", "Mao", "Chen", "Si", "Wu", "Wei", "Shen", "You", "Xu", "Hai"]

        var hanja: String { Self.stems[stem] + Self.branches[branch] }

        /// 한자를 읽는 법. 일본어·중국어는 한자만 보여 준다.
        func reading(for locale: Locale) -> String? {
            switch locale.language.languageCode?.identifier {
            case "ko": Self.stemsKo[stem] + Self.branchesKo[branch]
            case "en": Self.stemsEn[stem] + "-" + Self.branchesEn[branch]
            default: nil
            }
        }

        /// 오행 번호(0 木, 1 火, 2 土, 3 金, 4 水)
        var stemElement: Int { stem / 2 }
        var branchElement: Int { [4, 2, 0, 0, 2, 1, 1, 2, 3, 3, 2, 4][branch] }
    }

    static let elements = ["木", "火", "土", "金", "水"]
    private static let animals = ["🐭", "🐮", "🐯", "🐰", "🐲", "🐍", "🐴", "🐑", "🐵", "🐔", "🐶", "🐷"]

    /// 띠(입춘 기준 년지)
    var animal: String { Self.animals[year.branch] }
    var animalName: String {
        [L("쥐띠"), L("소띠"), L("호랑이띠"), L("토끼띠"), L("용띠"), L("뱀띠"),
         L("말띠"), L("양띠"), L("원숭이띠"), L("닭띠"), L("개띠"), L("돼지띠")][year.branch]
    }

    var pillars: [Pillar] { [year, month, day] }

    /// 세 기둥 여섯 글자의 오행 개수
    var elementCounts: [Int] {
        var counts = [0, 0, 0, 0, 0]
        for pillar in pillars {
            counts[pillar.stemElement] += 1
            counts[pillar.branchElement] += 1
        }
        return counts
    }

    /// 출생 연도가 없는 생일은 계산할 수 없다.
    init?(_ components: DateComponents?) {
        guard let y = components?.year, let m = components?.month, let d = components?.day, y > 1800 else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        // 절기 판정은 한국 시각 정오(03:00 UTC)를 기준으로 한다.
        guard let date = calendar.date(from: DateComponents(year: y, month: m, day: d, hour: 3)) else { return nil }
        self.date = date

        let julian = date.timeIntervalSince1970 / 86400 + 2440587.5
        let longitude = Self.sunLongitude(julian)
        // 입춘(황경 315°)부터 寅월, 30°마다 다음 달
        let monthIndex = Int((longitude - 315 + 360).truncatingRemainder(dividingBy: 360) / 30)
        let sajuYear = m <= 2 && longitude < 315 ? y - 1 : y
        let yearStem = (sajuYear - 4) % 10
        year = Pillar(stem: yearStem, branch: (sajuYear - 4) % 12)
        month = Pillar(stem: (yearStem * 2 + 2 + monthIndex) % 10, branch: (monthIndex + 2) % 12)
        // 한국 시각 0시~24시 사이에 12절(황경 15°+30°n)을 지나는지 본다.
        func termIndex(_ value: Double) -> Int { Int(((value - 15 + 360).truncatingRemainder(dividingBy: 360)) / 30) }
        isSolarTermDay = termIndex(Self.sunLongitude(julian - 0.5)) != termIndex(Self.sunLongitude(julian + 0.5))
        let dayIndex = (Int(julian.rounded()) + 49) % 60
        day = Pillar(stem: dayIndex % 10, branch: dayIndex % 12)
    }

    /// 태양의 겉보기 황경(도). 절기 판정에 충분한 근사식.
    private static func sunLongitude(_ julian: Double) -> Double {
        let n = julian - 2451545.0
        let mean = 280.460 + 0.9856474 * n
        let anomaly = (357.528 + 0.9856003 * n) * .pi / 180
        let value = mean + 1.915 * sin(anomaly) + 0.020 * sin(2 * anomaly)
        let wrapped = value.truncatingRemainder(dividingBy: 360)
        return wrapped < 0 ? wrapped + 360 : wrapped
    }

    /// "1990년 5월 3일 (목요일)"
    func dateText(_ locale: Locale) -> String {
        var style = Date.FormatStyle(locale: locale, calendar: Calendar(identifier: .gregorian), timeZone: .gmt)
        style = style.year().month(.wide).day().weekday(.wide)
        return date.formatted(style)
    }

    /// "1948.8.26 (목)" — 한 줄에 들어가도록 간략하게
    func shortDateText(_ locale: Locale) -> String {
        let cal = Calendar(identifier: .gregorian)
        var gmt = cal; gmt.timeZone = .gmt
        let c = gmt.dateComponents([.year, .month, .day], from: date)
        var style = Date.FormatStyle(locale: locale, calendar: cal, timeZone: .gmt)
        style = style.weekday(.abbreviated)
        return "\(c.year ?? 0).\(c.month ?? 0).\(c.day ?? 0) (" + date.formatted(style) + ")"
    }
}
