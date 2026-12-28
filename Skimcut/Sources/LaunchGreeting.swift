import SwiftUI

struct LaunchingHomeView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var elapsed = 0.0
    @State private var finished = false

    private var isGreetingVisible: Bool { !reduceMotion && !finished }

    var body: some View {
        HomeView()
            .accessibilityHidden(isGreetingVisible)
            .overlay {
                if isGreetingVisible {
                    LaunchGreeting(elapsed: elapsed)
                        .ignoresSafeArea()
                        .accessibilityHidden(true)
                        .onTapGesture { finished = true }
                }
            }
            .task {
                guard !finished else { return }
                if reduceMotion {
                    finished = true
                    return
                }
                withAnimation(.linear(duration: LaunchGreeting.duration), completionCriteria: .logicallyComplete) {
                    elapsed = LaunchGreeting.duration
                } completion: {
                    finished = true
                }
            }
    }
}

private struct LaunchGreeting: View, Animatable {
    static let duration = 1.35
    var elapsed: Double

    var animatableData: Double {
        get { elapsed }
        set { elapsed = newValue }
    }

    private let mascotSize: CGFloat = 144 // Matches the native launch storyboard.
    private let sourceSize: CGFloat = 172   // The square crop shared by both mascot assets.

    var body: some View {
        // Anticipation, takeoff, and landing share the same timeline.
        let tilt = sample([(0, 0), (0.22, -7), (0.55, 19), (0.84, -4), (1.06, 0)])
        let lift = sample([(0, 0), (0.22, 4), (0.53, -18), (0.79, 3), (0.94, -4), (1.09, 0)])
        let stretch = sample([(0, 1), (0.22, 0.96), (0.41, 1.045), (0.53, 1), (0.79, 0.92), (0.96, 1.02), (1.10, 1)])
        let wink = sample([(0.88, 1), (0.96, 0.13), (1.03, 0.13), (1.16, 1)])
        let opacity = sample([(1.16, 1), (Self.duration, 0)])

        ZStack {
            Color("LaunchIndigo")
            mascot(eyelid: wink)
                .scaleEffect(x: 1 / stretch, y: stretch, anchor: .center)
                .rotationEffect(.degrees(tilt))
                .offset(y: lift)
        }
        .opacity(opacity)
    }

    private func mascot(eyelid: CGFloat) -> some View {
        let unit = mascotSize / sourceSize
        return ZStack(alignment: .topLeading) {
            Image(eyelid == 1 ? "LaunchMascot" : "LaunchMascotFace")
                .resizable()
                .frame(width: mascotSize, height: mascotSize)

            if eyelid != 1 {
                // Restore just the right eye over the same crop while it winks.
                Capsule()
                    .fill(Color(red: 27.0 / 255, green: 21.0 / 255, blue: 54.0 / 255))
                    .frame(width: 28 * unit, height: 15 * unit)
                    .scaleEffect(x: 1, y: eyelid)
                    .rotationEffect(.degrees(-15))
                    .position(x: (146 - 42) * unit, y: (123.5 - 43) * unit)
            }
        }
        .frame(width: mascotSize, height: mascotSize)
    }

    private func sample(_ frames: [(time: Double, value: Double)]) -> Double {
        guard let first = frames.first else { return 0 }
        if elapsed <= first.time { return first.value }
        for (start, end) in zip(frames, frames.dropFirst()) where elapsed <= end.time {
            let progress = (elapsed - start.time) / (end.time - start.time)
            let eased = progress * progress * (3 - 2 * progress)
            return start.value + (end.value - start.value) * eased
        }
        return frames.last?.value ?? first.value
    }
}
