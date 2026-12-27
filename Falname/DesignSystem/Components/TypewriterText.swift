import SwiftUI

/// Reveals text progressively, like a falcı writing the reading in front of you.
/// Premium "the seer is writing…" effect without needing true token streaming.
struct TypewriterText: View {
    let text: String
    var font: Font = .body
    var color: Color = Theme.Colors.textPrimary
    /// Characters revealed per tick.
    var charsPerTick: Int = 2
    var tickInterval: Double = 0.012
    var onFinished: (() -> Void)? = nil

    @State private var revealed = 0
    @State private var task: Task<Void, Never>? = nil

    var body: some View {
        Text(String(text.prefix(revealed)))
            .font(font)
            .foregroundStyle(color)
            .lineSpacing(5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .onAppear { start() }
            .onDisappear { task?.cancel() }
            .onChange(of: text) { _, _ in start() }
            // Tap to reveal everything instantly (respect the user's time).
            .contentShape(Rectangle())
            .onTapGesture {
                task?.cancel()
                revealed = text.count
            }
    }

    private func start() {
        task?.cancel()
        revealed = 0
        task = Task { @MainActor in
            let total = text.count
            while revealed < total {
                try? await Task.sleep(for: .seconds(tickInterval))
                if Task.isCancelled { return }
                revealed = min(total, revealed + charsPerTick)
            }
            onFinished?()
        }
    }
}
