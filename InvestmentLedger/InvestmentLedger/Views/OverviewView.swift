import Charts
import SwiftData
import SwiftUI

struct OverviewView: View {
    @Query(sort: \SnapshotPeriod.createdAt, order: .reverse) private var periods: [SnapshotPeriod]
    @Query private var rates: [RateSetting]
    @Query private var entries: [BalanceEntry]
    @State private var showingRateEditor = false

    private var currentPeriod: SnapshotPeriod? { periods.first(where: \.isCurrent) }
    private var rateSetting: RateSetting? { rates.first }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let period = currentPeriod, let rateSetting {
                        summaryCard(period: period, rateSetting: rateSetting)
                        changeCard(period: period, rateSetting: rateSetting)
                        charts(period: period, rateSetting: rateSetting)
                        historyChart(rateSetting: rateSetting)
                    } else {
                        ContentUnavailableView(
                            "还没有本期记录",
                            systemImage: "tray",
                            description: Text("先添加账户，再开始记录本期净资产。")
                        )
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("总览")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("汇率") { showingRateEditor = true }
                }
            }
            .sheet(isPresented: $showingRateEditor) {
                RateEditorView()
            }
        }
    }

    @ViewBuilder
    private func summaryCard(period: SnapshotPeriod, rateSetting: RateSetting) -> some View {
        let summary = LedgerStore.summary(for: period, currentRate: rateSetting.usdToCny, entries: entries)
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(period.title)
                    .font(.headline)
                Spacer()
                Text(period.isLocked ? "已锁定汇率" : "汇率未锁定")
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.thinMaterial, in: Capsule())
            }

            if !rateSetting.hasBeenSet {
                Text("还没确认估值汇率。美元账户会先按 \(MoneyFormat.rate(rateSetting.usdToCny)) 折算，请到汇率里改成你采用的价格。")
                    .font(.footnote)
                    .foregroundStyle(.orange)
            }

            if let total = summary.totalCNY, let usd = summary.totalUSD {
                Text(MoneyFormat.cny(total))
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                Text("约 \(MoneyFormat.usd(usd))")
                    .foregroundStyle(.secondary)
            } else {
                Text("总资产暂不显示")
                    .font(.title2.weight(.semibold))
                Text("还有 \(summary.pendingCount) 个账户待更新。未填的账户不会按 0 计算。")
                    .foregroundStyle(.secondary)
                if summary.updatedCount > 0 {
                    Text("已录入部分合计 \(MoneyFormat.cny(summary.recordedCNY))")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            Text("1 USD = \(MoneyFormat.rate(summary.rate)) CNY")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    @ViewBuilder
    private func changeCard(period: SnapshotPeriod, rateSetting: RateSetting) -> some View {
        let summary = LedgerStore.summary(for: period, currentRate: rateSetting.usdToCny, entries: entries)
        let previous = LedgerStore.previousCompletePeriod(before: period, in: periods)
        let previousSummary = previous.map { LedgerStore.summary(for: $0, currentRate: rateSetting.usdToCny, entries: entries) }
        let change = PortfolioCalculator.change(current: summary.totalCNY, previous: previousSummary?.totalCNY)

        VStack(alignment: .leading, spacing: 8) {
            Text("较上期")
                .font(.headline)
            if let change, let previous {
                Text(MoneyFormat.signedCNY(change.deltaCNY))
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(change.deltaCNY >= 0 ? Color.red : Color.green)
                if let percent = change.percent {
                    Text(MoneyFormat.percent(percent))
                        .foregroundStyle(.secondary)
                }
                Text("对比 \(previous.title)。这个增减包含出入金和汇率影响，不等于投资收益。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                Text("本期和上一期都填齐后，这里会显示增减。")
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    @ViewBuilder
    private func charts(period: SnapshotPeriod, rateSetting: RateSetting) -> some View {
        let summary = LedgerStore.summary(for: period, currentRate: rateSetting.usdToCny, entries: entries)
        if summary.updatedCount > 0 {
            chartCard(title: "各平台", slices: summary.byPlatform, partial: !summary.isComplete)
            chartCard(title: "账户类型", slices: summary.byKind, partial: !summary.isComplete)
            chartCard(title: "计价币种", slices: summary.byCurrency, partial: !summary.isComplete)
        }
    }

    private func chartCard(title: String, slices: [MoneySlice], partial: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
            if partial {
                Text("只统计已更新的账户，金额已折成人民币。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Chart(slices) { slice in
                BarMark(
                    x: .value("金额", NSDecimalNumber(decimal: slice.amountCNY).doubleValue),
                    y: .value("分类", slice.title)
                )
                .foregroundStyle(Color.accentColor)
            }
            .chartYAxis(.hidden)
            .frame(height: CGFloat(max(slices.count, 1)) * 28 + 12)
            ForEach(slices) { slice in
                HStack {
                    Text(slice.title)
                    Spacer()
                    Text(MoneyFormat.cny(slice.amountCNY))
                        .foregroundStyle(.secondary)
                }
                .font(.subheadline)
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    @ViewBuilder
    private func historyChart(rateSetting: RateSetting) -> some View {
        let points: [(String, Decimal)] = periods
            .sorted { $0.createdAt < $1.createdAt }
            .enumerated()
            .compactMap { index, period in
                let summary = LedgerStore.summary(for: period, currentRate: rateSetting.usdToCny, entries: entries)
                guard let total = summary.totalCNY else { return nil }
                return ("\(index + 1). \(period.title)", total)
            }
        if points.count >= 2 {
            VStack(alignment: .leading, spacing: 12) {
                Text("已结清期次走势")
                    .font(.headline)
                Chart(points, id: \.0) { point in
                    LineMark(
                        x: .value("期次", point.0),
                        y: .value("总资产", NSDecimalNumber(decimal: point.1).doubleValue)
                    )
                    PointMark(
                        x: .value("期次", point.0),
                        y: .value("总资产", NSDecimalNumber(decimal: point.1).doubleValue)
                    )
                }
                .frame(height: 180)
                Text("每期使用各自锁定的汇率。走势变化包含出入金和汇率影响。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding()
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }
}
