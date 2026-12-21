import SwiftData
import SwiftUI

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var accounts: [Account]

    var body: some View {
        Group {
            if accounts.isEmpty {
                WelcomeView()
            } else {
                MainTabView()
            }
        }
        .onAppear {
            LedgerStore.bootstrap(in: modelContext)
        }
    }
}

struct MainTabView: View {
    var body: some View {
        TabView {
            OverviewView()
                .tabItem { Label("总览", systemImage: "chart.pie") }
            CurrentPeriodView()
                .tabItem { Label("本期", systemImage: "square.and.pencil") }
            HistoryView()
                .tabItem { Label("历史", systemImage: "clock") }
            AccountsView()
                .tabItem { Label("账户", systemImage: "building.columns") }
        }
    }
}
