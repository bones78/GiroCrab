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
    func testUsedCreditDisplayIsOptInAndOnlyForAmazonVisa() {
        XCTAssertFalse(ViewLayout.amazonVisaUsedCreditDefault)
        XCTAssertNil(CardAvailability.usedForDisplay(enabled: false, connector: .amazonVisa,
                                                      available: 480_000, limit: 500_000))
        XCTAssertEqual(CardAvailability.usedForDisplay(enabled: true, connector: .amazonVisa,
                                                        available: 480_000, limit: 500_000), 20_000)
        XCTAssertNil(CardAvailability.usedForDisplay(enabled: true, connector: .americanExpress,
                                                      available: 480_000, limit: 500_000))
        XCTAssertNil(CardAvailability.usedForDisplay(enabled: true, connector: nil,
                                                      available: 480_000, limit: 500_000))
        XCTAssertEqual(CardAvailability.usedForDisplay(enabled: true, connector: .amazonVisa,
                                                        available: 500_000, limit: 500_000), 0)
        XCTAssertNil(CardAvailability.usedForDisplay(enabled: true, connector: .amazonVisa,
                                                      available: nil, limit: 500_000))
        XCTAssertNil(CardAvailability.usedForDisplay(enabled: true, connector: .amazonVisa,
                                                      available: 480_000, limit: nil))
    }

    func testUsedCreditAdjustmentKeepsDebtSignedInTotals() {
        XCTAssertEqual(UsedCreditDisplay.adjustment(used: 75_000, booked: -70_000), -5_000)
        XCTAssertEqual(UsedCreditDisplay.adjustment(used: 0, booked: -70_000), 70_000)
        XCTAssertEqual(UsedCreditDisplay.adjustment(used: -5_000, booked: 2_000), 3_000)
        XCTAssertNil(UsedCreditDisplay.adjustment(used: Int64.min, booked: 0))
        XCTAssertNil(UsedCreditDisplay.adjustment(used: Int64.max, booked: 2))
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
