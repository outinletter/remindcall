import SwiftUI

/// 화면 테마. 시스템 설정을 따르거나, 밝게·어둡게 고정한다.
enum AppTheme: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .system: "시스템 설정"
        case .light: "밝게"
        case .dark: "어둡게"
        }
    }
}

/// iPhone 기본 전화 앱의 다크 배경: 남색 바탕에 양 모서리로 갈색 빛이 번진다.
struct PhoneDarkBackground: View {
    private static let navy = Color(red: 0.14, green: 0.18, blue: 0.27)
    private static let deepNavy = Color(red: 0.13, green: 0.17, blue: 0.25)
    // 모서리 빛 위에서도 보조 글자 대비 4.5:1을 지키는 밝기
    private static let warm = Color(red: 0.32, green: 0.20, blue: 0.09)

    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        ZStack {
            LinearGradient(colors: [Self.navy, Self.deepNavy], startPoint: .top, endPoint: .bottom)
            // '대비 증가'를 켜면 빛 번짐 없이 남색만 깐다.
            if contrast != .increased {
                RadialGradient(colors: [Self.warm.opacity(0.85), .clear],
                               center: .topTrailing, startRadius: 0, endRadius: 520)
                RadialGradient(colors: [Self.warm.opacity(0.75), .clear],
                               center: .bottomLeading, startRadius: 0, endRadius: 560)
            }
        }
        .ignoresSafeArea()
    }
}

/// 다크 모드일 때 목록 배경을 투명하게 하고 전화 앱 그라데이션을 깐다.
private struct PhoneThemeModifier: ViewModifier {
    let light: Color
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .scrollContentBackground(colorScheme == .dark ? .hidden : .automatic)
            .background {
                if colorScheme == .dark { PhoneDarkBackground() } else { light.ignoresSafeArea() }
            }
    }
}

/// 다크 모드에서는 목록 행의 검은 기본 배경을 없애 뒤의 그라데이션이 이어지게 한다.
private struct ThemedRowModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content.listRowBackground(colorScheme == .dark ? Color.clear : nil)
    }
}

extension View {
    func themedRow() -> some View { modifier(ThemedRowModifier()) }
}

/// 모든 탭이 같이 쓰는 머리줄: 왼쪽 제목, 같은 줄 오른쪽에 컨트롤. 검색창은 내용 쪽 첫 줄에 둔다.
/// 손쉬운 사용 큰 글자에서는 컨트롤을 아랫줄로 내린다.
private struct PageHeader<Controls: View>: View {
    let title: LocalizedStringKey
    let controls: Controls
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 10))
        layout {
            Text(title)
                .font(.title.bold())
                .lineLimit(1)
                .fixedSize()
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 4) { controls }
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.leading, 16)
        .padding(.trailing, 8)
        .padding(.vertical, 6)
        .frame(minHeight: 56)
        .padding(.bottom, 20) // 제목 줄과 내용 사이 여백
    }
}

/// 머리줄의 아이콘 버튼 모양(44pt).
struct HeaderIcon: View {
    let name: String

    var body: some View {
        Image(systemName: name)
            .font(.title3)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }
}

/// 목록 끝에 두는 안내 문구.
struct ListHint: View {
    let text: LocalizedStringKey

    var body: some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
            .selectionDisabled()
    }
}

extension View {
    /// 내비게이션 바를 그대로 쓰는 화면에 테마 배경만 깐다.
    func phoneTheme(light: Color) -> some View {
        modifier(PhoneThemeModifier(light: light))
    }

    /// 내비게이션 바 대신 공통 머리줄을 두고, 테마 배경을 깐다.
    func pageHeader(_ title: LocalizedStringKey, light: Color = Color(.systemBackground),
                    @ViewBuilder controls: () -> some View = { EmptyView() }) -> some View {
        VStack(spacing: 0) {
            PageHeader(title: title, controls: controls())
            frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .modifier(PhoneThemeModifier(light: light))
        .navigationTitle(title)
        .toolbar(.hidden, for: .navigationBar)
    }
}
