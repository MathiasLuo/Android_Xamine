import SwiftData
import SwiftUI

struct CurrentPeriodView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \SnapshotPeriod.recordedOn, order: .reverse) private var periods: [SnapshotPeriod]
    @Query private var rates: [RateSetting]
    @Query private var accounts: [Account]
    @Query private var entries: [BalanceEntry]

    @State private var editingEntry: BalanceEntry?
    @State private var showingNewPeriod = false
    @State private var newPeriodDate = Date()
    @State private var newPeriodNote = ""
    @State private var alertMessage: String?

    private var currentPeriod: SnapshotPeriod? { periods.first(where: \.isCurrent) }
    private var rateSetting: RateSetting? { rates.first }

    var body: some View {
        NavigationStack {
            Group {
                if let period = currentPeriod {
                    periodList(period)
                } else {
                    ContentUnavailableView(
                        "还没有本期",
                        systemImage: "square.and.pencil",
                        description: Text(accounts.contains(where: { !$0.isArchived }) ? "可以开始一期新的记录。" : "请先添加账户。")
                    )
                }
            }
            .navigationTitle("本期")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("新一期") { showingNewPeriod = true }
                        .disabled(!accounts.contains(where: { !$0.isArchived }))
                }
            }
            .sheet(item: $editingEntry) { entry in
                BalanceEditorView(entry: entry, isLocked: currentPeriod?.isLocked ?? true)
            }
            .sheet(isPresented: $showingNewPeriod) {
                newPeriodSheet
            }
            .alert("无法继续", isPresented: Binding(
                get: { alertMessage != nil },
                set: { if !$0 { alertMessage = nil } }
            )) {
                Button("好", role: .cancel) { alertMessage = nil }
            } message: {
                Text(alertMessage ?? "")
            }
        }
    }

    private func periodList(_ period: SnapshotPeriod) -> some View {
        let summary = LedgerStore.summary(for: period, currentRate: rateSetting?.usdToCny ?? 0, entries: entries)
        let periodEntries = entries
            .filter { $0.period?.id == period.id }
            .sorted {
                ($0.account?.name ?? "").localizedStandardCompare($1.account?.name ?? "") == .orderedAscending
            }

        return List {
            Section {
                LabeledContent("记录日期", value: MoneyFormat.day(period.recordedOn))
                LabeledContent("进度", value: "\(summary.updatedCount)/\(summary.accountCount)")
                LabeledContent("汇率", value: "1 USD = \(MoneyFormat.rate(summary.rate)) CNY")
                if period.isLocked {
                    Text("本期已锁定。要改数字，先解锁。锁定后的汇率不会跟着最新汇率变。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            Section("账户净资产") {
                ForEach(periodEntries, id: \.id) { entry in
                    Button {
                        editingEntry = entry
                    } label: {
                        entryRow(entry, rate: summary.rate)
                    }
                    .disabled(period.isLocked)
                }
            }

            Section {
                if period.isLocked {
                    Button("解锁本期") {
                        LedgerStore.unlockCurrentPeriod(in: modelContext)
                    }
                } else {
                    Button("结账并锁定汇率") {
                        if summary.isComplete {
                            LedgerStore.lockCurrentPeriod(in: modelContext)
                        } else {
                            alertMessage = "还有 \(summary.pendingCount) 个账户没更新。全部填齐后才能锁定本期。"
                        }
                    }
                }
            } footer: {
                Text("结账会把当前汇率写进本期。以后改汇率，只影响还没锁定的本期。")
            }
        }
    }

    private func entryRow(_ entry: BalanceEntry, rate: Decimal) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.account?.name ?? "账户")
                    .foregroundStyle(.primary)
                Text("\(entry.account?.platform ?? "") · \(entry.account?.currency.title ?? "")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if entry.isUpdated, let amount = entry.amount, let currency = entry.account?.currency {
                VStack(alignment: .trailing, spacing: 4) {
                    Text(MoneyFormat.currency(amount, code: currency))
                        .foregroundStyle(.primary)
                    if let cny = PortfolioCalculator.convertToCNY(amount, currency: currency, rate: rate), currency == .usd {
                        Text(MoneyFormat.cny(cny))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            } else {
                Text("待更新")
                    .foregroundStyle(.orange)
            }
        }
    }

    private var newPeriodSheet: some View {
        NavigationStack {
            Form {
                DatePicker("记录日期", selection: $newPeriodDate, displayedComponents: .date)
                    .environment(\.calendar, LedgerCalendar.calendar)
                    .environment(\.timeZone, LedgerCalendar.shanghai)
                TextField("备注", text: $newPeriodNote, axis: .vertical)
                Text("新一期会带上当前仍在使用的账户，并清空余额。上一期如果还没锁定，会先按当前汇率锁定。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .navigationTitle("开始新一期")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { showingNewPeriod = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("开始") {
                        startNewPeriod()
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func startNewPeriod() {
        if let period = currentPeriod, let rateSetting {
            let summary = LedgerStore.summary(for: period, currentRate: rateSetting.usdToCny, entries: entries)
            if !summary.isComplete {
                alertMessage = "本期还有账户没更新。请先填齐，或继续改本期。"
                showingNewPeriod = false
                return
            }
        }
        _ = LedgerStore.startPeriod(in: modelContext, recordedOn: newPeriodDate, note: newPeriodNote)
        newPeriodNote = ""
        showingNewPeriod = false
    }
}
