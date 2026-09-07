import SwiftUI
import Observation

// MARK: - Pull Cord

struct PullCord: View {

    let onPull: () -> Void

    @State private var physics = CordPhysics()
    @State private var isHandleGrabbed = false // Track valid handle touch

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                drawCord(context: &context)
            }
            .onChange(of: timeline.date) { _, newDate in
                physics.update(time: newDate)
            }
        }
        .frame(width: 300, height: 280)
        // Keep contentShape transparent or remove it so taps outside don't block other elements.
        // A non-zero minimumDistance prevents taps and finger micro-jitter from being interpreted
        // as a drag — otherwise a brief touch near the handle would snap it to the finger and
        // apply an unintended release impulse, making the cord swing without deliberate interaction.
        .gesture(
            DragGesture(minimumDistance: 5)
                .onChanged { value in
                    // On initial touch down, check if user tapped the handle
                    if !isHandleGrabbed {
                        if physics.isLocationOnHandle(value.startLocation) {
                            isHandleGrabbed = true
                        } else {
                            return // Ignore drag if started outside handle
                        }
                    }

                    physics.beginDrag(at: value.location)
                }
                .onEnded { value in
                    guard isHandleGrabbed else { return }
                    isHandleGrabbed = false

                    let distance = sqrt(
                        value.translation.width * value.translation.width +
                        value.translation.height * value.translation.height
                    )

                    physics.endDrag()

                    if distance >= 30 {
                        onPull()
                    }
                }
        )
        .onAppear {
            physics.start()
        }
    }

    // MARK: Drawing

    private func drawCord(
        context: inout GraphicsContext
    ) {
        let points = physics.points

        guard points.count >= 2 else {
            return
        }

        var path = Path()

        path.move(to: points[0])

        if points.count == 2 {
            path.addLine(to: points[1])
        } else {
            for i in 1..<(points.count - 1) {
                let previous = points[i]
                let next = points[i + 1]

                let midpoint = CGPoint(
                    x: (previous.x + next.x) * 0.5,
                    y: (previous.y + next.y) * 0.5
                )

                if i == 1 {
                    path.addLine(to: midpoint)
                } else {
                    path.addQuadCurve(
                        to: midpoint,
                        control: previous
                    )
                }
            }

            if let last = points.last {
                path.addLine(to: last)
            }
        }

        // Shadow
        context.stroke(
            path,
            with: .color(.black.opacity(0.20)),
            style: StrokeStyle(
                lineWidth: 4,
                lineCap: .round,
                lineJoin: .round
            )
        )

        // Cord
        context.stroke(
            path,
            with: .color(.white),
            style: StrokeStyle(
                lineWidth: 2.5,
                lineCap: .round,
                lineJoin: .round
            )
        )

        // Handle (Rotated according to last segment angle)
        if let end = points.last {
            let secondToLast = points[points.count - 2]
            
            // Calculate the angle of the last cord segment
            let dx = end.x - secondToLast.x
            let dy = end.y - secondToLast.y
            
            // atan2 gives angle from horizontal (right = 0 rad).
            // Subtracting .pi / 2 aligns it so 0 rad points straight down.
            let angle = Angle(radians: atan2(dy, dx) - .pi / 2)

            // Draw handle inside a isolated context state to apply local rotation
            context.drawLayer { handleContext in
                // Move origin to end of the cord, then rotate
                handleContext.translateBy(x: end.x, y: end.y)
                handleContext.rotate(by: angle)

                // Draw handle centered horizontally at x: -10 relative to the local origin
                let handleRect = CGRect(
                    x: -10,
                    y: 0,
                    width: 20,
                    height: 30
                )

                let handlePath = Path(
                    roundedRect: handleRect,
                    cornerRadius: 7
                )

                // Fill Handle Gradient
                handleContext.fill(
                    handlePath,
                    with: .linearGradient(
                        Gradient(colors: [
                            .white,
                            Color.gray.opacity(0.7)
                        ]),
                        startPoint: CGPoint(x: handleRect.minX, y: handleRect.minY),
                        endPoint: CGPoint(x: handleRect.maxX, y: handleRect.maxY)
                    )
                )

                // Stroke Handle Outline
                handleContext.stroke(
                    handlePath,
                    with: .color(.black.opacity(0.25)),
                    lineWidth: 1
                )
            }
        }

        // Anchor
        let anchor = points[0]

        context.fill(
            Path(
                ellipseIn: CGRect(
                    x: anchor.x - 4,
                    y: anchor.y - 4,
                    width: 8,
                    height: 8
                )
            ),
            with: .color(.black.opacity(0.75))
        )
    }
}

// MARK: - Rope Physics

@Observable
final class CordPhysics {

    let anchor = CGPoint(
        x: 278,
        y: 0
    )

    private let particleCount = 20
    private let segmentLength: CGFloat = 8
    private let gravity: CGFloat = 1100
    private let damping: CGFloat = 0.992

    private(set) var points: [CGPoint] = []
    private var previousPoints: [CGPoint] = []

    private var isDragging = false
    private var lastDragPosition: CGPoint?
    private var lastDragTime: Date?
    private var releaseVelocity = CGPoint.zero
    private var isStarted = false

    init() {
        reset()
    }

    private func reset() {
        points.removeAll()
        previousPoints.removeAll()

        for i in 0..<particleCount {
            let point = CGPoint(
                x: anchor.x,
                y: anchor.y + CGFloat(i) * segmentLength
            )

            points.append(point)
            previousPoints.append(point)
        }
    }

