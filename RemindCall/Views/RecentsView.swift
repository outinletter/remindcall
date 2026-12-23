import SwiftData
import SwiftUI

/// RemindCall에서 건 통화와 남긴 메모를 연락처별로 묶어 최근 활동순으로 보여 준다.
struct RecentsView: View {
    let store: ContactsStore
    let onSelect: (ContactInfo) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var detailRowHeight: CGFloat = 38
    @State private var selection = Set<String>()
    @State private var editMode = EditMode.inactive
    @State private var confirmClear = false
    @State private var filter = Filter.all
    @State private var expanded = Set<String>()
    @State private var pendingDelete: ContactGroup?

    private enum Filter { case all, calls, notes }
    @Query(sort: \CallLog.calledAt, order: .reverse) private var calls: [CallLog]
    @Query(sort: \ContactNote.createdAt, order: .reverse) private var notes: [ContactNote]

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
                                .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] + 52 }
                                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 8))
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    Button("삭제", role: .destructive) {
                                        if group.events.count > 1 { pendingDelete = group }
                                        else { delete(group) }
                                    }
                                    .tint(.red)
                                }
                            if expanded.contains(group.id), group.events.count > 1, !editMode.isEditing {
                                // 최근 3개만 보이고 나머지는 이 안에서 스크롤
                                ScrollView {
                                    LazyVStack(spacing: 0) {
                                        ForEach(group.events.prefix(30)) { event in
                                            detailRow(event, contact: group.contact)
                                                .contextMenu { Button("삭제", role: .destructive) { delete(event) } }
                                            Divider().padding(.leading, 40)
                                        }
                                    }
                                }
                                .scrollBounceBehavior(.basedOnSize)
                                .frame(maxHeight: detailRowHeight * 3)
                                .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
                                .listRowSeparator(.hidden)
                                .selectionDisabled()
                            }
                        }
                    }
                    .listStyle(.plain)
                    // 안내 문구는 목록 길이와 상관없이 하단에 고정
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        Text("RemindCall에서 건 통화만 표시됩니다 · 부재중은 전화 앱에서")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(.bar)
                    }
                }
            }
            .phoneTheme()
            .navigationTitle("최근")
            .environment(\.editMode, $editMode)
            .toolbar {
                if !(calls.isEmpty && notes.isEmpty) {
                    // 기본 전화 앱처럼 필터는 상단 바 가운데, 제목은 큰 글씨
                    ToolbarItem(placement: .principal) {
                        Picker("보기", selection: $filter) {
                            Text("전체").tag(Filter.all)
                            Text("통화").tag(Filter.calls)
                            Text("filter.notes").tag(Filter.notes)
                        }
                        .pickerStyle(.segmented)
                        .frame(width: editMode.isEditing ? 160 : 200)
                        .onChange(of: filter) { selection.removeAll() }
                    }
                    ToolbarItem(placement: .topBarTrailing) { EditButton() }
                }
                if editMode.isEditing {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("전체 지우기", role: .destructive) { confirmClear = true }
                    }
                    ToolbarItem(placement: .bottomBar) {
                        Button(L("삭제 (\(selection.count))"), role: .destructive) {
                            groups.filter { selection.contains($0.id) }.forEach(delete)
                            selection.removeAll()
                        }
                        .disabled(selection.isEmpty)
                    }
                }
            }
            .confirmationDialog("모든 기록을 지울까요?", isPresented: $confirmClear, titleVisibility: .visible) {
                Button("전체 지우기", role: .destructive) {
                    calls.forEach { context.delete($0) }
                    notes.forEach { context.delete($0) }
                    selection.removeAll()
                    editMode = .inactive
                }
            } message: {
                Text("RemindCall에서 건 통화 기록과 메모가 모두 지워지며 되돌릴 수 없습니다.")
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
        expanded.remove(group.id)
    }

    private func groupRow(_ group: ContactGroup) -> some View {
        let contact = group.contact
        let count = group.events.count
        let isOpen = expanded.contains(group.id)
        let preview = group.events.first { !$0.isCall } ?? group.latest
        // 전화 앱처럼 행을 누르면 발신, 길게 누르면 상세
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
                                    .foregroundStyle(.white, group.latest.isCall ? .green : .yellow)
                                    .offset(x: 3, y: 3)
                            }
                            .accessibilityHidden(true)
                    } else {
                        Image(systemName: group.latest.isCall ? "phone.arrow.up.right" : "note.text")
                            .foregroundStyle(group.latest.isCall ? .green : .yellow)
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
                .frame(minHeight: 62)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if !editMode.isEditing {
                if count > 1 {
                    Button {
                        withAnimation(reduceMotion ? nil : .default) { _ = isOpen ? expanded.remove(group.id) : expanded.insert(group.id).memberAfterInsert }
                    } label: {
                        Image(systemName: isOpen ? "chevron.up" : "chevron.down")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(isOpen ? L("접기") : L("펼치기"))
                } else {
                    Color.clear.frame(width: 44, height: 44) // 시각 열을 맞추기 위한 자리
                }
            }
        }
        .contextMenu {
            if let contact { Button { onSelect(contact) } label: { Label("상세 보기", systemImage: "person.text.rectangle") } }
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
                HStack(spacing: 10) {
                    if let number { Text(number).monospacedDigit().fixedSize() }
                    birthLine(badge, icon: contact.birthdayIcon, accessibilityText: contact.birthdayAccessibilityLabel)
                }
                VStack(alignment: .leading, spacing: 2) {
                    if let number { Text(number).monospacedDigit() }
                    birthLine(badge, icon: contact.birthdayIcon, accessibilityText: contact.birthdayAccessibilityLabel)
                }
            }
            .font(.listMeta)
            .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func birthLine(_ badge: (text: String, urgent: Bool)?, icon: String?, accessibilityText: String? = nil) -> some View {
        if let badge {
            HStack(spacing: 4) {
                if let icon { ZodiacCircle(icon: icon) }
                Text(badge.text).foregroundStyle(badge.urgent ? Color.urgent : Color.secondary)
            }.fixedSize()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText ?? badge.text)
        }
    }

    private func detailRow(_ event: Event, contact: ContactInfo?) -> some View {
        Button {
            // 메모는 내용을 읽는 것이 목적이라 상세 화면을 연다.
            if !event.isCall, let contact { onSelect(contact) }
            else { call(event, contact: contact) }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: event.isCall ? "phone.arrow.up.right" : "note.text")
                    .font(.footnote)
                    .foregroundStyle(event.isCall ? .green : .yellow)
                if !event.text.isEmpty { Text(event.text).font(.listBody).foregroundStyle(.secondary).lineLimit(2) }
                Spacer()
                if !event.isCall { Text(Self.timeText(event.date)).font(.listMeta).foregroundStyle(.secondary) }
            }
            .padding(.leading, 40)
            .frame(minHeight: detailRowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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
