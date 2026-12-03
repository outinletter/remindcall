import SwiftData
import SwiftUI

/// 번호를 누르면 일치하는 연락처 카드가 위에 나타난다.
struct KeypadView: View {
    let store: ContactsStore
    let onSelect: (ContactInfo) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL
    @AppStorage("postCallEnabled") private var postCallEnabled = false
    @AppStorage("postCallMinutes") private var postCallMinutes = 10
    @AppStorage("labelEnabled") private var labelEnabled = false
    @State private var number = ""
    @State private var showLabelEditor = false
    @State private var keySize: CGFloat = 74
    @ScaledMetric(relativeTo: .largeTitle) private var numberFontSize: CGFloat = 38
    @Query(filter: #Predicate<ContactProfile> { $0.isFavorite }) private var favorites: [ContactProfile]
    @Query(sort: \CallLog.calledAt, order: .reverse) private var calls: [CallLog]
    @Query(sort: \ContactNote.createdAt, order: .reverse) private var notes: [ContactNote]

    private let rows = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["*", "0", "#"]]

    private var matches: [ContactInfo] {
        let digits = number.filter(\.isNumber)
        guard digits.count >= 2 else { return [] }
        let typed = PhoneKey.make(number)
        let favoriteKeys = Set(favorites.map(\.phoneKey))
        var lastContact: [String: Date] = [:]
        for call in calls where lastContact[call.phoneKey] == nil { lastContact[call.phoneKey] = call.calledAt }
        for note in notes where (lastContact[note.phoneKey] ?? .distantPast) < note.createdAt {
            lastContact[note.phoneKey] = note.createdAt
        }

        // 정렬: 번호 완전 일치 > 뒷자리 일치 > 즐겨찾기 > 최근 연락 > 이름
        struct Ranked { let contact: ContactInfo; let score: Int; let last: Date }
        let ranked: [Ranked] = store.contacts.compactMap { contact in
            let keys = contact.phones.map(\.key)
            let byNumber = keys.contains { $0.contains(digits) }
            // 번호가 맞지 않으면 이름으로 찾고, 번호 일치보다 뒤에 둔다.
            guard byNumber || (!keys.isEmpty && NameKeypad.matches(contact.name, digits: digits)) else { return nil }
            var score = byNumber ? 16 : 0
            if keys.contains(typed) { score += 8 }
            if keys.contains(where: { $0.hasSuffix(digits) }) { score += 4 }
            if contact.allKeys.contains(where: favoriteKeys.contains) { score += 2 }
            let last = contact.allKeys.compactMap { lastContact[$0] }.max() ?? .distantPast
            return Ranked(contact: contact, score: score, last: last)
        }
        let best = ranked.sorted {
            if $0.score != $1.score { return $0.score > $1.score }
            if $0.last != $1.last { return $0.last > $1.last }
            return $0.contact.name.localizedStandardCompare($1.contact.name) == .orderedAscending
        }
        return Array(best.prefix(20).map(\.contact))
    }

    private func isFavorite(_ contact: ContactInfo) -> Bool {
        let keys = Set(favorites.map(\.phoneKey))
        return contact.allKeys.contains(where: keys.contains)
    }

