import SwiftData
import SwiftUI

struct FavoritesView: View {
    let store: ContactsStore
    let onSelect: (ContactInfo) -> Void

    // 목록 보기는 연락처 탭의 표시 설정을 그대로 따른다.
    @AppStorage("listFieldOrder") private var orderRaw = InfoField.listOrder
    @AppStorage("listFieldEnabled") private var enabledRaw = InfoField.listEnabled
    @State private var editMode = EditMode.inactive
    @AppStorage("favContactOrder") private var contactOrderRaw = ""
    @AppStorage("favSort") private var sort = FavoriteSort.manual

    /// 기본은 큰 사진 카드. 편집(순서·삭제) 중에는 목록으로 보여 준다.
    @AppStorage("favPhotoGrid") private var photoGrid = true
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
            case .birthday: return Double(c.nextBirthday?.days ?? .max)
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
            Group {
                if photoGrid, !editMode.isEditing, !favoriteContacts.isEmpty {
                    grid
                } else {
                    List {
                        favoriteRows
                        unmatchedList
                            .listRowSeparator(.hidden)
                            .themedRow()
                        if !favoriteContacts.isEmpty {
                            ListHint(text: editMode.isEditing
                                     ? "삭제해도 즐겨찾기에서만 빠지고 연락처는 남습니다"
                                     : "누르면 전화, ⓘ로 상세 보기")
                                .themedRow()
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .pageHeader("즐겨찾기") {
                if !favoriteContacts.isEmpty {
                    EditButton().frame(minWidth: 44, minHeight: 44)
                    if !editMode.isEditing {
                        Button {
                            withAnimation(reduceMotion ? nil : .smooth(duration: 0.3)) { photoGrid.toggle() }
                        } label: {
                            HeaderIcon(name: photoGrid ? "list.bullet" : "square.grid.2x2")
                        }
                        .accessibilityLabel(photoGrid ? L("목록으로 보기") : L("큰 사진으로 보기"))
                    }
                }
                if !editMode.isEditing {
                    Menu {
                        Picker("정렬", selection: $sort) {
                            ForEach(FavoriteSort.allCases, id: \.self) { Text($0.title).tag($0) }
                        }
                    } label: {
                        HeaderIcon(name: "arrow.up.arrow.down.circle")
                    }
                    .accessibilityLabel("정렬")
                }
            }
            .environment(\.editMode, $editMode)
            .sensoryFeedback(.selection, trigger: photoGrid)
            .onChange(of: favoriteContacts.isEmpty) { _, isEmpty in
                if isEmpty { editMode = .inactive }
            }
        }
    }

    private var grid: some View {
        let memos = latestMemos
        let last = lastContactDates
        let tags = tagsByKey
        let fields = InfoField.visible(orderRaw: orderRaw, enabledRaw: enabledRaw)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top),
                            count: typeSize.isAccessibilitySize ? 1 : 2)
        return ScrollView {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(favoriteContacts) { contact in
                    photoCard(contact, FavoritePhotoCard(
                        contact: contact, fields: fields,
                        memo: contact.allKeys.compactMap { memos[$0] }.max { $0.createdAt < $1.createdAt }?.body,
                        tags: contact.allKeys.compactMap { tags[$0] }.first ?? [],
                        lastDate: contact.allKeys.compactMap { last[$0] }.max()
                    ))
                }
            }
            .padding(.horizontal, 16)
            VStack(spacing: 12) {
                unmatchedList
            }
            .padding(16)
        }
    }

    private func photoCard(_ contact: ContactInfo, _ card: FavoritePhotoCard) -> some View {
        Button { callOrOpen(contact) } label: {
            card
        }
        .buttonStyle(PressableCardStyle())
        .accessibilityAction(named: Text("상세 보기")) { onSelect(contact) }
        .overlay(alignment: .topTrailing) {
            Button { onSelect(contact) } label: {
                HeaderIcon(name: "info.circle").foregroundStyle(Color.accentColor)
            }
            .buttonStyle(.plain)
            .padding(4)
            .accessibilityLabel("\(contact.displayName), \(L("상세 보기"))")
        }
        .contactMenu(contact, isFavorite: true, onOpen: { onSelect(contact) })
    }

    /// 전화 앱처럼: 누르면 바로 전화, 번호가 없으면 상세 카드.
    private func callOrOpen(_ contact: ContactInfo) {
        if let phone = contact.phones.first {
            ContactActions.call(phone, contact: contact, context: context, openURL: openURL)
        } else {
            onSelect(contact)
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
                .themedRow()
        } else {
            let memos = latestMemos
            let last = lastContactDates
            let tagsByKey = tagsByKey
            let fields = InfoField.visible(orderRaw: orderRaw, enabledRaw: enabledRaw)
            ForEach(contacts) { contact in
                if editMode.isEditing {
                    // 편집 중에는 밀기·길게 누르기 동작을 붙이지 않는다(삭제 버튼과 겹친다).
                    editRow(contact)
                        .themedRow()
                } else {
                    cardButton(contact, fields: fields, memos: memos, tagsByKey: tagsByKey, last: last)
                        .listRowInsets(EdgeInsets(top: 16, leading: 28, bottom: 16, trailing: 20))
                        .listRowSeparator(.hidden)
                        .listRowBackground(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(Color.primary.opacity(0.08))
                                .padding(.horizontal, 16)
                                .padding(.vertical, 4)
                        )
                }
            }
            .onMove { from, to in
                var moved = contacts
                moved.move(fromOffsets: from, toOffset: to)
                contactOrderRaw = moved.map(\.primaryKey).joined(separator: "\n")
                sort = .manual // 직접 옮기면 직접 정한 순서로
            }
            .onDelete { offsets in
                offsets.forEach { ContactActions.setFavorite(contacts[$0], false, context: context) }
            }
        }
    }

    private func editRow(_ contact: ContactInfo) -> some View {
        HStack(spacing: 12) {
            AvatarView(contact: contact, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(contact.displayName).font(.listName)
                if let phone = contact.phones.first {
                    Text(phone.display).font(.listMeta).foregroundStyle(.secondary)
                }
            }
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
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
        // 전화 앱처럼: 행을 누르면 바로 전화(번호가 없으면 상세 카드), ⓘ는 상세 카드.
        HStack(spacing: 4) {
        Button {
            callOrOpen(contact)
        } label: {
            FavoriteRow(
                contact: contact, fields: fields,
                memo: contact.allKeys.compactMap { memos[$0] }.max { $0.createdAt < $1.createdAt }?.body,
                tags: contact.allKeys.compactMap { tagsByKey[$0] }.first ?? [],
                lastDate: contact.allKeys.compactMap { last[$0] }.max()
            )
        }
        .buttonStyle(.plain)
        .accessibilityAction(named: Text("상세 보기")) { onSelect(contact) }
        Button { onSelect(contact) } label: {
            HeaderIcon(name: "info.circle").foregroundStyle(Color.accentColor)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L("상세 보기"))
        }
        .contactMenu(contact, isFavorite: true, swipe: true, onOpen: { onSelect(contact) })
    }

    private var tagsByKey: [String: [String]] {
        Dictionary(profiles.filter { !$0.tags.isEmpty }.map { ($0.phoneKey, $0.tags) },
                   uniquingKeysWith: { first, _ in first })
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

/// 즐겨찾기 행. 연락처 목록과 같은 ContactRow를 쓴다.
struct FavoriteRow: View {
    let contact: ContactInfo
    let fields: [InfoField]
    let memo: String?
    let tags: [String]
    let lastDate: Date?

    var body: some View {
        ContactRow(
            contact: contact,
            fields: fields,
            memo: memo, tags: tags, isFavorite: true, showStar: false, lastDate: lastDate,
            trailing: nil
        )
        .contentShape(Rectangle())
    }
}

/// 큰 사진 카드: 원형 사진, 이름, 아래에 연락처 탭의 표시 설정 항목.
private struct FavoritePhotoCard: View {
    let contact: ContactInfo
    let fields: [InfoField]
    let memo: String?
    let tags: [String]
    let lastDate: Date?

    @Environment(\.dynamicTypeSize) private var typeSize

    /// 카드 배경 위에서도 잘 읽히도록 .secondary보다 진하게.
    private static let metaColor = Color.primary.opacity(0.75)

    private var lineLimit: Int { typeSize.isAccessibilitySize ? 3 : 1 }

    var body: some View {
        VStack(spacing: 10) {
            photo
                .frame(width: 96, height: 96)
                .clipShape(Circle())
                .accessibilityHidden(true)
                .overlay(alignment: .bottomTrailing) {
                    // 누르면 전화가 걸린다는 표시. 번호가 없으면 상세 카드가 열리므로 붙이지 않는다.
                    if !contact.phones.isEmpty {
                        Image(systemName: "phone.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Color(.systemBackground))
                            .frame(width: 30, height: 30)
                            .background(Color.accentColor, in: Circle())
                            .overlay(Circle().stroke(Color(.systemBackground), lineWidth: 2))
                            .accessibilityLabel(L("전화"))
                    }
                }
            VStack(spacing: 4) {
                Text(contact.displayName).font(.listName)
                    .lineLimit(lineLimit)
                ForEach(fields) { field in
                    line(field)
                }
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity)
        }
        .padding(.top, 20)
        .padding(.bottom, 14)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Color.primary.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
            .strokeBorder(Color.primary.opacity(0.1)))
        .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    @ViewBuilder
    private func line(_ field: InfoField) -> some View {
        switch field {
        case .number:
            // 이름이 번호 자체이면 같은 숫자를 되풀이하지 않는다.
            if let phone = contact.phones.first,
               contact.name.filter(\.isNumber) != phone.number.filter(\.isNumber) || contact.name.contains(where: \.isLetter) {
                meta(phone.display)
            }
        case .company:
            if !contact.company.isEmpty, contact.company != contact.name { meta(contact.company) }
        case .birthday:
            if let badge = contact.birthdayBadge {
                HStack(spacing: 4) {
                    if let icon = contact.birthdayIcon { ZodiacCircle(icon: icon) }
                    Text(badge.text)
                        .font(.listMeta.weight(.semibold))
                        .foregroundStyle(badge.urgent ? Color.urgent : Self.metaColor)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(contact.birthdayAccessibilityLabel ?? badge.text)
            }
        case .last:
            if let lastDate {
                meta(L("연락 \(lastDate.formatted(.relative(presentation: .named).locale(LanguageManager.shared.locale)))"))
            }
        case .memo:
            if let memo, !memo.isEmpty {
                Label(memo.replacingOccurrences(of: "\n", with: " "), systemImage: "note.text")
                    .font(.listMeta).foregroundStyle(Self.metaColor)
                    .lineLimit(typeSize.isAccessibilitySize ? 3 : 2)
            }
        case .tags:
            if !tags.isEmpty {
                HStack(spacing: 4) {
                    ForEach(tags.prefix(2), id: \.self) { tag in
                        Text(tag)
                            .font(.caption)
                            .lineLimit(1)
                            .padding(.horizontal, 8).padding(.vertical, 2)
                            .background(.secondary.opacity(0.18), in: Capsule())
                    }
                    if tags.count > 2 {
                        Text("+\(tags.count - 2)").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func meta(_ text: String) -> some View {
        Text(text).font(.listMeta).foregroundStyle(Self.metaColor).lineLimit(lineLimit)
    }

    @ViewBuilder
    private var photo: some View {
        if let data = contact.photo, let image = UIImage(data: data) {
            Image(uiImage: image).resizable().scaledToFill()
        } else {
            ZStack {
                LinearGradient(colors: [contact.tint.opacity(0.9), contact.tint.opacity(0.5)],
                               startPoint: .top, endPoint: .bottom)
                if let first = contact.name.first, first.isLetter {
                    Text(String(first)).font(.system(size: 40, weight: .semibold))
                } else {
                    Image(systemName: "person.fill").font(.system(size: 40))
                }
            }
            .foregroundStyle(.white)
        }
    }
}

private struct PressableCardStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}
