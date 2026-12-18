import SwiftData
import SwiftUI

/// 아이폰 통화 화면 배치: 위에 이름·번호, 가운데 카드, 아래 액션 버튼.
/// 실제 통화는 시스템 전화 앱이 처리한다. (음소거·키패드 같은 통화 제어 버튼은 두지 않는다.)
struct CallCardView: View {
    let contact: ContactInfo

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Query private var notes: [ContactNote]
    @Query private var calls: [CallLog]
    @Query private var profiles: [ContactProfile]

    @AppStorage("postCallEnabled") private var postCallEnabled = false
    @AppStorage("postCallMinutes") private var postCallMinutes = 10

    @State private var memoDraft = ""
    @FocusState private var memoFocused: Bool
    @State private var memoRequest = 0
    @State private var showTagEditor = false
    @State private var showNumberPicker = false
    @State private var showMessagePicker = false

    // 오른쪽 스와이프·아래로 끌어내리기로 닫기
    @State private var dragOffset: CGSize = .zero
    @State private var dragMode = DragMode.undecided
    @State private var scrollY: CGFloat = 0

    private enum DragMode { case undecided, horizontal, vertical, ignored }

    init(contact: ContactInfo) {
        self.contact = contact
        let keys = contact.allKeys
        _notes = Query(filter: #Predicate<ContactNote> { keys.contains($0.phoneKey) },
                       sort: \.createdAt, order: .reverse)
        _calls = Query(filter: #Predicate<CallLog> { keys.contains($0.phoneKey) },
                       sort: \.calledAt, order: .reverse)
        _profiles = Query(filter: #Predicate<ContactProfile> { keys.contains($0.phoneKey) })
    }

    private func toggleLunar() {
        let profile = profiles.first ?? {
            let new = ContactProfile(phoneKey: contact.primaryKey)
            context.insert(new)
            return new
        }()
        profile.useLunarBirthday.toggle()
        try? context.save()
        LunarBirthdays.shared.update((try? context.fetch(FetchDescriptor<ContactProfile>())) ?? [])
    }

    private var tags: [String] { profiles.first?.tags ?? [] }

    private var lastContact: Date? {
        [calls.first?.calledAt, notes.first?.createdAt].compactMap { $0 }.max()
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [contact.tint.opacity(colorScheme == .dark ? 0.85 : 0.35), Color(.systemBackground)],
                           startPoint: .top, endPoint: .center)
                .background(Color(.systemBackground))
                .ignoresSafeArea()

            VStack(spacing: 0) {
                header
                ScrollViewReader { scroller in
                ScrollView {
                    VStack(spacing: 14) {
                        PhoneCard(phones: contact.phones, onCall: call)
                        BirthdayCard(next: contact.nextBirthday, birthDate: contact.birthday, lunar: contact.lunarEquivalent, usesLunar: contact.usesLunar, onToggleLunar: toggleLunar)
                        if SajuSetting.shared.isOn {
                            if let info = BirthInfo(contact.birthday) { BirthInfoCard(info: info) }
                        } else if let birthday = contact.birthday, let sign = StarSign(birthday) {
                            StarSignCard(sign: sign, info: BirthInfo(birthday))
                        }
                        MemoCard(notes: notes, draft: $memoDraft, focused: $memoFocused,
                                 onDelete: { context.delete($0) }, onSave: saveMemo)
                            .id("memo")
                        TagCard(tags: tags, onEdit: { showTagEditor = true })
                        HistoryCard(calls: calls)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 44)
                    .background(GeometryReader { proxy in
                        Color.clear.preference(key: ScrollOffsetKey.self,
                                               value: proxy.frame(in: .named("cardScroll")).minY)
                    })
                }
                .coordinateSpace(name: "cardScroll")
                .onPreferenceChange(ScrollOffsetKey.self) { scrollY = $0 }
                .scrollDismissesKeyboard(.interactively)
                // 아래 '메모' 버튼: 메모란으로 이동해 바로 입력
                .onChange(of: memoRequest) {
                    withAnimation(reduceMotion ? nil : .default) { scroller.scrollTo("memo", anchor: .top) }
                    memoFocused = true
                }
                }
                // 입력 중에는 키보드 위 공간을 메모에 쓴다.
                if !memoFocused { actionBar }
            }
        }
        .offset(dragOffset)
        .background(Color(.systemBackground).ignoresSafeArea())
        .simultaneousGesture(dismissGesture)
        .sensoryFeedback(.success, trigger: notes.count) { old, new in new > old }
        .sensoryFeedback(.impact, trigger: isFavorite)
        // 저장을 누르지 않고 벗어나거나 화면을 닫아도 적은 내용은 남긴다.
        .onChange(of: memoFocused) { _, isOn in if !isOn { saveMemo() } }
        .onDisappear(perform: saveMemo)
        .sheet(isPresented: $showTagEditor) {
            TagEditorView(tags: tags) { newTags in
                if let profile = profiles.first {
                    profile.tags = newTags
                } else {
                    let profile = ContactProfile(phoneKey: contact.primaryKey)
                    profile.tags = newTags
                    context.insert(profile)
                }
            }
        }
        .confirmationDialog("전화할 번호", isPresented: $showNumberPicker, titleVisibility: .visible) {
            ForEach(contact.phones, id: \.self) { phone in
                Button("\(phone.label) \(phone.number)") { call(phone) }
            }
        }
        .confirmationDialog("메시지 보낼 번호", isPresented: $showMessagePicker, titleVisibility: .visible) {
            ForEach(contact.phones, id: \.self) { phone in
                Button("\(phone.label) \(phone.number)") { message(phone) }
            }
        }
    }

    private func saveMemo() {
        let text = memoDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        memoDraft = ""
        context.insert(ContactNote(phoneKey: contact.primaryKey, body: text))
    }

    /// 이름 아래에 생일·띠(또는 별자리)·D-day를 알약 모양으로 요약한다.
    private var heroChips: some View {
        let chips = heroChipItems
        return Group {
            if !chips.isEmpty {
                FlowLayout(spacing: 8) {
                    ForEach(chips, id: \.text) { chip in
                        HStack(spacing: 4) {
                            if let icon = chip.icon { Text(verbatim: icon).accessibilityHidden(true) }
                            Text(verbatim: chip.text)
                        }
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(chip.urgent ? Color.primary : Color.primary.opacity(0.85))
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(chip.urgent ? Color.orange.opacity(0.28) : Color.primary.opacity(0.08), in: Capsule())
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.top, 4)
            }
        }
    }

    private var heroChipItems: [(icon: String?, text: String, urgent: Bool)] {
        var items: [(icon: String?, text: String, urgent: Bool)] = []
        let locale = LanguageManager.shared.locale
        if let next = contact.nextBirthday {
            if let b = contact.birthday, let y = b.year, y > 1900, let m = b.month, let d = b.day {
                items.append(("🎂", "\(y).\(m).\(d)", false))
            } else {
                items.append(("🎂", next.date.formatted(.dateTime.month().day().locale(locale)), false))
            }
            if SajuSetting.shared.isOn, let info = BirthInfo(contact.birthday) {
                items.append((info.animal, info.animalName, false))
            } else if let sign = StarSign(contact.birthday) {
                items.append((sign.symbol, sign.name, false))
            }
            items.append((nil, next.days == 0 ? L("오늘!") : "D-\(next.days)", next.days <= 7))
        }
        return items
    }

    private var header: some View {
        VStack(spacing: 6) {
            AvatarView(contact: contact, size: 88)
                .padding(.top, 24)
            Text(contact.name)
                .font(.largeTitle.weight(.semibold))
                .multilineTextAlignment(.center)
            if !contact.company.isEmpty {
                Text(contact.company).font(.subheadline).foregroundStyle(.secondary)
            }
            heroChips
            Text(lastContact.map { L("마지막 연락 \($0.formatted(.relative(presentation: .named).locale(LanguageManager.shared.locale)))") } ?? L("아직 연락 기록 없음"))
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
        .overlay(alignment: .topLeading) {
            // 아래로 끌어 닫기와 같은 방향을 알려 주는 표준 닫기 버튼
            Button { dismiss() } label: {
                Image(systemName: "chevron.down")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Color.primary.opacity(0.8))
                    .padding(16)
            }
            .accessibilityLabel("닫기")
        }
        .overlay(alignment: .topTrailing) {
            HStack(spacing: 0) {
            ShareLink(item: ([contact.name] + contact.phones.map(\.number)).joined(separator: "\n")) {
                Image(systemName: "square.and.arrow.up")
                    .font(.title3)
                    .foregroundStyle(Color.primary.opacity(0.8))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .padding(.vertical, 7)
            .accessibilityLabel("공유")
            Button(action: toggleFavorite) {
                Image(systemName: isFavorite ? "star.fill" : "star")
                    .font(.title2)
                    .foregroundStyle(isFavorite ? .yellow : Color.primary.opacity(0.8))
                    .padding(16)
            }
            .accessibilityLabel(isFavorite ? L("즐겨찾기에서 제거") : L("즐겨찾기에 추가"))
            }
        }
    }

    private var dismissGesture: some Gesture {
        DragGesture(minimumDistance: 40)
            .onChanged { value in
                let w = value.translation.width, h = value.translation.height
                if dragMode == .undecided {
                    // 방향이 분명할 때만 닫기 동작으로 본다(대각선·스크롤 중 오작동 방지)
                    if abs(w) > abs(h) * 2 {
                        dragMode = w > 0 ? .horizontal : .ignored
                    } else if abs(h) < abs(w) * 2 {
                        dragMode = .ignored
                    } else {
                        // 아래로 끌어내리기는 카드 목록이 맨 위일 때만
                        dragMode = (h > 0 && scrollY >= -1) ? .vertical : .ignored
                    }
                }
                switch dragMode {
                case .horizontal: dragOffset = CGSize(width: max(0, w), height: 0)
                case .vertical: dragOffset = CGSize(width: 0, height: max(0, h))
                default: break
                }
            }
            .onEnded { value in
                let close = (dragMode == .horizontal && (value.translation.width > 170 || value.predictedEndTranslation.width > 450))
                    || (dragMode == .vertical && (value.translation.height > 220 || value.predictedEndTranslation.height > 600))
                dragMode = .undecided
                if close {
                    dismiss()
                } else {
                    withAnimation(reduceMotion ? nil : .spring(duration: 0.3)) { dragOffset = .zero }
                }
            }
    }

    private var isFavorite: Bool { profiles.first?.isFavorite ?? false }

    private func toggleFavorite() {
        if let profile = profiles.first {
            profile.isFavorite.toggle()
        } else {
            let profile = ContactProfile(phoneKey: contact.primaryKey)
            profile.isFavorite = true
            context.insert(profile)
        }
    }

    private var actionBar: some View {
        HStack(spacing: 36) {
            ActionButton(symbol: "message.fill", title: "메시지", tint: Color.primary.opacity(0.14), symbolColor: .primary) {
                if contact.phones.count > 1 {
                    showMessagePicker = true
                } else if let phone = contact.phones.first {
                    message(phone)
                }
            }
            .disabled(contact.phones.isEmpty)
            ActionButton(symbol: "phone.fill", title: "전화", tint: .green, size: 76) {
                // 탭하면 첫 번호로 바로 건다. 다른 번호는 길게 눌러 고른다.
                if let phone = contact.phones.first { call(phone) }
            }
            .disabled(contact.phones.isEmpty)
            .contextMenu {
                if contact.phones.count > 1 {
                    ForEach(contact.phones, id: \.self) { phone in
                        Button("\(phone.label) \(phone.number)") { call(phone) }
                    }
                }
            }
            ActionButton(symbol: "square.and.pencil", title: "메모", tint: Color.primary.opacity(0.14), symbolColor: .primary) {
                memoRequest += 1
            }
        }
        .padding(.top, 10)
        .padding(.bottom, 14)
    }

    /// 시스템 메시지 앱으로 넘긴다(앱은 문자를 읽거나 보내지 않는다).
    private func message(_ phone: PhoneEntry) {
        let number = phone.number.filter { $0.isNumber || $0 == "+" }
        if let url = URL(string: "sms:\(number)") { openURL(url) }
    }

    private func call(_ phone: PhoneEntry) {
        let key = phone.key.isEmpty ? contact.primaryKey : phone.key
        PendingCall.shared.begin(key: key, name: contact.name)
        let dial = phone.number.filter { $0.isNumber || $0 == "+" }
        if let url = URL(string: "tel://\(dial)") { openURL(url) }
    }
}

private struct ScrollOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

private struct ActionButton: View {
    let symbol: String
    let title: LocalizedStringKey
    let tint: Color
    var size: CGFloat = 64
    var symbolColor: Color = .white
    let action: () -> Void

    var body: some View {
        VStack(spacing: 6) {
            Button(action: action) {
                Image(systemName: symbol)
                    .font(.system(size: size * 0.36, weight: .semibold))
                    .foregroundStyle(symbolColor)
                    .frame(width: size, height: size)
                    .background(tint, in: Circle())
            }
            .accessibilityLabel(Text(title))
            Text(title).font(.caption).foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
    }
}
