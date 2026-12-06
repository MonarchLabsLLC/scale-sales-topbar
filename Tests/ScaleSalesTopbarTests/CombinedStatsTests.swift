import Foundation
import Testing
@testable import ScaleSalesTopbar

@MainActor
struct CombinedStatsTests {
    @Test func testRegionalCatalog() {
        #expect(InterfaceLanguage.spanish.text("Sales") == "Ventas")
        #expect(InterfaceLanguage.english.text("A customer's product") == "A customer's product")
        #expect(InterfaceLanguage.french.text("Next {count} days", "count", "30").contains("30"))
        #expect(InterfaceLanguage.profile.resolved(using: .german) == .german)
        #expect(InterfaceLanguage.italian.resolved(using: .german) == .italian)
    }

    @Test func testParseAmount() {
        #expect(CombinedStats.parseAmount("$1,234.50") == 1234.5)
        #expect(CombinedStats.parseAmount("12+3") == 15)
        #expect(CombinedStats.parseAmount(nil) == 0)
    }

    @Test func testSampleDataDecodes() {
        #expect(SampleData.widgets(SampleData.grooveJSON).count == 2)
        #expect(SampleData.widgets(SampleData.scaleJSON).count == 2)
        #expect(SampleData.projections() != nil)
    }

    @Test func testCombinedTotalsAddBothSources() {
        let combined = CombinedStats.build(
            scaleGg: SampleData.widgets(SampleData.scaleJSON),
            groove: SampleData.widgets(SampleData.grooveJSON)
        )
        let today = combined[0].data(for: .today)!
        #expect(today.summary.first { $0.label == "Revenue" }?.value == "$6,910.00")
        #expect(today.summary.first { $0.label == "Orders" }?.value == "24")
        let rows = combined[1].data(for: .today)!.table!.rows
        #expect(rows.first?.cells.first == "Groove.cm")
        #expect(rows.count == 3)
        #expect(combined[0].appName == "ScalePay + Groove.cm")
    }

    @Test func testCombinedWithOneSourceUsesItsSeries() {
        let combined = CombinedStats.build(scaleGg: nil, groove: SampleData.widgets(SampleData.grooveJSON))
        #expect(combined[0].data(for: .today)!.series.count == 10)
        #expect(combined[0].appName == "Groove.cm")
    }

    @Test func testDesktopCompletionDetection() {
        #expect(AuthController.isSignInComplete(URL(string: "https://app.scaleplus.gg/auth/desktop/complete?code=sample")))
        #expect(!AuthController.isSignInComplete(URL(string: "https://app.scaleplus.gg/login?returnTo=%2F")))
        #expect(!AuthController.isSignInComplete(URL(string: "https://app.scaleplus.gg/auth/callback?code=x")))
        #expect(!AuthController.isSignInComplete(URL(string: "https://auth.example.com/realms/x")))
    }
}
