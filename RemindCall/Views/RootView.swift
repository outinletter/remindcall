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
    @State private var showTempStore = false
    @AppStorage("bdayHour") private var bdayHour = 9
    @AppStorage("bdayMinute") private var bdayMinute = 0
    @AppStorage("bdayAlert") private var bdayAlert = 0
    @AppStorage("bdaySecondAlert") private var bdaySecondAlert = 1
    @AppStorage("bdayFavoritesOnly") private var bdayFavoritesOnly = false
    @AppStorage("labelEnabled") private var labelEnabled = false
    @AppStorage("appTheme") private var themeRaw = AppTheme.system.rawValue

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
        // 배지를 누르면 보이는 것과 맞도록 즐겨찾기만 센다.
        let favoriteKeys = Set(profiles.filter(\.isFavorite).map(\.phoneKey))
        return store.contacts.filter { $0.nextBirthday?.days == 0 && $0.allKeys.contains(where: favoriteKeys.contains) }.count
    }

    var body: some View {
        TabView(selection: $tab) {
            FavoritesView(store: store) { selected = $0 }
                .tabItem { Label("즐겨찾기", systemImage: "star.fill") }
                .badge(birthdaysToday) // 오늘 생일인 즐겨찾기 수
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
        .preferredColorScheme((AppTheme(rawValue: themeRaw) ?? .system).colorScheme)
        .onAppear { showTempStore = Store.isTemporary }
        .alert("저장소를 열 수 없습니다", isPresented: $showTempStore) {
            Button("확인", role: .cancel) {}
        } message: {
            Text("임시로 실행 중이라 앱을 종료하면 즐겨찾기·메모·통화 기록이 사라집니다. 기기를 다시 시작한 뒤에도 같으면 앱을 다시 설치해 주세요.")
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
