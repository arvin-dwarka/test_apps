import SwiftUI

/// Audio level waveform visualization — vertical bars whose height tracks audio levels.
struct WaveformView: View {
    let levels: [Float]
    let barCount: Int
    let barSpacing: CGFloat = 2
    let maxBarHeight: CGFloat = 24
    let minBarHeight: CGFloat = 3

    var body: some View {
        HStack(spacing: barSpacing) {
            ForEach(0..<barCount, id: \.self) { index in
                let level = index < levels.count ? CGFloat(levels[index]) : 0
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(.white.opacity(0.9))
                    .frame(width: 3, height: max(minBarHeight, level * maxBarHeight))
                    .animation(.interpolatingSpring(stiffness: 300, damping: 15), value: level)
            }
        }
    }
}
