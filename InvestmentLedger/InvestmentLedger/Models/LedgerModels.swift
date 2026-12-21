import Foundation
import SwiftData

enum CurrencyCode: String, Codable, CaseIterable, Identifiable {
    case cny = "CNY"
    case usd = "USD"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cny: "人民币"
        case .usd: "美元"
        }
    }

    var symbol: String {
        switch self {
        case .cny: "¥"
        case .usd: "$"
        }
    }
}

enum AccountKind: String, Codable, CaseIterable, Identifiable {
    case bank
    case broker
    case crypto
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .bank: "银行"
        case .broker: "券商"
        case .crypto: "加密平台"
        case .other: "其他"
        }
    }

    var recordingHint: String {
        switch self {
        case .bank: "填写账户余额。"
        case .broker: "填写含现金和持仓、扣除融资负债后的账户净值，不要填购买力。"
        case .crypto: "填写折成美元的净资产。现货、理财和合约不要重复计算；稳定币若不等于美元，请在备注里写明。"
        case .other: "填写该账户的净资产。"
        }
    }
}

@Model
final class Account {
    var id: UUID
    var name: String
    var platform: String
    var kindRaw: String
    var currencyRaw: String
    var note: String
    var isArchived: Bool
    var sortOrder: Int
    var createdAt: Date

    @Relationship(deleteRule: .cascade, inverse: \BalanceEntry.account)
    var entries: [BalanceEntry] = []

    init(
        name: String,
        platform: String,
        kind: AccountKind,
        currency: CurrencyCode,
        note: String = "",
        sortOrder: Int = 0
    ) {
        self.id = UUID()
        self.name = name
        self.platform = platform
        self.kindRaw = kind.rawValue
        self.currencyRaw = currency.rawValue
        self.note = note
        self.isArchived = false
        self.sortOrder = sortOrder
        self.createdAt = Date()
    }

    var kind: AccountKind {
        get { AccountKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }

    var currency: CurrencyCode {
        get { CurrencyCode(rawValue: currencyRaw) ?? .cny }
        set { currencyRaw = newValue.rawValue }
    }
}

@Model
final class SnapshotPeriod {
    var id: UUID
    var title: String
    var recordedOn: Date
    var lockedRate: Decimal?
    var isCurrent: Bool
    var note: String
    var createdAt: Date

    @Relationship(deleteRule: .cascade, inverse: \BalanceEntry.period)
    var entries: [BalanceEntry] = []

    init(title: String, recordedOn: Date, note: String = "", isCurrent: Bool = true) {
        self.id = UUID()
        self.title = title
        self.recordedOn = recordedOn
        self.lockedRate = nil
        self.isCurrent = isCurrent
        self.note = note
        self.createdAt = Date()
    }

    var isLocked: Bool { lockedRate != nil }
}

@Model
final class BalanceEntry {
    var id: UUID
    var amount: Decimal?
    var asOf: Date?
    var isUpdated: Bool
    var note: String
    var account: Account?
    var period: SnapshotPeriod?

    init(account: Account, period: SnapshotPeriod) {
        self.id = UUID()
        self.amount = nil
        self.asOf = nil
        self.isUpdated = false
        self.note = ""
        self.account = account
        self.period = period
    }
}

@Model
final class RateSetting {
    var usdToCny: Decimal
    var quoteDate: Date
    var sourceNote: String
    var updatedAt: Date
    var hasBeenSet: Bool

    init(usdToCny: Decimal, quoteDate: Date, sourceNote: String, hasBeenSet: Bool) {
        self.usdToCny = usdToCny
        self.quoteDate = quoteDate
        self.sourceNote = sourceNote
        self.updatedAt = Date()
        self.hasBeenSet = hasBeenSet
    }
}
