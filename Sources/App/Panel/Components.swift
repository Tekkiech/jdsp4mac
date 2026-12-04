import AppKit
import Config
import Engine
import SwiftUI

/// One effect in the panel's list: symbol, name, an optional inline control, an enable switch,
/// and a detail area that expands inline (one row open at a time).
struct EffectRow<Primary: View, Detail: View>: View {
    let title: String
    let symbol: String
    @Binding var enabled: Bool
    let isExpanded: Bool
    var isFocused = false
    let toggleExpanded: () -> Void
    @ViewBuilder var primary: Primary
    @ViewBuilder var detail: Detail
    @State private var hovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.tertiary)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .frame(width: 10)
                Image(systemName: symbol)
                    .font(.system(size: 13))
                    .foregroundStyle(enabled ? Color.accentColor : Color.secondary)
                    .frame(width: 20)
                Text(title)
                    .foregroundStyle(enabled ? .primary : .secondary)
                    .lineLimit(1)
                    .fixedSize()
                Spacer(minLength: 8)
                primary
                    .disabled(!enabled)
                    .opacity(enabled ? 1 : 0.65)
                Toggle(title, isOn: $enabled)
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .labelsHidden()
            }
            .padding(.horizontal, 10)
            .frame(height: 32)
            .contentShape(Rectangle())
            .onTapGesture { withAnimation(.snappy(duration: 0.2)) { toggleExpanded() } }
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isButton)
            .accessibilityHint(isExpanded ? "Collapse" : "Show settings")

            if isExpanded {
                VStack(alignment: .leading, spacing: 10) { detail }
                    .padding(.leading, 48)
                    .padding(.trailing, 12)
                    .padding(.bottom, 12)
                    .padding(.top, 2)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.primary.opacity(isExpanded ? 0.06 : hovering ? 0.04 : 0))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Color.accentColor.opacity(isFocused ? 0.8 : 0), lineWidth: 1.5)
        )
        .onHover { hovering = $0 }
    }
}

/// A labelled slider with its value. Values are shown and set in `unit` after `scale`
/// (e.g. tube pregain is stored in hundredths of a dB).
struct ValueSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double = 0
    var format: (Double) -> String = { String(format: "%.1f", $0) }

    var body: some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.callout)
                .foregroundStyle(.secondary)
                .frame(width: 92, alignment: .leading)
            slider
            Text(format(value))
                .font(.callout.monospacedDigit())
                .frame(width: 58, alignment: .trailing)
        }
    }

    /// Steps are applied by rounding, not with Slider(step:), which draws tick marks.
    private var slider: some View {
        Slider(value: Binding(get: { min(max(value, range.lowerBound), range.upperBound) },
                              set: { value = step > 0 ? ($0 / step).rounded() * step : $0 }),
               in: range)
            .controlSize(.small)
    }
}

/// Compact slider for a row's inline control.
struct InlineSlider: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double = 0
    let label: String

    var body: some View {
        HStack(spacing: 6) {
            Slider(value: Binding(get: { min(max(value, range.lowerBound), range.upperBound) },
                                  set: { value = step > 0 ? ($0 / step).rounded() * step : $0 }),
                   in: range)
                .controlSize(.mini)
                .frame(width: 90)
            Text(label)
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 54, alignment: .trailing)
        }
    }
}

struct LabeledPicker<Value: Hashable, Content: View>: View {
    let title: String
    @Binding var selection: Value
    @ViewBuilder var content: Content

    var body: some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.callout)
                .foregroundStyle(.secondary)
                .frame(width: 92, alignment: .leading)
            Picker(title, selection: $selection) { content }
                .labelsHidden()
                .controlSize(.small)
                .fixedSize()
            Spacer(minLength: 0)
        }
    }
}

/// Vertical band sliders (FIR EQ, compander response). `values` is the whole key: frequencies
/// first, then gains.
struct BandEditor: View {
    @Binding var gains: [Double]
    let frequencies: [Double]
    let range: ClosedRange<Double>
    var resolution: Double = 0.1
    var format: (Double) -> String = BandEditor.compact

