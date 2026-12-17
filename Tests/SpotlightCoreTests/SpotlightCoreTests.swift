import Foundation
import Testing
@testable import SpotlightCore

@Suite("SpotlightCore Engines")
struct SpotlightCoreTests {

    @Test("Calculator expressions and safety guards")
    func testCalculatorExpressions() {
        #expect(CalcEngine.evaluate("12*7+3")?.value == 87)
        #expect(CalcEngine.evaluate("20% of 250")?.value == 50)
        #expect(CalcEngine.evaluate("250 + 10%")?.value == 275)
        #expect(CalcEngine.evaluate("2^10")?.value == 1024)
        #expect(CalcEngine.evaluate("sqrt(144)")?.value == 12)
        #expect(CalcEngine.evaluate("max(1,234)")?.value == 234)
        #expect(CalcEngine.evaluate("1,000 + 2,500")?.value == 3500)
        #expect(CalcEngine.evaluate("14:30") == nil)
        #expect(CalcEngine.evaluate("v1.2.3") == nil)
        #expect(CalcEngine.evaluate("hello world") == nil)
        #expect(CalcEngine.evaluate("10/0") == nil)
    }

    @Test("Offline unit conversions across families")
    func testUnitConversions() throws {
        let kmToMi = try #require(UnitsEngine.convert("10 km to miles"))
        #expect(abs(kmToMi.value - 6.2137119) < 0.001)
        #expect(kmToMi.text.hasSuffix("mi"))
        #expect(!UnitsEngine.related(kmToMi).isEmpty)

        let fToC = try #require(UnitsEngine.convert("72f in c"))
        #expect(abs(fToC.value - 22.2222) < 0.01)

        let gibToMb = try #require(UnitsEngine.convert("5 GiB to MB"))
        #expect(abs(gibToMb.value - 5368.709) < 0.1)

        #expect(UnitsEngine.convert("10 km to kg") == nil)
    }

    @Test("Currency parsing, shorthand guards, and multi-currency arithmetic")
    func testCurrencyParsingAndEvaluation() throws {
        let simple = try #require(CurrencyEngine.parse("100 USD to EUR"))
        #expect(simple.amount == 100)
        #expect(simple.base == "USD")
        #expect(simple.quote == "EUR")

        let shorthand = try #require(CurrencyEngine.parse("$50", defaultCurrency: "EUR"))
        #expect(shorthand.base == "USD")
        #expect(shorthand.quote == "EUR")

        #expect(CurrencyEngine.parse("2 cup", defaultCurrency: "EUR") == nil)
        #expect(CurrencyEngine.parse("5 pounds", defaultCurrency: "EUR") == nil)

        let expr = try #require(CurrencyEngine.parse("10 USD + 20 EUR to GBP"))
        #expect(expr.expression != nil)
        let now = Date().timeIntervalSince1970
        let rates: [String: ExchangeRate] = [
            "USD/GBP": ExchangeRate(base: "USD", quote: "GBP", rate: 0.8, date: "2026-11-28", fetchedAt: now),
            "EUR/GBP": ExchangeRate(base: "EUR", quote: "GBP", rate: 0.85, date: "2026-11-28", fetchedAt: now)
        ]
        let res = CurrencyEngine.result(for: expr, rates: rates, now: now)
        #expect(res?.text == "25 GBP")
    }

    @Test("Natural-language reminder, calendar event, and ICS generation")
    func testNaturalTimeParsing() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = cal.date(from: DateComponents(year: 2026, month: 11, day: 28, hour: 10, minute: 0))!

        let rem = try #require(NaturalTimeEngine.parseReminder("remind me in 20m to check the oven", now: now, calendar: cal))
        #expect(!rem.needsTime)
        #expect(rem.message == "Check the oven")
        #expect(rem.minutes == 20)

        let ev = try #require(NaturalTimeEngine.parseEvent("meeting with sarah tomorrow at 13:00 for 2 hours", now: now, calendar: cal))
        #expect(ev.title == "Meeting with sarah")
        #expect(ev.durationMinutes == 120)
        #expect(!ev.allDay)

