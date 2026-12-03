import AppIntents
import Contacts
import SwiftData
import UIKit

/// Siri·단축어: "RemindCall로 <이름>에게 전화"
struct ContactEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "연락처"
    static let defaultQuery = ContactEntityQuery()

    let id: String
    let name: String
    let number: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: "\(number)")
    }
}

struct ContactEntityQuery: EntityStringQuery {
    private func all() -> [ContactEntity] {
        let status = CNContactStore.authorizationStatus(for: .contacts)
        guard status != .notDetermined, status != .denied, status != .restricted else { return [] }
        return ContactsStore.fetchAll().compactMap { contact in
            contact.phones.first.map { ContactEntity(id: contact.id, name: contact.name, number: $0.number) }
        }
    }

    func entities(for identifiers: [String]) async throws -> [ContactEntity] {
        all().filter { identifiers.contains($0.id) }
    }

    func entities(matching string: String) async throws -> [ContactEntity] {
        all().filter { $0.name.localizedCaseInsensitiveContains(string) }
    }

    /// 말로 부를 수 있는 이름은 즐겨찾기로 한정한다.
    @MainActor func suggestedEntities() async throws -> [ContactEntity] {
        guard let context = Store.shared?.mainContext else { return [] }
        let favorites = (try? context.fetch(FetchDescriptor<ContactProfile>(predicate: #Predicate { $0.isFavorite }))) ?? []
        let keys = Set(favorites.map(\.phoneKey))
        return all().filter { keys.contains(PhoneKey.make($0.number)) }
    }
}

struct CallContactIntent: AppIntent {
    static let title: LocalizedStringResource = "전화 걸기"
    static let openAppWhenRun = true

    @Parameter(title: "연락처")
    var contact: ContactEntity

    @MainActor func perform() async throws -> some IntentResult {
        let dial = contact.number.filter { $0.isNumber || $0 == "+" }
        if let url = URL(string: "tel://\(dial)") {
            if let context = Store.shared?.mainContext {
                context.insert(CallLog(phoneKey: PhoneKey.make(contact.number)))
            }
            await UIApplication.shared.open(url)
        }
        return .result()
    }
}

struct RemindCallShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: CallContactIntent(),
            phrases: [
                "\(.applicationName)로 \(\.$contact)에게 전화",
                "\(.applicationName)로 전화",
            ],
            shortTitle: "전화 걸기",
            systemImageName: "phone.fill"
        )
    }
}
