import Foundation
import SwiftData

enum LedgerStore {
    static func bootstrap(in context: ModelContext) {
        let rates = (try? context.fetch(FetchDescriptor<RateSetting>())) ?? []
        if rates.isEmpty {
            context.insert(
                RateSetting(
                    usdToCny: Decimal(string: "7.0000") ?? 7,
                    quoteDate: LedgerCalendar.startOfDay(),
                    sourceNote: "请改成你采用的估值汇率，例如中国银行美元中行折算价。",
                    hasBeenSet: false
                )
            )
        }

        let accounts = (try? context.fetch(FetchDescriptor<Account>())) ?? []
        let periods = (try? context.fetch(FetchDescriptor<SnapshotPeriod>())) ?? []
        if periods.isEmpty, !accounts.isEmpty {
            _ = startPeriod(in: context, recordedOn: Date(), note: "")
        }
        try? context.save()
    }

    static func currentRate(in context: ModelContext) -> RateSetting? {
        let rates = (try? context.fetch(FetchDescriptor<RateSetting>())) ?? []
        return rates.first
    }

    static func currentPeriod(in context: ModelContext) -> SnapshotPeriod? {
        let periods = (try? context.fetch(FetchDescriptor<SnapshotPeriod>())) ?? []
        return periods.first(where: \.isCurrent)
    }

    static func activeAccounts(in context: ModelContext) -> [Account] {
        let accounts = (try? context.fetch(FetchDescriptor<Account>())) ?? []
        return accounts
            .filter { !$0.isArchived }
            .sorted { lhs, rhs in
                if lhs.sortOrder == rhs.sortOrder {
                    return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
                }
                return lhs.sortOrder < rhs.sortOrder
            }
    }

    @discardableResult
    static func addAccount(
        in context: ModelContext,
        name: String,
        platform: String,
        kind: AccountKind,
        currency: CurrencyCode,
        note: String
    ) -> Account {
        let nextOrder = ((try? context.fetch(FetchDescriptor<Account>())) ?? []).map(\.sortOrder).max() ?? -1
        let account = Account(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            platform: platform.trimmingCharacters(in: .whitespacesAndNewlines),
            kind: kind,
            currency: currency,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            sortOrder: nextOrder + 1
        )
        context.insert(account)

        if let period = currentPeriod(in: context), !period.isLocked {
            let entry = BalanceEntry(account: account, period: period)
            context.insert(entry)
        } else if currentPeriod(in: context) == nil {
            _ = startPeriod(in: context, recordedOn: Date(), note: "")
        }
        try? context.save()
        return account
    }

    static func archive(_ account: Account, in context: ModelContext) {
        account.isArchived = true
        if let period = currentPeriod(in: context), !period.isLocked {
            for entry in period.entries where entry.account?.id == account.id && !entry.isUpdated {
                context.delete(entry)
            }
        }
        try? context.save()
    }

    static func restore(_ account: Account, in context: ModelContext) {
        account.isArchived = false
        if let period = currentPeriod(in: context), !period.isLocked {
            let alreadyLinked = period.entries.contains { $0.account?.id == account.id }
            if !alreadyLinked {
                context.insert(BalanceEntry(account: account, period: period))
            }
        }
        try? context.save()
    }

    @discardableResult
    static func startPeriod(in context: ModelContext, recordedOn: Date, note: String) -> SnapshotPeriod {
        if let current = currentPeriod(in: context) {
            if current.lockedRate == nil, let rate = currentRate(in: context)?.usdToCny {
                current.lockedRate = rate
            }
            current.isCurrent = false
        }

        let period = SnapshotPeriod(
            title: LedgerCalendar.periodTitle(for: recordedOn),
            recordedOn: LedgerCalendar.startOfDay(recordedOn),
            note: note,
            isCurrent: true
        )
        context.insert(period)
        for account in activeAccounts(in: context) {
            context.insert(BalanceEntry(account: account, period: period))
        }
        try? context.save()
        return period
    }

    static func saveBalance(
        _ entry: BalanceEntry,
        amount: Decimal,
        asOf: Date,
        note: String,
        in context: ModelContext
    ) {
        entry.amount = amount
        entry.asOf = LedgerCalendar.startOfDay(asOf)
        entry.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        entry.isUpdated = true
        try? context.save()
    }

    static func clearBalance(_ entry: BalanceEntry, in context: ModelContext) {
        entry.amount = nil
        entry.asOf = nil
        entry.isUpdated = false
        try? context.save()
    }

