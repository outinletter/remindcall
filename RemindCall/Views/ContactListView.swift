import SwiftData
import SwiftUI

enum ContactSort: String, CaseIterable, Identifiable {
    case name, nameDesc, company, recent, stale, birthday, birthMonth, ageOld, ageYoung, favorites

    var id: String { rawValue }

    var title: String {
        switch self {
        case .name: L("이름순")
        case .nameDesc: L("이름 역순")
        case .company: L("회사순")
        case .recent: L("최근 연락순")
        case .stale: L("연락 오래된 순")
        case .birthday: L("생일 임박순")
        case .birthMonth: L("생일 달력순")
        case .ageOld: L("나이 많은 순")
        case .ageYoung: L("나이 적은 순")
        case .favorites: L("즐겨찾기 먼저")
        }
    }

    var symbol: String {
        switch self {
        case .name: "arrow.down"
        case .nameDesc: "arrow.up"
        case .company: "building.2"
        case .recent: "clock"
        case .stale: "hourglass"
        case .birthday: "gift"
        case .birthMonth: "calendar"
        case .ageOld: "person.badge.clock"
        case .ageYoung: "figure.child"
        case .favorites: "star"
        }
    }
}

struct ContactListView: View {
    let store: ContactsStore
    let onSelect: (ContactInfo) -> Void

    @State private var query = ""
    @State private var showSettings = false
    @AppStorage("contactSort") private var sort: ContactSort = .name
    @AppStorage("latinByFamily") private var latinByFamily = false
    @AppStorage("listFieldOrder") private var orderRaw = InfoField.listOrder
    @AppStorage("listFieldEnabled") private var enabledRaw = InfoField.listEnabled
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize

    @Query private var calls: [CallLog]
    @Query private var notes: [ContactNote]
    @Query private var profiles: [ContactProfile]

    /// 번호 키 → 마지막 연락 시각 (앱에서 건 통화, 남긴 메모 기준)
    private var lastByKey: [String: Date] {
        var result: [String: Date] = [:]
        for call in calls { result[call.phoneKey] = max(result[call.phoneKey] ?? .distantPast, call.calledAt) }
        for note in notes { result[note.phoneKey] = max(result[note.phoneKey] ?? .distantPast, note.createdAt) }
        return result
    }

    /// 번호 키 → 가장 최근 메모
    private var latestMemoByKey: [String: ContactNote] {
        var result: [String: ContactNote] = [:]
        for note in notes where note.createdAt > (result[note.phoneKey]?.createdAt ?? .distantPast) {
            result[note.phoneKey] = note
        }
        return result
    }

