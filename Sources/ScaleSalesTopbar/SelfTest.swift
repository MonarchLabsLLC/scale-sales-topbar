import Foundation

/// `ScaleSalesTopbar --self-test` runs the core checks without XCTest, for
/// machines that only have the Command Line Tools. Xcode and CI also run the
/// same checks in Tests/ScaleSalesTopbarTests.
enum SelfTest {
    @MainActor
    static func run() -> Int32 {
        var failures = 0
        func check(_ ok: Bool, _ name: String) {
            print(ok ? "PASS  \(name)" : "FAIL  \(name)")
            if !ok { failures += 1 }
        }
        check(CombinedStats.parseAmount("$1,234.50") == 1234.5, "parse money")
        check(CombinedStats.parseAmount("12+3") == 15, "parse sales + rebills")
        check(CombinedStats.parseAmount(nil) == 0, "parse empty")
        check(SampleData.widgets(SampleData.grooveJSON).count == 2, "decode Groove widgets")
        check(SampleData.widgets(SampleData.scaleJSON).count == 2, "decode ScalePay widgets")
        check(SampleData.projections() != nil, "decode forecast")

        let combined = CombinedStats.build(
            scaleGg: SampleData.widgets(SampleData.scaleJSON),
            groove: SampleData.widgets(SampleData.grooveJSON)
        )
        let today = combined[0].data(for: .today)
        check(today?.summary.first { $0.label == "Revenue" }?.value == "$6,910.00", "combined revenue")
        check(today?.summary.first { $0.label == "Orders" }?.value == "24", "combined orders")
        let rows = combined[1].data(for: .today)?.table?.rows ?? []
        check(rows.count == 3 && rows.first?.cells.first == "Groove.cm", "combined transactions newest first")
        check(combined[0].appName == "ScalePay + Groove.cm", "combined app name")

        let grooveOnly = CombinedStats.build(scaleGg: nil, groove: SampleData.widgets(SampleData.grooveJSON))
        check(grooveOnly[0].data(for: .today)?.series.count == 10, "combined with one source keeps its series")

        check(AuthController.isSignedInLanding(URL(string: "https://app.scaleplus.gg/")), "landing: dashboard home")
        check(!AuthController.isSignedInLanding(URL(string: "https://app.scaleplus.gg/login?returnTo=%2F")), "landing: not /login")
        check(!AuthController.isSignedInLanding(URL(string: "https://app.scaleplus.gg/auth/callback?code=x")), "landing: not /auth")
        check(!AuthController.isSignedInLanding(URL(string: "https://sso.example.com/realms/x")), "landing: not identity provider")

        print(failures == 0 ? "All checks passed." : "\(failures) check(s) failed.")
        return failures == 0 ? 0 : 1
    }
}
