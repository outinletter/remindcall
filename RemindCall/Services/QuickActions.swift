import SwiftData
import UIKit

/// 홈 화면 아이콘을 길게 누르면 즐겨찾기에게 바로 전화.
@MainActor
enum QuickActions {
    private static let type = "call"

    static func update(favorites: [ContactInfo]) {
        UIApplication.shared.shortcutItems = favorites.prefix(4).compactMap { contact in
            guard let phone = contact.phones.first else { return nil }
            return UIApplicationShortcutItem(type: type, localizedTitle: contact.name, localizedSubtitle: phone.number,
                                             icon: UIApplicationShortcutIcon(systemImageName: "phone.fill"),
                                             userInfo: ["number": phone.number as NSString])
        }
    }

    static func perform(_ item: UIApplicationShortcutItem) {
        guard item.type == type, let number = item.userInfo?["number"] as? String,
              let url = URL(string: "tel://\(number.filter { $0.isNumber || $0 == "+" })") else { return }
        Task {
            // 앱이 활성화된 뒤에 전화 화면을 띄운다.
            try? await Task.sleep(for: .milliseconds(600))
            Store.shared?.mainContext.insert(CallLog(phoneKey: PhoneKey.make(number)))
            await UIApplication.shared.open(url)
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        if let item = options.shortcutItem { QuickActions.perform(item) }
        let configuration = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        configuration.delegateClass = QuickActionSceneDelegate.self
        return configuration
    }
}

final class QuickActionSceneDelegate: NSObject, UIWindowSceneDelegate {
    func windowScene(_ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem) async -> Bool {
        QuickActions.perform(shortcutItem)
        return true
    }
}
