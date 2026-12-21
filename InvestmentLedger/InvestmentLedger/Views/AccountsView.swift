import SwiftData
import SwiftUI

struct AccountsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Account.sortOrder) private var accounts: [Account]
    @State private var showingEditor = false
    @State private var editingAccount: Account?
    @State private var showingRateEditor = false

    private var activeAccounts: [Account] { accounts.filter { !$0.isArchived } }
    private var archivedAccounts: [Account] { accounts.filter(\.isArchived) }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(activeAccounts, id: \.id) { account in
                        Button {
                            editingAccount = account
                        } label: {
                            accountRow(account)
                        }
                    }
                    .onDelete(perform: archiveActive)
                } header: {
                    Text("使用中")
                } footer: {
                    Text("左滑可停用账户。停用后不再进入新的一期，历史记录会保留。")
                }

                if !archivedAccounts.isEmpty {
                    Section("已停用") {
                        ForEach(archivedAccounts, id: \.id) { account in
                            HStack {
                                accountRow(account)
                                Spacer()
                                Button("恢复") {
                                    LedgerStore.restore(account, in: modelContext)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("账户")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("汇率") { showingRateEditor = true }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingEditor = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingEditor) {
                AccountEditorView(account: nil)
            }
            .sheet(item: $editingAccount) { account in
                AccountEditorView(account: account)
            }
            .sheet(isPresented: $showingRateEditor) {
                RateEditorView()
            }
        }
    }

    private func accountRow(_ account: Account) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(account.name)
                .foregroundStyle(.primary)
            Text("\(account.platform) · \(account.kind.title) · \(account.currency.title)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func archiveActive(at offsets: IndexSet) {
        for index in offsets {
            LedgerStore.archive(activeAccounts[index], in: modelContext)
        }
    }
}

struct AccountEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let account: Account?

    @State private var name = ""
    @State private var platform = ""
    @State private var kind: AccountKind = .broker
    @State private var currency: CurrencyCode = .cny
    @State private var note = ""
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("账户") {
                    TextField("账户名称", text: $name)
                    TextField("平台", text: $platform)
                    Picker("类型", selection: $kind) {
                        ForEach(AccountKind.allCases) { item in
                            Text(item.title).tag(item)
                        }
                    }
                    Picker("币种", selection: $currency) {
                        ForEach(CurrencyCode.allCases) { item in
                            Text(item.title).tag(item)
                        }
                    }
                    TextField("备注", text: $note, axis: .vertical)
                }

                Section {
                    Text(kind.recordingHint)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Text("同一账户如果同时有人民币和美元，请分成两条账户分别记录。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red)
                }
            }
            .navigationTitle(account == nil ? "添加账户" : "编辑账户")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                }
            }
            .onAppear {
                guard let account else { return }
                name = account.name
                platform = account.platform
                kind = account.kind
                currency = account.currency
                note = account.note
            }
        }
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPlatform = platform.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty, !trimmedPlatform.isEmpty else {
            errorMessage = "请填写账户名称和平台。"
            return
        }
        if let account {
            account.name = trimmedName
            account.platform = trimmedPlatform
            account.kind = kind
            account.currency = currency
            account.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
            try? modelContext.save()
        } else {
            LedgerStore.addAccount(
                in: modelContext,
                name: trimmedName,
                platform: trimmedPlatform,
                kind: kind,
                currency: currency,
                note: note
            )
        }
        dismiss()
    }
}
