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
                            Text(phone.display)
                                .font(.system(.title2, design: .rounded, weight: .semibold))
                                .monospacedDigit()
                            Text(phone.label).font(.footnote).foregroundStyle(Color.softText)
                        }
                        Spacer()
                        Image(systemName: "phone.circle.fill")
                            .font(.title)
                            .foregroundStyle(Color.callGreen)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L("\(phone.label) \(phone.display)에 전화"))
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
            ForEach(notes) { note in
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
        .accessibilityAction(named: Text("메모 입력")) { focused.wrappedValue = true }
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
                    Label(tags.isEmpty ? L("태그 추가") : L("편집"), systemImage: tags.isEmpty ? "plus" : "pencil")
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
    let onDelete: (CallLog) -> Void
    @ScaledMetric(relativeTo: .body) private var rowHeight: CGFloat = 26
    private let rowSpacing: CGFloat = 6

    var body: some View {
        InfoCard(title: "통화 기록", symbol: "clock.arrow.circlepath") {
            if calls.isEmpty {
                Text("기록 없음").foregroundStyle(.secondary)
            }
            if !calls.isEmpty {
                // 최근 2개만 보이고, 이전 기록은 카드 안에서 스크롤
                ScrollView {
                    VStack(alignment: .leading, spacing: rowSpacing) {
                        ForEach(calls) { log in
                            HStack {
                                Image(systemName: "phone.arrow.up.right").foregroundStyle(Color.callGreen)
                                Text(log.calledAt.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened, locale: LanguageManager.shared.locale)))
                            }
                            .frame(maxWidth: .infinity, minHeight: rowHeight, alignment: .leading)
                            .contentShape(Rectangle())
                            .accessibilityElement(children: .combine)
                            .contextMenu {
                                Button("삭제", systemImage: "trash", role: .destructive) { onDelete(log) }
                            }
                        }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(maxHeight: rowHeight * 2 + rowSpacing)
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
        .presentationDetents([.medium])
    }
}

