import SwiftUI

struct InfoCard<Content: View>: View {
    let title: LocalizedStringKey
    let symbol: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: symbol)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

struct PhoneCard: View {
    let phones: [PhoneEntry]
    let onCall: (PhoneEntry) -> Void
    @Environment(\.openURL) private var openURL

    var body: some View {
        InfoCard(title: "전화번호", symbol: "phone") {
            if phones.isEmpty {
                Text("저장된 번호가 없습니다").foregroundStyle(.secondary)
            }
            ForEach(phones, id: \.self) { phone in
                Button { onCall(phone) } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(phone.number)
                                .font(.system(.title2, design: .rounded, weight: .semibold))
                                .monospacedDigit()
                            Text(phone.label).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "phone.circle.fill")
                            .font(.title)
                            .foregroundStyle(.green)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L("\(phone.label) \(phone.number)에 전화"))
                .contextMenu {
                    Button { onCall(phone) } label: { Label("전화", systemImage: "phone") }
                    Button { ContactActions.message(phone, openURL: openURL) } label: {
                        Label("메시지", systemImage: "message")
                    }
                    Button { ContactActions.copy(phone.number) } label: {
                        Label("번호 복사", systemImage: "doc.on.doc")
                    }
                }
            }
        }
    }
}

struct BirthdayCard: View {
    let next: (date: Date, days: Int, turning: Int?)?
    var birthDate: DateComponents?
    var lunar: LunarBirthday?
    var usesLunar = false
    let onToggleLunar: () -> Void

    var body: some View {
        let locale = LanguageManager.shared.locale
        InfoCard(title: "생일", symbol: "gift") {
            if let next {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(headline(next.date, locale))
                        .font(.title2.weight(.semibold))
                    if let turning = next.turning {
                        Text("\(turning)번째 생일").font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    Text(next.days == 0 ? L("오늘!") : "D-\(next.days)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(next.days <= 7 ? Color.orange : Color.secondary)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background((next.days <= 7 ? Color.orange : Color.secondary).opacity(0.15), in: Capsule())
                        .accessibilityLabel(next.days == 0 ? L("오늘이 생일이에요") : L("생일까지 \(next.days)일"))
                }
                Text(subtitle(next.date, locale))
                    .font(.footnote).foregroundStyle(.secondary)
            }
            if lunar != nil {
                Picker("생일 기준", selection: Binding(get: { usesLunar }, set: { if $0 != usesLunar { onToggleLunar() } })) {
                    Text("양력").tag(false)
                    Text("음력").tag(true)
                }
                .pickerStyle(.segmented)
                .frame(minHeight: 44)
                .accessibilityHint(L("양력 생일을 음력으로 환산한 날짜를 생일로 씁니다. 윤달은 자동으로 처리됩니다."))
            }
        }
    }

    /// 큰 글씨: 출생 연도가 있으면 태어난 날(연·월·일), 없으면 다가오는 생일의 월·일
    private func headline(_ next: Date, _ locale: Locale) -> String {
        if let birth = birthDate, let year = birth.year, year > 1900, let month = birth.month, let day = birth.day,
           let date = Calendar(identifier: .gregorian).date(from: DateComponents(year: year, month: month, day: day, hour: 12)) {
            return date.formatted(.dateTime.year().month().day().locale(locale))
        }
        return next.formatted(.dateTime.month().day().locale(locale))
    }

    private func subtitle(_ date: Date, _ locale: Locale) -> String {
        var parts = [L("다음 생일 \(date.formatted(.dateTime.year().month().day().weekday(.wide).locale(locale)))")]
        if let lunar { parts.append(lunar.text) }
        return parts.joined(separator: " · ")
    }
}

/// 생년월일, 태어난 요일, 띠, 명리(사주 세 기둥·오행)
struct BirthInfoCard: View {
    let info: BirthInfo

    private static let elementColors: [Color] = [.green, .orange, .brown, .gray, .blue]