    private var sortedContacts: [ContactInfo] {
        let keyed = store.contacts
            .filter { $0.matches(query) }
            .map { ($0, NameSort.key($0.sortName, familyFirst: latinByFamily)) }
        // 키가 같으면 ID로 가려서 새로고침마다 순서가 바뀌지 않게 한다.
        let base = keyed.sorted {
            let order = $0.1.localizedStandardCompare($1.1)
            return order == .orderedSame ? $0.0.id < $1.0.id : order == .orderedAscending
        }.map(\.0)
        switch sort {
        case .name:
            return base
        case .nameDesc:
            return base.reversed()
        case .company:
            let withCompany = base.filter { !$0.company.isEmpty }
                .sorted {
                    let order = $0.company.localizedStandardCompare($1.company)
                    return order == .orderedSame ? $0.name.localizedStandardCompare($1.name) == .orderedAscending : order == .orderedAscending
                }
            return withCompany + base.filter { $0.company.isEmpty }
        case .birthMonth:
            let dated = base.compactMap { c -> (ContactInfo, Int)? in
                guard let m = c.birthday?.month, let d = c.birthday?.day else { return nil }
                return (c, m * 100 + d)
            }
            let ids = Set(dated.map(\.0.id))
            return dated.sorted { $0.1 < $1.1 }.map(\.0) + base.filter { !ids.contains($0.id) }
        case .ageOld, .ageYoung:
            let aged = base.compactMap { c -> (ContactInfo, DateComponents)? in
                guard let b = c.birthday, let y = b.year, y > 1900, b.month != nil, b.day != nil else { return nil }
                return (c, b)
            }
            let key: (DateComponents) -> Int = { ($0.year ?? 0) * 10000 + ($0.month ?? 0) * 100 + ($0.day ?? 0) }
            let ids = Set(aged.map(\.0.id))
            let ordered = aged.sorted { sort == .ageOld ? key($0.1) < key($1.1) : key($0.1) > key($1.1) }.map(\.0)
            return ordered + base.filter { !ids.contains($0.id) }
        case .recent, .stale:
            let last = lastByKey
            func date(_ c: ContactInfo) -> Date? { c.allKeys.compactMap { last[$0] }.max() }
            let withDate = base.compactMap { c in date(c).map { (c, $0) } }
                .sorted { sort == .recent ? $0.1 > $1.1 : $0.1 < $1.1 }
                .map(\.0)
            let ids = Set(withDate.map(\.id))
            return withDate + base.filter { !ids.contains($0.id) }
        case .birthday:
            let withDays = base.compactMap { c in c.nextBirthday.map { (c, $0.days) } }
                .sorted { $0.1 < $1.1 }
                .map(\.0)
            let ids = Set(withDays.map(\.id))
            return withDays + base.filter { !ids.contains($0.id) }
        case .favorites:
            let favoriteKeys = Set(profiles.filter(\.isFavorite).map(\.phoneKey))
            let favorites = base.filter { c in c.allKeys.contains(where: favoriteKeys.contains) }
            let ids = Set(favorites.map(\.id))
            return favorites + base.filter { !ids.contains($0.id) }
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if store.status == .denied || store.status == .restricted {
                    deniedView
                } else if store.isLoading && store.contacts.isEmpty {
                    ProgressView()
                } else {
                    list
                }
            }
            .phoneTheme()
            // 내비게이션 바에 넣으면 폭이 모자라 제목이 "…"로 접히므로 머리줄을 직접 그린다.
            .navigationTitle("연락처")
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .top, spacing: 0) { header }
            .sheet(isPresented: $showSettings) {
                FieldSettingsView(
                    title: "연락처 표시 설정",
                    orderRaw: $orderRaw, enabledRaw: $enabledRaw,
                    defaultOrder: InfoField.listOrder, defaultEnabled: InfoField.listEnabled
                ) { fields in
                    ContactRow(contact: .sample, fields: fields, memo: SampleData.memo,
                               tags: SampleData.tags, isFavorite: true, showStar: true,
                               lastDate: SampleData.lastDate, trailing: nil)
                        .padding(14)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .padding(.horizontal, 16)
                }
            }
        }
    }

    /// 제목·검색창·버튼 한 줄. 손쉬운 사용 큰 글자에서는 검색창을 아랫줄로 내린다.
    private var header: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            Text("연락처")
                .font(.title.bold())
                .lineLimit(1)
                .fixedSize()
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 2) {
                searchField
                Button { showSettings = true } label: {
                    headerIcon("slider.horizontal.3")
                }
                .accessibilityLabel("표시 설정")
                Menu {
                    Picker("정렬", selection: $sort) {
                        ForEach(ContactSort.allCases) { option in
                            Label(option.title, systemImage: option.symbol).tag(option)
                        }
                    }
                    Divider()
                    Toggle("영문 이름은 성 기준", isOn: $latinByFamily)
                } label: {
                    headerIcon("arrow.up.arrow.down.circle")
                }
                .accessibilityLabel("정렬")
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, 8)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.bar)
    }

    private func headerIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.title3)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            TextField("검색", text: $query)
                .accessibilityHint(Text("이름, 번호 뒷자리, 초성"))
                .textFieldStyle(.plain)
                .submitLabel(.search)
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .accessibilityLabel("검색어 지우기")
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 36)
        .frame(maxWidth: .infinity)
        .background(Color(.systemGray5), in: Capsule())
    }

    private var list: some View {
        let contacts = sortedContacts
        let last = lastByKey
        let memos = latestMemoByKey
        let tagsByKey = Dictionary(profiles.filter { !$0.tags.isEmpty }.map { ($0.phoneKey, $0.tags) },
                                   uniquingKeysWith: { first, _ in first })
        let favoriteKeys = Set(profiles.filter(\.isFavorite).map(\.phoneKey))
        let fields = InfoField.visible(orderRaw: orderRaw, enabledRaw: enabledRaw)
        func row(_ contact: ContactInfo) -> some View {
            let lastDate = contact.allKeys.compactMap { last[$0] }.max()
            let favorite = contact.allKeys.contains(where: favoriteKeys.contains)
            return Button { onSelect(contact) } label: {
                ContactRow(
                    contact: contact,
                    fields: fields,
                    memo: contact.allKeys.compactMap { memos[$0] }.max { $0.createdAt < $1.createdAt }?.body,
                    tags: contact.allKeys.compactMap { tagsByKey[$0] }.first ?? [],
                    isFavorite: favorite,
                    showStar: true,
                    lastDate: lastDate,
                    // 최근 연락순·오래된 순일 때는 마지막 연락 시점을 이름 줄 오른쪽에 붙인다.
                    trailing: (sort == .recent || sort == .stale) && !fields.contains(.last)
                        ? lastDate.map { $0.formatted(.relative(presentation: .named).locale(LanguageManager.shared.locale)) } : nil
                )
            }
            .contactMenu(contact, isFavorite: favorite, swipe: true)
            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
            .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] + 52 }
        }
        return List {
            if sort == .name && query.isEmpty {
                // 이름순일 때는 첫 글자로 묶고 오른쪽 색인 바로 이동한다.
                ForEach(IndexGroup.make(contacts, familyFirst: latinByFamily), id: \.title) { group in
                    Section(group.title) {
                        ForEach(group.contacts) { row($0) }
                    }
                    .indexLabel(group.title)
                }
            } else {
                ForEach(contacts) { row($0) }
            }
        }
        .listStyle(.plain)
        .scrollDismissesKeyboard(.immediately)
        .contentMargins(.bottom, 16, for: .scrollContent)
        .indexBarVisible()
        .overlay {
            if contacts.isEmpty && !store.isLoading {
                ContentUnavailableView.search(text: query)
            }
        }
    }

    private var deniedView: some View {
        ContentUnavailableView {
            Label("연락처 접근이 꺼져 있습니다", systemImage: "person.crop.circle.badge.exclamationmark")
        } description: {
            Text("설정에서 RemindCall의 연락처 접근을 허용해 주세요.")
        } actions: {
            Button("설정 열기") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
        }
    }
}

