import SwiftUI

/// The surface of the water. `level` is the filled share of the rect, `phase` moves the waves.
struct WaveShape: Shape {
    var level: Double
    var phase: Double
    var amplitude: CGFloat = 7
    var wavelength: CGFloat = 220

    var animatableData: Double {
        get { level }
        set { level = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let surface = rect.maxY - rect.height * min(1, max(0, level))
        // Waves flatten out when the vessel is empty or full.
        let swell = level <= 0 ? 0 : amplitude
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        for x in stride(from: rect.minX, through: rect.maxX + 4, by: 4) {
            let angle = Double(x / wavelength) * 2 * .pi + phase
            let y = surface + swell * CGFloat(sin(angle) + 0.35 * sin(angle * 2.3 + phase * 0.6))
            path.addLine(to: CGPoint(x: x, y: y))
        }
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

/// A round gauge filled to the outage's progress: the small sibling of the hero's water.
struct DropGauge: View {
    let level: Double
    let tint: Color
    var size: CGFloat = 46
    var symbol: String

    var body: some View {
        ZStack {
            Circle().fill(tint.opacity(0.12))
            WaveShape(level: level, phase: 1.2, amplitude: size * 0.045, wavelength: size * 0.9)
                .fill(tint.opacity(0.35))
                .clipShape(Circle())
            Image(systemName: symbol)
                .font(.system(size: size * 0.36, weight: .semibold))
                .foregroundStyle(tint)
        }
        .frame(width: size, height: size)
        .overlay(Circle().strokeBorder(tint.opacity(0.35), lineWidth: 1))
        .accessibilityHidden(true)
    }
}
