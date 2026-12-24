import SwiftData
import SwiftUI

/// RemindCall에서 건 통화와 남긴 메모를 연락처별로 묶어 최근 활동순으로 보여 준다.
struct RecentsView: View {
    let store: ContactsStore
    let onSelect: (ContactInfo) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL
    @State private var selection = Set<String>()
    @State private var editMode = EditMode.inactive
    @State private var confirmClear = false
    @State private var filter = Filter.all
    @State private var pendingDelete: ContactGroup?

    private enum Filter { case all, calls, notes }
    @Query(sort: \CallLog.calledAt, order: .reverse) private var calls: [CallLog]
    @Query(sort: \ContactNote.createdAt, order: .reverse) private var notes: [ContactNote]
    @Query(filter: #Predicate<ContactProfile> { $0.isFavorite }) private var favorites: [ContactProfile]

    private struct Event: Identifiable {
        let id: String
        let key: String
        let date: Date
        let isCall: Bool
        let text: String
        let call: CallLog?
        let note: ContactNote?
    }

    private struct ContactGroup: Identifiable {
        let id: String
        let contact: ContactInfo?
        let events: [Event] // 최신순
        var latest: Event { events[0] }
    }

    /// 같은 연락처(번호가 여러 개여도)는 하나로 묶는다.
    private var clearTitle: String {
        switch filter {
        case .all: L("모든 기록을 지울까요?")
        case .calls: L("통화 기록을 모두 지울까요?")
        case .notes: L("메모를 모두 지울까요?")
        }
    }

    private var clearMessage: String {
        switch filter {
        case .all: L("RemindCall에서 건 통화 기록과 메모가 모두 지워지며 되돌릴 수 없습니다.")
        case .calls: L("RemindCall에서 건 통화 기록이 모두 지워지며 되돌릴 수 없습니다. 메모는 남습니다.")
        case .notes: L("남긴 메모가 모두 지워지며 되돌릴 수 없습니다. 통화 기록은 남습니다.")
        }
    }

    private var groups: [ContactGroup] {
        let callEvents = filter == .notes ? [] : calls.map {
            Event(id: "c-\(String(describing: $0.persistentModelID))", key: $0.phoneKey,
                  date: $0.calledAt, isCall: true, text: $0.calledAt.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened, locale: LanguageManager.shared.locale)), call: $0, note: nil)
        }
        let noteEvents = filter == .calls ? [] : notes.map {
            Event(id: "n-\(String(describing: $0.persistentModelID))", key: $0.phoneKey,
                  date: $0.createdAt, isCall: false, text: $0.body, call: nil, note: $0)
        }
        let grouped = Dictionary(grouping: callEvents + noteEvents) { store.byKey[$0.key]?.id ?? $0.key }
        let all = grouped.map { id, events in
            let sorted = events.sorted { $0.date > $1.date }
            return ContactGroup(id: id, contact: store.byKey[sorted[0].key], events: sorted)
        }
        return Array(all.sorted { $0.latest.date > $1.latest.date }.prefix(100))
    }

    var body: some View {
        NavigationStack {
            Group {
                if calls.isEmpty && notes.isEmpty {
                    ContentUnavailableView("기록이 없습니다", systemImage: "clock",
                                           description: Text("RemindCall에서 건 통화와 남긴 메모가 여기에 표시됩니다."))
                } else {
                    List(selection: $selection) {
                        ForEach(groups) { group in
                            groupRow(group)
                                .themedRow()
                                .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] + 52 }
                                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 8))
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    Button("삭제", role: .destructive) {
                                        if group.events.count > 1 { pendingDelete = group }
                                        else { delete(group) }
                                    }
                                    .tint(.red)
                                }
                        }
                        ListHint(text: "RemindCall에서 건 통화만 표시됩니다 · 부재중은 전화 앱에서")
                            .themedRow()
                    }
                    .listStyle(.plain)
                }
            }
            .pageHeader("최근") {
                if !(calls.isEmpty && notes.isEmpty) {
                    if editMode.isEditing {
                        Button("전체 지우기", role: .destructive) { confirmClear = true }
                            .font(.subheadline)
                            .frame(minHeight: 44)
                        Spacer(minLength: 0)
                    }
                    Picker("보기", selection: $filter) {
                        Text("전체").tag(Filter.all)
                        Text("통화").tag(Filter.calls)
                        Text("filter.notes").tag(Filter.notes)
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: editMode.isEditing ? 150 : 200)
                    .onChange(of: filter) { selection.removeAll() }
                    EditButton().frame(minWidth: 44, minHeight: 44)
                }
            }
            .environment(\.editMode, $editMode)
            .toolbar {
                if editMode.isEditing {
                    ToolbarItem(placement: .bottomBar) {
                        Button(L("삭제 (\(selection.count))"), role: .destructive) {
                            groups.filter { selection.contains($0.id) }.forEach(delete)
                            selection.removeAll()
                        }
                        .disabled(selection.isEmpty)
                    }
                }
            }
            .confirmationDialog(clearTitle, isPresented: $confirmClear, titleVisibility: .visible) {
                Button("전체 지우기", role: .destructive) {
                    if filter != .notes { calls.forEach { context.delete($0) } }
                    if filter != .calls { notes.forEach { context.delete($0) } }
                    selection.removeAll()
                    editMode = .inactive
                }
            } message: {
                Text(clearMessage)
            }
            .confirmationDialog("이 연락처의 기록을 모두 지울까요?",
                                isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
                                titleVisibility: .visible, presenting: pendingDelete) { group in
                Button("삭제", role: .destructive) { delete(group) }
            } message: { _ in
                Text("되돌릴 수 없습니다.")
            }
        }
    }

    private func delete(_ event: Event) {
        if let call = event.call { context.delete(call) }
        if let note = event.note { context.delete(note) }
    }

    private func delete(_ group: ContactGroup) {
        group.events.forEach(delete)
    }

    private func groupRow(_ group: ContactGroup) -> some View {
        let contact = group.contact
        let count = group.events.count
        let preview = group.events.first { !$0.isCall } ?? group.latest
        // 전화 앱처럼 행을 누르면 발신, ⓘ를 누르면 상세
        return HStack(spacing: 0) {
            Button {
                call(group.latest, contact: contact)
            } label: {
                HStack(spacing: 12) {
                    if let contact {
                        AvatarView(contact: contact, size: 40)
                            .overlay(alignment: .bottomTrailing) {
                                Image(systemName: group.latest.isCall ? "phone.arrow.up.right.circle.fill" : "note.text")
                                    .font(.caption2)
                                    .symbolRenderingMode(.palette)
                                    .foregroundStyle(.white, group.latest.isCall ? Color.callGreen : .indigo)
                                    .offset(x: 3, y: 3)
                            }
                            .accessibilityHidden(true)
                    } else {
                        Image(systemName: group.latest.isCall ? "phone.arrow.up.right" : "note.text")
                            .foregroundStyle(group.latest.isCall ? Color.callGreen : .indigo)
                            .frame(width: 40)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        // 시각은 이름 줄에 두어 아랫줄들이 행 너비를 다 쓰게 한다.
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(contact?.displayName ?? group.latest.key).font(.listName).lineLimit(1)
                            if count > 1 { Text(verbatim: "(\(count))").font(.listBody).foregroundStyle(.secondary).fixedSize() }
                            Spacer(minLength: 8)
                            Text(Self.timeText(group.latest.date))
                                .font(.listMeta)
                                .foregroundStyle(.secondary)
                                .fixedSize()
                        }
                        .foregroundStyle(.primary)
                        if !preview.isCall { Text(preview.text).font(.listBody).foregroundStyle(.secondary).lineLimit(1) }
                        if let contact { infoLine(contact) }
                    }
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // 통화·메모 구분 아이콘은 VoiceOver에 값으로 알린다.
            .accessibilityValue(group.latest.isCall ? L("통화") : L("메모"))
            .accessibilityAction(named: Text("상세 보기")) { if let contact { onSelect(contact) } }
            if !editMode.isEditing {
                if let contact {
                    Button { onSelect(contact) } label: {
                        HeaderIcon(name: "info.circle").foregroundStyle(Color.accentColor)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L("상세 보기"))
                } else {
                    Color.clear.frame(width: 44, height: 44) // 시각 열을 맞추기 위한 자리
                }
            }
        }
        .modifier(RecentMenu(contact: contact, favoriteKeys: Set(favorites.map(\.phoneKey)), onSelect: onSelect))
    }

    /// 즐겨찾기 탭과 같은 길게 누르기 메뉴. 연락처에 없는 번호에는 메뉴가 없다.
    private struct RecentMenu: ViewModifier {
        let contact: ContactInfo?
        let favoriteKeys: Set<String>
        let onSelect: (ContactInfo) -> Void

        func body(content: Content) -> some View {
            if let contact {
                content.contactMenu(contact, isFavorite: contact.allKeys.contains(where: favoriteKeys.contains),
                                    onOpen: { onSelect(contact) })
            } else {
                content
            }
        }
    }

    /// 번호 · 띠·생일
    @ViewBuilder
    private func infoLine(_ contact: ContactInfo) -> some View {
        let badge = contact.birthdayBadge
        let number = contact.phones.first?.display
        if badge != nil || number != nil {
            // 한 줄에 다 안 들어가면(큰 글자 크기) 번호 아래로 내린다. 번호는 자르지 않는다.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) {
                    if let number { Text(number).monospacedDigit().fixedSize() }
                    birthLine(badge, icon: contact.birthdayIcon, accessibilityText: contact.birthdayAccessibilityLabel)
                }
                VStack(alignment: .leading, spacing: 2) {
                    if let number { Text(number).monospacedDigit() }
                    birthLine(badge, icon: contact.birthdayIcon, accessibilityText: contact.birthdayAccessibilityLabel)
                }
            }
            .font(.listBody)
            .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func birthLine(_ badge: (text: String, urgent: Bool)?, icon: String?, accessibilityText: String? = nil) -> some View {
        if let badge {
            HStack(spacing: 4) {
                if let icon { ZodiacCircle(icon: icon) }
                Text(badge.text)
                    .font(.listMeta.weight(.semibold))
                    .foregroundStyle(badge.urgent ? Color.urgent : Color.secondary)
            }.fixedSize()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText ?? badge.text)
        }
    }

    /// 전화 앱처럼: 오늘은 시각, 어제, 일주일 안은 요일, 그 전은 날짜
    private static func timeText(_ date: Date) -> String {
        let calendar = Calendar.current
        let locale = LanguageManager.shared.locale
        if calendar.isDateInToday(date) { return date.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: locale)) }
        if calendar.isDateInYesterday(date) { return L("어제") }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: .now)).day ?? 0
        if days > 1, days < 7 { return date.formatted(.dateTime.weekday(.wide).locale(locale)) }
        if calendar.isDate(date, equalTo: .now, toGranularity: .year) { return date.formatted(.dateTime.month(.defaultDigits).day().locale(locale)) }
        return date.formatted(Date.FormatStyle(date: .numeric, time: .omitted, locale: locale))
    }

    private func call(_ event: Event, contact: ContactInfo?) {
        guard !editMode.isEditing else { return }
        if let contact, let phone = contact.phones.first(where: { $0.key == event.key }) ?? contact.phones.first {
            ContactActions.call(phone, contact: contact, context: context, openURL: openURL)
        } else if !event.key.isEmpty, event.key.allSatisfy(\.isNumber), let url = URL(string: "tel://\(event.key)") {
            PendingCall.shared.begin(key: event.key, name: event.key)
            openURL(url)
        }
    }
}
