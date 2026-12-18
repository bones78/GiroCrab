import XCTest
@testable import GiroCrabUI

final class CardAvailabilityTests: XCTestCase {
    func testIssuerAmountTakesPrecedenceIncludingZeroAndNegativeValues() {
        let reportedAmounts: [Int64] = [240_000, 0, -500]
        for available in reportedAmounts {
            let credit = CardAvailability(available: available, limit: 500_000, balance: -210_000)
            XCTAssertEqual(credit?.available, available)
            XCTAssertEqual(credit?.limit, 500_000)
            XCTAssertEqual(credit?.isEstimated, false)
        }
        XCTAssertEqual(CardAvailability(available: 0, limit: nil, balance: -100)?.available, 0)
    }

    func testEstimatedAndMissingAmounts() {
        let credit = CardAvailability(available: nil, limit: 250_000, balance: -35_000)
        XCTAssertEqual(credit?.available, 215_000)
        XCTAssertEqual(credit?.isEstimated, true)
        XCTAssertEqual(CardAvailability(available: nil, limit: 100, balance: -200)?.available, 0)
        XCTAssertNil(CardAvailability(available: nil, limit: nil, balance: 0))
    }
    func testHeaderUsesReportedCreditOnlyForAmazonVisa() {
        let credit = CardAvailability(available: 480_000, limit: 500_000, balance: -15_000)
        XCTAssertEqual(credit?.headerUsed(for: .amazonVisa), 20_000)
        XCTAssertNil(credit?.headerUsed(for: .americanExpress))
        XCTAssertNil(credit?.headerUsed(for: nil))
        let unused = CardAvailability(available: 500_000, limit: 500_000, balance: -100)
        XCTAssertEqual(unused?.headerUsed(for: .amazonVisa), 0)
        let estimated = CardAvailability(available: nil, limit: 500_000, balance: -15_000)
        XCTAssertNil(estimated?.headerUsed(for: .amazonVisa))
        let missingLimit = CardAvailability(available: 480_000, limit: nil, balance: -15_000)
        XCTAssertNil(missingLimit?.headerUsed(for: .amazonVisa))
    }

    func testUsedCreditRequiresAnIssuerAmountAndLimit() {
        XCTAssertEqual(CardAvailability(available: 480_000, limit: 500_000, balance: -15_000)?.used, 20_000)
        XCTAssertEqual(CardAvailability(available: 0, limit: 500_000, balance: -500_000)?.used, 500_000)
        XCTAssertEqual(CardAvailability(available: -500, limit: 500_000, balance: -500_000)?.used, 500_500)
        XCTAssertNil(CardAvailability(available: nil, limit: 500_000, balance: -15_000)?.used)
        XCTAssertNil(CardAvailability(available: 100, limit: nil, balance: -15_000)?.used)
        XCTAssertNil(CardAvailability(available: Int64.min, limit: 1, balance: 0)?.used)
    }

}