    static func lockCurrentPeriod(in context: ModelContext) {
        guard let period = currentPeriod(in: context),
              let rate = currentRate(in: context)?.usdToCny,
              rate > 0 else { return }
        period.lockedRate = rate
        try? context.save()
    }

    static func unlockCurrentPeriod(in context: ModelContext) {
        guard let period = currentPeriod(in: context), period.isCurrent else { return }
        period.lockedRate = nil
        try? context.save()
    }

    static func lines(for period: SnapshotPeriod, entries: [BalanceEntry]? = nil) -> [AccountLine] {
        let source = entries ?? period.entries
        return source.filter { $0.period?.id == period.id }.compactMap { entry in
            guard let account = entry.account else { return nil }
            return AccountLine(
                id: entry.id,
                name: account.name,
                platform: account.platform.isEmpty ? account.name : account.platform,
                kind: account.kind,
                currency: account.currency,
                amount: entry.amount,
                isUpdated: entry.isUpdated
            )
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    static func summary(for period: SnapshotPeriod, currentRate: Decimal, entries: [BalanceEntry]? = nil) -> PeriodSummary {
        let rate = PortfolioCalculator.effectiveRate(lockedRate: period.lockedRate, currentRate: currentRate)
        return PortfolioCalculator.summarize(lines: lines(for: period, entries: entries), rate: rate)
    }

    static func previousCompletePeriod(before period: SnapshotPeriod, in periods: [SnapshotPeriod]) -> SnapshotPeriod? {
        periods
            .filter { $0.id != period.id && $0.createdAt < period.createdAt }
            .sorted { $0.createdAt > $1.createdAt }
            .first
    }

    static func loadExampleAccounts(in context: ModelContext) {
        let existing = (try? context.fetch(FetchDescriptor<Account>())) ?? []
        guard existing.isEmpty else { return }
        let samples: [(String, String, AccountKind, CurrencyCode)] = [
            ("工资卡", "示例银行", .bank, .cny),
            ("A股账户", "示例券商", .broker, .cny),
            ("美元券商", "示例海外券商", .broker, .usd),
            ("美元存款", "示例海外银行", .bank, .usd)
        ]
        for (index, sample) in samples.enumerated() {
            let account = Account(
                name: sample.0,
                platform: sample.1,
                kind: sample.2,
                currency: sample.3,
                sortOrder: index
            )
            context.insert(account)
        }
        if let rate = currentRate(in: context) {
            rate.usdToCny = Decimal(string: "7.1000") ?? 7.1
            rate.hasBeenSet = true
            rate.sourceNote = "示例汇率，仅用于查看界面。正式记录前请改成你的估值汇率。"
            rate.updatedAt = Date()
        }
        _ = startPeriod(in: context, recordedOn: Date(), note: "示例期次")
        try? context.save()
    }

    static func csv(for period: SnapshotPeriod, currentRate: Decimal, entries: [BalanceEntry]? = nil) -> String {
        let summary = summary(for: period, currentRate: currentRate, entries: entries)
        var rows = ["期次,记录日期,账户,平台,类型,币种,净资产,截至日期,已更新,备注,折合人民币,使用汇率"]
        let source = (entries ?? period.entries).filter { $0.period?.id == period.id }
        let entries = source.sorted {
            ($0.account?.name ?? "").localizedStandardCompare($1.account?.name ?? "") == .orderedAscending
        }
        for entry in entries {
            guard let account = entry.account else { continue }
            let cny: String
            if let amount = entry.amount,
               let converted = PortfolioCalculator.convertToCNY(amount, currency: account.currency, rate: summary.rate) {
                cny = MoneyFormat.inputText(for: converted)
            } else {
                cny = ""
            }
            let fields = [
                period.title,
                MoneyFormat.day(period.recordedOn),
                account.name,
                account.platform,
                account.kind.title,
                account.currency.rawValue,
                entry.amount.map { MoneyFormat.inputText(for: $0) } ?? "",
                entry.asOf.map { MoneyFormat.day($0) } ?? "",
                entry.isUpdated ? "是" : "否",
                entry.note,
                cny,
                MoneyFormat.rate(summary.rate)
            ].map(csvEscape)
            rows.append(fields.joined(separator: ","))
        }
        return rows.joined(separator: "\n")
    }

    private static func csvEscape(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") {
            return "\"\(value.replacingOccurrences(of: "\"", with: "\"\""))\""
        }
        return value
    }
}