    func start() {
        guard !isStarted else { return }
        isStarted = true
        lastUpdateTime = nil
        timeAccumulator = 0
    }

    private var lastUpdateTime: Date?
    private var timeAccumulator: CGFloat = 0

    // Fixed physics timestep. Verlet integration is unstable under variable dt
    // — when the animation timeline stalls (e.g. during ARKit plane-tracking
    // CPU spikes as the phone is moved), gravity applied over a larger dt no
    // longer matches the constraint-solver's per-step correction, so residual
    // motion accumulates and the cord visibly drifts without user input.
    // Stepping the simulation in fixed increments keeps behavior deterministic
    // regardless of how the render loop paces itself.
    private static let fixedStep: CGFloat = 1.0 / 60.0
    private static let maxAccumulator: CGFloat = 1.0 / 6.0

    func update(time: Date) {
        guard isStarted else { return }

        guard let previousTime = lastUpdateTime else {
            lastUpdateTime = time
            return
        }

        lastUpdateTime = time

        let elapsed = CGFloat(time.timeIntervalSince(previousTime))
        guard elapsed > 0 else { return }

        // Cap the accumulator so we don't try to catch up dozens of steps
        // after a long stall (e.g. returning from background).
        timeAccumulator = min(timeAccumulator + elapsed, Self.maxAccumulator)

        while timeAccumulator >= Self.fixedStep {
            simulate(dt: Self.fixedStep)
            timeAccumulator -= Self.fixedStep
        }
    }

    func beginDrag(at location: CGPoint) {
        if !isDragging {
            isDragging = true
            lastDragPosition = location
            lastDragTime = Date()
            releaseVelocity = .zero
            return
        }

        let now = Date()

        if let previousPosition = lastDragPosition,
           let previousTime = lastDragTime {

            let dt = max(
                now.timeIntervalSince(previousTime),
                0.001
            )

            releaseVelocity = CGPoint(
                x: (location.x - previousPosition.x) / CGFloat(dt),
                y: (location.y - previousPosition.y) / CGFloat(dt)
            )
        }

        lastDragPosition = location
        lastDragTime = now

        let minimumY = anchor.y + 30
        // Zwiększony limit pozwala na rozciąganie sznurka w dół
        let maximumY = anchor.y + CGFloat(particleCount - 1) * segmentLength + 60

        let target = CGPoint(
            x: location.x,
            y: min(
                max(location.y, minimumY),
                maximumY
            )
        )

        let last = particleCount - 1
        points[last] = target

        for _ in 0..<20 {
            solveConstraints()
        }

        for i in 1..<particleCount {
            let current = points[i]
            let previous = previousPoints[i]

            let movement = CGPoint(
                x: current.x - previous.x,
                y: current.y - previous.y
            )

            let inherited = CGPoint(
                x: movement.x * 45,
                y: movement.y * 45
            )

            previousPoints[i] = CGPoint(
                x: current.x - inherited.x * 0.002,
                y: current.y - inherited.y * 0.002
            )
        }
    }

    func endDrag() {
        guard isDragging else { return }

        isDragging = false

        let last = particleCount - 1
        let impulse = CGPoint(
            x: releaseVelocity.x * 0.65,
            y: releaseVelocity.y * 0.65
        )

        let current = points[last]

        previousPoints[last] = CGPoint(
            x: current.x - impulse.x / 60,
            y: current.y - impulse.y / 60
        )

        lastDragPosition = nil
        lastDragTime = nil
    }

    private func simulate(dt: CGFloat) {
        guard !isDragging else { return }

        var newPoints = points

        for i in 1..<particleCount {
            let current = points[i]
            let previous = previousPoints[i]

            let velocity = CGPoint(
                x: (current.x - previous.x) * damping,
                y: (current.y - previous.y) * damping
            )

            previousPoints[i] = current

            newPoints[i] = CGPoint(
                x: current.x + velocity.x,
                y: current.y + velocity.y + gravity * dt * dt
            )
        }

        points = newPoints

        for _ in 0..<12 {
            solveConstraints()
        }

        points[0] = anchor
    }

    private func solveConstraints() {
        guard points.count > 1 else { return }

        points[0] = anchor

        for i in 1..<points.count {
            let a = points[i - 1]
            let b = points[i]

            let dx = b.x - a.x
            let dy = b.y - a.y

            let distance = max(
                sqrt(dx * dx + dy * dy),
                0.0001
            )

            let difference = (distance - segmentLength) / distance

            let correctionX = dx * difference
            let correctionY = dy * difference

            if i == 1 {
                points[i].x -= correctionX
                points[i].y -= correctionY
            } else {
                points[i - 1].x += correctionX * 0.5
                points[i - 1].y += correctionY * 0.5

                points[i].x -= correctionX * 0.5
                points[i].y -= correctionY * 0.5
            }
        }

        points[0] = anchor
    }
    
    func isLocationOnHandle(_ location: CGPoint, hitRadius: CGFloat = 30) -> Bool {
        guard let handlePos = points.last else { return false }
        
        // Calculate distance from tap location to handle center
        let dx = location.x - handlePos.x
        let dy = location.y - (handlePos.y + 15) // +15 offsets to center of handle height
        let distance = sqrt(dx * dx + dy * dy)
        
        return distance <= hitRadius
    }
}
