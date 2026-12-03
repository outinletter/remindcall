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
