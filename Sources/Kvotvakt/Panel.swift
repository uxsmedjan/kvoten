import KvotvaktCore
import SwiftUI

struct Panel: View {
    let model: Model
    @State private var showsSettings = false

    var body: some View {
        VStack(spacing: 10) {
            header
            if showsSettings {
                SettingsCard(model: model)
            } else if model.visible.isEmpty {
                Text(model.installed.isEmpty ? "No supported tools found on this Mac." : "All tools are turned off in Settings.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .card()
            } else {
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    VStack(spacing: 8) {
                        ForEach(model.visible) { ProviderCard(model: model, provider: $0, now: context.date) }
                    }
                }
            }
        }
        .padding(12)
        .frame(width: 340)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in model.panelOpened() }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Text(showsSettings ? "Settings" : "Usage limits").font(.headline)
            if model.demo {
                Text("Example data").font(.caption).padding(.horizontal, 7).padding(.vertical, 2)
                    .background(.orange.opacity(0.25), in: .capsule)
            }
            Spacer()
            if model.isLoading { ProgressView().controlSize(.small) }
            if !showsSettings {
                Button("Refresh", systemImage: "arrow.clockwise") { model.refresh() }
                    .keyboardShortcut("r")
                    .disabled(model.isLoading)
                    .help("Refresh")
            }
            Button(showsSettings ? "Done" : "Settings", systemImage: showsSettings ? "checkmark" : "gearshape") {
                showsSettings.toggle()
            }
            .keyboardShortcut(",")
            .help(showsSettings ? "Done" : "Settings")
        }
        .labelStyle(.iconOnly)
        .toolbarButtonStyle()
        .padding(.leading, 4)
    }
}

private struct SettingsCard: View {
    let model: Model

    var body: some View {
        VStack(spacing: 8) {
            VStack(spacing: 10) {
                ForEach(Provider.allCases) { provider in
                    let installed = model.installed.contains(provider)
                    row(isOn: Binding(get: { installed && !model.disabled.contains(provider) },
                                      set: { model.setEnabled(provider, $0) })) {
                        Label(provider.title, systemImage: provider.symbol)
                        if !installed { Text("Not installed").font(.caption).foregroundStyle(.secondary) }
                    }
                    .disabled(!installed)
                }
            }
            .card()
            VStack(alignment: .leading, spacing: 6) {
                row(isOn: Binding(get: { model.opensAtLogin }, set: { model.setOpensAtLogin($0) })) { Text("Open at login") }
                if model.loginItemNeedsApproval {
                    Text("Allow Kvotvakt in System Settings → General → Login Items.").font(.caption).foregroundStyle(.secondary)
                }
            }
            .card()
            Button("Quit Kvotvakt") { NSApp.terminate(nil) }
                .keyboardShortcut("q")
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    private func row(isOn: Binding<Bool>, @ViewBuilder label: () -> some View) -> some View {
        Toggle(isOn: isOn) {
            HStack(content: label).frame(maxWidth: .infinity, alignment: .leading)
        }
        .toggleStyle(.switch)
        .controlSize(.small)
    }
}

private struct ProviderCard: View {
    let model: Model
    let provider: Provider
    let now: Date

    private var status: Model.Status { model.statuses[provider] ?? .init() }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Label(provider.title, systemImage: provider.symbol).fontWeight(.semibold)
                Spacer()
                if status.reading != nil {
                    Text(provider.hasLimits ? "Resets in" : "Local use").font(.caption).foregroundStyle(.secondary)
                }
            }
            switch status.reading {
            case .limits(let limits):
                ForEach(Array(limits.enumerated()), id: \.element.key) { index, limit in
                    if let group = limit.group, index == 0 || limits[index - 1].group != group {
                        Text(group).font(.caption).foregroundStyle(.secondary)
                    }
                    LimitRow(limit: limit, now: now)
                }
            case .usage(let usage):
                ForEach(usage, id: \.days) { UsageRow(usage: $0) }
            case nil:
                if status.error == nil { Text("Checking…").font(.callout).foregroundStyle(.secondary) }
            }
            if let error = status.error { problem(error) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        .contextMenu {
            Button("Turn off \(provider.title)") { model.setEnabled(provider, false) }
        }
    }

    @ViewBuilder private func problem(_ error: ReadError) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(provider.explanation(error), systemImage: "exclamationmark.triangle")
            if error.isSignIn, let command = provider.signInCommand {
                Text(command).monospaced().textSelection(.enabled)
            }
            if status.reading != nil, let updated = status.updated {
                Text("Last read \(updated.formatted(date: .abbreviated, time: .shortened))")
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct LimitRow: View {
    let limit: Limit
    let now: Date

    var body: some View {
        HStack(spacing: 8) {
            Text(limit.periodName).foregroundStyle(.secondary).frame(width: 62, alignment: .leading)
            GeometryReader { geometry in
                Capsule().fill(.primary.opacity(0.2)).overlay(alignment: .leading) {
                    Capsule().fill(limit.isExhausted ? Color.red : limit.isWarning ? Color.orange : Color.accentColor)
                        .frame(width: geometry.size.width * limit.usedPercent / 100)
                }
            }
            .frame(height: 6)
            Text(limit.isExhausted ? String(localized: "Out") : limit.percentText).fontWeight(limit.isWarning ? .semibold : .regular).frame(width: 44, alignment: .trailing)
            Text(limit.countdown(from: now)).foregroundStyle(.secondary).frame(width: 64, alignment: .trailing)
        }
        .font(.callout)
        .monospacedDigit()
        .lineLimit(1)
        .help(limit.resetsAt?.formatted(date: .complete, time: .shortened) ?? "")
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(limit.title)
        .accessibilityValue("\(limit.percentText) used, resets in \(limit.countdown(from: now))")
    }
}

private struct UsageRow: View {
    let usage: Usage

    var body: some View {
        HStack {
            Text(usage.title).foregroundStyle(.secondary)
            Spacer()
            Text("\(usage.tokenText) tokens")
            // Subscription models often record no cost, which would read as free.
            if usage.cost > 0 {
                Text(usage.costText).foregroundStyle(.secondary).frame(width: 64, alignment: .trailing)
            }
        }
        .font(.callout)
        .monospacedDigit()
        .accessibilityElement(children: .combine)
    }
}

private extension View {
    /// Content stays on a plain fill. Liquid Glass belongs to the window and its controls.
    func card() -> some View {
        padding(.horizontal, 12).padding(.vertical, 10)
            .background(.primary.opacity(0.07), in: .rect(cornerRadius: 14, style: .continuous))
    }

    @ViewBuilder func toolbarButtonStyle() -> some View {
        if #available(macOS 26, *) {
            buttonStyle(.glass).buttonBorderShape(.circle)
        } else {
            buttonStyle(.borderless)
        }
    }
}
