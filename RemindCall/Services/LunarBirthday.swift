import Foundation
import Observation

/// 인물별로 앱에서 지정한 음력 생일. 지정하면 양력 생일 대신 음력 기준으로 다음 생일을 계산한다.
struct LunarBirthday: Equatable {
    var month: Int
    var day: Int
    var leap: Bool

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
    private(set) var byKey: [String: LunarBirthday] = [:]

    func update(_ profiles: [ContactProfile]) {
        var map: [String: LunarBirthday] = [:]
        for p in profiles where p.lunarMonth > 0 && p.lunarDay > 0 {
            map[p.phoneKey] = LunarBirthday(month: p.lunarMonth, day: p.lunarDay, leap: p.lunarLeap)
        }
        if map != byKey { byKey = map }
    }
}

extension ContactInfo {
    var lunarBirthday: LunarBirthday? {
        for key in allKeys { if let value = LunarBirthdays.shared.byKey[key] { return value } }
        return nil
    }

    /// 음력 생일이 지정돼 있으면 그것을, 아니면 연락처의 양력 생일을 기준으로 다음 생일을 돌려준다.
    var nextBirthday: (date: Date, days: Int, turning: Int?)? {
        if let lunar = lunarBirthday, let next = lunar.next() { return next }
        return birthday?.nextBirthday()
    }
}
