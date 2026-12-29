import SwiftUI

struct LaunchingHomeView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var startedAt: Date?
    @State private var finished = false
    @State private var homeMascotFrame: CGRect?

    private var isGreetingVisible: Bool { !reduceMotion && !finished }

    var body: some View {
        HomeView(greetingInProgress: isGreetingVisible)
            .onPreferenceChange(HomeMascotFrameKey.self) { frame in
                if let frame { homeMascotFrame = frame }
            }
            .accessibilityHidden(isGreetingVisible)
            .overlay {
                if isGreetingVisible {
                    TimelineView(.animation(paused: startedAt == nil)) { context in
                        let elapsed = startedAt.map { context.date.timeIntervalSince($0) } ?? 0
                        LaunchGreeting(
                            elapsed: min(LaunchGreeting.duration, max(0, elapsed)),
                            homeMascotFrame: homeMascotFrame
                        )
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
    static let duration = 3.0
    let elapsed: Double
    let homeMascotFrame: CGRect?

    private let mascotSize: CGFloat = 144 // Matches the native launch storyboard.
    private let sourceSize: CGFloat = 172   // The square crop shared by both mascot assets.
    // Use the artwork's lower edge as the contact point during the squash.
    private let sole = UnitPoint(x: 0.5, y: 156.0 / 172)
    private let pushOff = 0.20
    private let impact = 0.71
    private let rebound = 0.79
    private let secondLanding = 1.03
    private let ground: Double = 4
    private let flightHeight: Double = 50
    private let takeoffX: Double = -9
    private let impactX: Double = 29
    private let eyeInk = Color(red: 27.0 / 255, green: 21.0 / 255, blue: 54.0 / 255)

    var body: some View {
        let tilt = sample([(0, 0), (pushOff, -12), (0.46, 28), (impact, 5), (0.76, -8), (0.93, 5), (1.10, -3), (1.35, 0)])
        let turn = sample([(0, 0), (pushOff, -12), (0.43, 27), (impact, 7), (0.83, -8), (1.29, 0)])
        let drift = horizontalOffset
        let stretch = sample([
            (0, 1), (pushOff, 0.86), (0.28, 1.11), (0.47, 1), (0.67, 1.04),
            (impact, 1), (0.75, 0.80), (rebound, 1.045), (0.91, 1.02),
            (secondLanding, 0.94), (1.18, 1)
        ])
        let glanceX = sample([(0, 0), (0.04, 0), (0.13, 4), (0.55, 4), (0.82, 0)])
        let glanceY = sample([(0, 0), (0.15, 2), (0.40, -3), (0.65, 4), (0.88, 0)])
        let leftEye = sample([(0.68, 1), (0.745, 0.48), (0.86, 1), (1.06, 1), (1.17, 0.89), (1.32, 1)])
        let rightEye = sample([
            (0.69, 1), (0.759, 0.48), (0.87, 1),
            (1.01, 1), (1.075, 0), (1.15, 0), (1.33, 1)
        ])
        let logoRise = sample([(1.18, 0), (1.53, -27)])
        let slogan = sample([(1.25, 0), (1.57, 1)])
        let trace = sample([(0.24, 0), (0.34, 0.58), (0.46, 0.47), (0.61, 0)])
        let exitOpacity = sample([(2.19, 1), (2.43, 0)])
        let cut = sample([(2.32, 0), (2.94, 1)])
        let settle = sample([(2.19, 0), (2.95, 1)])
        let tile = sample([(2.55, 0), (2.88, 1)])
        let airborne = max(0, ground - verticalOffset) / flightHeight
        let shadow = sample([(0, 0), (0.16, 0.27), (impact, 0.29), (0.75, 0.36), (1.02, 0.25), (1.22, 0)])

        GeometryReader { geometry in
            let canvas = geometry.frame(in: .global)
            let target = homeMascotFrame.flatMap { canvas.contains($0) ? $0 : nil }
            let x = target.map { (1 - settle) * drift + settle * ($0.midX - canvas.midX) } ?? drift
            let y = verticalOffset + logoRise
            let offsetY = target.map { (1 - settle) * y + settle * ($0.midY - canvas.midY) } ?? y
            let scale = target == nil ? 1 : 1 + settle * (HomeMascot.markSize / mascotSize - 1)

            ZStack {
                ZStack {
                    Color("LaunchIndigo")
                    Ellipse()
                        .fill(eyeInk)
                        .frame(width: 76, height: 11)
                        .scaleEffect(x: 1 - 0.38 * airborne, y: 1 - 0.32 * airborne)
                        .opacity(shadow * (1 - 0.68 * airborne))
                        .offset(x: drift, y: mascotSize * (sole.y - 0.5) + ground + 3)
                    VStack(alignment: .trailing, spacing: 7) {
                        Capsule().frame(width: 31, height: 3)
                        Capsule().frame(width: 15, height: 2)
                            .offset(x: -10)
                    }
                        .foregroundStyle(Color(red: 0.82, green: 0.77, blue: 1))
                        .scaleEffect(x: 0.4 + 0.6 * trace, y: 1, anchor: .trailing)
                        .rotationEffect(.degrees(-34))
                        .opacity(trace)
                        .offset(x: drift - 67, y: verticalOffset + 19)
                    Text("See what you came for.")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                        .padding(.horizontal, 24)
                        .opacity(slogan * exitOpacity)
                        .offset(y: 68 + 9 * (1 - slogan))
                }
                .clipShape(LaunchCut(progress: cut))

                ZStack {
                    if target != nil {
                        RoundedRectangle(cornerRadius: HomeMascot.radius)
                            .fill(HomeMascot.ink)
                            .frame(width: HomeMascot.tileSize, height: HomeMascot.tileSize)
                            .scaleEffect(0.9 + 0.1 * tile)
                            .opacity(tile)
                    }
                    mascot(leftEye: leftEye, rightEye: rightEye, glanceX: glanceX, glanceY: glanceY)
                        .scaleEffect(x: 1 / stretch, y: stretch, anchor: sole)
                        .rotation3DEffect(.degrees(turn), axis: (x: 0.22, y: 1, z: 0), perspective: 0.68)
                        .rotationEffect(.degrees(tilt))
                        .scaleEffect(scale)
                }
                .offset(x: x, y: offsetY)
                .opacity(target == nil ? exitOpacity : 1)
            }
        }
    }

    private var verticalOffset: Double {
        if elapsed < pushOff { return sample([(0, 0), (pushOff, ground)]) }
        if elapsed < impact { return jump(from: pushOff, to: impact, height: flightHeight) }
        if elapsed < rebound { return ground }
        if elapsed < secondLanding { return jump(from: rebound, to: secondLanding, height: 12) }
        return sample([(secondLanding, ground), (1.19, 0)])
    }

    private var horizontalOffset: Double {
        if elapsed < pushOff { return sample([(0, 0), (pushOff, takeoffX)]) }

        let speed = (impactX - takeoffX) / (impact - pushOff)
        if elapsed < impact { return takeoffX + speed * (elapsed - pushOff) }

        // Carry momentum into the squash, then ease out as the mascot settles.
        let contactTime = rebound - impact
        if elapsed < rebound {
            let progress = (elapsed - impact) / contactTime
            return impactX + speed * contactTime * (progress - progress * progress / 2)
        }
        let contactEnd = impactX + speed * contactTime / 2
        return sample([(rebound, contactEnd), (secondLanding, 12), (1.23, 0)])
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
