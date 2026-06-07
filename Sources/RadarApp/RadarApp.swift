import SwiftUI

@main
struct RadarApp: App {
    @StateObject private var model: RadarAppModel

    init() {
        let model = RadarAppModel()
        _model = StateObject(wrappedValue: model)
        model.start()
    }

    var body: some Scene {
        MenuBarExtra("Radar", systemImage: "bolt.fill") {
            RadarMenuView()
                .environmentObject(model)
        }
        .menuBarExtraStyle(.window)

        Settings {
            RadarSettingsView()
                .environmentObject(model)
        }
    }
}
