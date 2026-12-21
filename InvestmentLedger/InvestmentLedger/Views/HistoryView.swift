import SwiftData
import SwiftUI

struct HistoryView: View {
    @Query(sort: \SnapshotPeriod.createdAt, order: .reverse) private var periods: [SnapshotPeriod]
    @Query private var rates: [RateSetting]
    @Query private var entries: [BalanceEntry]

    var body: some View {
        NavigationStack {
            List(periods, id: \.id) { period in
                NavigationLink {
                    PeriodDetailView(period: period)
                } label: {
                    historyRow(period)
                }
            }
            .overlay {
                if periods.isEmpty {
                    ContentUnavailableView("还没有历史记录", systemImage: "clock")
                }
            }
            .navigationTitle("历史")
        }
    }

    private func historyRow(_ period: SnapshotPeriod) -> some View {
        let summary = LedgerStore.summary(for: period, currentRate: rates.first?.usdToCny ?? 0, entries: entries)
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(period.title)
                    .font(.headline)
                if period.isCurrent {
                    Text("本期")
                        .font(.caption)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(.tint.opacity(0.15), in: Capsule())
                }
                Spacer()
                if let total = summary.totalCNY {
                    Text(MoneyFormat.cny(total))
                } else {
                    Text("未填齐")
                        .foregroundStyle(.orange)
                }
            }
            Text("\(summary.updatedCount)/\(summary.accountCount) 个账户 · 汇率 \(MoneyFormat.rate(summary.rate))")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}

struct PeriodDetailView: View {
    let period: SnapshotPeriod
    @Query private var rates: [RateSetting]
    @Query private var allEntries: [BalanceEntry]
    @State private var exportURL: URL?

    var body: some View {
        let rate = rates.first?.usdToCny ?? 0
        let summary = LedgerStore.summary(for: period, currentRate: rate, entries: allEntries)
        let entries = allEntries
            .filter { $0.period?.id == period.id }
            .sorted {
                ($0.account?.name ?? "").localizedStandardCompare($1.account?.name ?? "") == .orderedAscending
            }

        List {
            Section("合计") {
                if let total = summary.totalCNY, let usd = summary.totalUSD {
                    LabeledContent("人民币", value: MoneyFormat.cny(total))
                    LabeledContent("美元", value: MoneyFormat.usd(usd))
                } else {
                    Text("还有 \(summary.pendingCount) 个账户待更新，总额暂不显示。")
                        .foregroundStyle(.secondary)
                }
                LabeledContent("使用汇率", value: "1 USD = \(MoneyFormat.rate(summary.rate)) CNY")
                LabeledContent("汇率状态", value: period.isLocked ? "已锁定" : "未锁定")
                if !period.note.isEmpty {
                    LabeledContent("备注", value: period.note)
                }
            }

            Section("账户") {
                ForEach(entries, id: \.id) { entry in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(entry.account?.name ?? "账户")
                            Spacer()
                            if entry.isUpdated, let amount = entry.amount, let currency = entry.account?.currency {
                                Text(MoneyFormat.currency(amount, code: currency))
                            } else {
                                Text("待更新")
                                    .foregroundStyle(.orange)
                            }
                        }
                        Text(entry.account?.platform ?? "")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if !entry.note.isEmpty {
                            Text(entry.note)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .navigationTitle(period.title)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if let exportURL {
                    ShareLink(item: exportURL) {
                        Image(systemName: "square.and.arrow.up")
                    }
                }
            }
        }
        .onAppear {
            exportURL = writeCSV(rate: rate, entries: allEntries)
        }
    }

    private func writeCSV(rate: Decimal, entries: [BalanceEntry]) -> URL? {
        let csv = LedgerStore.csv(for: period, currentRate: rate, entries: entries)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("资产记录-\(period.title).csv")
        do {
            try csv.data(using: .utf8)?.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }
}
