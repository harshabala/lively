import SwiftUI

/// The update banner's three states: available, downloading or installing, and failed.
struct UpdateStatusView: View {
    let version: String
    var compact = false
    var onLater: () -> Void

    @ObservedObject private var installer = UpdateInstaller.shared

    var body: some View {
        VStack(alignment: .leading, spacing: LivelyBrand.Spacing.sm) {
            HStack(spacing: LivelyBrand.Spacing.sm) {
                if installer.isInstalling {
                    ProgressView().controlSize(.small)
                    title(installer.progress == nil ? "Installing \(version)\u{2026}" : "Downloading Lively \(version)\u{2026}")
                    Spacer(minLength: LivelyBrand.Spacing.xs)
                    if let progress = installer.progress {
                        Text("\(Int(progress * 100))%")
                            .font(LivelyBrand.Typography.mono)
                            .foregroundStyle(LivelyBrand.onSurfaceVariant)
                        LivelySecondaryButton(title: "Cancel") { installer.cancel() }
                    }
                } else if let error = installer.errorMessage {
                    PhIcon(systemName: "exclamationmark.triangle.fill", size: 16)
                        .foregroundStyle(LivelyBrand.error)
                    VStack(alignment: .leading, spacing: 0) {
                        title(compact ? "Update failed" : "Could not install Lively \(version)")
                        Text(compact ? error : "\(error) Your current installation is unaffected.")
                            .font(LivelyBrand.Typography.bodySm)
                            .foregroundStyle(LivelyBrand.onSurfaceVariant)
                            .lineLimit(2)
                    }
                    Spacer(minLength: LivelyBrand.Spacing.xs)
                    if !compact {
                        LivelySecondaryButton(title: "Download Manually") { UpdateChecker.shared.openReleasePage() }
                    }
                    LivelyPrimaryButton(title: compact ? "Retry" : "Retry Update", action: install)
                } else {
                    Circle()
                        .fill(LivelyBrand.primary)
                        .frame(width: LivelyBrand.Spacing.sm, height: LivelyBrand.Spacing.sm)
                    title("Lively \(version) is available")
                    Spacer(minLength: LivelyBrand.Spacing.xs)
                    if !compact {
                        LivelySecondaryButton(title: "Release Notes") { UpdateChecker.shared.openReleasePage() }
                    }
                    LivelyPrimaryButton(title: compact ? "Update" : "Update & Relaunch", action: install)
                    LivelyIconButton(systemImage: "xmark", help: "Remind me later", action: onLater)
                }
            }
            if installer.isInstalling, let progress = installer.progress {
                ProgressView(value: progress).tint(LivelyBrand.primary)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("App update")
    }

    private func title(_ text: String) -> some View {
        Text(text)
            .font(LivelyBrand.Typography.labelMd)
            .foregroundStyle(LivelyBrand.onSurface)
            .lineLimit(1)
    }

    private func install() {
        Task { await installer.installAndRelaunch() }
    }
}
