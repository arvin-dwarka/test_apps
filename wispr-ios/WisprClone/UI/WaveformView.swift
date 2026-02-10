import SwiftUI

/// Audio level waveform visualization — vertical bars whose height tracks audio levels.
struct WaveformView: View {
    let levels: [Float]
    let barCount: Int
    var barSpacing: CGFloat = 3
    var maxBarHeight: CGFloat = 40
    var minBarHeight: CGFloat = 4
    var barColor: Color = .white.opacity(0.9)

    var body: some View {
        HStack(spacing: barSpacing) {
            ForEach(0..<barCount, id: \.self) { index in
                let level = index < levels.count ? CGFloat(levels[index]) : 0
                RoundedRectangle(cornerRadius: 2)
                    .fill(barColor)
                    .frame(width: 4, height: max(minBarHeight, level * maxBarHeight))
                    .animation(.interpolatingSpring(stiffness: 300, damping: 15), value: level)
            }
        }
    }
}
