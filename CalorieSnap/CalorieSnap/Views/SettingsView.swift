import SwiftUI

struct SettingsView: View {
    @AppStorage("dailyCalorieGoal") private var goal: Double = 2000
    @State private var apiKey = KeychainStore.string(for: KeychainStore.anthropicAPIKey) ?? ""
    @State private var savedKey = KeychainStore.string(for: KeychainStore.anthropicAPIKey) ?? ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Daily goal") {
                    Stepper(value: $goal, in: 800...6000, step: 50) {
                        LabeledContent("Calories", value: "\(goal.rounded0) kcal")
                    }
                }

                Section {
                    SecureField("sk-ant-…", text: $apiKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    HStack {
                        Button("Save key") {
                            let trimmed = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
                            KeychainStore.set(trimmed, for: KeychainStore.anthropicAPIKey)
                            apiKey = trimmed
                            savedKey = trimmed
                        }
                        .disabled(apiKey == savedKey)
                        Spacer()
                        if !savedKey.isEmpty {
                            Button("Remove", role: .destructive) {
                                KeychainStore.set(nil, for: KeychainStore.anthropicAPIKey)
                                apiKey = ""
                                savedKey = ""
                            }
                        }
                    }
                    .buttonStyle(.borderless)
                    if !savedKey.isEmpty {
                        Label("Key saved on this device", systemImage: "checkmark.seal.fill")
                            .foregroundStyle(.green)
                            .font(.footnote)
                    }
                } header: {
                    Text("Photo estimates (Claude)")
                } footer: {
                    Text("Photo calorie estimates use Anthropic's Claude API with your own API key, which you can create at console.anthropic.com. The key is stored in the iOS Keychain on this device only. Usage is billed to your Anthropic account. Barcode lookups are free and need no key.")
                }

                Section("About") {
                    LabeledContent("Barcode data", value: "Open Food Facts")
                    LabeledContent("Photo model", value: ClaudeFoodEstimator.model)
                }
            }
            .navigationTitle("Settings")
        }
    }
}
