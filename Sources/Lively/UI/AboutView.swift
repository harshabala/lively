import SwiftUI
import AppKit

public struct AboutView: View {
    @ObservedObject private var updateChecker = UpdateChecker.shared
    @ViewState private var reportedUpToDate = false

    public init() {}

    private var versionBadge: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "v\(version) (\(build))"
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: LivelyBrand.Spacing.md) {
            identityCard
            linksSection
            firstLaunchHelpCard
            Text(String(format: "© %d Harsha Balakrishnan. All rights reserved.", Calendar.current.component(.year, from: Date())))
                .font(LivelyBrand.Typography.bodySm)
                .foregroundStyle(LivelyBrand.onSurfaceVariant)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onChange(of: updateChecker.isChecking) { wasChecking, isChecking in
            if wasChecking && !isChecking && updateChecker.availableVersion == nil && updateChecker.lastError == nil {
                reportedUpToDate = true
            }
        }
    }

    private var identityCard: some View {
        VStack(alignment: .leading, spacing: LivelyBrand.Spacing.md) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: LivelyBrand.Spacing.md) {
                    identityCopy
                    Spacer(minLength: LivelyBrand.Spacing.md)
                    updateActions
                }
                VStack(alignment: .leading, spacing: LivelyBrand.Spacing.md) {
                    identityCopy
                    updateActions
                }
            }

            if let lastError = updateChecker.lastError {
                Text(lastError)
                    .font(LivelyBrand.Typography.bodySm)
                    .foregroundStyle(LivelyBrand.error)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(LivelyBrand.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LivelyBrand.surfaceContainerLowest)
        .clipShape(RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg))
        .overlay(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
        )
    }

    private var identityCopy: some View {
        HStack(alignment: .center, spacing: LivelyBrand.Spacing.md) {
            LivelyAppMark(size: 48)

            VStack(alignment: .leading, spacing: LivelyBrand.Spacing.xs) {
                HStack(spacing: LivelyBrand.Spacing.sm) {
                    Text("Lively")
                        .font(LivelyBrand.Typography.title)
                        .foregroundStyle(LivelyBrand.onSurface)
                    Text(versionBadge)
                        .font(LivelyBrand.Typography.mono)
                        .foregroundStyle(LivelyBrand.onSurfaceVariant)
                        .monospacedDigit()
                        .padding(.horizontal, LivelyBrand.Spacing.sm)
                        .padding(.vertical, 2)
                        .background(
                            RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                                .fill(LivelyBrand.surfaceContainer)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
                        )
                        .accessibilityLabel("Version \(versionBadge)")
                }
                Text("Video wallpapers that evoke emotion, spark inspiration, and keep the beauty of the world in view.")
                    .font(LivelyBrand.Typography.bodySm)
                    .foregroundStyle(LivelyBrand.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var updateActions: some View {
        HStack(spacing: LivelyBrand.Spacing.sm) {
            quietButton("Release Notes") {
                updateChecker.openReleasePage()
            }
            .accessibilityHint("Opens release notes in the browser")

            quietButton(updateButtonTitle) {
                reportedUpToDate = false
                Task { await updateChecker.checkNow() }
            }
            .disabled(updateChecker.isChecking)
            .accessibilityLabel(updateButtonTitle)
        }
    }

    private var updateButtonTitle: String {
        if updateChecker.isChecking { return "Checking…" }
        if let version = updateChecker.availableVersion { return "Update \(version)" }
        if reportedUpToDate { return "Up to Date" }
        return "Check for Updates"
    }

    private var linksSection: some View {
        VStack(spacing: 0) {
            linkRow(title: "View on GitHub", systemImage: "chevron.left.forwardslash.chevron.right", url: githubURL)
            hairline()
            linkRow(title: "Report an Issue", systemImage: "exclamationmark.bubble", url: issuesURL)
            hairline()
            linkRow(title: "Privacy Policy", systemImage: "hand.raised", url: privacyURL)
        }
        .background(LivelyBrand.surfaceContainerLowest)
        .clipShape(RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg))
        .overlay(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
        )
    }

    private var firstLaunchHelpCard: some View {
        VStack(alignment: .leading, spacing: LivelyBrand.Spacing.sm) {
            Text("First launch help")
                .font(LivelyBrand.Typography.title)
                .foregroundStyle(LivelyBrand.onSurface)
            Text("Lively lives in the menu bar. There is no Dock icon.")
                .font(LivelyBrand.Typography.bodySm)
                .foregroundStyle(LivelyBrand.onSurfaceVariant)
                .fixedSize(horizontal: false, vertical: true)
            Text("If macOS blocks the app after download, run once in Terminal:")
                .font(LivelyBrand.Typography.bodySm)
                .foregroundStyle(LivelyBrand.onSurfaceVariant)
            Text("xattr -dr com.apple.quarantine /Applications/Lively.app")
                .font(LivelyBrand.Typography.mono)
                .foregroundStyle(LivelyBrand.onSurface)
                .textSelection(.enabled)
                .padding(LivelyBrand.Spacing.sm)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                        .fill(LivelyBrand.surfaceContainerLow)
                )
            Text("Or right-click Lively.app, choose Open, then confirm. Prefer the DMG: drag Lively into Applications.")
                .font(LivelyBrand.Typography.bodySm)
                .foregroundStyle(LivelyBrand.onSurfaceVariant)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(LivelyBrand.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LivelyBrand.surfaceContainerLowest)
        .clipShape(RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg))
        .overlay(
            RoundedRectangle(cornerRadius: LivelyBrand.Radius.lg)
                .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }

    private func linkRow(title: String, systemImage: String, url: URL?) -> some View {
        Button {
            if let url {
                NSWorkspace.shared.open(url)
            }
        } label: {
            HStack(spacing: LivelyBrand.Spacing.md) {
                PhIcon(systemName: systemImage, size: 16)
                    .foregroundStyle(LivelyBrand.onSurfaceVariant)
                    .frame(width: 20)
                    .accessibilityHidden(true)
                Text(title)
                    .font(LivelyBrand.Typography.label)
                    .foregroundStyle(LivelyBrand.onSurface)
                Spacer(minLength: LivelyBrand.Spacing.sm)
                PhIcon(systemName: "arrow.up.right", size: 16)
                    .foregroundStyle(LivelyBrand.onSurfaceVariant)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, LivelyBrand.Spacing.lg)
            .frame(minHeight: LivelyBrand.Spacing.controlMin + LivelyBrand.Spacing.sm)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleButtonStyle())
        .livelyFocusRing(cornerRadius: LivelyBrand.Radius.sm)
        .disabled(url == nil)
        .accessibilityLabel(title)
        .accessibilityHint("Opens in browser")
    }

    private func quietButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(LivelyBrand.Typography.labelSm)
                .foregroundStyle(LivelyBrand.onSurface)
                .lineLimit(1)
                .padding(.horizontal, LivelyBrand.Spacing.md)
                .frame(height: LivelyBrand.Spacing.controlMin)
                .background(
                    RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                        .fill(LivelyBrand.surfaceContainerLow)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: LivelyBrand.Radius.sm)
                        .strokeBorder(LivelyBrand.outlineVariant, lineWidth: 1)
                )
        }
        .buttonStyle(PressScaleButtonStyle())
        .livelyFocusRing(cornerRadius: LivelyBrand.Radius.sm)
    }

    private func hairline() -> some View {
        Rectangle()
            .fill(LivelyBrand.outlineVariant)
            .frame(height: 1)
            .accessibilityHidden(true)
    }

    private var githubURL: URL? {
        URL(string: "https://github.com/harshabala/Lively")
    }

    private var issuesURL: URL? {
        URL(string: "https://github.com/harshabala/Lively/issues")
    }

    private var privacyURL: URL? {
        URL(string: "https://github.com/harshabala/Lively/blob/master/README.md#privacy")
    }
}
