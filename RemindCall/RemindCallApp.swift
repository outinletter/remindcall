import SwiftData
import SwiftUI

@main
struct RemindCallApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    private let container = Store.makeContainer()
    @State private var language = LanguageManager.shared

    init() {
        NotificationManager.shared.setup(container: container)
        Store.shared = container
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(\.locale, language.locale)
                .id(language.code)
                .onChange(of: language.code) {
                    if Demo.isOn { Demo.seed(container.mainContext) }
                }
        }
        .modelContainer(container)
    }
}