        let ics = NaturalTimeEngine.makeICS(for: ev)
        #expect(ics.contains("BEGIN:VEVENT"))
        #expect(ics.contains("SUMMARY:Meeting with sarah"))
    }

    @Test("Web bangs, DeepL translation pairs, URL detection, and Spotify Jam")
    func testWebEngine() {
        let gh = WebEngine.bang("gh swift spotlight")
        #expect(gh?.key == "gh")
        #expect(gh?.query == "swift spotlight")
        #expect(WebEngine.searchURL(query: "swift", engineKey: "gh").contains("github.com/search"))

        let tr = WebEngine.translation("hello world to italian")
        #expect(tr?.code == "it")
        #expect(tr?.text == "hello world")
        #expect(WebEngine.searchURL(query: "hello world to italian", engineKey: "tr").contains("#en/it/"))

        #expect(WebEngine.detectURL("github.com/apple/swift") == "https://github.com/apple/swift")
        #expect(WebEngine.detectURL("localhost:3000") == "http://localhost:3000")
        #expect(WebEngine.isSpotifyJamURL("https://spotify.link/abc12345"))
        #expect(WebEngine.isSpotifyJamURL("https://open.spotify.com/socialsession/1234567890abcdef"))
    }

    @Test("Fuzzy tiers, frecency bonuses, and FileRank depth penalties")
    func testFuzzyAndRanking() {
        let exact = FuzzyEngine.match(FuzzyCandidate(title: "Safari"), query: "safari")
        let prefix = FuzzyEngine.match(FuzzyCandidate(title: "Safari Technology Preview"), query: "safari")
        let acronym = FuzzyEngine.match(FuzzyCandidate(title: "Visual Studio Code"), query: "vsc")
        #expect(exact?.tier == .exact)
        #expect(prefix?.tier == .prefix)
        #expect(acronym?.tier == .metadata)

        var store = FrecencyStoreData()
        store = FrecencyEngine.bump(store: store, id: "app:com.apple.Safari", contextKeys: ["query:sa"], now: 1_000_000)
        let bonuses = FrecencyEngine.bonuses(store: store, id: "app:com.apple.Safari", contextKey: "query:sa", now: 1_000_500)
        #expect(bonuses.recency > 0)
        #expect(bonuses.frequency > 0)
        #expect(bonuses.context > 0)

        let files = [
            FileCandidate(path: "/Users/me/.cache/a/b/c/d/download", name: "download", dir: "/Users/me/.cache/a/b/c/d", isDir: true),
            FileCandidate(path: "/Users/me/Downloads", name: "Downloads", dir: "/Users/me", isDir: true)
        ]
        let rankedFiles = FileRankEngine.rank(files, pattern: "Download", searchRoot: "/Users/me")
        #expect(rankedFiles.first?.name == "Downloads")
    }

    @Test("Query parser filters, colon views, and weather intent detection")
    func testQueryParserAndWeatherIntent() {
        let p1 = QueryParser.parse("f invoice")
        #expect(p1.filter == "file")
        #expect(p1.text == "invoice")

        let p2 = QueryParser.parse("ports: 8080")
        #expect(p2.filter == "ports")
        #expect(p2.text == "8080")
        #expect(QueryParser.isView("ports"))

        let p3 = QueryParser.parse("ai: explain DNS")
        #expect(p3.filter == "ai")
        #expect(p3.text == "explain DNS")

        #expect(WeatherIntent.isWeather("what's the weather in Milan?"))
        #expect(!WeatherIntent.isWeather("explain LLM temperature parameter"))
    }

    @Test("AI artifact validation and pure Swift unified diff generation")
    func testArtifactValidationAndDiff() throws {
        let paletteObj: [String: Any] = [
            "type": "palette",
            "title": "Nord",
            "colors": [
                ["label": "Bg", "hex": "#2e3440"],
                ["label": "Accent", "hex": "#88c0d0"]
            ]
        ]
        let art = try ArtifactValidator.validate(paletteObj)
        if case .palette(let p) = art {
            #expect(p.colors[0].hex == "#2E3440")
        } else {
            Issue.record("Expected palette artifact")
        }

        let diffObj: [String: Any] = [
            "type": "diff",
            "title": "Config update",
            "note": "Illustrative example",
            "files": [[
                "path": "config.toml",
                "before": "port = 8080\ndebug = false",
                "after": "port = 9090\ndebug = true"
            ]]
        ]
        let diffArt = try ArtifactValidator.validate(diffObj)
        if case .diff(let d) = diffArt {
            #expect(d.files.first?.added == 2)
            #expect(d.files.first?.removed == 2)
        } else {
            Issue.record("Expected diff artifact")
        }

        #expect(throws: Error.self) {
            try ArtifactValidator.validateMap([
                "title": "Invalid", "latitude": 0.0, "longitude": 0.0, "zoom": 10
            ])
        }
    }

    @Test("Italian natural-language reminders, events, units, currencies, and filters")
    func testItalianLocalization() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = cal.date(from: DateComponents(year: 2026, month: 11, day: 28, hour: 10, minute: 0))!

        let rem = try #require(NaturalTimeEngine.parseReminder("ricordami tra 20m di controllare il forno", now: now, calendar: cal))
        #expect(!rem.needsTime)
        #expect(rem.message == "Controllare il forno")
        #expect(rem.minutes == 20)
        #expect(rem.label == "oggi alle 10:20")

        let ev = try #require(NaturalTimeEngine.parseEvent("riunione con sarah domani alle 13:00 per 2 ore", now: now, calendar: cal))
        #expect(ev.title == "Riunione con sarah")
        #expect(ev.durationMinutes == 120)
        #expect(ev.label == "domani alle 13:00")

        let km = try #require(UnitsEngine.convert("10 chilometri in miglia"))
        #expect(abs(km.value - 6.2137) < 0.001)

        let cur = try #require(CurrencyEngine.parse("100 dollari in euro"))
        #expect(cur.base == "USD")
        #expect(cur.quote == "EUR")

        let tr = try #require(WebEngine.translation("ciao mondo in inglese"))
        #expect(tr.code == "en")
        #expect(tr.name == "Inglese")

        let q1 = QueryParser.parse("appunti: ssh")
        #expect(q1.filter == "clipboard")
        #expect(q1.text == "ssh")

        let q2 = QueryParser.parse("azione: modalità scura")
        #expect(q2.filter == "action")
        #expect(q2.text == "modalità scura")
    }
}
