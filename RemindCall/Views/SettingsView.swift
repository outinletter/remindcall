import CallKit
import CloudKit
import SwiftData
import SwiftUI

/// 기능별 켜기/끄기. 알림이 필요한 기능은 켤 때 알림 권한을 요청한다.
struct SettingsView: View {
    @AppStorage("postCallEnabled") private var postCallEnabled = false
    @AppStorage("postCallMinutes") private var postCallMinutes = 10
    @AppStorage("bdayEnabled") private var bdayEnabled = false
    @AppStorage("bdayHour") private var bdayHour = 9
    @AppStorage("bdayMinute") private var bdayMinute = 0
    @AppStorage("bdayAlert") private var bdayAlert = 0
    @AppStorage("bdaySecondAlert") private var bdaySecondAlert = 1
    @AppStorage("bdayFavoritesOnly") private var bdayFavoritesOnly = false
    @AppStorage("labelEnabled") private var labelEnabled = false
    @AppStorage("appTheme") private var themeRaw = AppTheme.system.rawValue

    @Query private var labels: [NumberLabel]
    @Query private var profiles: [ContactProfile]
    @Query private var notes: [ContactNote]
    @Query private var calls: [CallLog]
    @State private var cloudStatus: CKAccountStatus?
    @State private var showDenied = false
    @State private var mailCopied = false
    @State private var directoryStatus: CXCallDirectoryManager.EnabledStatus = .unknown
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            Form {
                themeSection
                postCallSection
                birthdaySection
                sajuSection
                labelSection
                dataSection
                infoSection
            }
            .contentMargins(.top, 8, for: .scrollContent)
            .pageHeader("설정", light: Color(.systemGroupedBackground))
            .alert("알림이 꺼져 있습니다", isPresented: $showDenied) {
                Button("설정 열기") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                Button("취소", role: .cancel) {}
            } message: {
                Text("설정에서 RemindCall의 알림을 허용한 뒤 다시 켜 주세요.")
            }
            .alert("메일 앱을 열 수 없습니다", isPresented: $mailCopied) {
                Button("확인", role: .cancel) {}
            } message: {
                Text("문의 주소를 복사했어요. 원하는 메일 앱에 붙여 넣어 보내 주세요.")
            }
            .task { directoryStatus = await LabelDirectory.status() }
            .task {
                guard !Demo.isOn else { cloudStatus = .available; return }
                cloudStatus = try? await CKContainer(identifier: "iCloud.com.addvalue.remindcall").accountStatus()
            }
            .onChange(of: labelEnabled) {
                Task {
                    // 기능을 켜거나 끈 직후 확장 상태를 다시 확인한다.
                    try? await Task.sleep(for: .seconds(1))
                    directoryStatus = await LabelDirectory.status()
                }
            }
            .onChange(of: postCallEnabled) { _, isOn in
                if !isOn { NotificationManager.shared.cancelPostCall() }
            }
        }
    }

    // MARK: 통화 후 메모 알림

    private var postCallSection: some View {
        Section {
            Toggle("통화 후 메모 알림", isOn: permissionBinding($postCallEnabled))
            if postCallEnabled {
                Picker("알림 시점", selection: $postCallMinutes) {
                    Text("5분 후").tag(5)
                    Text("10분 후").tag(10)
                    Text("30분 후").tag(30)
                    Text("1시간 후").tag(60)
                }
            }
        } header: {
            Text("통화")
        } footer: {
            Text("RemindCall에서 전화를 건 뒤 정한 시간에 알림이 옵니다. 알림을 길게 누르면 바로 메모를 남길 수 있어요.")
        }
    }

    // MARK: 생일 알림

    private var birthdaySection: some View {
        Section {
            Toggle("생일 알림", isOn: permissionBinding($bdayEnabled))
            if bdayEnabled {
                Picker("첫 번째 알림", selection: $bdayAlert) {
                    ForEach(BirthdayAlert.choices, id: \.self) { Text(BirthdayAlert.title($0)).tag($0) }
                }
                Picker("두 번째 알림", selection: $bdaySecondAlert) {
                    Text("없음").tag(-1)
                    ForEach(BirthdayAlert.choices.filter { $0 != bdayAlert }, id: \.self) {
                        Text(BirthdayAlert.title($0)).tag($0)
                    }
                }
                DatePicker("알림 시각", selection: Binding(
                    get: { Calendar.current.date(bySettingHour: bdayHour, minute: bdayMinute, second: 0, of: .now) ?? .now },
                    set: {
                        let parts = Calendar.current.dateComponents([.hour, .minute], from: $0)
                        bdayHour = parts.hour ?? 9
                        bdayMinute = parts.minute ?? 0
                    }
                ), displayedComponents: .hourAndMinute)
                Toggle("즐겨찾기에 있는 사람만", isOn: $bdayFavoritesOnly)
                    .onChange(of: bdayAlert) { _, new in if bdaySecondAlert == new { bdaySecondAlert = -1 } }
            }
        } header: {
            Text("생일")
        } footer: {
            Text("정한 시각에 알림이 옵니다. 앱을 열 때마다 가까운 생일 순으로 최대 50개를 예약합니다.")
        }
    }

    // MARK: 띠·명리

    private var sajuSection: some View {
        Section {
            Toggle("띠·명리 정보 표시", isOn: Binding(get: { SajuSetting.shared.isOn },
                                              set: { SajuSetting.shared.isOn = $0 }))
        } header: {
            Text("표시")
        } footer: {
            Text("끄면 띠와 사주 대신 서양 별자리를 보여 줍니다.")
        }
    }

    // MARK: 모르는 번호 이름표

    private var labelSection: some View {
        Section {
            Toggle("모르는 번호 이름표", isOn: $labelEnabled)
            if labelEnabled {
                NavigationLink {
                    NumberLabelsView()
                } label: {
                    LabeledContent("이름표 관리", value: L("\(labels.count)개"))
                }
                switch directoryStatus {
                case .enabled:
                    Label { Text("전화 앱에서 켜져 있습니다") } icon: {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                    }
                case .disabled:
                    Label { Text("전화 앱에서 아직 꺼져 있습니다") } icon: {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    }
                    Button("전화 설정 열기") { LabelDirectory.openSettings() }
                default:
                    Label("상태 확인 중", systemImage: "ellipsis.circle").foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("수신 전화")
        } footer: {
            Text("연락처에 없는 번호에서 전화가 오면 정해 둔 이름표가 수신 화면에 표시됩니다. 전화 앱 설정에서 RemindCall을 허용해야 합니다.")
        }
    }

    // MARK: 저장 데이터

    private var dataSection: some View {
        Section {
            LabeledContent("iCloud", value: cloudText)
            if !Store.isLocalOnly, cloudStatus == .noAccount || cloudStatus == .restricted {
                Button("iCloud 설정 열기") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
            }
            LabeledContent("즐겨찾기", value: L("\(profiles.filter(\.isFavorite).count)개"))
            LabeledContent("메모", value: L("\(notes.count)개"))
            LabeledContent("통화 기록", value: L("\(calls.count)개"))
        } header: {
            Text("저장 데이터")
        } footer: {
            Text("즐겨찾기·메모·통화 기록은 이 기기와 내 iCloud에 저장됩니다.")
        }
    }

    private var cloudText: String {
        if Store.isTemporary { return L("임시 저장 중 (종료하면 사라짐)") }
        if Store.isLocalOnly { return L("이 기기에만 저장 중") }
        switch cloudStatus {
        case .available: return L("사용 가능")
        case .noAccount: return L("로그인 안 됨")
        case .restricted: return L("제한됨")
        case nil: return L("상태 확인 중")
        default: return L("일시적으로 사용할 수 없음")
        }
    }

    // MARK: 정보

    private var themeSection: some View {
        Section {
            Picker("화면 테마", selection: Binding(
                get: { AppTheme(rawValue: themeRaw) ?? .system },
                set: { themeRaw = $0.rawValue })) {
                ForEach(AppTheme.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
        } header: {
            Text("화면 테마")
        } footer: {
            Text("어둡게를 고르면 iPhone 기본 전화 앱과 같은 어두운 배경을 씁니다.")
        }
    }

    @ViewBuilder
    private var infoSection: some View {
        Section {
            // iOS 표준: 앱별 언어는 시스템 설정 > 앱 > RemindCall > 언어에서 바꾼다.
            Picker(selection: Binding(get: { LanguageManager.shared.code },
                                      set: { LanguageManager.shared.set($0) })) {
                Text("시스템 설정").tag("")
                ForEach(LanguageManager.supported, id: \.self) { Text(LanguageManager.name($0)).tag($0) }
            } label: {
                Label("언어", systemImage: "globe")
            }
            .pickerStyle(.navigationLink)
        } footer: {
            Text("한국어, 영어, 일본어, 중국어(간체)를 지원합니다. 시스템 설정을 고르면 iPhone 언어를 따릅니다.")
        }
        Section("정보") {
            Link(destination: URL(string: "https://outinletter.github.io/privacy-policy/remindcall.html")!) {
                Label("개인정보 처리방침", systemImage: "hand.raised")
            }
            Button {
                let address = "outinaddvalue@gmail.com"
                if let url = URL(string: "mailto:\(address)") {
                    openURL(url) { accepted in
                        if !accepted { UIPasteboard.general.string = address; mailCopied = true }
                    }
                }
            } label: {
                Label("지원 및 문의", systemImage: "envelope")
            }
            LabeledContent("버전", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
        }
    }

    // MARK: 도우미

    /// 켤 때 알림 권한을 요청하고, 거부되어 있으면 안내한다.
    private func permissionBinding(_ isOn: Binding<Bool>) -> Binding<Bool> {
        Binding(
            get: { isOn.wrappedValue },
            set: { newValue in
                guard newValue else { isOn.wrappedValue = false; return }
                Task {
                    if await NotificationManager.shared.requestAuthorization() {
                        isOn.wrappedValue = true
                    } else {
                        showDenied = true
                    }
                }
            }
        )
    }

    private static func hourText(_ hour: Int) -> String {
        let date = Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: .now) ?? .now
        return date.formatted(.dateTime.hour().locale(LanguageManager.shared.locale))
    }
}

// MARK: - 이름표 관리

struct NumberLabelsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \NumberLabel.createdAt, order: .reverse) private var labels: [NumberLabel]
    @State private var editing: NumberLabel?
    @State private var showNew = false

    var body: some View {
        List {
            if labels.isEmpty {
                ContentUnavailableView("이름표가 없습니다", systemImage: "tag",
                                       description: Text("오른쪽 위 +로 번호와 이름표를 추가하세요. 키패드에서 모르는 번호를 입력해도 추가할 수 있어요."))
            }
            ForEach(labels) { item in
                Button { editing = item } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.label).font(.body.weight(.medium)).foregroundStyle(.primary)
                        Text(PhoneDisplay.format(item.number)).font(.subheadline).foregroundStyle(.secondary)
                        if LabelDirectory.e164(item.number) == nil {
                            Text("번호 형식을 확인하세요").font(.caption).foregroundStyle(Color.urgent)
                        }
                    }
                }
            }
            .onDelete { offsets in
                for index in offsets { context.delete(labels[index]) }
            }
        }
        .phoneTheme(light: Color(.systemGroupedBackground))
        .navigationTitle("이름표 관리")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showNew = true } label: { Image(systemName: "plus") }
                    .accessibilityLabel("이름표 추가")
            }
        }
        .sheet(isPresented: $showNew) { LabelEditorView(existing: nil, number: "") }
        .sheet(item: $editing) { LabelEditorView(existing: $0, number: $0.number) }
    }
}