    /// The exact value at 0.1 dB, as short as it goes: "0", "+3", "+3.5".
    nonisolated static func compact(_ v: Double) -> String {
        let r = (v * 10).rounded() / 10
        if r == 0 { return "0" }
        return String(format: r == r.rounded() ? "%+.0f" : "%+.1f", r)
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 0) {
            ForEach(gains.indices, id: \.self) { i in
                VStack(spacing: 4) {
                    Text(format(gains[i]))
                        .font(.system(size: 9).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    VerticalSlider(value: Binding(get: { gains[i] }, set: { gains[i] = $0 }), range: range, resolution: resolution)
                        .frame(height: 110)
                    Text(Self.hz(frequencies[i]))
                        .font(.system(size: 9))
                        .foregroundStyle(.tertiary)
                        .fixedSize()
                }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                // Double-click a band to reset it (eqMini does the same).
                .simultaneousGesture(TapGesture(count: 2).onEnded { gains[i] = 0 })
                .help("Drag up or down; hold Option for fine steps. Double-click to reset to 0.")
            }
        }
    }

    static func hz(_ f: Double) -> String {
        f >= 1000 ? String(format: f.truncatingRemainder(dividingBy: 1000) == 0 ? "%.0fk" : "%.1fk", f / 1000) : String(format: "%.0f", f)
    }
}

/// An upright slider that follows vertical drags. Dragging moves the value from where it was (a click
/// alone changes nothing); hold Option for a tenth of the speed. Values snap to `resolution`.
/// (A native Slider turned with rotationEffect still tracked the pointer left to right.)
struct VerticalSlider: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    var resolution: Double = 0.1
    /// Value and pointer height where the current drag (or its fine part) started.
    @State private var anchor: (value: Double, y: CGFloat, fine: Bool)?

    var body: some View {
        GeometryReader { geo in
            let h = max(geo.size.height - 12, 1)  // travel of the thumb's centre
            let span = range.upperBound - range.lowerBound
            let clamped = min(max(value, range.lowerBound), range.upperBound)
            let y = 6 + h * (1 - (clamped - range.lowerBound) / span)
            let zero = 6 + h * (1 - (min(max(0, range.lowerBound), range.upperBound) - range.lowerBound) / span)
            ZStack(alignment: .top) {
                Capsule().fill(.quaternary).frame(width: 4)
                Rectangle().fill(Color.accentColor).frame(width: 4, height: abs(zero - y)).offset(y: min(zero, y))
                Circle().fill(.white).shadow(color: .black.opacity(0.35), radius: 1.5, y: 0.5)
                    .frame(width: 12, height: 12).offset(y: y - 6)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 1)
                .onChanged { drag in
                    let fine = NSEvent.modifierFlags.contains(.option)
                    // Re-anchor when Option is pressed or released, so the thumb never jumps.
                    if anchor == nil || anchor?.fine != fine { anchor = (clamped, drag.location.y, fine) }
                    guard let a = anchor else { return }
                    let moved = Double(a.y - drag.location.y) / Double(h) * span * (fine ? 0.1 : 1)
                    let snapped = ((a.value + moved) / resolution).rounded() * resolution
                    value = min(max(snapped, range.lowerBound), range.upperBound)
                }
                .onEnded { _ in anchor = nil })
        }
        .frame(minWidth: 14)
        .accessibilityElement()
        .accessibilityValue(String(format: "%+.1f", value))
        .accessibilityAdjustableAction { direction in
            let step = resolution * 5
            value = min(max(value + (direction == .increment ? step : -step), range.lowerBound), range.upperBound)
        }
    }
}

/// Picks a file from one of the library folders (impulse responses, DDC, liveprog), or adds one.
struct LibraryFileMenu: View {
    let kind: FileLibrary.Kind
    @Binding var file: String
    var library: FileLibrary = .standard
    @State private var files: [String] = []

    var body: some View {
        Menu {
            ForEach(files, id: \.self) { name in
                Button { file = name } label: {
                    if name == current { Label(name, systemImage: "checkmark") } else { Text(name) }
                }
            }
            if !files.isEmpty { Divider() }
            Button("Add File…") { add() }
            Button("Show in Finder") { NSWorkspace.shared.open(library.folder(kind)) }
        } label: {
            Text(current.isEmpty ? "None" : current)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .menuStyle(.borderlessButton)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: 150)
        .onAppear { files = library.files(kind) }
    }

    /// Presets from Linux carry full paths; show and match by file name.
    private var current: String { (file as NSString).lastPathComponent }