/// 이름은 항상 첫 줄에 고정하고, 선택한 정보를 정해진 순서대로 이름 아래에 보여 준다.
struct ContactRow: View {
    let contact: ContactInfo
    let fields: [InfoField]
    let memo: String?
    let tags: [String]
    let isFavorite: Bool
    let showStar: Bool
    let lastDate: Date?
    let trailing: String?

    /// 번호 줄이 있으면 생일은 그 줄 오른쪽에 붙인다.
    private var birthdayInline: Bool {
        fields.contains(.number) && fields.contains(.birthday) && !contact.phones.isEmpty
    }

    /// 전화번호와 회사는 한 줄("번호 · 회사")로 합쳐, 먼저 나오는 쪽 위치에 둔다.
    private var lines: [InfoField] {
        var result: [InfoField] = []
        var subtitleAdded = false
        for field in fields {
            if field == .birthday && birthdayInline { continue }
            if field == .company || field == .number {
                if !subtitleAdded { result.append(field); subtitleAdded = true }
            } else {
                result.append(field)
            }
        }
        return result
    }

    @Environment(\.dynamicTypeSize) private var typeSize
    private var largeText: Bool { typeSize >= .xxLarge }

    var body: some View {
        HStack(spacing: 12) {
            AvatarView(contact: contact, size: 40)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(contact.displayName).font(.listName).foregroundStyle(.primary).lineLimit(1)
                        .layoutPriority(1)
                    // 그룹(태그)은 이름과 같은 줄에
                    if lines.contains(.tags), !largeText { tagChips }
                    Spacer(minLength: 4)
                    if let trailing {
                        Text(trailing).font(.listMeta).foregroundStyle(.secondary)
                    }
                    if showStar && isFavorite {
                        Image(systemName: "star.fill").font(.footnote).foregroundStyle(.yellow)
                            .accessibilityLabel(L("즐겨찾기"))
                    }
                }
                ForEach(lines.filter { $0 != .tags }) { field in
                    line(field)
                }
                if lines.contains(.tags), largeText { tagChips }
            }
        }
    }

    @ViewBuilder
    private func line(_ field: InfoField) -> some View {
        switch field {
        case .company, .number:
            HStack(spacing: 6) {
                if let text = subtitle {
                    Text(text).font(.listBody).foregroundStyle(.secondary).lineLimit(1)
                }
                if birthdayInline, let badge = contact.birthdayBadge {
                    HStack(spacing: 4) {
                        if let icon = contact.birthdayIcon { ZodiacCircle(icon: icon) }
                        Text(badge.text)
                            .font(.listMeta.weight(.semibold))
                            .foregroundStyle(badge.urgent ? Color.urgent : Color.secondary)
                    }
                    .fixedSize()
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(contact.birthdayAccessibilityLabel ?? "")
                }
            }
        case .birthday:
            if let badge = contact.birthdayBadge {
                HStack(spacing: 4) {
                    if let icon = contact.birthdayIcon { ZodiacCircle(icon: icon) }
                    Text(badge.text)
                        .font(.listMeta.weight(.semibold))
                        .foregroundStyle(badge.urgent ? Color.urgent : Color.secondary)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(contact.birthdayAccessibilityLabel ?? "")
            }
        case .last:
            if let lastDate {
                Text("연락 \(lastDate.formatted(.relative(presentation: .named).locale(LanguageManager.shared.locale)))")
                    .font(.listBody).foregroundStyle(.secondary)
            }
        case .memo:
            if let memo, !memo.isEmpty {
                HStack(spacing: 4) {
                    Image(systemName: "note.text")
                    Text(memo.replacingOccurrences(of: "\n", with: " ")).lineLimit(1)
                }
                .font(.listBody).foregroundStyle(.secondary)
            }
        case .tags:
            EmptyView()
        }
    }

    @ViewBuilder
    private var tagChips: some View {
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

    private var subtitle: String? {
        var parts: [String] = []
        // 이름이 번호 자체이면(저장 이름 없음) 같은 숫자를 둘째 줄에 되풀이하지 않는다.
        if fields.contains(.number), let phone = contact.phones.first,
           contact.name.filter(\.isNumber) != phone.number.filter(\.isNumber) || contact.name.contains(where: \.isLetter) {
            parts.append(phone.display)
        }
        if fields.contains(.company), !contact.company.isEmpty, contact.company != contact.name { parts.append(contact.company) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

struct AvatarView: View {
    let contact: ContactInfo
    let size: CGFloat

    var body: some View {
        Group {
            if let data = contact.photo, let image = UIImage(data: data) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                ZStack {
                    LinearGradient(colors: [contact.tint.opacity(0.9), contact.tint.opacity(0.5)],
                                   startPoint: .top, endPoint: .bottom)
                    if let first = contact.name.first, first.isLetter {
                        Text(String(first))
                            .font(.system(size: size * 0.42, weight: .semibold))
                            .foregroundStyle(.white)
                    } else {
                        // 숫자·기호로 시작하면 이니셜 대신 사람 모양을 쓴다.
                        Image(systemName: "person.fill")
                            .font(.system(size: size * 0.45))
                            .foregroundStyle(.white)
                    }
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}

/// 이름 정렬 키: 앞의 괄호·기호와 "The "를 건너뛰고, 원하면 영문 이름을 성 기준으로 바꾼다.
enum NameSort {
    static func key(_ name: String, familyFirst: Bool) -> String {
        var s = name.trimmingCharacters(in: .whitespacesAndNewlines)
        s = String(s.drop(while: { !$0.isLetter && !$0.isNumber }))
        if s.lowercased().hasPrefix("the ") { s = String(s.dropFirst(4)) }
        guard !s.isEmpty else { return name }
        guard familyFirst, !s.contains(","), s.unicodeScalars.allSatisfy({ $0.value < 0x250 }) else { return s }
        var tokens = s.split(whereSeparator: { $0 == " " }).map(String.init)
        // Jr., III, PhD 같은 뒤 호칭은 성으로 보지 않는다.
        let suffixes: Set<String> = ["jr", "sr", "ii", "iii", "iv", "phd", "md", "esq"]
        var tail: [String] = []
        while tokens.count > 2, let last = tokens.last, suffixes.contains(last.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))) {
            tail.insert(tokens.removeLast(), at: 0)
        }
        guard tokens.count >= 2, let family = tokens.last else { return s }
        return ([family] + tokens.dropLast() + tail).joined(separator: " ")
    }
}

/// 이름 첫 글자 묶음: 한글은 초성(ㄱ~ㅎ), 영문은 A~Z, 그 밖은 #
struct IndexGroup {
    let title: String
    let contacts: [ContactInfo]

    static func make(_ contacts: [ContactInfo], familyFirst: Bool = false) -> [IndexGroup] {
        var order: [String] = []
        var groups: [String: [ContactInfo]] = [:]
        for contact in contacts {
            let key = title(for: NameSort.key(contact.sortName, familyFirst: familyFirst))
            if groups[key] == nil { order.append(key) }
            groups[key, default: []].append(contact)
        }
        return order.sorted { rank($0) < rank($1) }.map { IndexGroup(title: $0, contacts: groups[$0] ?? []) }
    }

    private static let initials = Array("ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ")
    private static let merge: [Character: Character] = ["ㄲ": "ㄱ", "ㄸ": "ㄷ", "ㅃ": "ㅂ", "ㅆ": "ㅅ", "ㅉ": "ㅈ"]

    static func title(for name: String) -> String {
        guard let first = name.trimmingCharacters(in: .whitespaces).first else { return "#" }
        if let row = JapaneseReading.row(of: String(first)) { return row }
        if let scalar = first.unicodeScalars.first, (0xAC00...0xD7A3).contains(scalar.value) {
            let initial = initials[Int(scalar.value - 0xAC00) / 588]
            return String(merge[initial] ?? initial)
        }
        // 악센트(É, Å 등)는 기본 글자로 묶는다.
        let folded = String(first).folding(options: .diacriticInsensitive, locale: nil)
        if let ascii = folded.uppercased().first, ascii.isASCII, ascii.isLetter { return String(ascii) }
        return "#"
    }

    /// 한글 → 영문 → #
    private static func rank(_ title: String) -> (Int, String) {
        if title == "#" { return (2, title) }
        if let index = JapaneseReading.rowTitles.firstIndex(of: title) { return (0, "0\(index)") }
        if let scalar = title.unicodeScalars.first, scalar.isASCII { return (1, title) }
        return (0, title)
    }
}

private extension View {
    @ViewBuilder
    func indexLabel(_ title: String) -> some View {
        if #available(iOS 26.0, *) { sectionIndexLabel(title) } else { self }
    }

    @ViewBuilder
    func indexBarVisible() -> some View {
        if #available(iOS 26.0, *) { listSectionIndexVisibility(.visible) } else { self }
    }
}
