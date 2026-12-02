import XCTest
@testable import RepMileUI

/// #174 option A (Founder, comment 7328650242): screen 32 is "Seu plano fica neste iPhone" (`837:1323`, sheet `1791:10754`), one working way
/// on and the legal line; no account control and no promise. #147 B: 34 offers "Mudar dias", never hours.
final class LocalPlanSheetTests: XCTestCase {
    func testTheSheetSaysWhatTheCanonicalFrameSays() {
        XCTAssertEqual(L.t("ob.local.title"), "Seu plano fica neste iPhone")
        XCTAssertEqual(L.t("ob.local.body"), "Nesta versão não há conta. O plano e os seus registros ficam guardados só neste iPhone, e o treinador "
                       + "acompanha daqui mesmo. Ainda não sincroniza com outros aparelhos e não guardamos cópia na nuvem: se você apagar o app, o "
                       + "plano e os registros vão junto.")
        XCTAssertEqual(L.t("ob.local.continue"), "Continuar neste iPhone")
        XCTAssertEqual(L.t("ob.local.terms"), "Ao continuar, você aceita os Termos de uso e a Política de privacidade.")
    }

    /// The dead account controls are gone from the copy table, not only hidden: a missing key reads back as itself.
    func testNoDeadAccountCopyIsLeft() {
        for key in ["ob.account.title", "ob.account.body", "ob.account.apple", "ob.account.google", "ob.account.email", "ob.account.signIn",
                    "ob.alpha.unavailable", "ob.alpha.haveAccount", "ob.alpha.title", "ob.alpha.body"] {
            XCTAssertEqual(L.t(key), key, "\(key) still in the copy table")
        }
    }

    func testTheFirstWeekOffersDaysNotHours() {
        XCTAssertEqual(L.t("ob.firstWeek.change"), "Mudar dias")
    }
}
