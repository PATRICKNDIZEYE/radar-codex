import ServiceManagement
import SwiftUI

struct RadarSettingsView: View {
    @EnvironmentObject private var model: RadarAppModel
    @AppStorage("ollamaEndpoint") private var ollamaEndpoint = "http://localhost:11434"
    @AppStorage("ollamaModel") private var ollamaModel = "gemma3:4b"
    @AppStorage("launchAtLogin") private var launchAtLogin = false
    @State private var launchError: String?

    var body: some View {
        Form {
            Section("Local AI") {
                TextField("Ollama endpoint", text: $ollamaEndpoint)
                TextField("Model", text: $ollamaModel)
                Text("Radar falls back to source excerpts when Ollama is unavailable.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Behavior") {
                LabeledContent("Refresh interval", value: "2 hours")
                LabeledContent("Maximum visible items", value: "10")
                Toggle("Launch Radar at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, enabled in
                        updateLaunchAtLogin(enabled)
                    }
            }

            if let launchError {
                Text(launchError)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            Section {
                Button("Refresh Now") {
                    model.refreshNow()
                }
                .disabled(model.isRefreshing)
            }
        }
        .formStyle(.grouped)
        .frame(width: 480, height: 360)
        .padding()
    }

    private func updateLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            launchError = nil
        } catch {
            launchError = "Launch at login could not be changed: \(error.localizedDescription)"
            launchAtLogin.toggle()
        }
    }
}
