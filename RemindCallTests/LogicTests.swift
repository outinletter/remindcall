import Foundation
import Testing
@testable import RemindCall

struct PhoneDisplayTests {
    @Test func formatsKoreanMobile() {
        #expect(PhoneDisplay.format("01012345678") == "010-1234-5678")
    }
    @Test func keepsInternationalPrefix() {
        #expect(PhoneDisplay.format("+821012345678").hasPrefix("+82"))
    }
}

struct NameSortTests {
    @Test func skipsLeadingSymbolsAndThe() {
        #expect(NameSort.key("(The Cybersecurity Center) 사이버", familyFirst: false) == "Cybersecurity Center) 사이버")
        #expect(NameSort.key("The Home Depot", familyFirst: false) == "Home Depot")
    }
    @Test func familyFirstSwapsLatinNames() {
        #expect(NameSort.key("Zed Adams", familyFirst: true) == "Adams Zed")
    }
    @Test func familyFirstKeepsSuffixAndComma() {
        #expect(NameSort.key("Alexander Montgomery III", familyFirst: true) == "Montgomery Alexander III")
        #expect(NameSort.key("Adams, Zed", familyFirst: true) == "Adams, Zed")
    }
    @Test func familyFirstLeavesHangulAlone() {
        #expect(NameSort.key("김철수", familyFirst: true) == "김철수")
    }
}

struct IndexGroupTests {
    @Test func accentFoldsToBaseLetter() {
        #expect(IndexGroup.title(for: "Émile Zola") == "E")
        #expect(IndexGroup.title(for: "Ångström") == "A")
    }
    @Test func hangulInitialAndOthers() {
        #expect(IndexGroup.title(for: "강민경") == "ㄱ")
        #expect(IndexGroup.title(for: "까치") == "ㄱ")
        #expect(IndexGroup.title(for: "1st Choice") == "#")
        #expect(IndexGroup.title(for: "日本") == "#")
    }
}

struct StarSignTests {
    @Test func boundaries() {
        #expect(StarSign(DateComponents(month: 3, day: 21))?.index == 0)  // 양자리 시작
        #expect(StarSign(DateComponents(month: 3, day: 20))?.index == 11) // 물고기자리 끝
        #expect(StarSign(DateComponents(month: 1, day: 20))?.index == 10) // 물병자리 시작
    }
    @Test func invalidMonth() {
        #expect(StarSign(DateComponents(month: 13, day: 1)) == nil)
    }
}

struct LunarBirthdayTests {
    @Test func convertsKnownDate() {
        // 2024-02-10 = 음력 2024년 1월 1일
        let lunar = LunarBirthday(solar: DateComponents(year: 2024, month: 2, day: 10))
        #expect(lunar?.month == 1)
        #expect(lunar?.day == 1)
        #expect(lunar?.leap == false)
    }
    @Test func needsYear() {
        #expect(LunarBirthday(solar: DateComponents(month: 2, day: 10)) == nil)
    }
}
