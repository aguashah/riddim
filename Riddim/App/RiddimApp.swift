import SwiftData
import SwiftUI

@main
struct RiddimApp: App {
    let container: ModelContainer
    @State private var showSplash = !ProcessInfo.processInfo.arguments.contains("-noSplash")

    init() {
        let schema = Schema(ModelSchema.all)
        let inMemory = ProcessInfo.processInfo.arguments.contains("-inMemory")
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
        do {
            container = try ModelContainer(for: schema, configurations: config)
        } catch {
            // Last resort if an old database can't be migrated: start fresh rather than crash on launch.
            let path = config.url.path
            for suffix in ["", "-shm", "-wal"] { try? FileManager.default.removeItem(atPath: path + suffix) }
            do {
                container = try ModelContainer(for: schema, configurations: config)
            } catch {
                fatalError("Could not open the database: \(error)")
            }
        }
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-demoData") {
            MainActor.assumeIsolated { ProgressStore.seedDemo(container.mainContext) }
        }
        #endif
        Self.styleSystemBars()
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                RootView()
                if showSplash {
                    SplashView { showSplash = false }
                        .transition(.identity)
                        .zIndex(1)
                }
            }
            .preferredColorScheme(.dark)
            .tint(.rdAccent)
        }
        .modelContainer(container)
    }

    private static func styleSystemBars() {
        let tab = UITabBarAppearance()
        tab.configureWithOpaqueBackground()
        tab.backgroundColor = .black
        tab.shadowColor = UIColor(white: 1, alpha: 0.08)
        let item = UITabBarItemAppearance()
        item.normal.iconColor = UIColor(white: 0.45, alpha: 1)
        item.normal.titleTextAttributes = [.foregroundColor: UIColor(white: 0.45, alpha: 1)]
        tab.stackedLayoutAppearance = item
        UITabBar.appearance().standardAppearance = tab
        UITabBar.appearance().scrollEdgeAppearance = tab

        let nav = UINavigationBarAppearance()
        nav.configureWithOpaqueBackground()
        nav.backgroundColor = .black
        nav.shadowColor = .clear
        let rounded = UIFont.systemFont(ofSize: 17, weight: .bold).fontDescriptor.withDesign(.rounded)!
        nav.titleTextAttributes = [.foregroundColor: UIColor.white, .font: UIFont(descriptor: rounded, size: 17)]
        UINavigationBar.appearance().standardAppearance = nav
        UINavigationBar.appearance().scrollEdgeAppearance = nav
    }
}
