import AppKit
import SwiftUI

/// Made-up sample data in the dashboard's response shape. Used only by the
/// `--snapshot` developer command and the tests; the app never shows it.
enum SampleData {
    static let grooveJSON = """
    {"widgets":[
     {"id":"groove-sales","title":"Sales Overview","appName":"Groove.cm","sourceLabel":"Live GrooveSell sales","kind":"bar","seriesLabel":"Revenue",
      "ranges":{
       "today":{"summary":[{"label":"Sales + Rebills","value":"1+15"},{"label":"Refunds","value":"3"},{"label":"Revenue","value":"$5,670.00","positive":true},{"label":"Profit","value":"$5,670.00","positive":true}],
        "series":[{"label":"12 AM","value":410},{"label":"01 AM","value":230},{"label":"02 AM","value":560},{"label":"04 AM","value":560},{"label":"05 AM","value":460},{"label":"06 AM","value":1020},{"label":"08 AM","value":230},{"label":"10 AM","value":80},{"label":"11 AM","value":1020},{"label":"01 PM","value":560}]},
       "yesterday":{"summary":[{"label":"Sales + Rebills","value":"4+22"},{"label":"Refunds","value":"1"},{"label":"Revenue","value":"$8,120.00","positive":true},{"label":"Profit","value":"$8,020.00","positive":true}],"series":[{"label":"9 AM","value":2100},{"label":"1 PM","value":3020},{"label":"5 PM","value":3000}]},
       "7d":{"summary":[{"label":"Sales + Rebills","value":"19+120"},{"label":"Refunds","value":"9"},{"label":"Revenue","value":"$41,300.00","positive":true},{"label":"Profit","value":"$40,100.00","positive":true}],"series":[{"label":"Nov 21","value":5200},{"label":"Nov 22","value":6100},{"label":"Nov 23","value":4800},{"label":"Nov 24","value":7300},{"label":"Nov 25","value":6500},{"label":"Nov 26","value":5730},{"label":"Nov 27","value":5670}]},
       "14d":{"summary":[],"series":[]},
       "30d":{"summary":[],"series":[]}
      }},
     {"id":"groove-recent-transactions","title":"Recent Transactions","appName":"Groove.cm","sourceLabel":"Past 30 days","kind":"table","seriesLabel":"Transactions","showRangeControls":false,"showSummary":false,
      "ranges":{
       "today":{"summary":[],"series":[],"table":{"primaryHeader":"When","headers":["Customer","Product","Amount","Status"],"emptyLabel":"No transactions in the past 30 days.","rows":[
        {"id":"1","name":"November 27, 2026 · 02:02 pm EST","cells":["Alex Sample","ScalePlus Custom Plan","$97.00","Plan amount"],"tone":"warning","sortKey":1795806120000},
        {"id":"2","name":"November 27, 2026 · 01:35 pm EST","cells":["Jordan Example","ScalePlus Custom Plan","$297.00","Refund"],"tone":"danger","sortKey":1795804500000},
        {"id":"3","name":"November 27, 2026 · 01:34 pm EST","cells":["Casey Demo","ScalePlus Custom Plan","$97.00","Sale"],"tone":"success","sortKey":1795804440000},
        {"id":"4","name":"November 27, 2026 · 01:22 pm EST","cells":["Riley Test","ScalePlus Custom Plan","$97.00","Rebill"],"tone":"info","sortKey":1795803720000}
       ]}},
       "yesterday":{"summary":[],"series":[]},"7d":{"summary":[],"series":[]},"14d":{"summary":[],"series":[]},
       "30d":{"summary":[],"series":[],"table":{"primaryHeader":"When","headers":["Customer","Product","Amount","Status"],"emptyLabel":"No transactions in the past 30 days.","rows":[
        {"id":"1","name":"November 27, 2026 · 02:02 pm EST","cells":["Alex Sample","ScalePlus Custom Plan","$97.00","Plan amount"],"tone":"warning","sortKey":1795806120000},
        {"id":"3","name":"November 27, 2026 · 01:34 pm EST","cells":["Casey Demo","ScalePlus Custom Plan","$97.00","Sale"],"tone":"success","sortKey":1795804440000}
       ]}}
      }}
    ]}
    """

