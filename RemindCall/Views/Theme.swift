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
    private static let navy = Color(red: 0.15, green: 0.18, blue: 0.27)
    private static let deepNavy = Color(red: 0.11, green: 0.13, blue: 0.20)
    private static let warm = Color(red: 0.42, green: 0.26, blue: 0.10)

    var body: some View {
        ZStack {
            LinearGradient(colors: [Self.navy, Self.deepNavy], startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [Self.warm.opacity(0.9), .clear],
                           center: .topTrailing, startRadius: 0, endRadius: 520)
            RadialGradient(colors: [Self.warm.opacity(0.8), .clear],
                           center: .bottomLeading, startRadius: 0, endRadius: 560)
        }
        .ignoresSafeArea()
    }
}

/// 다크 모드일 때 목록 배경을 투명하게 하고 전화 앱 그라데이션을 깐다.
private struct PhoneThemeModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    @ViewBuilder
    func body(content: Content) -> some View {
        if colorScheme == .dark {
            content
                .scrollContentBackground(.hidden)
                .background { PhoneDarkBackground() }
        } else {
            content
        }
    }
}

extension View {
    /// 화면 루트에 붙이면 다크 모드에서 전화 앱 그라데이션 배경이 적용된다.
    func phoneTheme() -> some View {
        modifier(PhoneThemeModifier())
    }
}