struct LabelEditorView: View {
    let existing: NumberLabel?
    @State var number: String
    @State private var label: String

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focus: Field?
    private enum Field { case number, label }

    init(existing: NumberLabel?, number: String) {
        self.existing = existing
        _number = State(initialValue: number)
        _label = State(initialValue: existing?.label ?? "")
    }

    private var canSave: Bool {
        LabelDirectory.e164(number) != nil && !label.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("전화번호", text: $number)
                        .keyboardType(.phonePad)
                        .focused($focus, equals: .number)
                    TextField("이름표 (예: 배달 기사)", text: $label)
                        .focused($focus, equals: .label)
                        .submitLabel(.done)
                        .onSubmit { focus = nil }
                } footer: {
                    VStack(alignment: .leading, spacing: 4) {
                        if !number.trimmingCharacters(in: .whitespaces).isEmpty, LabelDirectory.e164(number) == nil {
                            Label("번호 형식을 확인하세요", systemImage: "exclamationmark.circle")
                                .foregroundStyle(Color.urgent)
                        }
                        Text("국내 번호는 010-1234-5678처럼, 해외 번호는 +국가번호로 입력하세요.")
                    }
                }
            }
            .navigationTitle(existing == nil ? L("이름표 추가") : L("이름표 편집"))
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("완료") { focus = nil }
                }
                ToolbarItem(placement: .cancellationAction) { Button("취소") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") {
                        let text = label.trimmingCharacters(in: .whitespaces)
                        if let existing {
                            existing.number = number
                            existing.label = text
                        } else {
                            context.insert(NumberLabel(number: number, label: text))
                        }
                        dismiss()
                    }
                    .disabled(!canSave)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// 생일 알림 시점(생일 며칠 전). 캘린더 앱의 생일 알림과 같은 선택지.
enum BirthdayAlert {
    static let choices = [0, 1, 2, 7]

    static func title(_ days: Int) -> String {
        switch days {
        case 0: L("당일")
        case 7: L("1주 전")
        default: L("\(days)일 전")
        }
    }

    /// 저장된 두 값을 겹치지 않는 시점 목록으로
    static func offsets(first: Int, second: Int) -> [Int] {
        Array(Set([first, second].filter { $0 >= 0 })).sorted()
    }
}
