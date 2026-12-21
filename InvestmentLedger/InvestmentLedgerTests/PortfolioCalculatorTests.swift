import XCTest
@testable import InvestmentLedger

final class PortfolioCalculatorTests: XCTestCase {
    func testCNYAmountStaysInCNY() {
        let converted = PortfolioCalculator.convertToCNY(100, currency: .cny, rate: 7)
        XCTAssertEqual(converted, 100)
    }

    func testUSDAmountConvertsWithRate() {
        let converted = PortfolioCalculator.convertToCNY(10, currency: .usd, rate: Decimal(string: "7.1")!)
        XCTAssertEqual(converted, Decimal(string: "71"))
    }

    func testZeroRateIsRejected() {
        XCTAssertNil(PortfolioCalculator.convertToCNY(10, currency: .usd, rate: 0))
        XCTAssertNil(PortfolioCalculator.convertToUSD(10, currency: .cny, rate: 0))
    }

    func testIncompletePeriodHidesTotalAndIgnoresMissingAmount() {
        let lines = [
            line(name: "银行", platform: "招行", kind: .bank, currency: .cny, amount: 100, updated: true),
            line(name: "券商", platform: "富途", kind: .broker, currency: .usd, amount: nil, updated: false)
        ]
        let summary = PortfolioCalculator.summarize(lines: lines, rate: 7)
        XCTAssertFalse(summary.isComplete)
        XCTAssertNil(summary.totalCNY)
        XCTAssertEqual(summary.pendingCount, 1)
        XCTAssertEqual(summary.recordedCNY, 100)
    }

    func testExplicitZeroCountsAsUpdated() {
        let lines = [
            line(name: "银行", platform: "汇丰", kind: .bank, currency: .cny, amount: 0, updated: true),
            line(name: "券商", platform: "嘉信", kind: .broker, currency: .usd, amount: 10, updated: true)
        ]
        let summary = PortfolioCalculator.summarize(lines: lines, rate: 7)
        XCTAssertTrue(summary.isComplete)
        XCTAssertEqual(summary.totalCNY, 70)
        XCTAssertEqual(summary.totalUSD, 10)
    }

    func testLockedRateIsPreferred() {
        let rate = PortfolioCalculator.effectiveRate(lockedRate: Decimal(string: "6.7"), currentRate: 7.2)
        XCTAssertEqual(rate, Decimal(string: "6.7"))
    }

    func testUnlockedPeriodUsesCurrentRate() {
        let rate = PortfolioCalculator.effectiveRate(lockedRate: nil, currentRate: Decimal(string: "7.05")!)
        XCTAssertEqual(rate, Decimal(string: "7.05"))
    }

    func testChangeIncludesPercent() {
        let change = PortfolioCalculator.change(current: 110, previous: 100)
        XCTAssertEqual(change?.deltaCNY, 10)
        XCTAssertEqual(change?.percent, 10)
    }

    func testPlatformSlicesUseConvertedCNY() {
        let lines = [
            line(name: "人民币", platform: "支付宝", kind: .broker, currency: .cny, amount: 30, updated: true),
            line(name: "美元", platform: "支付宝", kind: .broker, currency: .usd, amount: 10, updated: true)
        ]
        let summary = PortfolioCalculator.summarize(lines: lines, rate: 7)
        XCTAssertEqual(summary.byPlatform.first?.amountCNY, 100)
        XCTAssertEqual(summary.byCurrency.count, 2)
    }

    private func line(
        name: String,
        platform: String,
        kind: AccountKind,
        currency: CurrencyCode,
        amount: Decimal?,
        updated: Bool
    ) -> AccountLine {
        AccountLine(
            id: UUID(),
            name: name,
            platform: platform,
            kind: kind,
            currency: currency,
            amount: amount,
            isUpdated: updated
        )
    }
}
