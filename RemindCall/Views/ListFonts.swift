import SwiftUI
import UIKit

/// 연락처 목록 글자 크기. 글자 크기 설정(Dynamic Type)을 따른다.
extension Font {
    /// 이름: 19pt
    static var listName: Font {
        .system(size: UIFontMetrics(forTextStyle: .title3).scaledValue(for: 19), weight: .semibold)
    }
    /// 번호·메모: 16pt
    static var listBody: Font { .callout }
    /// 시각·생일: 14pt
    static var listMeta: Font {
        .system(size: UIFontMetrics(forTextStyle: .subheadline).scaledValue(for: 14))
    }
}

extension Color {
    /// 흰 배경에서도 글자 대비 4.5:1 이상이 되는 주의(주황) 글자색
    static let urgent = Color(UIColor { $0.userInterfaceStyle == .dark
        ? UIColor.systemOrange : UIColor(red: 0.70, green: 0.32, blue: 0.0, alpha: 1) })
    /// 흰 아이콘을 얹어도 대비가 충분한 통화 초록
    static let callGreen = Color(red: 0.11, green: 0.58, blue: 0.24)
}

extension Color {
    /// 연한 카드 위에서도 읽히는 보조 글자색(.secondary보다 진함)
    static let softText = Color.primary.opacity(0.68)
}
