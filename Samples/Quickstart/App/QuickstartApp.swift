import SwiftUI
#if QSV_PRO
import QSVFacePro
#else
import QSVFace
#endif

@main
struct QuickstartApp: App {
    var body: some Scene {
        WindowGroup { HomeView() }
    }
}

/// Face SDK Quickstart home: license state, then 1:1 verification or 1:N identification.
struct HomeView: View {
    private enum LicenseState {
        case checking, active, missing, failed(String)
    }

    @State private var license = LicenseState.checking

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Shows the Face SDK calls step by step. Each screen lists every call it makes and what the SDK returned.")
                    Text(Edition.api)
                        .font(.system(.caption, design: .monospaced))
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 8))
                        .listRowSeparator(.hidden)
                }
                Section("License") {
                    licenseRow
                }
                Section {
                    NavigationLink {
                        VerifyView()
                    } label: {
                        menuRow("1:1 Verification", "Compare two photos: are they the same person?",
                                symbol: "person.2")
                    }
                    NavigationLink {
                        IdentifyView()
                    } label: {
                        menuRow("1:N Identification", "Enroll a few faces, then find who is in a new photo.",
                                symbol: "person.3")
                    }
                }
                .disabled(!isActive)
            }
            .navigationTitle(Edition.appName)
        }
        .task { await checkLicense() }
    }

    private var isActive: Bool {
        if case .active = license { return true }
        return false
    }

    @ViewBuilder private var licenseRow: some View {
        switch license {
        case .checking:
            Label("Checking…", systemImage: "hourglass")
        case .active:
            VStack(alignment: .leading, spacing: 4) {
                Label("Activated", systemImage: "checkmark.shield.fill").foregroundStyle(.green)
                Text("QsvFace(license:) → license activated, models loaded")
                    .font(.system(.caption, design: .monospaced)).foregroundStyle(.secondary)
            }
        case .missing:
            VStack(alignment: .leading, spacing: 4) {
                Label("No license", systemImage: "key").foregroundStyle(.orange)
                Text("Add a license for \(Bundle.main.bundleIdentifier ?? "this app") to Licenses.plist.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        case .failed(let message):
            VStack(alignment: .leading, spacing: 4) {
                Label("Not activated", systemImage: "xmark.shield.fill").foregroundStyle(.red)
                Text("QsvFace(license:) throws \(message)")
                    .font(.system(.caption, design: .monospaced)).foregroundStyle(.secondary)
            }
        }
    }

    private func menuRow(_ title: String, _ subtitle: String, symbol: String) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: symbol)
        }
        .padding(.vertical, 4)
    }

    /// QsvFace(license:) activates the license and loads the models, so it runs off the main
    /// thread. It throws FaceError if the license can't be used.
    private func checkLicense() async {
        guard SampleLicense.current != nil else {
            license = .missing
            return
        }
        license = .checking
        do {
            _ = try await offMain { try Sdk.get() }
            license = .active
        } catch {
            license = .failed(describe(error))
        }
    }
}

/// A rounded card used for results.
struct ResultCard<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            content
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
    }
}

/// Monospaced SDK call log.
struct CallLog: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(.caption, design: .monospaced))
            .frame(maxWidth: .infinity, alignment: .leading)
            .textSelection(.enabled)
    }
}
