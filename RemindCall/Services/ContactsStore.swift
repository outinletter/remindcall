import Contacts
import Observation
import SwiftUI

/// 국내 번호에 하이픈을 넣어 보여 준다. +·*·#가 있으면 입력 그대로 둔다.
enum PhoneDisplay {
    static func format(_ raw: String) -> String {
        guard raw.allSatisfy(\.isNumber), raw.count > 3, raw.count <= 11 else { return raw }
        let head: Int
        if raw.hasPrefix("02") { head = 2 }
        else if raw.hasPrefix("0") { head = 3 }
        else if raw.hasPrefix("1"), raw.count <= 8 { head = 4 }
        else { return raw }
        guard raw.count > head else { return raw }
        let first = String(raw.prefix(head))
        let rest = String(raw.dropFirst(head))
        if head == 4 || rest.count <= 4 { return "\(first)-\(rest)" }
        if rest.count > 8 { return raw }
        let middle = rest.count == 8 ? 4 : 3
        return "\(first)-\(rest.prefix(middle))-\(rest.dropFirst(middle))"
    }
}

struct PhoneEntry: Hashable {
    let label: String
    let number: String
    var display: String { PhoneDisplay.format(number) }
    var key: String { PhoneKey.make(number) }
}

struct ContactInfo: Identifiable, Hashable {
    let id: String
    let name: String
    let company: String
    let phones: [PhoneEntry]
    let birthday: DateComponents?
    let photo: Data?

    /// 번호가 없는 연락처는 연락처 ID를 대신 키로 쓴다.
    var allKeys: [String] {
        let keys = phones.map(\.key).filter { !$0.isEmpty }
        return keys.isEmpty ? [id] : keys
    }
    var primaryKey: String { allKeys[0] }

    var tint: Color {
        let hue = name.unicodeScalars.reduce(0) { ($0 * 31 + Int($1.value)) % 360 }
        return Color(hue: Double(hue) / 360, saturation: 0.6, brightness: 0.5)
    }

    /// VoiceOver용 생일 설명: "쥐띠 생일 1948.8.26"
    var birthdayAccessibilityLabel: String? {
        guard let badge = birthdayBadge else { return nil }
        let kind: String
        if SajuSetting.shared.isOn, let info = BirthInfo(birthday) { kind = info.animalName }
        else if let sign = StarSign(birthday) { kind = sign.name }
        else { kind = "" }
        return [kind, L("생일"), badge.text].filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// 이름이 번호뿐이면 번호 서식으로 보여 준다.
    var displayName: String { PhoneDisplay.format(name) }

    /// 띠(출생 연도 필요) 또는 별자리 아이콘
    var birthdayIcon: String? {
        SajuSetting.shared.isOn ? BirthInfo(birthday)?.animal : StarSign(birthday)?.symbol
    }

    /// 생일 표시 규칙(모든 화면 공통): 오늘 / 30일 이내 D-day / 그 밖에는 날짜
    var birthdayBadge: (text: String, urgent: Bool)? {
        guard let next = nextBirthday else { return nil }
        let animal = "" // 띠·별자리 아이콘은 birthdayIcon으로 따로 그린다.
        if next.days == 0 { return (animal + L("오늘"), true) }
        if next.days <= 30 { return (animal + "D-\(next.days)", next.days <= 7) }
        // 출생 연도가 있으면 "1953.5.9"처럼 간결하게 연도까지 보여 준다.
        if let birth = birthday, let year = birth.year, year > 1900, let month = birth.month, let day = birth.day {
            return (animal + "\(year).\(month).\(day)", false)
        }
        return (animal + next.date.formatted(.dateTime.month().day().locale(LanguageManager.shared.locale)), false)
    }

    func matches(_ query: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespaces)
        if q.isEmpty { return true }
        if name.localizedCaseInsensitiveContains(q) || company.localizedCaseInsensitiveContains(q) { return true }
        if q.allSatisfy({ $0.isNumber || $0 == "-" }) {
            let digits = q.filter(\.isNumber)
            return !digits.isEmpty && phones.contains { $0.key.contains(digits) }
        }
        return name.choseong.contains(q)
    }
}

extension String {
    /// "김철수" → "ㄱㅊㅅ" (한글 이외 글자는 그대로)
    var choseong: String {
        let table = Array("ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ")
        return String(unicodeScalars.map { scalar -> Character in
            if (0xAC00...0xD7A3).contains(scalar.value) {
                return table[Int(scalar.value - 0xAC00) / 588]
            }
            return Character(scalar)
        })
    }
}

