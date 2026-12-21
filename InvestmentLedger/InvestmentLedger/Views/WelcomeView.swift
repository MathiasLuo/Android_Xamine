import SwiftData
import SwiftUI

struct WelcomeView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var showingAccountEditor = false
    @State private var showingRateEditor = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("资产记录")
                        .font(.largeTitle.bold())
                    Text("按账户记下每一期的净资产。人民币和美元会按你设定的汇率折算。历史期次使用当时锁定的汇率，之后改汇率不会改写旧记录。")
                        .foregroundStyle(.secondary)

                    VStack(alignment: .leading, spacing: 12) {
                        rule("银行填余额。")
                        rule("券商填含现金和持仓、扣除融资负债后的净值。")
                        rule("同一账户如果有多个币种，请分成多条账户。")
                        rule("没有余额时请明确填 0。账户没填齐时，总资产先不显示。")
                        rule("较上期增减含出入金和汇率，不是投资收益。")
                    }
                    .padding()
                    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                    Button {
                        showingAccountEditor = true
                    } label: {
                        Text("添加第一个账户")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)

                    Button("先设置汇率") {
                        showingRateEditor = true
                    }
                    .frame(maxWidth: .infinity)

                    Button("载入示例账户") {
                        LedgerStore.loadExampleAccounts(in: modelContext)
                    }
                    .frame(maxWidth: .infinity)
                    .foregroundStyle(.secondary)
                }
                .padding(24)
            }
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showingAccountEditor) {
                AccountEditorView(account: nil)
            }
            .sheet(isPresented: $showingRateEditor) {
                RateEditorView()
            }
        }
    }

    private func rule(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "checkmark.circle")
                .foregroundStyle(.tint)
            Text(text)
        }
    }
}
