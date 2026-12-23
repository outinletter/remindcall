import SwiftUI

/// 즐겨찾기 카드와 연락처 목록 행에 표시할 수 있는 정보.
/// 순서(위→아래, 이름 아래)와 표시 여부는 탭마다 따로 저장한다.
enum InfoField: String, CaseIterable, Identifiable {
    case birthday, company, number, last, memo, tags

    var id: String { rawValue }

    var title: String {
        switch self {
        case .birthday: L("생일")
        case .company: L("회사")
        case .number: L("전화번호")
        case .last: L("마지막 연락")
        case .memo: L("메모 미리보기")
        case .tags: L("태그")
        }
    }

    var symbol: String {
        switch self {
        case .birthday: "gift"
        case .company: "building.2"
        case .number: "phone"
        case .last: "clock"
        case .memo: "note.text"
        case .tags: "tag"
        }
    }

    static let favOrder = "birthday,company,number,last,memo,tags"
    static let favEnabled = "birthday,last,memo,tags"
    static let listOrder = "number,company,birthday,last,memo,tags"
    static let listEnabled = "number,company,birthday,memo,tags"

    /// 저장된 순서를 읽고, 빠진 항목은 뒤에 붙인다.
    static func parseOrder(_ raw: String) -> [InfoField] {
        var result: [InfoField] = []
        for part in raw.split(separator: ",") {
            if let field = InfoField(rawValue: String(part)), !result.contains(field) { result.append(field) }
        }
        for field in allCases where !result.contains(field) { result.append(field) }
        return result
    }

    static func parseEnabled(_ raw: String) -> Set<InfoField> {
        Set(raw.split(separator: ",").compactMap { InfoField(rawValue: String($0)) })
    }

    /// 표시할 항목만, 정해진 순서대로
    static func visible(orderRaw: String, enabledRaw: String) -> [InfoField] {
        let enabled = parseEnabled(enabledRaw)
        return parseOrder(orderRaw).filter(enabled.contains)
    }
}

/// 설정 시트 미리보기에 쓰는 예시 데이터
extension ContactInfo {
    static var sample: ContactInfo {
        let soon = Calendar.current.date(byAdding: .day, value: 3, to: .now) ?? .now
        return ContactInfo(
            id: "sample",
            name: L("김민수"),
            company: L("ABC 상사"),
            phones: [PhoneEntry(label: L("휴대폰"), number: PhoneDisplay.isJapan ? "090-0000-0000" : "010-0000-0000")],
            birthday: Calendar.current.dateComponents([.month, .day], from: soon),
            photo: nil
        )
    }
}

enum SampleData {
    static var memo: String { L("지난달 이사함. 아들 이름은 민수") }
    static var tags: [String] { [L("가족"), L("동창"), L("거래처")] }
    static var lastDate: Date { Date.now.addingTimeInterval(-3 * 86_400) }
}

struct ExtraToggle {
    let title: LocalizedStringKey
    let symbol: String
    let isOn: Binding<Bool>
}

/// 표시 설정 시트: 위에 미리보기, "표시 중"(순서 변경·숨기기), "숨김"(추가).
struct FieldSettingsView<Preview: View>: View {
    let title: LocalizedStringKey
    @Binding var orderRaw: String
    @Binding var enabledRaw: String
    let defaultOrder: String
    let defaultEnabled: String
    var extra: ExtraToggle?
    @ViewBuilder let preview: ([InfoField]) -> Preview

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var confirmReset = false

    private var visible: [InfoField] { InfoField.visible(orderRaw: orderRaw, enabledRaw: enabledRaw) }
    private var hidden: [InfoField] {
        let enabled = InfoField.parseEnabled(enabledRaw)
        return InfoField.parseOrder(orderRaw).filter { !enabled.contains($0) }
    }

