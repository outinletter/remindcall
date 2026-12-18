import SwiftData
import SwiftUI

struct RootView: View {
    private enum Tab: Hashable { case favorites, recents, contacts, keypad, settings }

    @State private var store = ContactsStore()
    @State private var selected: ContactInfo?
    @State private var tab: Tab = .contacts
    @State private var refreshToken = UUID()

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.modelContext) private var context
    @Query private var profiles: [ContactProfile]
    @Query private var notes: [ContactNote]
    @Query private var labels: [NumberLabel]

    @AppStorage("bdayEnabled") private var bdayEnabled = false
    @AppStorage("bdayHour") private var bdayHour = 9
    @AppStorage("bdayMinute") private var bdayMinute = 0
    @AppStorage("bdayAlert") private var bdayAlert = 0
    @AppStorage("bdaySecondAlert") private var bdaySecondAlert = 1
    @AppStorage("bdayFavoritesOnly") private var bdayFavoritesOnly = false
    @AppStorage("labelEnabled") private var labelEnabled = false

    /// 이 값이 바뀌면 생일 알림을 다시 예약한다.
    private var birthdayKey: String {
        "\(store.contacts.count)|\(bdayEnabled)|\(bdayHour):\(bdayMinute)|\(bdayAlert)|\(bdaySecondAlert)|\(bdayFavoritesOnly)|"
            + "\(profiles.filter(\.isFavorite).count)|\(LunarBirthdays.shared.enabledKeys.count)|\(notes.count)|\(refreshToken)|\(LanguageManager.shared.code)"
    }

    /// 이 값이 바뀌면 이름표 목록을 확장에 다시 전달한다.
    private var labelKey: String {
        "\(labelEnabled)|" + labels.map { $0.number + $0.label }.joined(separator: ";")
    }

    private func updateQuickActions() {
        let order = (UserDefaults.standard.string(forKey: "favContactOrder") ?? "").split(separator: "\n").map(String.init)
        var seen = Set<String>()
        let favorites = profiles.filter(\.isFavorite).compactMap { store.byKey[$0.phoneKey] }
            .filter { seen.insert($0.id).inserted }
            .sorted { (order.firstIndex(of: $0.primaryKey) ?? .max, $0.name) < (order.firstIndex(of: $1.primaryKey) ?? .max, $1.name) }
        QuickActions.update(favorites: favorites)
    }

    private var birthdaysToday: Int {
        store.contacts.filter { $0.nextBirthday?.days == 0 }.count
    }

    var body: some View {
        TabView(selection: $tab) {
            FavoritesView(store: store) { selected = $0 }
                .tabItem { Label("즐겨찾기", systemImage: "star.fill") }
                .badge(birthdaysToday) // 오늘 생일인 사람 수
                .tag(Tab.favorites)
            RecentsView(store: store) { selected = $0 }
                .tabItem { Label("최근", systemImage: "clock.fill") }
                .tag(Tab.recents)
            ContactListView(store: store) { selected = $0 }
                .tabItem { Label("연락처", systemImage: "person.crop.circle.fill") }
                .tag(Tab.contacts)
            KeypadView(store: store) { selected = $0 }
                .tabItem { Label("키패드", systemImage: "circle.grid.3x3.fill") }
                .tag(Tab.keypad)
            SettingsView()
                .tabItem { Label("설정", systemImage: "gearshape.fill") }
                .tag(Tab.settings)
        }
        .task {
            if !Demo.isOn { Store.normalizeKeys(context) }
            await store.requestAndLoad()
            if !Demo.isOn { RemindCallShortcuts.updateAppShortcutParameters() }
        }
        .task(id: profiles.filter(\.useLunarBirthday).map(\.phoneKey).sorted().joined(separator: ",")) {
            LunarBirthdays.shared.update(profiles)
        }
        .task(id: birthdayKey) { if !Demo.isOn { await rescheduleBirthdays() } }
        .task(id: labelKey) {
            guard !Demo.isOn else { return }
            LabelDirectory.sync(labels: labels.map { ($0.number, $0.label) }, enabled: labelEnabled)
        }
        .onChange(of: scenePhase) { _, phase in
            PendingCall.shared.scenePhaseChanged(phase)
            // 홈 화면으로 나갈 때 빠른 메뉴를 즐겨찾기 순서대로 갱신한다.
            if phase == .background, !Demo.isOn { updateQuickActions() }
            if phase == .active {
                refreshToken = UUID()
                // 연락처 앱에서 바뀐 이름·번호·생일을 다시 읽는다.
                Task { await store.requestAndLoad() }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .openContactKey)) { notification in
            if let key = notification.userInfo?["phoneKey"] as? String, let contact = store.byKey[key] {
                selected = contact
            }
        }
        .fullScreenCover(item: $selected) { CallCardView(contact: $0) }
    }

    private func rescheduleBirthdays() async {
        var memos: [String: ContactNote] = [:]
        for note in notes where note.createdAt > (memos[note.phoneKey]?.createdAt ?? .distantPast) {
            memos[note.phoneKey] = note
        }
        await NotificationManager.shared.rescheduleBirthdays(
            contacts: store.contacts,
            enabled: bdayEnabled, hour: bdayHour, minute: bdayMinute, offsets: BirthdayAlert.offsets(first: bdayAlert, second: bdaySecondAlert),
            favoritesOnly: bdayFavoritesOnly,
            favoriteKeys: Set(profiles.filter(\.isFavorite).map(\.phoneKey)),
            memos: memos.mapValues(\.body)
        )
    }
}
