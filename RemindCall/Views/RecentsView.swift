import SwiftData
import SwiftUI

/// RemindCall에서 건 통화와 남긴 메모를 시간순으로 보여 준다.
struct RecentsView: View {
    let store: ContactsStore
    let onSelect: (ContactInfo) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL
    @State private var selection = Set<String>()
    @State private var editMode = EditMode.inactive
    @State private var confirmClear = false
    @State private var filter = Filter.all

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

    private var events: [Event] {
        let callEvents = calls.prefix(100).map {
            Event(id: "c-\(String(describing: $0.persistentModelID))", key: $0.phoneKey,
                  date: $0.calledAt, isCall: true, text: L("RemindCall에서 건 통화"), call: $0, note: nil)
        }
        let noteEvents = notes.prefix(100).map {
            Event(id: "n-\(String(describing: $0.persistentModelID))", key: $0.phoneKey,
                  date: $0.createdAt, isCall: false, text: $0.body, call: nil, note: $0)
        }
        let chosen = (filter == .notes ? [] : Array(callEvents)) + (filter == .calls ? [] : Array(noteEvents))
        return Array(chosen.sorted { $0.date > $1.date }.prefix(100))
    }

    var body: some View {
        NavigationStack {
            Group {
                if calls.isEmpty && notes.isEmpty {
                    ContentUnavailableView("기록이 없습니다", systemImage: "clock",
                                           description: Text("RemindCall에서 건 통화와 남긴 메모가 여기에 표시됩니다."))
                } else {
                    List(selection: $selection) {
                        ForEach(events) { event in
                            row(event)
                        }
                        .onDelete { offsets in
                            let list = events
                            offsets.forEach { delete(list[$0]) }
                        }
                        Text("시스템 전화 앱의 통화 기록은 iOS 정책상 볼 수 없어, RemindCall에서 건 통화만 표시됩니다.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .listRowSeparator(.hidden)
                    }
                    .listStyle(.plain)
                }
            }
            .safeAreaInset(edge: .top) {
                if !(calls.isEmpty && notes.isEmpty) {
                    Picker("보기", selection: $filter) {
                        Text("전체").tag(Filter.all)
                        Text("통화").tag(Filter.calls)
                        Text("메모").tag(Filter.notes)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 6)
                    .background(.bar)
                    .onChange(of: filter) { selection.removeAll() }
                }
            }
            .navigationTitle("최근")
            .environment(\.editMode, $editMode)
            .toolbar {
                if !(calls.isEmpty && notes.isEmpty) {
                    ToolbarItem(placement: .topBarTrailing) { EditButton() }
                }
                if editMode.isEditing {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("전체 지우기", role: .destructive) { confirmClear = true }
                    }
                    ToolbarItem(placement: .bottomBar) {
                        Button(L("삭제 (\(selection.count))"), role: .destructive) {
                            let chosen = events.filter { selection.contains($0.id) }
                            chosen.forEach(delete)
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
        }
    }

    private func delete(_ event: Event) {
        if let call = event.call { context.delete(call) }
        if let note = event.note { context.delete(note) }
    }

    private func row(_ event: Event) -> some View {
        let contact = store.byKey[event.key]
        // 전화 앱처럼 행을 누르면 발신, ⓘ를 누르면 상세
        return HStack(spacing: 4) {
        Button {
            call(event, contact: contact)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: event.isCall ? "phone.arrow.up.right" : "note.text")
                    .foregroundStyle(event.isCall ? .green : .yellow)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(contact?.name ?? event.key).font(.body).foregroundStyle(.primary)
                    Text(event.text).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                Text(Self.timeText(event.date))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        if let contact {
            Button { onSelect(contact) } label: {
                Image(systemName: "info.circle")
                    .font(.title3)
                    .foregroundStyle(.tint)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("상세 보기")
        }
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
        return date.formatted(Date.FormatStyle(date: .numeric, time: .omitted, locale: locale))
    }

    private func call(_ event: Event, contact: ContactInfo?) {
        guard !editMode.isEditing else { return }
        if let contact, let phone = contact.phones.first(where: { $0.key == event.key }) ?? contact.phones.first {
            ContactActions.call(phone, contact: contact, context: context, openURL: openURL)
        } else if !event.key.isEmpty, event.key.allSatisfy(\.isNumber), let url = URL(string: "tel://\(event.key)") {
            context.insert(CallLog(phoneKey: event.key))
            openURL(url)
        }
    }
}
