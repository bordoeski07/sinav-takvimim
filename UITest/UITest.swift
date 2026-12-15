import XCTest

final class UITest: XCTestCase {
    let app = XCUIApplication()
    override func setUp() { continueAfterFailure = true }

    func cek(_ ad: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = ad; a.lifetime = .keepAlways
        add(a)
    }
    func ac(_ ek: [String] = []) {
        app.launchArguments = ["-ornek", "-AppleLanguages", "(tr)", "-AppleLocale", "tr_TR"] + ek
        app.launch()
        let sb = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for _ in 0..<2 {
            let b = sb.alerts.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Full' OR label == 'Allow' OR label CONTAINS[c] 'Tam Eri' OR label == 'İzin Ver'")).firstMatch
            if b.waitForExistence(timeout: 10) { b.tap() } else { break }
        }
    }
    func gun(_ n: Int) -> XCUIElement {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return app.buttons["gun-" + f.string(from: Calendar.current.date(byAdding: .day, value: n, to: .now)!)]
    }

    func testAkis() {
        ac()
        XCTAssertTrue(app.buttons["sinavSeridi"].waitForExistence(timeout: 15), "sınav şeridi")
        sleep(1); cek("01-ay")
        let ilk = app.staticTexts.firstMatch.label
        app.swipeUp(); app.swipeUp(); sleep(1); cek("02-kaydir")
        XCTAssertTrue(app.buttons["Bugün"].exists, "bugün düğmesi (\(ilk))")
        app.buttons["Bugün"].tap(); sleep(1)
        XCTAssertTrue(gun(0).isHittable, "bugüne dönüş")
        gun(0).tap()
        XCTAssertTrue(app.staticTexts["gunBasligi"].waitForExistence(timeout: 5)); sleep(1); cek("03-gun")
        // ekle
        app.buttons["Bu güne ekle"].tap()
        let t = app.descendants(matching: .any)["baslik"].firstMatch
        XCTAssertTrue(t.waitForExistence(timeout: 5)); t.tap(); t.typeText("Deneme final"); sleep(1); cek("04-ekle")
        app.buttons["Ekle"].tap(); sleep(2); cek("05-eklendi")
        let d = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Deneme final'")).firstMatch
        XCTAssertTrue(d.waitForExistence(timeout: 5), "eklenen görünmüyor")
        // sürükle
        if !d.isHittable { app.swipeUp() }
        let once = d.label, m = d.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.4))
        m.press(forDuration: 0.8, thenDragTo: m.withOffset(.init(dx: 0, dy: -90)), withVelocity: .slow, thenHoldForDuration: 0.3)
        sleep(1); cek("06-tasindi")
        XCTAssertNotEqual(once, d.label, "sürükleme")
        sleep(6)
        // sil
        d.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.4)).tap()
        XCTAssertTrue(app.buttons["Kaydet"].waitForExistence(timeout: 5)); sleep(1); cek("07-duzenle")
        app.swipeUp(); app.swipeUp()
        app.buttons["Etkinliği sil"].tap(); sleep(1); cek("08-sil")
        app.buttons["Sil"].firstMatch.tap(); sleep(2)
        XCTAssertFalse(d.exists, "silinmedi"); cek("09-silindi")
        // yana kaydırınca sonraki gün
        let b = app.staticTexts["gunBasligi"].label
        app.windows.firstMatch.swipeLeft(); sleep(1); cek("10-ertesi")
        XCTAssertNotEqual(b, app.staticTexts["gunBasligi"].label, "gün kaydırma")
        app.navigationBars.buttons.firstMatch.tap(); sleep(1)
        app.buttons["Ara ve listele"].tap(); sleep(1); cek("11-liste"); app.buttons["Bitti"].tap(); sleep(1)
        app.buttons["Ayarlar"].tap(); sleep(1); cek("12-ayar"); app.buttons["Deneme bildirimi gönder"].tap(); _ = app.alerts.firstMatch.waitForExistence(timeout: 5); cek("12b-deneme")
        let sb = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let bn = sb.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'navlarım çalışıyor'")).firstMatch
        XCTAssertTrue(bn.waitForExistence(timeout: 12), "bildirim gelmedi"); cek("14-bildirim")
    }

    func testGorunumler() {
        for (ad, ek) in [("koyu", ["-tema", "koyu"])] {
            ac(ek)
            _ = app.buttons["sinavSeridi"].waitForExistence(timeout: 15); sleep(1); cek("20-\(ad)-ay")
            if ad == "koyu" || ad == "lavanta" { gun(2).tap(); sleep(2); cek("21-\(ad)-gun") }
            app.terminate()
        }
        ac(["-widget"]); sleep(3); cek("30-widget")
        XCTAssertTrue(app.staticTexts["excel"].label.contains("MAT101 Matematik (Final) 2026-12-17 19:00-21:00 Amfi 2"), "excel: \(app.staticTexts["excel"].label)")
        app.terminate(); ac(["-widget", "-tema", "koyu"]); sleep(3); cek("31-widget-koyu")
    }

    /// Gerçek widget'ı ana ekrana ekler: uzantının takvimi okuyabildiğini gösterir
    func testWidgetAnaEkran() {
        ac(); sleep(3)
        let sb = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        XCUIDevice.shared.press(.home); sleep(2)
        sb.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.62)).press(forDuration: 2.5); sleep(1); cek("40-anaekran")
        func dokun(_ p: String, _ s: TimeInterval = 4) -> Bool {
            let b = sb.buttons.matching(NSPredicate(format: p)).firstMatch
            guard b.waitForExistence(timeout: s) else { return false }
            b.tap(); sleep(1); return true
        }
        _ = dokun("label == 'Edit' OR label == 'Düzenle'")
        XCTAssertTrue(dokun("label CONTAINS[c] 'Add Widget' OR label CONTAINS[c] 'Araç Takımı Ekle'"), "widget ekle"); sleep(2); cek("41-galeri")
        let a = sb.searchFields.firstMatch
        if a.waitForExistence(timeout: 4) { a.tap(); a.typeText("navlar"); sleep(2) }
        cek("42-ara")
        let h = sb.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'navlarım' AND NOT (identifier CONTAINS 'search')")).allElementsBoundByIndex.last { $0.isHittable }
        h?.tap(); sleep(3); cek("43-sec")
        _ = dokun("label CONTAINS[c] 'Add Widget' OR label CONTAINS[c] 'Araç Takımı Ekle'"); sleep(3)
        _ = dokun("label == 'Done' OR label == 'Bitti'", 3); sleep(6); cek("44-widget-gercek")
    }
}
