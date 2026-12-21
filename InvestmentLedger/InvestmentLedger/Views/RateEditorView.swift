import SwiftData
import SwiftUI

struct RateEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var rates: [RateSetting]
    @Query private var periods: [SnapshotPeriod]

    @State private var rateText = ""
    @State private var quoteDate = Date()
    @State private var sourceNote = ""
    @State private var errorMessage: String?

    private var currentPeriodLocked: Bool {
        periods.first(where: \.isCurrent)?.isLocked ?? false
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("估值汇率") {
                    TextField("1 美元兑人民币", text: $rateText)
                        .keyboardType(.decimalPad)
                    DatePicker("报价日期", selection: $quoteDate, displayedComponents: .date)
                        .environment(\.calendar, LedgerCalendar.calendar)
                        .environment(\.timeZone, LedgerCalendar.shanghai)
                    TextField("来源说明", text: $sourceNote, axis: .vertical)
                }

                Section {
                    Text("这个汇率只用来把你录入的余额折成人民币或美元，不会更新股票或加密货币价格。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    if currentPeriodLocked {
                        Text("本期已经锁定。现在修改汇率，不会改变本期已经锁定的折算结果。")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("本期尚未锁定，修改汇率会重新折算本期已录入的余额。")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red)
                }
            }
            .navigationTitle("汇率")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                }
            }
            .onAppear {
                LedgerStore.bootstrap(in: modelContext)
                if let rate = rates.first {
                    rateText = MoneyFormat.rate(rate.usdToCny)
                    quoteDate = rate.quoteDate
                    sourceNote = rate.sourceNote
                }
            }
        }
    }

    private func save() {
        guard let value = MoneyFormat.parseAmount(rateText), value > 0 else {
            errorMessage = "请填写大于 0 的汇率，例如 7.1000。"
            return
        }
        let rate = rates.first ?? {
            let created = RateSetting(
                usdToCny: value,
                quoteDate: quoteDate,
                sourceNote: sourceNote,
                hasBeenSet: true
            )
            modelContext.insert(created)
            return created
        }()
        rate.usdToCny = value
        rate.quoteDate = LedgerCalendar.startOfDay(quoteDate)
        rate.sourceNote = sourceNote.trimmingCharacters(in: .whitespacesAndNewlines)
        rate.updatedAt = Date()
        rate.hasBeenSet = true
        try? modelContext.save()
        dismiss()
    }
}
