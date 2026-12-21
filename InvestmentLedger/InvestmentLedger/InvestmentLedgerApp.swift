import SwiftData
import SwiftUI

@main
struct InvestmentLedgerApp: App {
    private let container: ModelContainer

    init() {
        let schema = Schema([
            Account.self,
            SnapshotPeriod.self,
            BalanceEntry.self,
            RateSetting.self
        ])
        let memoryOnly = ProcessInfo.processInfo.arguments.contains("-uiTesting")
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: memoryOnly)
        do {
            container = try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("无法创建本地账本：\(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(container)
    }
}