    private func add() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = []
        panel.allowsOtherFileTypes = true
        panel.message = "Choose a file to copy into \(library.folder(kind).lastPathComponent)/"
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url, let name = try? library.add(url, kind: kind) else { return }
        files = library.files(kind)
        file = name
    }
}

extension Notification.Name {
    /// Posted with the script's URL after the panel's parameter controls or the script editor save it.
    static let liveprogScriptChanged = Notification.Name("jdsp4mac.liveprogScriptChanged")
}

/// Controls for the parameters a liveprog script declares in its header (RootlessJamesDSP style).
/// A change is written into the script file a moment after the last move, which reloads it.
struct LiveprogParamsView: View {
    let file: String
    let controller: EngineController
    @State private var params: [LiveprogParam] = []
    @State private var url: URL?
    /// Values moved but not yet written, by parameter name.
    @State private var unsaved: [String: Double] = [:]
    @State private var writer: Task<Void, Never>?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(params) { param in
                if let value = param.value {
                    if param.choices.isEmpty { slider(param, value) } else { picker(param, value) }
                }
            }
        }
        .onAppear(perform: load)
        .onChange(of: file) { load() }
        .onReceive(NotificationCenter.default.publisher(for: .liveprogScriptChanged)) { note in
            if note.object as? URL == url, unsaved.isEmpty { load() }
        }
    }

    private func slider(_ param: LiveprogParam, _ value: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(param.label).font(.callout).foregroundStyle(.secondary).lineLimit(1).truncationMode(.tail)
                Spacer(minLength: 4)
                Text(LiveprogParams.format(value, decimals: param.decimals)).font(.callout.monospacedDigit())
                resetButton(param, value)
            }
            Slider(value: Binding(get: { min(max(value, param.range.lowerBound), param.range.upperBound) },
                                  set: { set(param, $0) }),
                   in: param.range)
                .controlSize(.small)
        }
    }

    private func picker(_ param: LiveprogParam, _ value: Double) -> some View {
        let step = param.step ?? 1
        return HStack(spacing: 6) {
            Picker(param.label, selection: Binding(
                get: { Int(((value - param.range.lowerBound) / step).rounded()) },
                set: { set(param, param.range.lowerBound + Double($0) * step) })) {
                ForEach(Array(param.choices.enumerated()), id: \.offset) { Text($0.element).tag($0.offset) }
            }
            .controlSize(.small)
            resetButton(param, value)
        }
    }

    @ViewBuilder private func resetButton(_ param: LiveprogParam, _ value: Double) -> some View {
        if let d = param.defaultValue, abs(d - value) > 1e-9 {
            Button { set(param, d) } label: { Image(systemName: "arrow.counterclockwise") }
                .buttonStyle(.borderless)
                .controlSize(.small)
                .help("Reset to \(LiveprogParams.format(d, decimals: param.decimals))")
        }
    }

    private func set(_ param: LiveprogParam, _ raw: Double) {
        var v = min(max(raw, param.range.lowerBound), param.range.upperBound)
        if let step = param.step { v = param.range.lowerBound + ((v - param.range.lowerBound) / step).rounded() * step }
        v = Double(LiveprogParams.format(v, decimals: param.decimals)) ?? v
        guard let i = params.firstIndex(where: { $0.name == param.name }), params[i].value != v else { return }
        params[i].value = v
        unsaved[param.name] = v
        writer?.cancel()
        writer = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            write()
        }
    }

    private func write() {
        guard let url, var text = try? String(contentsOf: url, encoding: .utf8) else { return }
        for (name, value) in unsaved {
            if let param = LiveprogParams.parse(text).first(where: { $0.name == name }),
               let updated = LiveprogParams.setting(param, to: value, in: text) { text = updated }
        }
        unsaved = [:]
        do {
            try text.write(to: url, atomically: true, encoding: .utf8)
            NotificationCenter.default.post(name: .liveprogScriptChanged, object: url)
        } catch {
            controller.notify("Could not save \(url.lastPathComponent): \(error.localizedDescription)", isError: true)
        }
    }

    private func load() {
        url = FileLibrary.standard.resolve(file, kind: .liveprog)
        params = url.flatMap { try? String(contentsOf: $0, encoding: .utf8) }.map(LiveprogParams.parse) ?? []
    }
}
