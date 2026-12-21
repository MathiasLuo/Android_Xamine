import Foundation

struct AccountLine: Equatable, Identifiable {
    var id: UUID
    var name: String
    var platform: String
    var kind: AccountKind
    var currency: CurrencyCode
    var amount: Decimal?
    var isUpdated: Bool
}

struct MoneySlice: Equatable, Identifiable {
    var id: String
    var title: String
    var amountCNY: Decimal
}

struct PeriodSummary: Equatable {
    var accountCount: Int
    var updatedCount: Int
    var isComplete: Bool
    var rate: Decimal
    var totalCNY: Decimal?
    var totalUSD: Decimal?
    var recordedCNY: Decimal
    var recordedUSD: Decimal
    var byPlatform: [MoneySlice]
    var byKind: [MoneySlice]
    var byCurrency: [MoneySlice]

    var pendingCount: Int { max(accountCount - updatedCount, 0) }
}

struct PeriodChange: Equatable {
    var deltaCNY: Decimal
    var percent: Decimal?
}

enum PortfolioCalculator {
    static func convertToCNY(_ amount: Decimal, currency: CurrencyCode, rate: Decimal) -> Decimal? {
        guard rate > 0 else { return nil }
        switch currency {
        case .cny: return amount
        case .usd: return amount * rate
        }
    }

    static func convertToUSD(_ amount: Decimal, currency: CurrencyCode, rate: Decimal) -> Decimal? {
        guard rate > 0 else { return nil }
        switch currency {
        case .usd: return amount
        case .cny: return amount / rate
        }
    }

    static func effectiveRate(lockedRate: Decimal?, currentRate: Decimal) -> Decimal {
        if let lockedRate, lockedRate > 0 {
            return lockedRate
        }
        return currentRate
    }

    static func summarize(lines: [AccountLine], rate: Decimal) -> PeriodSummary {
        let updated = lines.filter { $0.isUpdated && $0.amount != nil }
        var recordedCNY: Decimal = 0
        var platformTotals: [String: Decimal] = [:]
        var kindTotals: [AccountKind: Decimal] = [:]
        var currencyTotals: [CurrencyCode: Decimal] = [:]

        for line in updated {
            guard let amount = line.amount,
                  let cny = convertToCNY(amount, currency: line.currency, rate: rate) else { continue }
            recordedCNY += cny
            platformTotals[line.platform, default: 0] += cny
            kindTotals[line.kind, default: 0] += cny
            currencyTotals[line.currency, default: 0] += cny
        }

        let isComplete = !lines.isEmpty && updated.count == lines.count && rate > 0
        let totalCNY = isComplete ? recordedCNY : nil
        let totalUSD = totalCNY.flatMap { convertToUSD($0, currency: .cny, rate: rate) }
        let recordedUSD = convertToUSD(recordedCNY, currency: .cny, rate: rate) ?? 0

        return PeriodSummary(
            accountCount: lines.count,
            updatedCount: updated.count,
            isComplete: isComplete,
            rate: rate,
            totalCNY: totalCNY,
            totalUSD: totalUSD,
            recordedCNY: recordedCNY,
            recordedUSD: recordedUSD,
            byPlatform: slices(from: platformTotals),
            byKind: AccountKind.allCases.compactMap { kind in
                guard let amount = kindTotals[kind] else { return nil }
                return MoneySlice(id: kind.rawValue, title: kind.title, amountCNY: amount)
            },
            byCurrency: CurrencyCode.allCases.compactMap { currency in
                guard let amount = currencyTotals[currency] else { return nil }
                return MoneySlice(id: currency.rawValue, title: currency.title, amountCNY: amount)
            }
        )
    }

    static func change(current: Decimal?, previous: Decimal?) -> PeriodChange? {
        guard let current, let previous else { return nil }
        let delta = current - previous
        let percent: Decimal? = previous == 0 ? nil : (delta / previous) * 100
        return PeriodChange(deltaCNY: delta, percent: percent)
    }

    private static func slices(from totals: [String: Decimal]) -> [MoneySlice] {
        totals
            .map { MoneySlice(id: $0.key, title: $0.key, amountCNY: $0.value) }
            .sorted { lhs, rhs in
                if lhs.amountCNY == rhs.amountCNY {
                    return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
                }
                return lhs.amountCNY > rhs.amountCNY
            }
    }
}
