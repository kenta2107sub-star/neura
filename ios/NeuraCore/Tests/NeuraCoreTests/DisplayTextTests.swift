import Foundation
import NeuraCore
import Testing

private func day(_ text: String) -> DayKey { DayKey(text)! }

@Test(arguments: [
    ("2026-12-23", "12月23日(水)"), ("2026-12-01", "12月1日(火)"), ("2026-01-04", "1月4日(日)"),
    ("2025-12-31", "2025年12月31日(水)"), ("2027-01-01", "2027年1月1日(金)"), ("2024-02-29", "2024年2月29日(木)"),
])
func dayTextHasTheYearOnlyForOtherYears(date: String, text: String) {
    #expect(day(date).displayText(today: day("2026-12-23")) == text)
}

@Test func timeTextUsesTheGivenTimeZone() throws {
    let date = try Date("2026-12-22T20:05:00Z", strategy: .iso8601)
    #expect(date.displayText(in: TimeZone(identifier: "Asia/Tokyo")!, today: day("2026-12-23")) == "12月23日(水) 5:05")
    #expect(date.displayText(in: .gmt, today: day("2027-01-01")) == "2026年12月22日(火) 20:05")
}

@Test(arguments: [("null", "ライセンス未確認"), (#""""#, "ライセンス未確認"), (#"" ""#, "ライセンス未確認"), (#""MIT""#, "MIT")])
func unknownLicenseIsShownAsUnconfirmed(json: String, text: String) throws {
    let data = Data(#"{"repo":"o/n","what":"x","license":\#(json),"source_url":"https://github.com/o/n"}"#.utf8)
    #expect(try JSONDecoder().decode(OSSGuide.self, from: data).licenseText == text)
}

@Test(arguments: [
    ("https://example.com/a", true), ("HTTP://example.com", true), ("javascript:alert(1)", false),
    ("mailto:a@example.com", false), ("tel:110", false), ("file:///etc/hosts", false), ("app-settings:", false),
    ("/relative", false), ("#anchor", false), ("https:", false),
])
func onlyWebLinksCanBeOpened(text: String, isWeb: Bool) throws {
    #expect(try #require(URL(string: text)).isWeb == isWeb)
}