    var body: some View {
        let locale = LanguageManager.shared.locale
        InfoCard(title: "생년월일 · 명리", symbol: "sparkles") {
            HStack(spacing: 12) {
                Text(verbatim: String(info.year.hanja.suffix(1)))
                    .font(.title3.weight(.semibold))
                    .frame(width: 44, height: 44)
                    .background(Color.green.opacity(0.18), in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(info.dateText(locale)).font(.headline)
                    Text(info.animalName + " · " + L("일간 \(BirthInfo.elements[info.day.stemElement])"))
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .combine)
            HStack(spacing: 8) {
                ForEach(Array(zip([L("년주"), L("월주"), L("일주")], info.pillars).enumerated()), id: \.offset) { _, item in
                    VStack(spacing: 2) {
                        Text(item.0).font(.caption).foregroundStyle(.secondary)
                        Text(verbatim: item.1.hanja).font(.title2.weight(.semibold))
                        if let reading = item.1.reading(for: locale) {
                            Text(verbatim: reading).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .accessibilityElement(children: .combine)
                }
            }
            VStack(spacing: 6) {
                ForEach(0..<5, id: \.self) { i in
                    HStack(spacing: 8) {
                        Text(verbatim: BirthInfo.elements[i]).font(.footnote).frame(width: 18)
                        GeometryReader { proxy in
                            Capsule().fill(Color.primary.opacity(0.08))
                                .overlay(alignment: .leading) {
                                    Capsule().fill(Self.elementColors[i])
                                        .frame(width: proxy.size.width * CGFloat(min(info.elementCounts[i], 4)) / 4)
                                }
                        }
                        .frame(height: 6)
                        Text("\(info.elementCounts[i])").font(.footnote.monospacedDigit())
                            .foregroundStyle(.secondary).frame(width: 14, alignment: .trailing)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(L("오행") + " " + BirthInfo.elements[i] + " \(info.elementCounts[i])")
                }
            }
            Text("양력·입춘 기준. 태어난 시각(시주)은 제외한 참고용 정보입니다.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

/// 띠·명리를 끈 경우: 별자리, 출생 연도가 있으면 생년월일과 요일
struct StarSignCard: View {
    let sign: StarSign
    let info: BirthInfo?

    var body: some View {
        InfoCard(title: "별자리", symbol: "sparkles") {
            HStack(spacing: 12) {
                Text(verbatim: sign.symbol)
                    .font(.title2)
                    .frame(width: 44, height: 44)
                    .background(Color.indigo.opacity(0.15), in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    if let info {
                        Text(info.dateText(LanguageManager.shared.locale)).font(.headline)
                        Text(sign.name).font(.subheadline).foregroundStyle(.secondary)
                    } else {
                        Text(sign.name).font(.headline)
                    }
                }
            }
            .accessibilityElement(children: .combine)
        }
    }
}

struct MemoCard: View {
    let notes: [ContactNote]
    @Binding var draft: String
    var focused: FocusState<Bool>.Binding
    let onDelete: (ContactNote) -> Void
    let onSave: () -> Void

    private var canSave: Bool { !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        InfoCard(title: "메모", symbol: "note.text") {
            // 줄이 늘어나면 칸 높이도 함께 커진다.
            TextField("메모 입력", text: $draft, axis: .vertical)
                .focused(focused)
                .lineLimit(1...)
                .padding(10)
                .frame(minHeight: 44)
                .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            if focused.wrappedValue || canSave {
                HStack {
                    Spacer()
                    Button("저장") {
                        onSave()
                        focused.wrappedValue = false
                    }
                    .font(.body.weight(.semibold))
                    .frame(minWidth: 44, minHeight: 44)
                    .disabled(!canSave)
                }
            }
            ForEach(notes.prefix(5)) { note in
                VStack(alignment: .leading, spacing: 2) {
                    Text(note.body)
                    Text(note.createdAt.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, locale: LanguageManager.shared.locale)))
                        .font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contextMenu {
                    Button("복사", systemImage: "doc.on.doc") { ContactActions.copy(note.body) }
                    Button("삭제", systemImage: "trash", role: .destructive) { onDelete(note) }
                }
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { focused.wrappedValue = true }
    }
}

struct TagCard: View {
    let tags: [String]
    let onEdit: () -> Void

    var body: some View {
        InfoCard(title: "태그", symbol: "tag") {
            FlowLayout(spacing: 8) {
                ForEach(tags, id: \.self) { tag in
                    Text(tag)
                        .font(.subheadline)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(Color.primary.opacity(0.12), in: Capsule())
                        .frame(minHeight: 44)
                }
                Button(action: onEdit) {
                    Label(tags.isEmpty ? L("태그 추가") : L("편집"), systemImage: "plus")
                        .font(.subheadline)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.3)))
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
            }
        }
    }
}

struct HistoryCard: View {
    let calls: [CallLog]

    var body: some View {
        InfoCard(title: "통화 기록", symbol: "clock.arrow.circlepath") {
            if calls.isEmpty {
                Text("기록 없음").foregroundStyle(.secondary)
            }
            ForEach(calls.prefix(5)) { log in
                HStack {
                    Image(systemName: "phone.arrow.up.right").foregroundStyle(.green)
                    Text(log.calledAt.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened, locale: LanguageManager.shared.locale)))
                }
            }
            Text("RemindCall에서 건 통화만 기록됩니다")
                .font(.caption2).foregroundStyle(.secondary)
        }
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(width: proposal.width ?? .infinity, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = arrange(width: bounds.width, subviews: subviews)
        for (index, point) in result.points.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + point.x, y: bounds.minY + point.y),
                                  proposal: .unspecified)
        }
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> (points: [CGPoint], size: CGSize) {
        var points: [CGPoint] = []
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxWidth: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0; y += rowHeight + spacing; rowHeight = 0
            }
            points.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            maxWidth = max(maxWidth, x - spacing)
        }
        return (points, CGSize(width: maxWidth, height: y + rowHeight))
    }
}

struct TagEditorView: View {
    let tags: [String]
    let onSave: ([String]) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("태그 (쉼표로 구분)") {
                    TextField("가족, 거래처, 동창", text: $text)
                }
            }
            .navigationTitle("태그 편집")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("취소") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장") {
                        onSave(text.split(whereSeparator: { $0 == "," || $0 == "," })
                            .map { $0.trimmingCharacters(in: .whitespaces) }
                            .filter { !$0.isEmpty })
                        dismiss()
                    }
                }
            }
            .onAppear { text = tags.joined(separator: ", ") }
        }
        .presentationDetents([.height(220)])
    }
}

