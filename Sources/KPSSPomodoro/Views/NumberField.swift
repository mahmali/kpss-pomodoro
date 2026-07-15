import SwiftUI

/// Duration editor that stores minutes internally but shows values in hours
/// (or hours+minutes when not whole). Presets are labeled as "X sa".
struct DurationField: View {
    let title: String
    let range: ClosedRange<Int>
    let step: Int
    let presetsHours: [Int]
    let tint: Color
    @Binding var minutes: Int

    @State private var buffer: String = ""
    @FocusState private var focused: Bool

    init(_ title: String,
         minutes: Binding<Int>,
         in range: ClosedRange<Int>,
         step: Int = 15,
         presetsHours: [Int] = [],
         tint: Color = .accentColor) {
        self.title = title
        self._minutes = minutes
        self.range = range
        self.step = step
        self.presetsHours = presetsHours
        self.tint = tint
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                Text(title)
                    .font(.system(size: 14, weight: .medium))
                Spacer(minLength: 8)
                stepperControl
            }

            if !presetsHours.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(presetsHours, id: \.self) { h in
                            presetChip(hours: h)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .onAppear { buffer = displayText(minutes) }
        .onChange(of: minutes) { _, newValue in
            if !focused { buffer = displayText(newValue) }
        }
    }

    private var stepperControl: some View {
        HStack(spacing: 0) {
            iconButton(systemName: "minus", enabled: minutes > range.lowerBound) {
                commit(minutes - step)
            }
            Divider().frame(height: 22)

            TextField("", text: $buffer)
                .textFieldStyle(.plain)
                .multilineTextAlignment(.center)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .frame(width: 108)
                .focused($focused)
                .onSubmit { commitBuffer() }
                .onChange(of: focused) { _, isFocused in
                    if isFocused {
                        buffer = "\(minutes)"      // switch to raw-minutes edit mode
                    } else {
                        commitBuffer()
                    }
                }

            Divider().frame(height: 22)
            iconButton(systemName: "plus", enabled: minutes < range.upperBound) {
                commit(minutes + step)
            }
        }
        .frame(height: 32)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .textBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 8)
                    .stroke(focused ? tint.opacity(0.55) : Color.primary.opacity(0.15),
                            lineWidth: focused ? 1.5 : 1))
    }

    private func iconButton(systemName: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(enabled ? tint : Color.secondary.opacity(0.4))
                .frame(width: 34, height: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private func presetChip(hours: Int) -> some View {
        let target = hours * 60
        let selected = minutes == target
        return Button {
            commit(target)
        } label: {
            Text("\(hours) sa")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(selected ? tint : Color.secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(selected ? tint.opacity(0.14) : Color.primary.opacity(0.06)))
                .overlay(Capsule().stroke(selected ? tint.opacity(0.5) : Color.clear, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func commit(_ rawMinutes: Int) {
        let clamped = min(max(rawMinutes, range.lowerBound), range.upperBound)
        minutes = clamped
        buffer = displayText(clamped)
    }

    private func commitBuffer() {
        let trimmed = buffer.trimmingCharacters(in: .whitespaces)
        if let n = Int(trimmed) {
            commit(n)
        } else if let parsed = parseHourMinuteString(trimmed) {
            commit(parsed)
        } else {
            buffer = displayText(minutes)
        }
    }

    /// Accepts "3", "3 sa", "3.5 sa", "3 sa 30 dk", "3:30".
    private func parseHourMinuteString(_ raw: String) -> Int? {
        let s = raw.lowercased()
        if s.contains(":") {
            let parts = s.split(separator: ":").map(String.init)
            if parts.count == 2, let h = Int(parts[0]), let m = Int(parts[1]) {
                return h * 60 + m
            }
        }
        if let saRange = s.range(of: "sa") {
            let hourPart = s[..<saRange.lowerBound].trimmingCharacters(in: .whitespaces)
            let rest = s[saRange.upperBound...]
            let hours = Double(hourPart) ?? 0
            var minutes = 0
            if let dkRange = rest.range(of: "dk") {
                let mPart = rest[..<dkRange.lowerBound].trimmingCharacters(in: .whitespaces)
                minutes = Int(mPart) ?? 0
            }
            return Int(hours * 60) + minutes
        }
        return nil
    }

    private func displayText(_ minutes: Int) -> String {
        let h = minutes / 60
        let m = minutes % 60
        if h == 0 { return "\(m) dk" }
        if m == 0 { return "\(h) sa" }
        return "\(h) sa \(m) dk"
    }
}

/// Numeric editor with large tappable −/+ buttons and direct keyboard entry.
/// Replaces the tiny macOS Stepper for touch-friendly, discoverable numeric input.
struct NumberField: View {
    let title: String
    let unit: String?
    let range: ClosedRange<Int>
    let step: Int
    let presets: [Int]
    let tint: Color
    @Binding var value: Int

    /// Local mirror so the user can type freely without the parent int
    /// snapping the caret mid-edit.
    @State private var buffer: String = ""
    @FocusState private var focused: Bool

    init(_ title: String,
         value: Binding<Int>,
         in range: ClosedRange<Int>,
         step: Int = 1,
         unit: String? = nil,
         presets: [Int] = [],
         tint: Color = .accentColor) {
        self.title = title
        self._value = value
        self.range = range
        self.step = step
        self.unit = unit
        self.presets = presets
        self.tint = tint
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                Text(title)
                    .font(.system(size: 14, weight: .medium))

                Spacer(minLength: 8)

                stepperControl
            }

            if !presets.isEmpty {
                HStack(spacing: 6) {
                    ForEach(presets, id: \.self) { p in
                        Button {
                            commit(p)
                        } label: {
                            Text("\(p)\(unit.map { " \($0)" } ?? "")")
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundStyle(value == p ? tint : Color.secondary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(
                                    Capsule().fill(value == p ? tint.opacity(0.14) : Color.primary.opacity(0.06))
                                )
                                .overlay(
                                    Capsule().stroke(value == p ? tint.opacity(0.5) : Color.clear, lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer()
                }
            }
        }
        .onAppear { buffer = "\(value)" }
        .onChange(of: value) { _, newValue in
            if !focused { buffer = "\(newValue)" }
        }
    }

    // MARK: - Stepper Row

    private var stepperControl: some View {
        HStack(spacing: 0) {
            iconButton(systemName: "minus", enabled: value > range.lowerBound) {
                commit(value - step)
            }

            Divider().frame(height: 22)

            TextField("", text: $buffer)
                .textFieldStyle(.plain)
                .multilineTextAlignment(.center)
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .frame(width: unit == nil ? 62 : 52)
                .focused($focused)
                .onSubmit { commitBuffer() }
                .onChange(of: focused) { _, isFocused in
                    if !isFocused { commitBuffer() }
                }

            if let unit {
                Text(unit)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.trailing, 6)
            }

            Divider().frame(height: 22)

            iconButton(systemName: "plus", enabled: value < range.upperBound) {
                commit(value + step)
            }
        }
        .frame(height: 32)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(nsColor: .textBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(focused ? tint.opacity(0.55) : Color.primary.opacity(0.15),
                        lineWidth: focused ? 1.5 : 1)
        )
    }

    private func iconButton(systemName: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(enabled ? tint : Color.secondary.opacity(0.4))
                .frame(width: 34, height: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    // MARK: - Commit

    private func commit(_ raw: Int) {
        let clamped = min(max(raw, range.lowerBound), range.upperBound)
        value = clamped
        buffer = "\(clamped)"
    }

    private func commitBuffer() {
        if let n = Int(buffer.trimmingCharacters(in: .whitespaces)) {
            commit(n)
        } else {
            buffer = "\(value)"
        }
    }
}
