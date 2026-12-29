import SwiftUI

struct LaunchingHomeView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var startedAt: Date?
    @State private var finished = false

    private var isGreetingVisible: Bool { !reduceMotion && !finished }

    var body: some View {
        HomeView(greetingInProgress: isGreetingVisible)
            .accessibilityHidden(isGreetingVisible)
            .overlay {
                if isGreetingVisible {
                    TimelineView(.animation(paused: startedAt == nil)) { context in
                        let elapsed = startedAt.map { context.date.timeIntervalSince($0) } ?? 0
                        LaunchGreeting(elapsed: min(LaunchGreeting.duration, max(0, elapsed)))
                    }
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
                // Keep the cover alive for the clock-driven sequence, even if
                // SwiftUI coalesces the first updates during a cold launch.
                startedAt = .now
                try? await Task.sleep(for: .seconds(LaunchGreeting.duration))
                finished = true
            }
    }
}

private struct LaunchGreeting: View {
    static let duration = 2.35
    let elapsed: Double

    private let mascotSize: CGFloat = 144 // Matches the native launch storyboard.
    private let sourceSize: CGFloat = 172   // The square crop shared by both mascot assets.
    private let pushOff = 0.21
    private let impact = 0.72
    private let secondLanding = 0.97
    private let ground: Double = 4
    private let eyeInk = Color(red: 27.0 / 255, green: 21.0 / 255, blue: 54.0 / 255)
    private let citron = Color(red: 223.0 / 255, green: 1, blue: 82.0 / 255)

    var body: some View {
        let tilt = sample([(0, 0), (pushOff, -12), (0.49, 28), (0.77, -7), (0.91, 3), (1.09, 0)])
        let drift = sample([(0, 0), (pushOff, -7), (0.48, 17), (impact, 21), (0.89, 8), (1.09, 0)])
        let stretch = sample([
            (0, 1), (pushOff, 0.87), (0.31, 1.075), (0.49, 1), (0.64, 1.06),
            (impact + 0.03, 0.82), (0.83, 1.045), (secondLanding, 0.95), (1.09, 1)
        ])
        let glanceX = sample([(0, 0), (0.12, 0), (pushOff, 4), (0.58, 3), (0.80, 0)])
        let glanceY = sample([(0, 0), (pushOff, 0), (0.48, -2), (0.67, 2), (0.85, 0)])
        let leftEye = sample([(0.71, 1), (0.77, 0.62), (0.88, 1)])
        let rightEye = sample([(0.78, 1), (0.84, 0), (0.90, 0), (1.07, 1)])
        let logoRise = sample([(1.09, 0), (1.44, -28)])
        let slogan = sample([(1.16, 0), (1.45, 1)])
        let trace = sample([(0.24, 0), (0.36, 0.86), (0.54, 0)])
        let underline = sample([(1.32, 0), (1.58, 1)])
        let exitLift = sample([(1.98, 0), (2.19, -12)])
        let exitOpacity = sample([(2.02, 1), (2.21, 0)])
        let cut = sample([(2.05, 0), (Self.duration, 1)])
        let airborne = max(0, ground - verticalOffset) / 44
        let shadow = sample([(0, 0), (0.17, 0.26), (1.04, 0.26), (1.17, 0)])

        ZStack {
            Color("LaunchIndigo")
            ZStack {
                Ellipse()
                    .fill(eyeInk)
                    .frame(width: 76, height: 11)
                    .scaleEffect(x: 1 - 0.38 * airborne, y: 1 - 0.32 * airborne)
                    .opacity(shadow * (1 - 0.68 * airborne))
                    .offset(x: drift, y: 67 + ground)
                Capsule()
                    .fill(citron)
                    .frame(width: 32, height: 3)
                    .scaleEffect(x: 0.35 + 0.65 * trace, y: 1, anchor: .trailing)
                    .rotationEffect(.degrees(-28))
                    .opacity(trace)
                    .offset(x: drift - 62, y: verticalOffset + 28)
                mascot(leftEye: leftEye, rightEye: rightEye, glanceX: glanceX, glanceY: glanceY)
                    .scaleEffect(x: 1 / stretch, y: stretch, anchor: .bottom)
                    .rotationEffect(.degrees(tilt))
                    .offset(x: drift, y: verticalOffset + logoRise)
                VStack(spacing: 9) {
                    Text("Un clip à la fois.")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    Capsule()
                        .fill(citron)
                        .frame(width: 36, height: 3)
                        .scaleEffect(x: underline, y: 1, anchor: .leading)
                        .opacity(underline)
                }
                .padding(.horizontal, 24)
                .opacity(slogan)
                .offset(y: 72 + 9 * (1 - slogan))
            }
            .opacity(exitOpacity)
            .offset(y: exitLift)
        }
        .clipShape(LaunchCut(progress: cut))
    }