    var body: some View {
        NavigationStack {
            List {
                if typeSize.isAccessibilitySize {
                    Section("미리보기") {
                        previewCard
                            .listRowBackground(Color.clear)
                            .listRowInsets(EdgeInsets())
                    }
                }

                Section {
                    if visible.isEmpty {
                        Text("표시할 정보가 없습니다. 아래 숨김 항목의 ⊕로 추가하세요.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    ForEach(visible) { field in
                        HStack(spacing: 12) {
                            Button { hide(field) } label: {
                                Image(systemName: "minus.circle.fill").foregroundStyle(.red).imageScale(.large)
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel(L("\(field.title) 숨기기"))
                            fieldLabel(field)
                        }
                        .listRowInsets(Self.rowInsets)
                    }
                    .onMove(perform: moveVisible)
                } header: {
                    Text("표시 중")
                } footer: {
                    Text("위에서부터 이름 아래에 표시됩니다. 오른쪽 손잡이를 끌어 순서를 바꿀 수 있어요.")
                }

                if !hidden.isEmpty {
                    Section("숨김") {
                        ForEach(hidden) { field in
                            HStack(spacing: 12) {
                                Button { show(field) } label: {
                                    Image(systemName: "plus.circle.fill").foregroundStyle(.green).imageScale(.large)
                                        .frame(width: 44, height: 44)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.borderless)
                                .accessibilityLabel(L("\(field.title) 표시하기"))
                                fieldLabel(field).foregroundStyle(.secondary)
                            }
                            .listRowInsets(Self.rowInsets)
                        }
                    }
                }

                if let extra {
                    Section {
                        Toggle(isOn: extra.isOn) { Label(extra.title, systemImage: extra.symbol) }
                    }
                }

                Section {
                    Button("기본값으로 되돌리기", role: .destructive) { confirmReset = true }
                        .confirmationDialog("표시 설정을 기본값으로 되돌릴까요?", isPresented: $confirmReset, titleVisibility: .visible) {
                            Button("기본값으로 되돌리기", role: .destructive) {
                                withAnimation(reduceMotion ? nil : .default) {
                                    orderRaw = defaultOrder
                                    enabledRaw = defaultEnabled
                                    extra?.isOn.wrappedValue = true
                                }
                            }
                            Button("취소", role: .cancel) {}
                        }
                }
            }
            .environment(\.editMode, .constant(.active))
            .environment(\.defaultMinListRowHeight, 48)
            .listSectionSpacing(.compact)
            .contentMargins(.top, 8, for: .scrollContent)
            // 항목을 바꾸는 동안 결과가 계속 보이도록 미리보기는 제목 줄 바로 아래에 고정한다.
            // 손쉬운 사용 큰 글자에서는 자리가 모자라 목록과 함께 스크롤한다.
            .safeAreaInset(edge: .top, spacing: 0) {
                if !typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("미리보기")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .padding(.leading, 16)
                            .accessibilityAddTraits(.isHeader)
                        previewCard
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color(.systemGroupedBackground))
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("완료") { dismiss() } }
            }
        }
        .presentationDetents([.large])
    }

    /// 44pt 버튼이 있어 위아래 여백은 최소로 둔다.
    private static var rowInsets: EdgeInsets { EdgeInsets(top: 2, leading: 8, bottom: 2, trailing: 16) }

    private func fieldLabel(_ field: InfoField) -> some View {
        Label {
            Text(field.title)
        } icon: {
            Image(systemName: field.symbol).foregroundStyle(.secondary)
        }
    }

    private var previewCard: some View {
        preview(visible)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .accessibilityElement(children: .combine)
    }

    private func save(order: [InfoField], enabled: Set<InfoField>) {
        orderRaw = order.map(\.rawValue).joined(separator: ",")
        enabledRaw = order.filter(enabled.contains).map(\.rawValue).joined(separator: ",")
    }

    private func moveVisible(from: IndexSet, to: Int) {
        var shown = visible
        shown.move(fromOffsets: from, toOffset: to)
        save(order: shown + hidden, enabled: Set(shown))
    }

    private func hide(_ field: InfoField) {
        withAnimation(reduceMotion ? nil : .default) {
            let shown = visible.filter { $0 != field }
            save(order: shown + [field] + hidden, enabled: Set(shown))
        }
    }

    private func show(_ field: InfoField) {
        withAnimation(reduceMotion ? nil : .default) {
            let shown = visible + [field]
            save(order: shown + hidden.filter { $0 != field }, enabled: Set(shown))
        }
    }
}