    var body: some View {
        content
            // 작은 화면에서는 키를 줄여 번호 칸과 목록이 들어갈 자리를 남긴다.
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                keySize = min(74, max(58, (height - 190) / 6.2))
            }
    }

    private var content: some View {
        VStack(spacing: 0) {
            // 남는 공간만 쓰고, 넘치면 그 안에서 스크롤한다(키패드는 밀리지 않음).
            // 목록이 짧으면 키패드 쪽(아래)에 붙이고, 길면 1순위가 보이는 맨 위부터 스크롤한다.
            GeometryReader { proxy in
                ScrollView {
                    matchList
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .frame(minHeight: proxy.size.height, alignment: .bottom)
                }
            }
            .clipped() // 상태 표시줄 아래로 목록이 비치지 않게
            .scrollBounceBehavior(.basedOnSize)
            .frame(minHeight: 0, maxHeight: .infinity)
            .layoutPriority(-1)

            HStack {
                Spacer(minLength: 44)
                Text(number.isEmpty ? " " : Self.formatted(number))
                    .font(.system(size: min(numberFontSize, 48), weight: .light, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .contentShape(Rectangle())
                    .contextMenu {
                        // iPhone 전화 앱처럼 번호 칸을 길게 눌러 붙여넣기·복사
                        Button("붙여넣기", systemImage: "doc.on.clipboard") { paste() }
                        if !number.isEmpty {
                            Button("복사", systemImage: "doc.on.doc") { ContactActions.copy(number) }
                        }
                    }
                if number.isEmpty {
                    Spacer(minLength: 44)
                } else {
                    Button { number.removeLast() } label: {
                        Image(systemName: "delete.left").font(.title3).foregroundStyle(.secondary)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("지우기")
                    .simultaneousGesture(LongPressGesture().onEnded { _ in number = "" })
                }
            }
            .padding(.horizontal, 16)
            .frame(height: 64)

            VStack(spacing: keySize < 74 ? 10 : 14) {
                ForEach(rows, id: \.self) { row in
                    HStack(spacing: 30) {
                        ForEach(row, id: \.self) { key in
                            keyButton(key)
                        }
                    }
                }
                Button(action: dial) {
                    Image(systemName: "phone.fill")
                        .font(.system(size: keySize * 0.46))
                        .foregroundStyle(.white)
                        .frame(width: keySize, height: keySize)
                        .background(Color(red: 0.2, green: 0.78, blue: 0.35), in: Circle())
                }
                .buttonStyle(KeyPressStyle())
                .accessibilityLabel("전화")
                .padding(.top, 10)
            }
            .sensoryFeedback(.selection, trigger: number) // 키를 누를 때 가벼운 햅틱
            .padding(.top, 4)
            .padding(.bottom, keySize < 74 ? 20 : 56) // iOS 전화 앱처럼 통화 버튼과 탭 바 사이를 넉넉히
        }
    }

    /// 0은 길게 누르면 +가 입력된다.
    @ViewBuilder
    private func keyButton(_ key: String) -> some View {
        if key == "0" {
            KeyFace(key: key, size: keySize)
                .modifier(ZeroKey(tap: { number.append("0") }, hold: { number.append("+") }))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Self.spoken(key))
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { number.append("0") }
                .accessibilityAction(named: Text(verbatim: "+")) { number.append("+") }
        } else {
            Button { number.append(key) } label: { KeyFace(key: key, size: keySize) }
                .buttonStyle(KeyPressStyle())
                .accessibilityLabel(Self.spoken(key))
        }
    }

    private struct ZeroKey: ViewModifier {
        let tap: () -> Void
        let hold: () -> Void
        @State private var pressed = false

        func body(content: Content) -> some View {
            content
                .brightness(pressed ? 0.25 : 0)
                .contentShape(Circle())
                .onTapGesture(perform: tap)
                .onLongPressGesture(minimumDuration: 0.5, perform: hold) { pressed = $0 }
        }
    }

    /// 국내 번호에 하이픈을 넣어 보여 준다. +·*·#가 있으면 입력 그대로 둔다.
    private static func formatted(_ raw: String) -> String {
        guard raw.allSatisfy(\.isNumber), raw.count > 3, raw.count <= 11 else { return raw }
        let head: Int
        if raw.hasPrefix("02") { head = 2 }
        else if raw.hasPrefix("0") { head = 3 }
        else if raw.hasPrefix("1"), raw.count <= 8 { head = 4 }
        else { return raw }
        guard raw.count > head else { return raw }
        let first = String(raw.prefix(head))
        let rest = String(raw.dropFirst(head))
        if head == 4 || rest.count <= 4 { return "\(first)-\(rest)" }
        if rest.count > 8 { return raw }
        let middle = rest.count == 8 ? 4 : 3
        return "\(first)-\(rest.prefix(middle))-\(rest.dropFirst(middle))"
    }

    @ViewBuilder
    private var matchList: some View {
        if matches.isEmpty {
            VStack(spacing: 8) {
                Text(number.filter(\.isNumber).count < 2 ? L("번호 뒷자리를 입력하면\n일치하는 연락처가 나타납니다") : L("일치하는 연락처가 없습니다"))
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                if labelEnabled, LabelDirectory.e164(number) != nil {
                    Button("이 번호에 이름표 달기") { showLabelEditor = true }
                        .font(.footnote.weight(.semibold))
                }
            }
            .padding(.bottom, 12)
            .sheet(isPresented: $showLabelEditor) { LabelEditorView(existing: nil, number: number) }
        } else {
            VStack(spacing: 6) {
                ForEach(matches) { contact in
                    Button { onSelect(contact) } label: {
                        HStack(spacing: 12) {
                            AvatarView(contact: contact, size: 34)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(contact.name).font(.body.weight(.semibold)).foregroundStyle(.primary)
                                Text(contact.phones.first?.number ?? "").font(.footnote).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if isFavorite(contact) {
                                Image(systemName: "star.fill").font(.caption).foregroundStyle(.yellow)
                            }
                            if let next = contact.birthday?.nextBirthday(), next.days <= 30 {
                                Text(next.days == 0 ? "🎂 " + L("오늘") : "🎂 D-\(next.days)").font(.caption)
                            }
                            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(.tertiary)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .contactMenu(contact, isFavorite: isFavorite(contact))
                }
            }
        }
    }

    /// iOS 전화 앱처럼 숫자 아래에 문자 표시
    private struct KeyFace: View {
        let key: String
        let size: CGFloat
        private static let letters = ["2": "ABC", "3": "DEF", "4": "GHI", "5": "JKL", "6": "MNO",
                                      "7": "PQRS", "8": "TUV", "9": "WXYZ", "0": "+"]
        var body: some View {
            VStack(spacing: -2) {
                Text(key)
                    .font(.system(size: size * (key == "*" ? 0.57 : 0.46), weight: .regular))
                    .offset(y: key == "*" ? 6 : 0)
                if let sub = Self.letters[key] {
                    Text(sub).font(.system(size: 10, weight: .bold)).tracking(2)
                }
            }
            .foregroundStyle(.primary)
            .frame(width: size, height: size)
            .background(Color(.systemGray5), in: Circle())
        }
    }

    private struct KeyPressStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label.brightness(configuration.isPressed ? 0.25 : 0)
        }
    }

    private static func spoken(_ key: String) -> String {
        switch key {
        case "*": L("별표")
        case "#": L("우물 정")
        default: key
        }
    }

    /// 복사한 번호에서 숫자와 + * #만 남긴다.
    private func paste() {
        guard let text = UIPasteboard.general.string else { return }
        let cleaned = text.filter { $0.isNumber || "+*#".contains($0) }
        if !cleaned.isEmpty { number = cleaned }
    }

    private func dial() {
        // 전화 앱처럼, 비어 있을 때 통화 버튼을 누르면 마지막에 건 번호를 불러온다.
        guard !number.isEmpty else {
            number = calls.first?.phoneKey ?? ""
            return
        }
        let key = PhoneKey.make(number)
        context.insert(CallLog(phoneKey: key))
        if postCallEnabled {
            NotificationManager.shared.schedulePostCall(name: matches.first?.name ?? number, phoneKey: key,
                                                        afterMinutes: postCallMinutes)
        }
        let encoded = number.replacingOccurrences(of: "#", with: "%23")
        if let url = URL(string: "tel://\(encoded)") { openURL(url) }
    }
}