extension DateComponents {
    /// 다음 생일 날짜, 남은 일수, 올해 맞는 나이(출생 연도가 있을 때)
    func nextBirthday(from now: Date = .now) -> (date: Date, days: Int, turning: Int?)? {
        guard let month, let day else { return nil }
        let cal = Calendar.current
        let today = cal.startOfDay(for: now)
        let thisYear = cal.component(.year, from: today)
        for year in [thisYear, thisYear + 1] {
            guard let date = cal.date(from: DateComponents(year: year, month: month, day: day)), date >= today else { continue }
            let days = cal.dateComponents([.day], from: today, to: date).day ?? 0
            let turning: Int? = {
                guard let birthYear = self.year, birthYear > 1900 else { return nil }
                return year - birthYear
            }()
            return (date, days, turning)
        }
        return nil
    }
}

@MainActor
@Observable
final class ContactsStore {
    var contacts: [ContactInfo] = []
    /// 번호 키 → 연락처 (최근·즐겨찾기 탭에서 이름을 찾는 데 쓴다)
    var byKey: [String: ContactInfo] = [:]
    var status: CNAuthorizationStatus = CNContactStore.authorizationStatus(for: .contacts)
    var isLoading = false

    var hasAccess: Bool {
        if status == .authorized { return true }
        if #available(iOS 18.0, *), status == .limited { return true }
        return false
    }

    func requestAndLoad() async {
        if Demo.isOn {
            status = .authorized
            contacts = Demo.contacts()
            byKey = Dictionary(contacts.flatMap { contact in contact.allKeys.map { ($0, contact) } },
                               uniquingKeysWith: { first, _ in first })
            return
        }
        // 설정에서 권한을 바꾸고 돌아온 경우도 반영
        status = CNContactStore.authorizationStatus(for: .contacts)
        if status == .notDetermined {
            _ = try? await CNContactStore().requestAccess(for: .contacts)
            status = CNContactStore.authorizationStatus(for: .contacts)
        }
        guard hasAccess else { return }
        isLoading = true
        let loaded = await Task.detached { Self.fetchAll() }.value
        contacts = loaded
        byKey = Dictionary(loaded.flatMap { contact in contact.allKeys.map { ($0, contact) } },
                           uniquingKeysWith: { first, _ in first })
        isLoading = false
    }

    nonisolated static func fetchAll() -> [ContactInfo] {
        let keys: [CNKeyDescriptor] = [
            CNContactFormatter.descriptorForRequiredKeys(for: .fullName),
            CNContactOrganizationNameKey as CNKeyDescriptor,
            CNContactPhoneNumbersKey as CNKeyDescriptor,
            CNContactBirthdayKey as CNKeyDescriptor,
            CNContactThumbnailImageDataKey as CNKeyDescriptor,
        ]
        let request = CNContactFetchRequest(keysToFetch: keys)
        request.sortOrder = .userDefault
        var result: [ContactInfo] = []
        try? CNContactStore().enumerateContacts(with: request) { contact, _ in
            let phones = contact.phoneNumbers.map { value -> PhoneEntry in
                let raw = value.label.map { CNLabeledValue<NSString>.localizedString(forLabel: $0) } ?? ""
                return PhoneEntry(label: raw.isEmpty ? L("전화") : raw, number: value.value.stringValue)
            }
            var name = CNContactFormatter.string(from: contact, style: .fullName) ?? ""
            if name.isEmpty { name = contact.organizationName }
            if name.isEmpty { name = phones.first?.number ?? "" }
            guard !name.isEmpty else { return }
            result.append(ContactInfo(
                id: contact.identifier,
                name: name,
                company: contact.organizationName,
                phones: phones,
                birthday: contact.birthday,
                photo: contact.thumbnailImageData
            ))
        }
        return result
    }
}

/// 십이지·별자리 아이콘을 원으로 감싼 작은 배지
struct ZodiacCircle: View {
    let icon: String
    @ScaledMetric(relativeTo: .footnote) private var diameter: CGFloat = 20
    var body: some View {
        Text(icon)
            .font(.system(size: diameter * 0.6))
            .frame(width: diameter, height: diameter)
            .background(Circle().fill(Color.secondary.opacity(0.18)))
            .accessibilityHidden(true)
    }
}