    private var verticalOffset: Double {
        if elapsed < pushOff { return sample([(0, 0), (pushOff, ground)]) }
        if elapsed < impact { return jump(from: pushOff, to: impact, height: 44) }
        if elapsed < secondLanding { return jump(from: impact, to: secondLanding, height: 10) }
        return sample([(secondLanding, ground), (1.09, 0)])
    }

    // The arc slows at its peak and accelerates into the ground.
    private func jump(from start: Double, to end: Double, height: Double) -> Double {
        let progress = (elapsed - start) / (end - start)
        return ground - 4 * height * progress * (1 - progress)
    }

    private func mascot(leftEye: CGFloat, rightEye: CGFloat, glanceX: CGFloat, glanceY: CGFloat) -> some View {
        let unit = mascotSize / sourceSize
        let atRest = leftEye == 1 && rightEye == 1 && glanceX == 0 && glanceY == 0
        return ZStack(alignment: .topLeading) {
            Image(atRest ? "LaunchMascot" : "LaunchMascotBody")
                .resizable()
                .frame(width: mascotSize, height: mascotSize)

            if !atRest {
                Capsule()
                    .fill(eyeInk)
                    .frame(width: 17 * unit, height: 29 * unit)
                    .scaleEffect(x: 1, y: leftEye, anchor: .bottom)
                    .position(x: (103.5 - 42 + glanceX) * unit, y: (120.5 - 43 + glanceY) * unit)

                Canvas { context, size in
                    let closed = 1 - rightEye
                    let middle = size.width / 2
                    let edge = (6.5 + 3.5 * closed) * unit
                    let y = size.height / 2 + 3.4 * closed * unit
                    var lid = Path()
                    lid.move(to: CGPoint(x: middle - edge, y: y))
                    lid.addQuadCurve(
                        to: CGPoint(x: middle + edge, y: y),
                        control: CGPoint(x: middle, y: y + 6 * closed * unit)
                    )
                    context.stroke(
                        lid,
                        with: .color(eyeInk),
                        style: StrokeStyle(lineWidth: (3.4 + 11.6 * rightEye) * unit, lineCap: .round)
                    )
                }
                    .frame(width: 36 * unit, height: 30 * unit)
                    .rotationEffect(.degrees(-15))
                    .position(x: (146 - 42 + glanceX) * unit, y: (123.5 - 43 + glanceY) * unit)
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

private struct LaunchCut: Shape {
    let progress: CGFloat

    func path(in rect: CGRect) -> Path {
        if progress <= 0 { return Path(rect) }
        if progress >= 1 { return Path() }

        let slant = min(rect.width * 0.36, 150)
        let edge = rect.maxY + slant - (rect.height + slant) * progress
        let top = rect.minY - slant
        var shape = Path()
        shape.move(to: CGPoint(x: rect.minX, y: top))
        shape.addLine(to: CGPoint(x: rect.maxX, y: top))
        shape.addLine(to: CGPoint(x: rect.maxX, y: edge - slant))
        shape.addLine(to: CGPoint(x: rect.minX, y: edge))
        shape.closeSubpath()
        return shape
    }
}
