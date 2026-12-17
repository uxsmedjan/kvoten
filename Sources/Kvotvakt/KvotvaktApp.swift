import SwiftUI

@main
struct KvotvaktApp: App {
    @State private var model = Model(demo: CommandLine.arguments.contains("--demo"))

    var body: some Scene {
        MenuBarExtra {
            Panel(model: model)
        } label: {
            Image(nsImage: MenuBarIcon.image(for: model.menuBarLevels))
                .task { await model.run() }
        }
        .menuBarExtraStyle(.window)
    }
}
