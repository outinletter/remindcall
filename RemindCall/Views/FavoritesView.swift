import SwiftData
import SwiftUI

struct FavoritesView: View {
    let store: ContactsStore
    let onSelect: (ContactInfo) -> Void

    @AppStorage("favFieldOrder") private var orderRaw = InfoField.favOrder
    @AppStorage("favFieldEnabled") private var enabledRaw = InfoField.favEnabled
    @State private var showSettings = false
    @State private var showReorder = false
    @AppStorage("favContactOrder") private var contactOrderRaw = ""
    @AppStorage("favSort") private var sort = FavoriteSort.manual

    private enum FavoriteSort: String, CaseIterable {
        case manual, name, recent, stale, birthday

        var title: String {
            switch self {
            case .manual: L("직접 정한 순서")
            case .name: L("이름순")
            case .recent: L("최근 연락순")
            case .stale: L("연락 오래된 순")
            case .birthday: L("생일 임박순")
            }
        }
    }

    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL

    @Query private var profiles: [ContactProfile]
    @Query private var notes: [ContactNote]
    @Query private var calls: [CallLog]

    private var favoriteContacts: [ContactInfo] {
        var seen = Set<String>()
        let found = profiles.filter(\.isFavorite)
            .compactMap { store.byKey[$0.phoneKey] }
            .filter { seen.insert($0.id).inserted }
        // 직접 정한 순서대로, 새로 추가한 항목은 이름순으로 뒤에 둔다.
        let order = contactOrderRaw.split(separator: "\n").map(String.init)
        let rank = Dictionary(order.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        let last = sort == .recent || sort == .stale ? lastContactDates : [:]
        // 작을수록 앞. 같으면 이름순
        func value(_ c: ContactInfo) -> Double {
            switch sort {
            case .manual: return Double(rank[c.primaryKey] ?? .max)
            case .name: return 0
            case .recent, .stale:
                guard let date = c.allKeys.compactMap({ last[$0] }).max() else { return .greatestFiniteMagnitude }
                return date.timeIntervalSince1970 * (sort == .recent ? -1 : 1)
            case .birthday: return Double(c.birthday?.nextBirthday()?.days ?? .max)
            }
        }
        return found.sorted {
            let a = value($0), b = value($1)
            if a != b { return a < b }
            return $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }

    var body: some View {
        NavigationStack {
            List {
                favoriteRows
                unmatchedList
                    .listRowSeparator(.hidden)
            }
            .listStyle(.plain)
            .navigationTitle("즐겨찾기")
            .toolbar {
                if sort == .manual, favoriteContacts.count > 1 {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("순서 편집") { showReorder = true }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Picker("정렬", selection: $sort) {
                            ForEach(FavoriteSort.allCases, id: \.self) { Text($0.title).tag($0) }
                        }
                    } label: {
                        Image(systemName: "arrow.up.arrow.down.circle")
                    }
                    .accessibilityLabel("정렬")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: {
                        Image(systemName: "slider.horizontal.3")
                    }
                }
            }
            .sheet(isPresented: $showReorder) {
                FavoriteOrderView(contacts: favoriteContacts) {
                    contactOrderRaw = $0.map(\.primaryKey).joined(separator: "\n")
                }
            }
            .sheet(isPresented: $showSettings) {
                FieldSettingsView(
                    title: "즐겨찾기 표시 설정",
                    orderRaw: $orderRaw, enabledRaw: $enabledRaw,
                    defaultOrder: InfoField.favOrder, defaultEnabled: InfoField.favEnabled
                ) { fields in
                    FavoriteCard(contact: .sample, fields: fields, memo: SampleData.memo,
                                 tags: SampleData.tags, lastDate: SampleData.lastDate)
                        .padding(.horizontal, 16)
                }
            }
        }
    }

    @ViewBuilder
    private var favoriteRows: some View {
        let contacts = favoriteContacts
        if contacts.isEmpty && unmatchedKeys.isEmpty {
            ContentUnavailableView("즐겨찾기가 없습니다", systemImage: "star",
                                   description: Text("연락처 카드의 별 버튼으로 추가하세요."))
                .padding(.top, 40)
                .listRowSeparator(.hidden)
        } else {
            let memos = latestMemos
            let last = lastContactDates
            let tagsByKey = Dictionary(profiles.filter { !$0.tags.isEmpty }.map { ($0.phoneKey, $0.tags) },
                                       uniquingKeysWith: { first, _ in first })
            let fields = InfoField.visible(orderRaw: orderRaw, enabledRaw: enabledRaw)
            ForEach(contacts) { contact in
                cardButton(contact, fields: fields, memos: memos, tagsByKey: tagsByKey, last: last)
                    .listRowInsets(EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16))
                    .listRowSeparator(.hidden)
            }
        }
    }

