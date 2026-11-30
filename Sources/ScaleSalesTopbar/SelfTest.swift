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

        let done = URL(string: "https://app.scaleplus.gg/auth/desktop/complete?code=abc")!
        check(AuthController.completionCode(done) == "abc", "sign-in: reads the code")
        check(AuthController.completionCode(URL(string: "https://app.scaleplus.gg/auth/desktop/complete?error=x")!) == nil, "sign-in: error has no code")
        check(!AuthController.isSignInComplete(URL(string: "https://sso.example.com/auth/desktop/complete?code=abc")), "sign-in: not another host")
        check(!AuthController.isSignInComplete(URL(string: "http://app.scaleplus.gg/auth/desktop/complete?code=abc")), "sign-in: not plain http")
        check(PKCE.challenge(for: "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk") == "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM", "sign-in: PKCE example from RFC 7636")
        check(PKCE.verifier().count == 43, "sign-in: verifier length")
        let reply = Data(#"{"token":"desktop:t.s","expiresAt":"2099-01-01T00:00:00.000Z"}"#.utf8)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let passes = PassStore(file: folder.appendingPathComponent("pass.json"))
        if let pass = AppPass.decode(reply) {
            for _ in 0..<2 { try? passes.save(pass) }
            check(passes.load() == pass, "pass: survives a restart")
            let mode = (try? FileManager.default.attributesOfItem(atPath: passes.file.path)[.posixPermissions]) as? Int
            check(mode == 0o600, "pass: only this user can read it")
            try? passes.save(AppPass(token: "old", expiresAt: Date(timeIntervalSinceNow: -1)))
            check(passes.load() == nil, "pass: not used after it ends")
            passes.clear()
            check(passes.load() == nil, "pass: cleared")
        } else {
            check(false, "pass: decodes the dashboard reply")
        }
        try? FileManager.default.removeItem(at: folder)

        print(failures == 0 ? "All checks passed." : "\(failures) check(s) failed.")
        return failures == 0 ? 0 : 1
    }
}
