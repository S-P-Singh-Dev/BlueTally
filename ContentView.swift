import SwiftUI
import WatchKit

enum HapticMode: Int, CaseIterable {
    case off = 0, soft, medium, strong
    var label: String {
        switch self {
        case .off:    return "Off"
        case .soft:   return "Soft"
        case .medium: return "Medium"
        case .strong: return "Strong"
        }
    }
}

enum ThemeMode: Int, CaseIterable {
    case blue = 0, black
    var label: String {
        switch self {
        case .blue:  return "Blue Gradient"
        case .black: return "Black"
        }
    }
}

struct ContentView: View {
    @AppStorage("savedCount") private var count = 0
    @AppStorage("hapticMode") private var hapticModeRaw: Int = HapticMode.medium.rawValue
    @AppStorage("themeMode")  private var themeModeRaw:  Int = ThemeMode.blue.rawValue

    private var hapticMode: HapticMode { HapticMode(rawValue: hapticModeRaw) ?? .medium }
    private var themeMode:  ThemeMode  { ThemeMode(rawValue: themeModeRaw)  ?? .blue }

    @State private var showInfo = false
    @State private var showOptions = false
    @State private var flash = false
    @State private var isTouching = false

    private let counterBaseSize: CGFloat = 100
    private let counterVerticalLift: CGFloat = -22
    private let bottomTuck: CGFloat = -8

    var body: some View {
        ZStack {
            backgroundView.ignoresSafeArea()

            // full-screen touch surface
            Color.clear
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in
                            if !isTouching {
                                isTouching = true
                                playPressHaptic()   // happens on finger-down
                            }
                        }
                        .onEnded { _ in
                            isTouching = false
                            increment()            // count increases on finger-up
                        }
                )

            Text("\(count)")
                .font(.system(size: counterBaseSize, weight: .thin, design: .default))
                .monospacedDigit()
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.18)
                .padding(.horizontal, 10)
                .offset(y: counterVerticalLift)
                .allowsHitTesting(false)

            Circle()
                .fill(Color.white.opacity(0.22))
                .frame(width: 120, height: 120)
                .blur(radius: 10)
                .opacity(flash ? 1 : 0)
                .animation(.easeOut(duration: 0.12), value: flash)
        }
        .overlay(alignment: .bottom) {
            HStack {
                HStack(spacing: 16) {
                    circleButton("⦿") {
                        count = 0
                        feedbackReset()
                    }
                    circleButton("–") {
                        if count > 0 {
                            count -= 1
                            feedbackDecrement()
                        } else {
                            feedbackZero()
                        }
                    }
                }
                Spacer(minLength: 0)
                circleButton("i",
                             tap: { showInfo = true },
                             longPress: { showOptions = true })
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 14)
            .padding(.bottom, bottomTuck)
            .ignoresSafeArea(edges: .bottom)
        }
        .alert("BlueTally", isPresented: $showInfo) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Developer: Surya Pratap Singh")
        }
        // unified dialog: haptics + background
        .confirmationDialog("Options", isPresented: $showOptions) {
            Group {
                Text("Haptic Strength").font(.caption)
                ForEach(HapticMode.allCases, id: \.rawValue) { mode in
                    Button(labelWithCheck(mode.label, isSelected: mode == hapticMode)) {
                        hapticModeRaw = mode.rawValue
                        previewFeedback(for: mode)
                    }
                }

                Divider()

                Text("Background").font(.caption)
                ForEach(ThemeMode.allCases, id: \.rawValue) { mode in
                    Button(labelWithCheck(mode.label, isSelected: mode == themeMode)) {
                        themeModeRaw = mode.rawValue
                    }
                }

                Button("Cancel", role: .cancel) {}
            }
        }
    }

    // MARK: Background
    @ViewBuilder private var backgroundView: some View {
        switch themeMode {
        case .blue:
            LinearGradient(
                colors: [
                    Color(red: 0.03, green: 0.09, blue: 0.22),
                    Color(red: 0.05, green: 0.20, blue: 0.55)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing)
        case .black:
            Color.black
        }
    }

    // MARK: Buttons
    private func circleButton(_ glyph: String,
                              tap: @escaping () -> Void,
                              longPress: (() -> Void)? = nil) -> some View {
        Text(glyph)
            .font(.system(size: 17, weight: .regular, design: .default))
            .frame(width: 32, height: 32)
            .foregroundStyle(.white)
            .background(.white.opacity(0.24))
            .clipShape(Circle())
            .contentShape(Circle())
            .onTapGesture(perform: tap)
            .onLongPressGesture(minimumDuration: 0.55) { longPress?() }
    }

    // MARK: Helpers
    private func labelWithCheck(_ title: String, isSelected: Bool) -> String {
        isSelected ? "\(title) ✓" : title
    }

    // MARK: Logic & Feedback
    private func increment() {
        if count < 1_000_000 {
            count += 1
            feedbackIncrement()
        } else {
            WKInterfaceDevice.current().play(.failure)
        }
    }

    private func playPressHaptic() {
        guard hapticMode != .off else { return }
        let dev = WKInterfaceDevice.current()
        switch hapticMode {
        case .soft: dev.play(.click)
        case .medium, .strong: dev.play(.directionUp)
        default: break
        }
    }

    private func feedbackIncrement() {
        if hapticMode == .off { triggerFlash(); return }
        switch hapticMode {
        case .soft: WKInterfaceDevice.current().play(.click)
        case .medium: WKInterfaceDevice.current().play(.directionUp)
        case .strong:
            let d = WKInterfaceDevice.current()
            d.play(.directionUp)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { d.play(.directionUp) }
        default: break
        }
    }

    private func feedbackDecrement() {
        if hapticMode == .off { triggerFlash(); return }
        WKInterfaceDevice.current().play(.directionDown)
    }

    private func feedbackReset() {
        if hapticMode == .off { triggerFlash(); return }
        let d = WKInterfaceDevice.current()
        d.play(.directionDown)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) { d.play(.directionUp) }
    }

    private func feedbackZero() {
        if hapticMode == .off { triggerFlash(); return }
        let d = WKInterfaceDevice.current()
        d.play(.directionDown)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { d.play(.directionDown) }
    }

    private func triggerFlash() {
        flash = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { flash = false }
    }

    private func previewFeedback(for mode: HapticMode) {
        switch mode {
        case .off: triggerFlash()
        case .soft: WKInterfaceDevice.current().play(.click)
        case .medium: WKInterfaceDevice.current().play(.directionUp)
        case .strong:
            let d = WKInterfaceDevice.current()
            d.play(.directionUp)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { d.play(.directionUp) }
        }
    }
}
