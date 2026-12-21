import Foundation

enum MoneyFormat {
    private static let zh = Locale(identifier: "zh_CN")

    static func currency(_ value: Decimal, code: CurrencyCode) -> String {
        let formatter = NumberFormatter()
        formatter.locale = zh
        formatter.numberStyle = .currency
        formatter.currencyCode = code.rawValue
        formatter.maximumFractionDigits = 2
        formatter.minimumFractionDigits = 2
        return formatter.string(from: value as NSDecimalNumber) ?? "\(code.symbol)\(value)"
    }

    static func cny(_ value: Decimal) -> String { currency(value, code: .cny) }
    static func usd(_ value: Decimal) -> String { currency(value, code: .usd) }

    static func signedCNY(_ value: Decimal) -> String {
        let formatted = cny(absDecimal(value))
        if value > 0 { return "+\(formatted)" }
        if value < 0 { return "-\(formatted)" }
        return formatted
    }

    static func percent(_ value: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.locale = zh
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 2
        formatter.minimumFractionDigits = 2
        formatter.positivePrefix = "+"
        let number = formatter.string(from: value as NSDecimalNumber) ?? "\(value)"
        return "\(number)%"
    }

    static func rate(_ value: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.locale = zh
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 4
        formatter.maximumFractionDigits = 4
        return formatter.string(from: value as NSDecimalNumber) ?? "\(value)"
    }

    static func day(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = zh
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    static func parseAmount(_ text: String) -> Decimal? {
        let trimmed = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: "，", with: "")
            .replacingOccurrences(of: "¥", with: "")
            .replacingOccurrences(of: "$", with: "")
        guard !trimmed.isEmpty else { return nil }
        return Decimal(string: trimmed, locale: Locale(identifier: "en_US_POSIX"))
    }

    static func inputText(for amount: Decimal?) -> String {
        guard let amount else { return "" }
        var value = amount
        var rounded = Decimal()
        NSDecimalRound(&rounded, &value, 2, .plain)
        return NSDecimalNumber(decimal: rounded).stringValue
    }

    private static func absDecimal(_ value: Decimal) -> Decimal {
        value < 0 ? -value : value
    }
}

enum LedgerCalendar {
    static let shanghai = TimeZone(identifier: "Asia/Shanghai") ?? .current

    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = shanghai
        return calendar
    }

    static func startOfDay(_ date: Date = Date()) -> Date {
        calendar.startOfDay(for: date)
    }

    static func periodTitle(for date: Date = Date()) -> String {
        MoneyFormat.day(date)
    }
}
