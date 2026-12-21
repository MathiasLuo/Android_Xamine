import SwiftData
import SwiftUI

struct BalanceEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let entry: BalanceEntry
    let isLocked: Bool

    @State private var amountText = ""
    @State private var asOf = Date()
    @State private var note = ""
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                if let account = entry.account {
                    Section("账户") {
                        LabeledContent("名称", value: account.name)
                        LabeledContent("平台", value: account.platform)
                        LabeledContent("类型", value: account.kind.title)
                        LabeledContent("币种", value: account.currency.title)
                        Text(account.kind.recordingHint)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("本期净资产") {
                    TextField("原币金额，没有余额请填 0", text: $amountText)
                        .keyboardType(.decimalPad)
                        .disabled(isLocked)
                        .accessibilityLabel("原币金额")
                    DatePicker("截至日期", selection: $asOf, displayedComponents: .date)
                        .disabled(isLocked)
                        .environment(\.calendar, LedgerCalendar.calendar)
                        .environment(\.timeZone, LedgerCalendar.shanghai)
                    TextField("备注", text: $note, axis: .vertical)
                        .disabled(isLocked)
                        .accessibilityLabel("备注")
                }

                if !isLocked, entry.isUpdated {
                    Section {
                        Button("清空这条记录", role: .destructive) {
                            LedgerStore.clearBalance(entry, in: modelContext)
                            dismiss()
                        }
                    }
                }

                if let errorMessage {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }
            }
            .navigationTitle(entry.account?.name ?? "填写余额")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
                if !isLocked {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("保存") { save() }
                    }
                }
            }
            .onAppear {
                amountText = MoneyFormat.inputText(for: entry.amount)
                asOf = entry.asOf ?? entry.period?.recordedOn ?? LedgerCalendar.startOfDay()
                note = entry.note
            }
        }
    }

    private func save() {
        guard let amount = MoneyFormat.parseAmount(amountText) else {
            errorMessage = "请填写原币金额。没有余额时填 0。"
            return
        }
        LedgerStore.saveBalance(entry, amount: amount, asOf: asOf, note: note, in: modelContext)
        dismiss()
    }
}
