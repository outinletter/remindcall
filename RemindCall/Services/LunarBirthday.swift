import Foundation
import Observation

/// 인물별로 앱에서 지정한 음력 생일. 지정하면 양력 생일 대신 음력 기준으로 다음 생일을 계산한다.
struct LunarBirthday: Equatable {
    var month: Int
    var day: Int
    var leap: Bool

    /// 양력 생년월일(연도 필요)을 음력 월·일·윤달로 환산한다.
    init?(solar: DateComponents?) {
        guard let solar, let year = solar.year, year > 1900, let month = solar.month, let day = solar.day,
              let date = Calendar(identifier: .gregorian).date(from: DateComponents(year: year, month: month, day: day, hour: 12))
        else { return nil }
        let parts = Calendar(identifier: .chinese).dateComponents([.month, .day], from: date)
        guard let m = parts.month, let d = parts.day else { return nil }
        self.init(month: m, day: d, leap: parts.isLeapMonth ?? false)
    }

    init(month: Int, day: Int, leap: Bool) {
        self.month = month; self.day = day; self.leap = leap
    }

    /// 오늘 이후 가장 가까운 양력 날짜
    func next(from now: Date = .now) -> (date: Date, days: Int, turning: Int?)? {
        var cal = Calendar(identifier: .chinese)
        cal.timeZone = .current
        let greg = Calendar.current
        let today = greg.startOfDay(for: now)
        let thisYear = greg.component(.year, from: today)
        for year in [thisYear - 1, thisYear, thisYear + 1] {
            // 6월 1일은 항상 그 해의 음력 해에 속한다.
            guard let anchor = greg.date(from: DateComponents(year: year, month: 6, day: 1)) else { continue }
            let base = cal.dateComponents([.era, .year], from: anchor)
            for (day, leap) in [(day, leap), (day, false), (min(day, 29), false)] {
                var parts = DateComponents(era: base.era, year: base.year, month: month, day: day)
                parts.isLeapMonth = leap
                guard let date = cal.date(from: parts),
                      cal.component(.day, from: date) == day,
                      cal.component(.month, from: date) == month else { continue }
                let start = greg.startOfDay(for: date)
                if start >= today {
                    return (start, greg.dateComponents([.day], from: today, to: start).day ?? 0, nil)
                }
                break
            }
        }
        return nil
    }

    /// 화면 표시용: "음력 3월 5일", "음력 윤4월 5일"
    var text: String {
        leap ? L("음력 윤\(month)월 \(day)일") : L("음력 \(month)월 \(day)일")
    }
}

@Observable
final class LunarBirthdays {
    static let shared = LunarBirthdays()
    private(set) var enabledKeys: Set<String> = []

    func update(_ profiles: [ContactProfile]) {
        let keys = Set(profiles.filter(\.useLunarBirthday).map(\.phoneKey))
        if keys != enabledKeys { enabledKeys = keys }
    }
}

extension ContactInfo {
    /// 양력 생일을 환산한 음력 날짜(출생 연도가 있을 때)
    var lunarEquivalent: LunarBirthday? { LunarBirthday(solar: birthday) }
    var usesLunar: Bool { allKeys.contains { LunarBirthdays.shared.enabledKeys.contains($0) } }

    /// 음력 기준을 켠 사람은 환산한 음력 생일(윤달은 해당 해에 없으면 평달)로, 아니면 양력 생일로 다음 생일을 계산한다.
    var nextBirthday: (date: Date, days: Int, turning: Int?)? {
        if usesLunar, let lunar = lunarEquivalent, var next = lunar.next() {
            if let year = birthday?.year, year > 1900 {
                next.turning = Calendar.current.component(.year, from: next.date) - year
            }
            return next
        }
        return birthday?.nextBirthday()
    }
}