    static let scaleJSON = """
    {"widgets":[
     {"id":"scalegg-sales","title":"Sales Overview","appName":"ScalePay","sourceLabel":"Live sales","kind":"bar","seriesLabel":"Revenue",
      "ranges":{
       "today":{"summary":[{"label":"Revenue","value":"$1,240.00","positive":true},{"label":"Orders","value":"8"},{"label":"Your Net","value":"$990.00","positive":true},{"label":"Refunds","value":"0"}],
        "series":[{"label":"12am","value":0},{"label":"4am","value":200},{"label":"8am","value":440},{"label":"12pm","value":600},{"label":"4pm","value":0},{"label":"8pm","value":0}]},
       "yesterday":{"summary":[],"series":[]},"7d":{"summary":[],"series":[]},"14d":{"summary":[],"series":[]},"30d":{"summary":[],"series":[]}
      }},
     {"id":"scalegg-latest-sales","title":"Latest Sales","appName":"ScalePay","sourceLabel":"Past 30 days","kind":"table","seriesLabel":"Sales","showRangeControls":false,"showSummary":false,
      "ranges":{"today":{"summary":[],"series":[]},"yesterday":{"summary":[],"series":[]},"7d":{"summary":[],"series":[]},"14d":{"summary":[],"series":[]},
       "30d":{"summary":[],"series":[],"table":{"primaryHeader":"When","headers":["Customer","Campaign","Amount","Net","Status"],"emptyLabel":"No sales yet.","rows":[
        {"id":"s1","name":"November 27, 2026 · 01:50 pm EST","cells":["Morgan Sample","Launch Funnel","$155.00","$124.00","Paid"],"tone":"success","sortKey":1795805400000}
       ]}}}}
    ]}
    """

    static let projectionsJSON = """
    {"projections":{"hasUsed":true,"currency":"USD","timezone":"America/New_York","generatedAt":"2026-11-27T12:00:00Z","pastDueSubscriptions":2,
     "windows":[
      {"days":7,"barUnit":"day","totals":{"scheduled":9800,"expected":8700,"charges":95},"products":[{"productId":"1","name":"ScalePlus Custom Plan","scheduled":7000,"expected":6300,"charges":70}],
       "bars":[{"date":"2026-11-28","label":"Nov 28","scheduled":{"monthly":1200,"annual":300,"payment_plan":200},"expected":{"monthly":1100,"annual":260,"payment_plan":180}},
               {"date":"2026-11-29","label":"Nov 29","scheduled":{"monthly":1400,"quarterly":200},"expected":{"monthly":1250,"quarterly":180}},
               {"date":"2026-11-30","label":"Nov 30","scheduled":{"monthly":1900,"payment_plan":400},"expected":{"monthly":1700,"payment_plan":350}}]},
      {"days":30,"barUnit":"week","totals":{"scheduled":41000,"expected":36500,"charges":410},"products":[{"productId":1,"name":"ScalePlus Custom Plan","scheduled":30000,"expected":27000,"charges":300},{"productId":"2","name":"Groove Pro Annual","scheduled":11000,"expected":9500,"charges":110}],
       "bars":[{"date":"2026-11-28","label":"Nov 28","scheduled":{"monthly":8000,"annual":1500,"payment_plan":900},"expected":{"monthly":7200,"annual":1300,"payment_plan":800}},
               {"date":"2026-12-05","label":"Dec 5","scheduled":{"monthly":9000,"quarterly":600},"expected":{"monthly":8000,"quarterly":540}},
               {"date":"2026-12-12","label":"Dec 12","scheduled":{"monthly":9500,"payment_plan":1200,"other":300},"expected":{"monthly":8400,"payment_plan":1000,"other":250}},
               {"date":"2026-12-19","label":"Dec 19","scheduled":{"monthly":8800,"annual":1200},"expected":{"monthly":7900,"annual":1100}}]}
     ]}}
    """

    static func widgets(_ json: String) -> [StatWidget] {
        (try? JSONDecoder().decode(WidgetsPayload.self, from: Data(json.utf8)).widgets) ?? nil ?? []
    }

    static func projections() -> RevenueProjections? {
        try? JSONDecoder().decode(ProjectionsPayload.self, from: Data(projectionsJSON.utf8)).projections
    }

    @MainActor
    static func snapshot(to url: URL, source: SalesSource, forecast: Bool, language: InterfaceLanguage = .english) {
        let auth = AuthController()
        let store = SalesStore(auth: auth)
        store.inject(feed: .groove, widgets: widgets(grooveJSON))
        store.inject(feed: .scalegg, widgets: widgets(scaleJSON))
        if let value = projections() { store.inject(projections: value) }

        let view = PopoverContent(source: source, tab: forecast ? .forecast : .sales)
            .environmentObject(store)
            .environmentObject(auth)
            .environment(\.salesLanguage, language)
            .environment(\.locale, language.formattingLocale)
            .padding(14)
            .frame(width: 600)
            .background(Theme.background)
            .environment(\.colorScheme, .light)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        guard let image = renderer.nsImage,
              let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else {
            FileHandle.standardError.write(Data("Snapshot failed\n".utf8))
            return
        }
        try? png.write(to: url)
    }
}

extension SalesStore {
    func inject(feed: SalesSource, widgets: [StatWidget]) {
        setFeed(feed, .ready(widgets))
    }

    func inject(projections value: RevenueProjections) {
        setProjections(.ready(value))
    }
}