    /// 즐겨찾기로 저장했지만 지금 연락처에서 번호를 찾지 못한 항목
    private var unmatchedKeys: [String] {
        guard store.hasAccess, !store.isLoading, !store.contacts.isEmpty else { return [] }
        return Set(profiles.filter { $0.isFavorite && store.byKey[$0.phoneKey] == nil }.map(\.phoneKey)).sorted()
    }

    @ViewBuilder
    private var unmatchedList: some View {
        if !unmatchedKeys.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("연락처에서 찾지 못한 즐겨찾기").font(.footnote).foregroundStyle(.secondary)
                ForEach(unmatchedKeys, id: \.self) { key in
                    HStack {
                        Text(key).monospacedDigit()
                        Spacer()
                        Button("즐겨찾기에서 제거", role: .destructive) {
                            profiles.filter { $0.phoneKey == key }.forEach { $0.isFavorite = false }
                        }
                        .font(.footnote)
                        .frame(minHeight: 44)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func cardButton(_ contact: ContactInfo, fields: [InfoField], memos: [String: ContactNote],
                            tagsByKey: [String: [String]], last: [String: Date]) -> some View {
        // 탭하면 바로 전화(번호가 없으면 상세 카드). 상세 카드는 길게 눌러 연다.
        Button {
            if let phone = contact.phones.first {
                ContactActions.call(phone, contact: contact, context: context, openURL: openURL)
            } else {
                onSelect(contact)
            }
        } label: {
            FavoriteCard(
                contact: contact, fields: fields,
                memo: contact.allKeys.compactMap { memos[$0] }.max { $0.createdAt < $1.createdAt }?.body,
                tags: contact.allKeys.compactMap { tagsByKey[$0] }.first ?? [],
                lastDate: contact.allKeys.compactMap { last[$0] }.max()
            )
        }
        .buttonStyle(.plain)
        .overlay(alignment: .topTrailing) {
            Button { onSelect(contact) } label: {
                Image(systemName: "info.circle")
                    .font(.title)
                    .frame(width: 56, height: 56)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("상세 보기")
        }
        .contactMenu(contact, isFavorite: true, swipe: true, onOpen: { onSelect(contact) })
    }

    private var latestMemos: [String: ContactNote] {
        var result: [String: ContactNote] = [:]
        for note in notes where note.createdAt > (result[note.phoneKey]?.createdAt ?? .distantPast) {
            result[note.phoneKey] = note
        }
        return result
    }

    private var lastContactDates: [String: Date] {
        var result: [String: Date] = [:]
        for call in calls { result[call.phoneKey] = max(result[call.phoneKey] ?? .distantPast, call.calledAt) }
        for note in notes { result[note.phoneKey] = max(result[note.phoneKey] ?? .distantPast, note.createdAt) }
        return result
    }
}

private struct FavoriteOrderView: View {
    @State var contacts: [ContactInfo]
    let onSave: ([ContactInfo]) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(contacts) { Text($0.name) }
                    .onMove { contacts.move(fromOffsets: $0, toOffset: $1) }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("순서 편집")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("취소") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("완료") {
                        onSave(contacts)
                        dismiss()
                    }
                }
            }
        }
    }
}

struct FavoriteCard: View {
    let contact: ContactInfo
    let fields: [InfoField]
    let memo: String?
    let tags: [String]
    let lastDate: Date?

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            AvatarView(contact: contact, size: 52)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(contact.name).font(.body.weight(.semibold)).foregroundStyle(.primary).lineLimit(1)
                    if fields.contains(.birthday) { fieldView(.birthday) }
                }
                ForEach(fields.filter { $0 != .birthday }) { field in
                    fieldView(field)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 12)
        .padding(.leading, 12)
        .padding(.trailing, 56) // ⓘ 버튼 자리
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private func fieldView(_ field: InfoField) -> some View {
        switch field {
        case .birthday:
            if let badge = contact.birthdayBadge {
                Text(badge.text)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(badge.urgent ? .orange : .secondary)
            }
        case .company:
            if !contact.company.isEmpty {
                Text(contact.company).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
        case .number:
            if let number = contact.phones.first?.number {
                Text(number).font(.caption).monospacedDigit().foregroundStyle(.secondary).lineLimit(1)
            }
        case .last:
            if let lastDate {
                Text("연락 \(lastDate.formatted(.relative(presentation: .named).locale(LanguageManager.shared.locale)))")
                    .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            }
        case .memo:
            if let memo, !memo.isEmpty {
                Text(memo.replacingOccurrences(of: "\n", with: " "))
                    .font(.caption).foregroundStyle(.secondary)
                    .lineLimit(2).multilineTextAlignment(.leading)
            }
        case .tags:
            if !tags.isEmpty {
                Text(tags.prefix(2).joined(separator: " · ") + (tags.count > 2 ? " +\(tags.count - 2)" : ""))
                    .font(.caption2)
                    .padding(.horizontal, 8).padding(.vertical, 2)
                    .background(.secondary.opacity(0.18), in: Capsule())
                    .lineLimit(1)
            }
        }
    }
}
