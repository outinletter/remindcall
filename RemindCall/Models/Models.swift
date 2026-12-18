import Foundation
import SwiftData

// CloudKit 동기화 조건: 모든 속성에 기본값, unique 제약 없음.
// 연락처와는 정규화한 전화번호(phoneKey)로 연결한다.

@Model
final class ContactNote {
    var phoneKey: String = ""
    var body: String = ""
    var createdAt: Date = Date()

    init(phoneKey: String, body: String) {
        self.phoneKey = phoneKey
        self.body = body
    }
}

@Model
final class CallLog {
    var phoneKey: String = ""
    var calledAt: Date = Date()

    init(phoneKey: String) {
        self.phoneKey = phoneKey
    }
}

@Model
final class ContactProfile {
    var phoneKey: String = ""
    var tagsText: String = ""
    var isFavorite: Bool = false
    /// 음력 생일(0이면 설정 안 함)
    var lunarMonth: Int = 0
    var lunarDay: Int = 0
    var lunarLeap: Bool = false

    init(phoneKey: String) {
        self.phoneKey = phoneKey
    }

    var tags: [String] {
        get { tagsText.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty } }
        set { tagsText = newValue.joined(separator: ",") }
    }
}

/// 연락처에 없는 번호에 붙이는 이름표 (수신 화면에 표시, Call Directory 확장이 사용)
@Model
final class NumberLabel {
    var number: String = ""
    var label: String = ""
    var createdAt: Date = Date()

    init(number: String, label: String) {
        self.number = number
        self.label = label
    }
}

enum PhoneKey {
    /// 숫자만 남기고, 국가번호 82(0082 포함)는 0으로 바꾼다. (+82 (0)10-1234-5678 → 01012345678)
    static func make(_ raw: String) -> String {
        var digits = raw.filter(\.isNumber)
        if digits.hasPrefix("0082") { digits.removeFirst(2) }
        if digits.hasPrefix("82"), digits.count > 9 {
            digits = "0" + digits.dropFirst(2).drop { $0 == "0" }
        }
        // 이전 버전이 "+82 010…"을 0010…으로 저장한 키
        if digits.hasPrefix("0010"), digits.count == 12 { digits.removeFirst() }
        return digits
    }
}

enum Store {
    /// 단축어(App Intents)에서 통화 기록을 남길 때 쓴다.
    @MainActor static var shared: ModelContainer?
    /// iCloud 저장소를 열지 못해 이 기기에만 저장 중인지
    @MainActor static var isLocalOnly = false

    /// 예전 규칙으로 저장된 번호 키를 현재 규칙으로 맞춘다. 연락처 ID를 키로 쓴 항목은 건드리지 않는다.
    @MainActor static func normalizeKeys(_ context: ModelContext) {
        func fixed(_ key: String) -> String? {
            guard !key.isEmpty, key.allSatisfy(\.isNumber) else { return nil }
            let new = PhoneKey.make(key)
            return new == key ? nil : new
        }
        for item in (try? context.fetch(FetchDescriptor<ContactProfile>())) ?? [] {
            if let key = fixed(item.phoneKey) { item.phoneKey = key }
        }
        for item in (try? context.fetch(FetchDescriptor<ContactNote>())) ?? [] {
            if let key = fixed(item.phoneKey) { item.phoneKey = key }
        }
        for item in (try? context.fetch(FetchDescriptor<CallLog>())) ?? [] {
            if let key = fixed(item.phoneKey) { item.phoneKey = key }
        }
    }

    @MainActor static func makeContainer() -> ModelContainer {
        let schema = Schema([ContactNote.self, CallLog.self, ContactProfile.self, NumberLabel.self])
        if Demo.isOn { return Demo.makeContainer(schema: schema) }
        let cloud = ModelConfiguration(schema: schema, cloudKitDatabase: .automatic)
        if let container = try? ModelContainer(for: schema, configurations: cloud) {
            return container
        }
        isLocalOnly = true
        let local = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
        return try! ModelContainer(for: schema, configurations: local)
    }
}
