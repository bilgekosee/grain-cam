import SwiftUI

/// Preferences, opened from the gear next to the shutter.
struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    @Environment(\.dismiss) private var dismiss

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(short) (\(build))"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Grain", selection: $settings.grain) {
                        ForEach(AppSettings.GrainLevel.allCases) { level in
                            Text(level.title).tag(level)
                        }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("Grain")
                } footer: {
                    Text("Filtrelerin film grenini azaltır ya da artırır. Kayıtlı fotoğraf da aynı görünür.")
                }

                Section {
                    Toggle("İpuçlarını göster", isOn: $settings.showsTips)
                    Toggle("Son filtre ve kılavuzu hatırla", isOn: $settings.remembersChoices)
                } header: {
                    Text("Kamera")
                } footer: {
                    Text("İpuçları kapalıyken çizgiler, uyarılar ve \"Tam yerinde\" yine görünür.")
                }

                Section {
                    Toggle("Filtresiz orijinali de kaydet", isOn: $settings.savesOriginal)
                } header: {
                    Text("Kayıt")
                } footer: {
                    Text("Açıkken her çekimde filtreli fotoğrafın yanında filtresiz bir kopya da kaydedilir.")
                }

                Section("Hakkında") {
                    HStack(spacing: 14) {
                        Image("Logo")
                            .resizable()
                            .frame(width: 56, height: 56)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        VStack(alignment: .leading, spacing: 3) {
                            Text("GrainCam").font(.headline)
                            Text("Sürüm \(version)").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                    Text("Fotoğrafların yalnızca bu cihazda işlenir. Uygulama internete bağlanmaz, veri toplamaz.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Ayarlar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Bitti") { dismiss() }
                }
            }
        }
    }
}
