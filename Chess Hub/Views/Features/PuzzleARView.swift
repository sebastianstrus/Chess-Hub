import SwiftUI
import ARKit
import RealityKit
import ChessKit
import Combine
import AVFoundation

// MARK: - Puzzle AR View

struct PuzzleARView: View {
    let initialPuzzle: Puzzle
    let theme: PuzzleTheme?
    /// Notifies the presenter whenever this view advances to a new puzzle
    /// (auto-advance or manual "next"), so a parent view showing the same
    /// puzzle elsewhere (e.g. PuzzleSolverView) can stay in sync.
    var onPuzzleChanged: ((Puzzle) -> Void)?

    @EnvironmentObject private var appState: AppState
    @Environment(PuzzleStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.layoutDirection) private var layoutDirection

    @State private var currentPuzzle: Puzzle
    @State private var boardPlaced = false
    @State private var surfaceDetected = false
    @State private var wrongFlash = false
    @State private var awaitingPromotion = false
    @State private var solveState: SolveState = .playing
    @State private var controller = ARPuzzleController()
    @State private var hasRecordedSolve = false
    @State private var pendingNextPuzzle: Puzzle?
    @State private var dismissedInstructionKeys: Set<String> = []
    /// Whether the hint (source-square highlight) is currently shown for
    /// the current expected move. Resets whenever the puzzle advances.
    @State private var showHint: Bool = false
    @AppStorage("puzzleARLightingEnabled") private var lightingEnabled = false
    @AppStorage("puzzleAR2DMode") private var mode2DEnabled = false

    @State private var cameraPermissionGranted = false
    @State private var showCameraPermissionAlert = false

    init(puzzle: Puzzle, theme: PuzzleTheme? = nil, onPuzzleChanged: ((Puzzle) -> Void)? = nil) {
        self.initialPuzzle = puzzle
        self.theme = theme
        self.onPuzzleChanged = onPuzzleChanged
        self._currentPuzzle = State(initialValue: puzzle)
    }

    enum SolveState {
        case playing
        case solved
        case failed
    }

    var body: some View {
        ZStack {
            if cameraPermissionGranted {
                ARBoardContainerView(
                    puzzle: initialPuzzle,
                    boardTheme: appState.boardTheme,
                    pieceSet: appState.pieceSet,
                    controller: controller,
                    lightingEnabled: lightingEnabled,
                    mode2DEnabled: mode2DEnabled,
                    boardPlaced: $boardPlaced,
                    surfaceDetected: $surfaceDetected,
                    onWrongMove: { flashWrong() },
                    onPromotionRequired: { _, _ in
                        withAnimation(.easeInOut(duration: 0.2)) {
                            awaitingPromotion = true
                        }
                    },
                    onPromotionResolved: {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            awaitingPromotion = false
                        }
                    },
                    onMoveResult: { correct in
                        handleMoveResult(correct: correct)
                    },
                    onSolveStateChanged: { newState in
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                            solveState = newState
                        }
                        switch newState {
                        case .playing:
                            hasRecordedSolve = false
                            pendingNextPuzzle = nil
                        case .solved:
                            if !hasRecordedSolve {
                                hasRecordedSolve = true
                                store.markSolvedInAR(currentPuzzle.id)
                            }
                            if pendingNextPuzzle == nil {
                                pendingNextPuzzle = computeNextPuzzle()
                            }
                            if appState.autoAdvanceEnabled, let nextPuzzle = pendingNextPuzzle {
                                let puzzleID = currentPuzzle.id
                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                                    guard solveState == .solved, currentPuzzle.id == puzzleID else { return }
                                    loadNextPuzzle(nextPuzzle)
                                }
                            }
                        case .failed:
                            pendingNextPuzzle = nil
                        }
                    }
                )
                // The AR scene is a camera view of a real-world board, not
                // interface layout: never mirror it (or its touch handling)
                // for right-to-left languages.
                .environment(\.layoutDirection, .leftToRight)
                .ignoresSafeArea()
                .overlay(alignment: .topTrailing) {
                    // The cord is drawn in a Canvas with fixed coordinates, so
                    // lay it out left-to-right and mirror the whole view in RTL.
                    // That keeps drawing and drag locations consistent and puts
                    // the cord at the leading edge, next to the 2D button.
                    PullCord {
                        lightingEnabled.toggle()
                        SoundManager.shared.playSound("light_switch", volume: 0.8)
                    }
                    .environment(\.layoutDirection, .leftToRight)
                    .scaleEffect(x: layoutDirection == .rightToLeft ? -1 : 1, y: 1)
                    .ignoresSafeArea()
                }

                if wrongFlash {
                    Color.red.opacity(0.18)
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                }

                VStack {
                    instructionBanner
                        .padding(.horizontal, DS.Spacing.xxl)
                        .padding(.top, DS.Spacing.md)
                    Spacer()
                    if solveState != .playing {
                        resultBanner
                            .padding(.horizontal, DS.Spacing.lg)
                            .padding(.bottom, DS.Spacing.xxl)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
            } else {
                cameraPermissionPlaceholder
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top) {
            customTopBar
        }
        .hidesTabBarAnimated()
        .statusBarHidden()
        .onAppear { evaluateCameraPermission() }
        .onChange(of: scenePhase) { _, newPhase in
            guard newPhase == .active, !cameraPermissionGranted else { return }
            evaluateCameraPermission()
        }
        .alert(L("Camera Access Needed"), isPresented: $showCameraPermissionAlert) {
            Button(L("settings.openSettings")) { openAppSettings() }
            Button(L("settings.cancel"), role: .cancel) { dismiss() }
        } message: {
            Text(L("Chess Hub needs camera access to show chess puzzles in Augmented Reality. Please enable it in Settings."))
        }
    }

    // MARK: - Camera Permission

    private var cameraPermissionPlaceholder: some View {
        ZStack {
            DS.Colors.background.ignoresSafeArea()
            VStack(spacing: DS.Spacing.md) {
                Image(systemName: "camera.fill")
                    .font(.system(size: 40, weight: .medium))
                    .foregroundColor(DS.Colors.textSecondary)
                Text(L("Camera Access Needed"))
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(DS.Colors.textPrimary)
            }
        }
    }

    /// Checks the current camera authorization status and reacts accordingly:
    /// - `.authorized` mounts the AR view.
    /// - `.notDetermined` triggers the system prompt (first launch only; iOS
    ///   will not show it again once the user has made a choice).
    /// - `.denied`/`.restricted` can't be re-prompted by the OS, so we show
    ///   our own alert pointing the user to Settings, with a way back out.
    private func evaluateCameraPermission() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            cameraPermissionGranted = true
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                Task { @MainActor in
                    if granted {
                        cameraPermissionGranted = true
                    } else {
                        cameraPermissionGranted = false
                        showCameraPermissionAlert = true
                    }
                }
            }
        case .denied, .restricted:
            cameraPermissionGranted = false
            showCameraPermissionAlert = true
        @unknown default:
            cameraPermissionGranted = false
            showCameraPermissionAlert = true
        }
    }

    private func openAppSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    // MARK: - Custom Top Bar

    private var customTopBar: some View {
        ZStack {
            Text("Puzzle #\(currentPuzzle.id)")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(DS.Colors.textPrimary)

            HStack {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.backward")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(DS.Colors.textPrimary)
                        .frame(width: 44, height: 44)
                }
                .glassEffect(.regular, in: .circle)
                .padding(.leading, 8)

                Button {
                    useHint()
                } label: {
                    Image(systemName: showHint ? "lightbulb.fill" : "lightbulb")
                        .font(.title2)
                        .foregroundColor(showHint ? DS.Colors.gold : DS.Colors.textPrimary)
                        .frame(width: 44, height: 44)
                }
                .glassEffect(.regular, in: .circle)
                .padding(.leading, 8)
                .disabled(!hintAvailable || showHint)
                .opacity(hintAvailable ? 1 : 0.6)

                Spacer()

                Button {
                    mode2DEnabled.toggle()
                    SoundManager.shared.playSelection()
                } label: {
                    Image(systemName: mode2DEnabled ? "view.3d" : "view.2d")
                        .font(.title2)
                        .foregroundStyle(DS.Colors.gold)
                        .frame(width: 44, height: 44)
                }
                .glassEffect(.regular, in: .circle)
                .padding(.trailing, 36)
            }
        }
        .frame(height: 44)
        .padding(.top, UIDevice.current.userInterfaceIdiom == .pad ? DS.Spacing.sm : 0)
    }

    // MARK: - Banners

    @ViewBuilder
    private var instructionBanner: some View {
        let content: (iconName: String, message: String, movesCount: Int?, key: String)? = {
            if !surfaceDetected {
                return ("viewfinder", L( "Move your device to detect a horizontal surface"), nil, "surface")
            } else if !boardPlaced {
                return ("hand.tap.fill", L( "Tap on the surface to place the chess board"), nil, "place")
            } else if solveState == .playing {
                let movesCount = (currentPuzzle.playerMoves.count + 1) / 2
                return ("hand.tap.fill",
                        currentPuzzle.playerIsWhite
                            ? L( "White to move!")
                            : L( "Black to move!"),
                        movesCount,
                        "playing")
            } else {
                return nil
            }
        }()

        if let content, !dismissedInstructionKeys.contains(content.key) {
            HStack(spacing: DS.Spacing.sm) {
                Image(systemName: content.iconName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(DS.Colors.gold)
                VStack(alignment: .leading, spacing: 2) {
                    Text(content.message)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(DS.Colors.textPrimary)
                        .multilineTextAlignment(.leading)
                    if let movesCount = content.movesCount {
                        Text(L("Find \(movesCount) move\(movesCount == 1 ? "" : "s")"))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(DS.Colors.textPrimary)
                            .multilineTextAlignment(.leading)
                    }
                }
                Spacer(minLength: 0)
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        _ = dismissedInstructionKeys.insert(content.key)
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(DS.Colors.textSecondary)
                        .frame(width: 24, height: 24)
                        .background(DS.Colors.surfaceElevated)
                        .clipShape(Circle())
                        .overlay(Circle().strokeBorder(DS.Colors.border, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Dismiss instruction")
            }
            .padding(DS.Spacing.md)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
            .overlay(RoundedRectangle(cornerRadius: DS.Radius.md).strokeBorder(DS.Colors.border, lineWidth: 1))
            .transition(.move(edge: .top).combined(with: .opacity))
        }
    }

    @ViewBuilder
    private var resultBanner: some View {
        let nextPuzzle = pendingNextPuzzle
        let autoAdvancing = solveState == .solved && appState.autoAdvanceEnabled && nextPuzzle != nil

        HStack(spacing: DS.Spacing.sm) {
            switch solveState {
            case .playing:
                EmptyView()
            case .solved:
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 20))
                    .foregroundColor(DS.Colors.success)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Puzzle Solved!")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(DS.Colors.success)
                    Text("Excellent calculation")
                        .font(.system(size: 12))
                        .foregroundColor(DS.Colors.textPrimary)
                }
            case .failed:
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 20))
                    .foregroundColor(DS.Colors.danger)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Incorrect Move")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(DS.Colors.danger)
                    Text("Study the position and try again")
                        .font(.system(size: 12))
                        .foregroundColor(DS.Colors.textPrimary)
                }
            }
            Spacer()

            if !autoAdvancing {
                HStack(spacing: DS.Spacing.sm) {
                    if solveState == .failed {
                        Button {
                            dismissFailedBanner()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(DS.Colors.textSecondary)
                                .frame(width: 36, height: 36)
                                .background(DS.Colors.surfaceElevated)
                                .clipShape(Circle())
                                .overlay(Circle().strokeBorder(DS.Colors.border, lineWidth: 1))
                        }
                    } else {
                        Button {
                            resetPuzzle()
                        } label: {
                            Image(systemName: "arrow.counterclockwise")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(DS.Colors.textSecondary)
                                .frame(width: 36, height: 36)
                                .background(DS.Colors.surfaceElevated)
                                .clipShape(Circle())
                                .overlay(Circle().strokeBorder(DS.Colors.border, lineWidth: 1))
                        }

                        if solveState == .solved, let nextPuzzle {
                            Button { loadNextPuzzle(nextPuzzle) } label: {
                                Image(systemName: "arrow.forward")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundColor(.white)
                                    .frame(width: 36, height: 36)
                                    .background(DS.Colors.success)
                                    .clipShape(Circle())
                            }
                        }
                    }
                }
            }
        }
        .padding(DS.Spacing.md)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
        .overlay(RoundedRectangle(cornerRadius: DS.Radius.md).strokeBorder(DS.Colors.border, lineWidth: 1))
    }

    // MARK: - Hint

    /// True while the puzzle has an active player move to hint at (board
    /// is placed, solving is in progress).
    private var hintAvailable: Bool {
        boardPlaced && solveState == .playing
    }

    private func useHint() {
        guard hintAvailable, !showHint else { return }
        store.recordHintUsed()
        withAnimation(.easeInOut(duration: 0.2)) {
            showHint = true
        }
        controller.showHint()
    }

    private func hideHint() {
        guard showHint else { return }
        withAnimation(.easeInOut(duration: 0.2)) {
            showHint = false
        }
        controller.clearHint()
    }

    // MARK: - Wrong flash / reset

    private func flashWrong() {
        withAnimation(.easeIn(duration: 0.08))             { wrongFlash = true  }
        withAnimation(.easeOut(duration: 0.4).delay(0.08)) { wrongFlash = false }
    }

    private func resetPuzzle() {
        withAnimation(.easeInOut(duration: 0.3)) {
            solveState = .playing
            awaitingPromotion = false
            wrongFlash = false
            showHint = false
        }
        hasRecordedSolve = false
        pendingNextPuzzle = nil
        controller.reset()
    }

    private func dismissFailedBanner() {
        withAnimation(.easeInOut(duration: 0.3)) {
            solveState = .playing
            wrongFlash = false
        }
        controller.resumePlaying()
    }

    private func handleMoveResult(correct: Bool) {
        store.recordMoveAttempt(correct: correct)

        // The expected move changes on a correct move — hide any active hint
        // so the user starts fresh for the next move.
        if correct {
            hideHint()
        }
    }

    private func loadNextPuzzle(_ next: Puzzle) {
        withAnimation(.easeInOut(duration: 0.3)) {
            currentPuzzle = next
            solveState = .playing
            awaitingPromotion = false
            dismissedInstructionKeys.removeAll()
            showHint = false
        }
        hasRecordedSolve = false
        pendingNextPuzzle = nil
        controller.loadPuzzle(next)
        onPuzzleChanged?(next)
    }

    // Returns the next puzzle to advance to. Uses the theme's ordered list
    // when available; otherwise falls back to a random unsolved puzzle
    // (used by "Play in AR" from HomeView, where no theme is set).
    private func computeNextPuzzle() -> Puzzle? {
        if let theme {
            return store.nextPuzzle(after: currentPuzzle, in: theme)
        }
        let candidates = store.puzzles.filter { $0.id != currentPuzzle.id && !store.isSolved($0.id) }
        return candidates.randomElement() ?? store.puzzles.first { $0.id != currentPuzzle.id }
    }
}

// MARK: - AR Puzzle Controller
// Bridges SwiftUI-side actions (reset, promotion picker) with the AR scene
// managed by the UIViewRepresentable's Coordinator.

@MainActor
final class ARPuzzleController {
    weak var coordinator: ARBoardContainerView.Coordinator?

    func reset() {
        coordinator?.resetScene()
    }

    func resumePlaying() {
        coordinator?.resumePlaying()
    }

    func loadPuzzle(_ puzzle: Puzzle) {
        coordinator?.loadPuzzle(puzzle)
    }

    func showHint() {
        coordinator?.showHint()
    }

    func clearHint() {
        coordinator?.clearHint()
    }
}

// MARK: - ARView Container

/// Builds the AR world-tracking configuration. Plane detection is only
/// needed before the board is placed — ARKit keeps scanning the whole
/// camera feed for new surfaces as long as it's enabled, which is wasted
/// GPU/CPU work once the board has a fixed anchor, so callers disable it
/// right after placement.
private func makeARWorldTrackingConfiguration(planeDetectionEnabled: Bool) -> ARWorldTrackingConfiguration {
    let config = ARWorldTrackingConfiguration()
    config.planeDetection = planeDetectionEnabled ? [.horizontal] : []
    config.environmentTexturing = .automatic

    if ARWorldTrackingConfiguration.supportsFrameSemantics(.personSegmentationWithDepth) {
        config.frameSemantics.insert(.personSegmentationWithDepth)
    } else if ARWorldTrackingConfiguration.supportsFrameSemantics(.personSegmentation) {
        config.frameSemantics.insert(.personSegmentation)
    }

    return config
}

struct ARBoardContainerView: UIViewRepresentable {
    let puzzle: Puzzle
    let boardTheme: DS.BoardTheme
    let pieceSet: DS.PieceSet
    let controller: ARPuzzleController
    let lightingEnabled: Bool
    let mode2DEnabled: Bool
    @Binding var boardPlaced: Bool
    @Binding var surfaceDetected: Bool

    let onWrongMove: () -> Void
    let onPromotionRequired: (Square, Square) -> Void
    let onPromotionResolved: () -> Void
    let onMoveResult: (Bool) -> Void
    let onSolveStateChanged: (PuzzleARView.SolveState) -> Void

    func makeCoordinator() -> Coordinator {
        let coord = Coordinator(
            puzzle: puzzle,
            boardTheme: boardTheme,
            pieceSet: pieceSet,
            initial2DMode: mode2DEnabled,
            boardPlaced: $boardPlaced,
            surfaceDetected: $surfaceDetected,
            onWrongMove: onWrongMove,
            onPromotionRequired: onPromotionRequired,
            onPromotionResolved: onPromotionResolved,
            onMoveResult: onMoveResult,
            onSolveStateChanged: onSolveStateChanged
        )
        controller.coordinator = coord
        return coord
    }

    func makeUIView(context: Context) -> ARView {
        let arView = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        // Keep the camera view, its gestures and raycasts left-to-right even
        // when the app's UIKit traits are right-to-left (Arabic, Hebrew, Urdu).
        arView.semanticContentAttribute = .forceLeftToRight
        arView.traitOverrides.layoutDirection = .leftToRight

        let config = makeARWorldTrackingConfiguration(planeDetectionEnabled: true)

        arView.renderOptions = [
            .disableDepthOfField
        ]

        arView.session.run(config, options: [])
        arView.session.delegate = context.coordinator

        let tap = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleTap(_:))
        )
        arView.addGestureRecognizer(tap)

        let pan = UIPanGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handlePan(_:))
        )
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        arView.addGestureRecognizer(pan)

        let rotation = UIRotationGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleRotation(_:))
        )
        rotation.delegate = context.coordinator
        arView.addGestureRecognizer(rotation)

        let pinch = UIPinchGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handlePinch(_:))
        )
        pinch.delegate = context.coordinator
        arView.addGestureRecognizer(pinch)

        context.coordinator.arView = arView
        return arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {
        context.coordinator.setLightingEnabled(lightingEnabled)
        context.coordinator.set2DMode(mode2DEnabled)
        context.coordinator.setPieceSet(pieceSet)
    }

    static func dismantleUIView(_ uiView: ARView, coordinator: Coordinator) {
        uiView.session.pause()
    }

    // MARK: - Coordinator
    final class Coordinator: NSObject, ARSessionDelegate, UIGestureRecognizerDelegate {
        private var puzzle: Puzzle
        private let boardTheme: DS.BoardTheme
        @Binding private var boardPlaced: Bool
        @Binding private var surfaceDetected: Bool

        weak var arView: ARView?
        private var boardAnchor: AnchorEntity?
        private var boardManipulator: Entity?
        private var scene: ARChessBoardScene?

        // Manipulation state (drag / rotate / pinch).
        // The anchor is always kept at identity transform relative to its
        // fixed anchor point — every user-facing transform lives on the
        // manipulator child. `anchorWorldPos` is the fixed world position
        // captured at placement; manipulator.position = boardWorldPos -
        // anchorWorldPos gives a simple, unambiguous local offset.
        private var anchorWorldPos: SIMD3<Float> = .zero
        private var boardWorldPos: SIMD3<Float> = .zero
        private var boardYaw: Float = 0
        private var boardScale: Float = 1
        private var panStartAnchorPosition: SIMD3<Float>?
        private var panStartHitPoint: SIMD3<Float>?
        private var rotationStartYaw: Float?
        private var pinchStartScale: Float?

        private static let minBoardScale: Float = 0.3
        private static let maxBoardScale: Float = 6.0

        // Visualizations for detected horizontal planes (shown until the
        // board is placed so users can see where they can tap). Each entry
        // has a very subtle interior fill and a bright glowing outline that
        // traces the plane's actual detected boundary.
        private var planeVisualizations: [UUID: (anchor: AnchorEntity, fill: ModelEntity, border: ModelEntity)] = [:]

        private var lightingEnabled: Bool = false
        private var is2DMode: Bool = false
        private var pieceSet: DS.PieceSet

        private let onWrongMove: () -> Void
        private let onPromotionRequired: (Square, Square) -> Void
        private let onPromotionResolved: () -> Void
        private let onMoveResult: (Bool) -> Void
        private let onSolveStateChanged: (PuzzleARView.SolveState) -> Void

        init(puzzle: Puzzle,
             boardTheme: DS.BoardTheme,
             pieceSet: DS.PieceSet,
             initial2DMode: Bool,
             boardPlaced: Binding<Bool>,
             surfaceDetected: Binding<Bool>,
             onWrongMove: @escaping () -> Void,
             onPromotionRequired: @escaping (Square, Square) -> Void,
             onPromotionResolved: @escaping () -> Void,
             onMoveResult: @escaping (Bool) -> Void,
             onSolveStateChanged: @escaping (PuzzleARView.SolveState) -> Void) {
            self.puzzle = puzzle
            self.boardTheme = boardTheme
            self.pieceSet = pieceSet
            self.is2DMode = initial2DMode
            self._boardPlaced = boardPlaced
            self._surfaceDetected = surfaceDetected
            self.onWrongMove = onWrongMove
            self.onPromotionRequired = onPromotionRequired
            self.onPromotionResolved = onPromotionResolved
            self.onMoveResult = onMoveResult
            self.onSolveStateChanged = onSolveStateChanged
        }

        // MARK: Session delegate
        func session(_ session: ARSession, didAdd anchors: [ARAnchor]) {
            var didDetectHorizontalPlane = false
            for anchor in anchors {
                guard let planeAnchor = anchor as? ARPlaneAnchor,
                      planeAnchor.alignment == .horizontal else { continue }
                didDetectHorizontalPlane = true
                addOrUpdatePlaneVisualization(for: planeAnchor)
            }
            if didDetectHorizontalPlane {
                Task { @MainActor in
                    if !self.surfaceDetected { self.surfaceDetected = true }
                }
            }
        }

        func session(_ session: ARSession, didUpdate anchors: [ARAnchor]) {
            for anchor in anchors {
                guard let planeAnchor = anchor as? ARPlaneAnchor,
                      planeAnchor.alignment == .horizontal else { continue }
                addOrUpdatePlaneVisualization(for: planeAnchor)
            }
        }

        func session(_ session: ARSession, didRemove anchors: [ARAnchor]) {
            for anchor in anchors {
                guard let planeAnchor = anchor as? ARPlaneAnchor else { continue }
                removePlaneVisualization(for: planeAnchor)
            }
        }

        // MARK: Plane visualization
        //
        // Renders each detected horizontal plane as a nearly-invisible frosted
        // interior with a bright glowing gold outline tracing the plane's
        // actual boundary. The look is inspired by premium AR apps
        // (Apple Object Capture, IKEA Place) — the surface feels highlighted
        // without competing with the "Tap to place" instruction. All
        // visualizations are cleared once the board is placed.

        private static let planeBorderThickness: Float = 0.006
        private static let planeBorderLift: Float = 0.0008

        private func addOrUpdatePlaneVisualization(for planeAnchor: ARPlaneAnchor) {
            guard boardAnchor == nil, let arView else { return }

            guard let fillMesh = makePlaneFillMesh(for: planeAnchor),
                  let borderMesh = makePlaneBorderMesh(for: planeAnchor) else { return }

            if let existing = planeVisualizations[planeAnchor.identifier] {
                existing.anchor.setTransformMatrix(planeAnchor.transform, relativeTo: nil)
                existing.fill.model?.mesh = fillMesh
                existing.border.model?.mesh = borderMesh
            } else {
                var fillMaterial = UnlitMaterial()
                fillMaterial.color = .init(tint: UIColor.white)
                fillMaterial.blending = .transparent(opacity: .init(floatLiteral: 0.06))
                let fill = ModelEntity(mesh: fillMesh, materials: [fillMaterial])

                var borderMaterial = UnlitMaterial()
                borderMaterial.color = .init(tint: UIColor(red: 0.98, green: 0.82, blue: 0.36, alpha: 1.0))
                borderMaterial.blending = .transparent(opacity: .init(floatLiteral: 0.95))
                let border = ModelEntity(mesh: borderMesh, materials: [borderMaterial])

                let anchor = AnchorEntity(world: planeAnchor.transform)
                anchor.addChild(fill)
                anchor.addChild(border)
                arView.scene.addAnchor(anchor)
                planeVisualizations[planeAnchor.identifier] = (anchor: anchor, fill: fill, border: border)
            }
        }

        private func makePlaneFillMesh(for planeAnchor: ARPlaneAnchor) -> MeshResource? {
            let geometry = planeAnchor.geometry
            var descriptor = MeshDescriptor(name: "planeFill")
            descriptor.positions = MeshBuffers.Positions(geometry.vertices)
            descriptor.primitives = .triangles(geometry.triangleIndices.map { UInt32($0) })
            return try? MeshResource.generate(from: [descriptor])
        }

        /// Builds a thin ring mesh hugging the plane's detected boundary.
        /// For each boundary vertex we emit an outer vertex on the boundary
        /// and an inner vertex offset toward the plane centroid; adjacent
        /// pairs form quads (two triangles) that render as a clean outline.
        private func makePlaneBorderMesh(for planeAnchor: ARPlaneAnchor) -> MeshResource? {
            let boundary = planeAnchor.geometry.boundaryVertices
            guard boundary.count >= 3 else { return nil }

            var centroid = SIMD3<Float>.zero
            for v in boundary { centroid += v }
            centroid /= Float(boundary.count)

            let thickness = Self.planeBorderThickness
            let lift      = Self.planeBorderLift

            var positions: [SIMD3<Float>] = []
            positions.reserveCapacity(boundary.count * 2)
            for v in boundary {
                let toCenter = SIMD3<Float>(centroid.x - v.x, 0, centroid.z - v.z)
                let len = simd_length(toCenter)
                let inward = len > 1e-5 ? toCenter / len : SIMD3<Float>(0, 0, 0)
                positions.append(SIMD3<Float>(v.x, v.y + lift, v.z))
                positions.append(SIMD3<Float>(v.x + inward.x * thickness, v.y + lift, v.z + inward.z * thickness))
            }

            var indices: [UInt32] = []
            let n = boundary.count
            indices.reserveCapacity(n * 6)
            for i in 0..<n {
                let next = (i + 1) % n
                let outerCurr = UInt32(i * 2)
                let innerCurr = UInt32(i * 2 + 1)
                let outerNext = UInt32(next * 2)
                let innerNext = UInt32(next * 2 + 1)
                indices.append(contentsOf: [outerCurr, outerNext, innerCurr])
                indices.append(contentsOf: [innerCurr, outerNext, innerNext])
            }

            var descriptor = MeshDescriptor(name: "planeBorder")
            descriptor.positions = MeshBuffers.Positions(positions)
            descriptor.primitives = .triangles(indices)
            return try? MeshResource.generate(from: [descriptor])
        }

        private func removePlaneVisualization(for planeAnchor: ARPlaneAnchor) {
            guard let entry = planeVisualizations.removeValue(forKey: planeAnchor.identifier) else { return }
            entry.anchor.removeFromParent()
        }

        private func clearAllPlaneVisualizations() {
            for (_, entry) in planeVisualizations {
                entry.anchor.removeFromParent()
            }
            planeVisualizations.removeAll()
        }



        // MARK: Tap handling
        @objc func handleTap(_ recognizer: UITapGestureRecognizer) {
            guard let arView else { return }
            let location = recognizer.location(in: arView)

            if boardAnchor == nil {
                placeBoardIfPossible(at: location, in: arView)
            } else {
                handleGameplayTap(at: location, in: arView)
            }
        }

        private func placeBoardIfPossible(at location: CGPoint, in arView: ARView) {
            let results = arView.raycast(
                from: location,
                allowing: .existingPlaneGeometry,
                alignment: .horizontal
            )
            guard let result = results.first ?? arView.raycast(
                from: location,
                allowing: .estimatedPlane,
                alignment: .horizontal
            ).first else { return }
            placeBoard(at: result.worldTransform, in: arView)
        }

        private func handleGameplayTap(at location: CGPoint, in arView: ARView) {
            guard let ray = arView.ray(through: location) else { return }
            scene?.handleTap(rayOrigin: ray.origin, rayDirection: ray.direction)
        }

        // MARK: Board manipulation gestures (drag / rotate / pinch)

        @objc func handlePan(_ recognizer: UIPanGestureRecognizer) {
            guard let arView, let boardManipulator else { return }
            let location = recognizer.location(in: arView)

            switch recognizer.state {
            case .began:
                guard let hit = planeHit(at: location, in: arView, planeY: boardWorldPos.y) else {
                    recognizer.state = .failed
                    return
                }
                panStartHitPoint = hit
                panStartAnchorPosition = boardWorldPos
            case .changed:
                guard let startHit = panStartHitPoint,
                      let startPos = panStartAnchorPosition,
                      let hit = planeHit(at: location, in: arView, planeY: startPos.y) else { return }
                let delta = hit - startHit
                let newPos = SIMD3<Float>(startPos.x + delta.x, startPos.y, startPos.z + delta.z)
                boardWorldPos = newPos
                // Anchor is at identity orientation & no scale, so the world
                // offset from the anchor is a plain local translation.
                boardManipulator.position = newPos - anchorWorldPos
            case .ended, .cancelled, .failed:
                panStartHitPoint = nil
                panStartAnchorPosition = nil
            default:
                break
            }
        }

        @objc func handleRotation(_ recognizer: UIRotationGestureRecognizer) {
            guard let boardManipulator else { return }

            switch recognizer.state {
            case .began:
                rotationStartYaw = boardYaw
            case .changed:
                guard let startYaw = rotationStartYaw else { return }
                // UI rotation is clockwise-positive; invert for 3D Y-axis (counter-clockwise-positive).
                let newYaw = startYaw - Float(recognizer.rotation)
                boardYaw = newYaw
                boardManipulator.orientation = simd_quatf(angle: newYaw, axis: SIMD3<Float>(0, 1, 0))
                scene?.setBoardYaw(newYaw)
            case .ended, .cancelled, .failed:
                rotationStartYaw = nil
            default:
                break
            }
        }

        @objc func handlePinch(_ recognizer: UIPinchGestureRecognizer) {
            guard let boardManipulator else { return }

            switch recognizer.state {
            case .began:
                pinchStartScale = boardScale
            case .changed:
                guard let startScale = pinchStartScale else { return }
                let raw = startScale * Float(recognizer.scale)
                let clamped = min(max(raw, Coordinator.minBoardScale), Coordinator.maxBoardScale)
                boardScale = clamped
                boardManipulator.scale = SIMD3<Float>(repeating: clamped)
            case .ended, .cancelled, .failed:
                pinchStartScale = nil
            default:
                break
            }
        }

        /// Intersect the screen-space touch ray with a fixed horizontal plane
        /// at world-space `planeY`. Using an explicit plane (rather than an
        /// ARKit raycast) keeps the finger anchored to the board's own
        /// height, so drags don't snap to a different detected plane
        /// between `began` and `changed` — which would cause the board to
        /// jump far away when the pan starts.
        private func planeHit(at location: CGPoint, in arView: ARView, planeY: Float) -> SIMD3<Float>? {
            guard let ray = arView.ray(through: location) else { return nil }
            let origin = ray.origin
            let direction = ray.direction
            guard abs(direction.y) > 1e-5 else { return nil }
            let t = (planeY - origin.y) / direction.y
            guard t > 0 else { return nil }
            return origin + direction * t
        }

        // MARK: UIGestureRecognizerDelegate

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            // Allow two-finger pinch and rotation to run together.
            let isTwoFinger: (UIGestureRecognizer) -> Bool = { g in
                g is UIPinchGestureRecognizer || g is UIRotationGestureRecognizer
            }
            return isTwoFinger(gestureRecognizer) && isTwoFinger(otherGestureRecognizer)
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            // Manipulation gestures only make sense once the board is placed.
            if gestureRecognizer is UIPanGestureRecognizer
                || gestureRecognizer is UIPinchGestureRecognizer
                || gestureRecognizer is UIRotationGestureRecognizer {
                return boardAnchor != nil
            }
            return true
        }

        private func placeBoard(at transform: simd_float4x4, in arView: ARView) {
            boardAnchor?.removeFromParent()
            clearAllPlaneVisualizations()

            // The board has a fixed anchor now — stop ARKit from continuing
            // to scan the camera feed for new planes. `options: []` keeps
            // world tracking and the just-created anchor intact.
            arView.session.run(
                makeARWorldTrackingConfiguration(planeDetectionEnabled: false),
                options: []
            )

            // Anchor stays fixed at the raycast hit and is never rotated,
            // scaled, or translated. All user-driven transforms go on the
            // manipulator child so its .position/.orientation/.scale are
            // unambiguously local to the anchor's coordinate space.
            let anchor = AnchorEntity(world: transform)
            let manipulator = Entity()
            anchor.addChild(manipulator)

            let boardWorldPosition = simd_make_float3(transform.columns.3)
            self.anchorWorldPos = boardWorldPosition
            self.boardWorldPos = boardWorldPosition

            // Orient the manipulator so +Z faces the camera, matching the
            // 2D board perspective.
            if let cameraTransform = arView.session.currentFrame?.camera.transform {
                let cameraPosition = simd_make_float3(cameraTransform.columns.3)
                let direction = cameraPosition - boardWorldPosition
                let yaw = atan2(direction.x, direction.z)
                manipulator.orientation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
                self.boardYaw = yaw
            } else {
                self.boardYaw = 0
            }
            self.boardScale = 1
            manipulator.scale = SIMD3<Float>(repeating: 1)

            let scene = ARChessBoardScene(
                puzzle: puzzle,
                boardTheme: boardTheme,
                pieceSet: pieceSet,
                initial2DMode: is2DMode,
                onWrongMove: onWrongMove,
                onPromotionRequired: onPromotionRequired,
                onPromotionResolved: onPromotionResolved,
                onMoveResult: onMoveResult,
                onSolveStateChanged: onSolveStateChanged
            )
            manipulator.addChild(scene.root)
            arView.scene.addAnchor(anchor)
            boardAnchor = anchor
            boardManipulator = manipulator
            self.scene = scene
            scene.setInitialBoardYaw(self.boardYaw)
            scene.setLightingEnabled(lightingEnabled)

            Task { @MainActor in
                if !self.boardPlaced { self.boardPlaced = true }
                try? await Task.sleep(nanoseconds: 800_000_000)
                self.scene?.playOpponentFirstMove()

                // Warm the template cache for any piece variants that
                // weren't in the initial position. Runs after placement
                // so it can't stall the "Tap to place" tap.
                try? await Task.sleep(nanoseconds: 300_000_000)
                await ChessPieceEntityFactory.preloadAll()
                await Chess2DPieceEntityFactory.preloadAll(pieceSet: self.pieceSet)
            }
        }

        // MARK: - Bridged actions
        func resetScene() {
            scene?.reset()
        }

        func resumePlaying() {
            scene?.resumePlaying()
        }

        func loadPuzzle(_ puzzle: Puzzle) {
            self.puzzle = puzzle
            scene?.loadPuzzle(puzzle)
        }

        func showHint() {
            scene?.showHint()
        }

        func clearHint() {
            scene?.clearHint()
        }

        func setLightingEnabled(_ enabled: Bool) {
            lightingEnabled = enabled
            scene?.setLightingEnabled(enabled)
        }

        func set2DMode(_ enabled: Bool) {
            is2DMode = enabled
            scene?.set2DMode(enabled)
        }

        func setPieceSet(_ set: DS.PieceSet) {
            pieceSet = set
            scene?.setPieceSet(set)
        }
    }
}

// MARK: - AR Chess Board Scene

/// Owns the 3D representation of the puzzle position and the interactive
/// puzzle-solving state. Handles piece selection, legal-move highlighting,
/// move animation, promotion, sounds and haptics.
@MainActor
private final class ARChessBoardScene {
    let root = Entity()
    private let boardContainer = Entity()
    private var puzzle: Puzzle

    // Chess state
    private var board: Board
    private var solutionIndex: Int = 0
    private var opponentMoved: Bool = false
    private var solveState: PuzzleARView.SolveState = .playing
    private var awaitingPromotion: Bool = false

    // Board visuals
    private var pieces: [Square: Entity] = [:]
    private var pieceInfo: [Square: (kind: Piece.Kind, color: Piece.Color)] = [:]
    private var squareEntities: [Square: ModelEntity] = [:]
    private var legalMoveIndicators: [Entity] = []

    // Highlight state
    private var selectedSquare: Square?
    private var legalDestinations: [Square] = []
    private var lastMoveFrom: Square?
    private var lastMoveTo: Square?
    private var hintSquare: Square?
    private var hintPulseTask: Task<Void, Never>?
    private var checkGlowEntity: Entity?
    private var checkGlowSquare: Square?

    // 3D promotion picker state
    private var promotionPickerFrom: Square?
    private var promotionPickerTo: Square?
    private var promotionPickerEntities: [Entity] = []
    private var promotionPickerLocalPositions: [SIMD3<Float>] = []
    private var promotionPickerKindsOrdered: [Piece.Kind] = []
    private var promotionPickerLocalY: Float = 0
    private static let promotionPickerKinds: [Piece.Kind] = [.queen, .knight, .rook, .bishop]

    // Callbacks
    private let onWrongMove: () -> Void
    private let onPromotionRequired: (Square, Square) -> Void
    private let onPromotionResolved: () -> Void
    private let onMoveResult: (Bool) -> Void
    private let onSolveStateChanged: (PuzzleARView.SolveState) -> Void

    // Lighting
    private var keyLight: DirectionalLight?
    private var fillLight: PointLight?
    // Manipulator yaw at placement time. The key light's world direction is
    // anchored to this frame so the shadow always falls in the same direction
    // relative to how the user first saw the board.
    private var initialBoardYaw: Float = 0
    // Current yaw of the board manipulator (as tracked by the coordinator).
    // Used together with `initialBoardYaw` to counter-rotate the key light so
    // the shadow direction stays fixed while the user rotates the board.
    private var boardYaw: Float = 0

    // Geometry
    static let boardSize: Float   = 0.30
    static let squareSize: Float  = boardSize / 8
    static let boardHeight: Float = 0.018
    static let pieceBaseY: Float  = boardHeight + 0.002
    private static let borderPadding: Float = 0.030

    // Palette
    private let lightSquareColor: UIColor
    private let darkSquareColor: UIColor
    private static let lightSelectedColor = UIColor(red: 0.965, green: 0.965, blue: 0.412, alpha: 1.0)
    private static let darkSelectedColor  = UIColor(red: 0.733, green: 0.800, blue: 0.267, alpha: 1.0)
    private static let lightLastMoveColor = UIColor(red: 0.804, green: 0.820, blue: 0.431, alpha: 1.0)
    private static let darkLastMoveColor  = UIColor(red: 0.667, green: 0.667, blue: 0.267, alpha: 1.0)
    private static let lightHintColor     = UIColor(red: 0.98,  green: 0.82,  blue: 0.36,  alpha: 1.0)
    private static let darkHintColor      = UIColor(red: 0.78,  green: 0.60,  blue: 0.20,  alpha: 1.0)
    private static let indicatorColor     = UIColor(red: 0.87,  green: 0.72,  blue: 0.30,  alpha: 0.9)

    // Whether pieces render as flat 2D image planes (true) or 3D USDZ
    // models (false). Toggled at runtime via `set2DMode(_:)`, which animates
    // the swap in place; when a new scene is created (e.g. loading a new
    // puzzle), the current mode is passed in via `initial2DMode` so the
    // scene starts in the correct representation.
    private var is2DMode: Bool = false

    // Active piece set for 2D rendering. Updates trigger a material refresh
    // so pieces reflect the new set without needing to leave AR.
    private var pieceSet: DS.PieceSet

    init(puzzle: Puzzle,
         boardTheme: DS.BoardTheme,
         pieceSet: DS.PieceSet,
         initial2DMode: Bool,
         onWrongMove: @escaping () -> Void,
         onPromotionRequired: @escaping (Square, Square) -> Void,
         onPromotionResolved: @escaping () -> Void,
         onMoveResult: @escaping (Bool) -> Void,
         onSolveStateChanged: @escaping (PuzzleARView.SolveState) -> Void) {
        self.puzzle = puzzle
        self.lightSquareColor = UIColor(boardTheme.lightSquare)
        self.darkSquareColor = UIColor(boardTheme.darkSquare)
        self.pieceSet = pieceSet
        self.is2DMode = initial2DMode
        self.onWrongMove = onWrongMove
        self.onPromotionRequired = onPromotionRequired
        self.onPromotionResolved = onPromotionResolved
        self.onMoveResult = onMoveResult
        self.onSolveStateChanged = onSolveStateChanged
        if let position = Position(fen: puzzle.fen) {
            self.board = Board(position: position)
        } else {
            self.board = Board()
        }

        root.addChild(boardContainer)

        buildBase()
        buildSquares()
        buildCoordinateLabels()
        buildInitialPieces()

        if !puzzle.playerIsWhite {
            boardContainer.orientation = simd_quatf(angle: .pi, axis: SIMD3<Float>(0, 1, 0))
        }
    }

    // Base orientation of the key light expressed in the initial-placement
    // frame (i.e., where the manipulator's +Z faces the camera). The elevation
    // is moderate so the shadow reaches sideways for a decent length, and the
    // azimuth places the light on the user's initial right so shadows fall to
    // their initial left rather than being hidden behind the pieces.
    private static let keyLightBaseOrientation: simd_quatf = {
        let elevation = simd_quatf(angle: -.pi / 3, axis: SIMD3<Float>(1, 0, 0))
        let azimuth   = simd_quatf(angle:  .pi / 2, axis: SIMD3<Float>(0, 1, 0))
        return azimuth * elevation
    }()

    // The key light lives inside `root`, which is a child of the user-rotated
    // manipulator entity. We want the light's world orientation to equal
    //   quat(initialBoardYaw, Y) * base
    // regardless of the manipulator's current yaw, so we compose a local
    // compensation that cancels the delta between initial and current yaw.
    private func computeKeyLightOrientation() -> simd_quatf {
        let deltaYaw = initialBoardYaw - boardYaw
        let compensation = simd_quatf(angle: deltaYaw, axis: SIMD3<Float>(0, 1, 0))
        return compensation * Self.keyLightBaseOrientation
    }

    // Called once by the coordinator after the board is placed, capturing the
    // manipulator's initial camera-facing yaw so the shadow direction stays
    // anchored to that view even as the user rotates the board later.
    func setInitialBoardYaw(_ yaw: Float) {
        initialBoardYaw = yaw
        boardYaw = yaw
        keyLight?.orientation = computeKeyLightOrientation()
    }

    // Called by the coordinator whenever the manipulator's yaw changes during
    // a rotate gesture so the key light can maintain its world-space direction.
    func setBoardYaw(_ yaw: Float) {
        boardYaw = yaw
        keyLight?.orientation = computeKeyLightOrientation()
    }

    /// Switches between 3D USDZ pieces and flat 2D image planes at
    /// runtime. Existing pieces are shrunk into the board and replaced
    /// with the new representation, which then blooms back to full size.
    /// The board layout, highlights and puzzle state are untouched — only
    /// the piece visuals change.
    func set2DMode(_ enabled: Bool) {
        guard is2DMode != enabled else { return }
        is2DMode = enabled

        // A promotion picker floating above the board would be left
        // dangling by the swap; dismiss it cleanly.
        if awaitingPromotion {
            clearPromotionPicker()
            awaitingPromotion = false
            onPromotionResolved()
        }

        let outgoing = pieces
        let infos = pieceInfo
        pieces.removeAll()
        pieceInfo.removeAll()
        clearLegalMoveIndicators()

        let shrinkDuration: TimeInterval = 0.28
        let bloomDuration:  TimeInterval = 0.40

        for entity in outgoing.values {
            var target = entity.transform
            target.scale = SIMD3<Float>(repeating: 0.01)
            entity.move(
                to: target,
                relativeTo: boardContainer,
                duration: shrinkDuration,
                timingFunction: .easeIn
            )
        }

        Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(shrinkDuration * 1_000_000_000))
            for entity in outgoing.values { entity.removeFromParent() }

            for (square, info) in infos {
                let pieceEntity = makePieceContainer(kind: info.kind, color: info.color)
                pieceEntity.position = Self.squarePosition(
                    file: square.fileIndex,
                    rank: square.rankIndex,
                    y: Self.pieceBaseY
                )
                pieceEntity.scale = SIMD3<Float>(repeating: 0.01)
                boardContainer.addChild(pieceEntity)

                var target = pieceEntity.transform
                target.scale = SIMD3<Float>(repeating: 1.0)
                pieceEntity.move(
                    to: target,
                    relativeTo: boardContainer,
                    duration: bloomDuration,
                    timingFunction: .easeOut
                )

                pieces[square] = pieceEntity
                pieceInfo[square] = info
            }

            updateCheckGlow()
        }
    }

    // Adds/removes explicit virtual lights so the board stays clearly visible
    // even when the room is dim and ARKit's real-world light estimate is low.
    // When disabled, only ARKit's automatic environment lighting is used,
    // which matches the real-world illumination more faithfully.
    func setLightingEnabled(_ enabled: Bool) {
        if enabled {
            guard keyLight == nil else { return }

            let key = DirectionalLight()
            key.light.color = .white
            key.light.intensity = 2200
            key.light.isRealWorldProxy = false
            // Cast shadows from pieces onto the board so the scene reads
            // as physically grounded once the virtual key light kicks in.
            key.shadow = DirectionalLightComponent.Shadow(
                maximumDistance: 3.0,
                depthBias: 5.0
            )
            key.orientation = computeKeyLightOrientation()
            root.addChild(key)
            keyLight = key

            let fill = PointLight()
            fill.light.color = UIColor(red: 1.0, green: 0.98, blue: 0.94, alpha: 1.0)
            fill.light.intensity = 3000
            fill.light.attenuationRadius = 1.5
            fill.position = SIMD3<Float>(0, 0.5, 0)
            root.addChild(fill)
            fillLight = fill
        } else {
            keyLight?.removeFromParent()
            keyLight = nil
            fillLight?.removeFromParent()
            fillLight = nil
        }
    }

    // MARK: - Static geometry

    private func buildBase() {
        let baseColor = UIColor(red: 0.08, green: 0.06, blue: 0.05, alpha: 1.0)
        let material = SimpleMaterial(color: baseColor, roughness: 0.6, isMetallic: false)
        let mesh = MeshResource.generateBox(
            size: SIMD3<Float>(Self.boardSize + Self.borderPadding, Self.boardHeight, Self.boardSize + Self.borderPadding)
        )
        let base = ModelEntity(mesh: mesh, materials: [material])
        base.position = SIMD3<Float>(0, Self.boardHeight / 2, 0)
        base.components.set(GroundingShadowComponent(castsShadow: true))
        boardContainer.addChild(base)
    }

    private func buildSquares() {
        let squareThickness: Float = 0.001
        let squareMesh = MeshResource.generateBox(
            size: SIMD3<Float>(Self.squareSize * 0.98, squareThickness, Self.squareSize * 0.98)
        )

        for rank in 0..<8 {
            for file in 0..<8 {
                let isLight = (rank + file).isMultiple(of: 2)
                let color = isLight ? lightSquareColor : darkSquareColor
                let material = SimpleMaterial(color: color, roughness: 0.5, isMetallic: false)
                let square = ModelEntity(mesh: squareMesh, materials: [material])
                square.position = Self.squarePosition(
                    file: file,
                    rank: rank,
                    y: Self.boardHeight + squareThickness / 2
                )
                boardContainer.addChild(square)
                squareEntities[Square.from(fileIndex: file, rankIndex: rank)] = square
            }
        }
    }

    // MARK: - Coordinate labels (a–h, 1–8)
    private func buildCoordinateLabels() {
        let files = ["a", "b", "c", "d", "e", "f", "g", "h"]
        let halfBoard    = Self.boardSize / 2
        let labelInset:  Float   = 0.008
        let labelY:      Float   = Self.boardHeight + 0.0006
        let fontSize:    CGFloat = 0.009

        for (i, letter) in files.enumerated() {
            let x = (Float(i) - 3.5) * Self.squareSize
            addFlatLabel(
                text: letter,
                position: SIMD3<Float>(x, labelY, halfBoard + labelInset),
                yaw: 0,
                fontSize: fontSize
            )
            addFlatLabel(
                text: letter,
                position: SIMD3<Float>(x, labelY, -halfBoard - labelInset),
                yaw: .pi,
                fontSize: fontSize
            )
        }

        for rank in 0..<8 {
            let z = (3.5 - Float(rank)) * Self.squareSize
            let letter = "\(rank + 1)"
            addFlatLabel(
                text: letter,
                position: SIMD3<Float>(-halfBoard - labelInset, labelY, z),
                yaw: 0,
                fontSize: fontSize
            )
            addFlatLabel(
                text: letter,
                position: SIMD3<Float>(halfBoard + labelInset, labelY, z),
                yaw: .pi,
                fontSize: fontSize
            )
        }
    }

    private func addFlatLabel(text: String, position: SIMD3<Float>, yaw: Float, fontSize: CGFloat) {
        let mesh = MeshResource.generateText(
            text,
            extrusionDepth: 0.0002,
            font: .systemFont(ofSize: fontSize, weight: .bold),
            containerFrame: .zero,
            alignment: .center,
            lineBreakMode: .byTruncatingTail
        )
        let material = SimpleMaterial(
            color: UIColor(red: 0.94, green: 0.86, blue: 0.62, alpha: 1.0),
            roughness: 0.5,
            isMetallic: false
        )
        let textEntity = ModelEntity(mesh: mesh, materials: [material])
        textEntity.position = -mesh.bounds.center

        let container = Entity()
        container.addChild(textEntity)
        let layFlat = simd_quatf(angle: -.pi / 2, axis: SIMD3<Float>(1, 0, 0))
        let yawRot  = simd_quatf(angle: yaw,      axis: SIMD3<Float>(0, 1, 0))
        container.orientation = yawRot * layFlat
        container.position = position

        boardContainer.addChild(container)
    }

    // MARK: - Initial pieces
    private func buildInitialPieces() {
        guard let position = Position(fen: puzzle.fen) else { return }

        for piece in position.pieces {
            let pieceEntity = makePieceContainer(kind: piece.kind, color: piece.color)

            pieceEntity.position = Self.squarePosition(
                file: piece.square.fileIndex,
                rank: piece.square.rankIndex,
                y: Self.pieceBaseY
            )

            boardContainer.addChild(pieceEntity)

            pieces[piece.square] = pieceEntity
            pieceInfo[piece.square] = (piece.kind, piece.color)
        }

        updateCheckGlow()
    }

    /// Builds a piece container Entity holding the raw rendered piece
    /// (either a 3D USDZ model or a flat 2D image plane, depending on the
    /// current mode). The container's position is where the piece appears
    /// on the board; the child holds the orientation appropriate to the
    /// current representation.
    private func makePieceContainer(kind: Piece.Kind, color: Piece.Color) -> Entity {
        let rawEntity: Entity
        if is2DMode {
            rawEntity = Chess2DPieceEntityFactory.loadPiece(kind: kind, color: color, pieceSet: pieceSet)
            rawEntity.orientation = Self.pieceOrientation2D(playerIsWhite: puzzle.playerIsWhite)
            // Lift the flat plane clearly above the legal-move indicator
            // Y (boardHeight + 0.0015). A sub-millimeter gap z-fights with
            // the ring on capture squares and the piece flickers; ~2 mm of
            // separation is imperceptible at the board's scale but wide
            // enough for the depth buffer to always resolve piece-on-top.
            rawEntity.position.y = Self.piece2DLift
        } else {
            rawEntity = ChessPieceEntityFactory.loadPiece(kind: kind, color: color)
            rawEntity.orientation = Self.pieceOrientation(kind: kind, color: color)
        }
        let container = Entity()
        container.addChild(rawEntity)
        return container
    }

    private static let piece2DLift: Float = 0.002

    /// Reapplies the material of every 2D piece, e.g. after the active
    /// piece set changes. No-op in 3D mode, where USDZ materials are
    /// untouched by this.
    private func refresh2DPieceMaterials() {
        guard is2DMode else { return }
        for (square, container) in pieces {
            guard let info = pieceInfo[square],
                  let modelEntity = container.children.first as? ModelEntity,
                  var modelComponent = modelEntity.model else { continue }
            modelComponent.materials = [
                Chess2DPieceEntityFactory.makeMaterial(
                    kind: info.kind,
                    color: info.color,
                    pieceSet: pieceSet
                )
            ]
            modelEntity.model = modelComponent
        }
    }

    // Applies a new piece set and rebuilds 2D piece materials so their
    // artwork switches immediately when the user changes the setting.
    func setPieceSet(_ newSet: DS.PieceSet) {
        guard newSet != pieceSet else { return }
        pieceSet = newSet
        refresh2DPieceMaterials()
    }

    // MARK: - Public interface

    func playOpponentFirstMove(duration: TimeInterval = 0.55) {
        guard let (from, to, promotion) = Self.parseUCI(puzzle.opponentFirstMove) else { return }
        applyMove(from: from, to: to, promotion: promotion, duration: duration)
        setLastMove(from: from, to: to)
        opponentMoved = true
    }

    func handleTap(rayOrigin: SIMD3<Float>, rayDirection: SIMD3<Float>) {
        guard opponentMoved else { return }

        // Any board interaction auto-dismisses the "Incorrect Move" banner —
        // the wrong move was never applied, so the player can immediately
        // resume solving from the same position.
        if solveState == .failed {
            solveState = .playing
            onSolveStateChanged(.playing)
        }

        guard solveState == .playing else { return }

        if awaitingPromotion {
            handlePromotionTap(rayOrigin: rayOrigin, rayDirection: rayDirection)
            return
        }

        // Test the ray against each piece's central vertical axis — taps
        // anywhere on the piece body (base, middle, top) resolve to that
        // piece's square rather than projecting through the top of the
        // piece onto the board plane behind it.
        let pieceHitSquare = pieceSquareUnderRay(
            rayOrigin: rayOrigin,
            rayDirection: rayDirection
        )

        // Fallback: intersect the ray with the board's top surface for
        // taps on empty squares (move targets, cancel taps, etc.).
        let planeHitSquare: Square?
        if let local = intersectRayInLocal(
            rayOrigin: rayOrigin,
            rayDirection: rayDirection,
            atLocalY: Self.boardHeight + 0.001
        ) {
            planeHitSquare = squareAtLocalPoint(local)
        } else {
            planeHitSquare = nil
        }

        // Prefer the plane hit when it lands on a legal destination — this
        // preserves the ability to tap empty highlighted squares (moves,
        // castling) even when the tap is visually near another piece.
        let tapped: Square
        if selectedSquare != nil,
           let plane = planeHitSquare,
           legalDestinations.contains(plane) {
            tapped = plane
        } else if let piece = pieceHitSquare {
            tapped = piece
        } else if let plane = planeHitSquare {
            tapped = plane
        } else {
            return
        }

        if let sel = selectedSquare {
            if tapped == sel {
                clearSelection()
            } else if legalDestinations.contains(tapped) {
                tryMove(from: sel, to: tapped)
            } else if let piece = board.position.piece(at: tapped), isPlayerPiece(piece) {
                SoundManager.shared.playSelection()
                select(square: tapped)
            } else {
                clearSelection()
            }
        } else if let piece = board.position.piece(at: tapped), isPlayerPiece(piece) {
            SoundManager.shared.playSelection()
            select(square: tapped)
        }
    }

    /// Find the front-most piece whose central vertical axis passes within
    /// its silhouette radius of the tap ray. Mirrors the promotion-picker
    /// tap logic so taps on the top or side of a tall piece register on
    /// the piece itself rather than projecting through it.
    private func pieceSquareUnderRay(rayOrigin: SIMD3<Float>,
                                     rayDirection: SIMD3<Float>) -> Square? {
        // In 2D mode pieces are flat planes with no vertical extent, so
        // fall back to the board-plane hit test in the caller.
        if is2DMode { return nil }

        let localOrigin    = boardContainer.convert(position: rayOrigin, from: nil)
        let localDirection = boardContainer.convert(direction: rayDirection, from: nil)

        let pieceHeight: Float = Self.squareSize
        let pieceBase = Self.pieceBaseY
        let pieceTop  = pieceBase + pieceHeight
        let yTolerance: Float = pieceHeight * 0.25
        // Slightly under half a square so adjacent squares' hit regions
        // don't overlap while still forgiving off-center taps.
        let hitRadius: Float = Self.squareSize * 0.45

        let horizMagSq = localDirection.x * localDirection.x
                       + localDirection.z * localDirection.z
        let horizMag   = sqrt(horizMagSq)

        var bestSquare: Square? = nil
        var bestS: Float = .infinity

        for (square, _) in pieces {
            let pos = Self.squarePosition(
                file: square.fileIndex,
                rank: square.rankIndex,
                y: pieceBase
            )
            let dx = pos.x - localOrigin.x
            let dz = pos.z - localOrigin.z

            let perpDist: Float
            let closestY: Float
            let s: Float

            if horizMag > 1e-5 {
                let cross = localDirection.x * dz - localDirection.z * dx
                perpDist = abs(cross) / horizMag
                s = (dx * localDirection.x + dz * localDirection.z) / horizMagSq
                closestY = localOrigin.y + s * localDirection.y
            } else {
                perpDist = sqrt(dx * dx + dz * dz)
                closestY = localOrigin.y
                s = abs(localDirection.y) > 1e-5
                    ? (pieceBase - localOrigin.y) / localDirection.y
                    : 0
            }

            guard perpDist <= hitRadius else { continue }
            guard closestY >= pieceBase - yTolerance,
                  closestY <= pieceTop  + yTolerance else { continue }
            guard s > 0 else { continue }

            // Front-most piece (smallest ray parameter) wins so occluding
            // pieces don't get shadowed by pieces behind them.
            if s < bestS {
                bestS = s
                bestSquare = square
            }
        }

        return bestSquare
    }

    private func handlePromotionTap(rayOrigin: SIMD3<Float>, rayDirection: SIMD3<Float>) {
        guard let from = promotionPickerFrom, let to = promotionPickerTo else { return }

        // Convert ray into boardContainer local space.
        let localOrigin    = boardContainer.convert(position: rayOrigin, from: nil)
        let localDirection = boardContainer.convert(direction: rayDirection, from: nil)

        // Approximate model height so we can bound the vertical extent of the
        // ray/piece test — pieces are scaled to ~1 squareSize tall.
        let pieceHeight: Float = Self.squareSize
        let pickerBase = promotionPickerLocalY
        let pickerTop  = promotionPickerLocalY + pieceHeight
        let yTolerance: Float = pieceHeight * 0.75

        // Squared magnitude of the ray direction's horizontal component.
        let horizMagSq = localDirection.x * localDirection.x
                       + localDirection.z * localDirection.z
        let horizMag   = sqrt(horizMagSq)

        // For each picker piece, compute the perpendicular distance from the
        // tap ray to that piece's central vertical axis. This is robust to
        // parallax — taps anywhere on the piece body (base, middle, top)
        // register as long as the ray passes near the piece's central line.
        var bestIdx: Int? = nil
        var bestDist: Float = .infinity

        for (i, pos) in promotionPickerLocalPositions.enumerated() {
            let dx = pos.x - localOrigin.x
            let dz = pos.z - localOrigin.z

            let perpDist: Float
            let closestY: Float

            if horizMag > 1e-5 {
                // 2D cross product gives the signed perpendicular distance
                // between the ray and the vertical line in the XZ plane.
                let cross = localDirection.x * dz - localDirection.z * dx
                perpDist = abs(cross) / horizMag
                // Ray parameter where the closest approach on the line
                // happens, used to check the closest point is within the
                // piece's vertical extent.
                let s = (dx * localDirection.x + dz * localDirection.z) / horizMagSq
                closestY = localOrigin.y + s * localDirection.y
            } else {
                // Ray is almost vertical — distance collapses to horizontal.
                perpDist = sqrt(dx * dx + dz * dz)
                closestY = localOrigin.y
            }

            // Reject taps that don't approach the piece's vertical span.
            guard closestY >= pickerBase - yTolerance,
                  closestY <= pickerTop  + yTolerance else { continue }

            if perpDist < bestDist { bestDist = perpDist; bestIdx = i }
        }

        // The piece models are ~0.4 · squareSize wide; use half a square
        // for comfortable tapping without overlapping adjacent pieces
        // (which are spaced 1 squareSize apart).
        let hitRadius: Float = Self.squareSize * 0.5

        if let idx = bestIdx, bestDist <= hitRadius {
            let kind = promotionPickerKindsOrdered[idx]
            SoundManager.shared.playSelection()
            awaitingPromotion = false
            onPromotionResolved()
            hidePromotionPickerAnimated { [weak self] in
                self?.performPlayerMove(from: from, to: to, promotion: kind)
            }
        } else {
            // Tap outside picker cancels the promotion.
            awaitingPromotion = false
            onPromotionResolved()
            hidePromotionPickerAnimated { }
        }
    }

    /// Swap the current puzzle for a new one with a premium fade / bloom
    /// transition. The AR anchor stays put — only the pieces animate out
    /// and in, then the opponent's first move is played automatically.
    func loadPuzzle(_ newPuzzle: Puzzle) {
        // Cancel any in-flight promotion picker.
        if awaitingPromotion {
            clearPromotionPicker()
            onPromotionResolved()
        }

        let fadeOutDuration: TimeInterval = 0.35
        let bloomInDuration: TimeInterval = 0.45

        // Capture the outgoing pieces and animate them shrinking into the board.
        let outgoing = Array(pieces.values)
        for entity in outgoing {
            var target = entity.transform
            target.scale = SIMD3<Float>(repeating: 0.01)
            entity.move(
                to: target,
                relativeTo: boardContainer,
                duration: fadeOutDuration,
                timingFunction: .easeIn
            )
        }
        clearLegalMoveIndicators()

        // Detach state from the outgoing entities immediately so no incoming
        // taps can interact with them while they animate away.
        pieces.removeAll()
        pieceInfo.removeAll()

        Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(fadeOutDuration * 1_000_000_000))

            for entity in outgoing { entity.removeFromParent() }

            // Reset highlighted squares back to their base colors.
            let oldSelected = selectedSquare
            let oldLastFrom = lastMoveFrom
            let oldLastTo   = lastMoveTo
            let oldHint     = hintSquare
            selectedSquare = nil
            legalDestinations = []
            lastMoveFrom = nil
            lastMoveTo = nil
            hintSquare = nil
            if let s = oldSelected { updateSquareColor(s) }
            if let s = oldLastFrom { updateSquareColor(s) }
            if let s = oldLastTo   { updateSquareColor(s) }
            if let s = oldHint     { updateSquareColor(s) }

            // Swap in the new puzzle.
            self.puzzle = newPuzzle
            if let position = Position(fen: newPuzzle.fen) {
                self.board = Board(position: position)
            } else {
                self.board = Board()
            }
            self.solutionIndex = 0
            self.opponentMoved = false
            self.awaitingPromotion = false
            self.solveState = .playing

            // Re-orient the board container to match the new player color.
            let yaw: Float = newPuzzle.playerIsWhite ? 0 : .pi
            boardContainer.orientation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))

            self.onSolveStateChanged(.playing)

            // Bloom in the new pieces.
            self.buildInitialPiecesAnimated(duration: bloomInDuration)

            // Give the bloom a moment to settle, then play the opponent's move.
            try? await Task.sleep(nanoseconds: UInt64((bloomInDuration + 0.35) * 1_000_000_000))
            self.playOpponentFirstMove()
        }
    }

    private func buildInitialPiecesAnimated(duration: TimeInterval) {
        guard let position = Position(fen: puzzle.fen) else { return }

        for piece in position.pieces {
            let pieceEntity = makePieceContainer(kind: piece.kind, color: piece.color)

            let finalPos = Self.squarePosition(
                file: piece.square.fileIndex,
                rank: piece.square.rankIndex,
                y: Self.pieceBaseY
            )
            pieceEntity.position = finalPos
            pieceEntity.scale = SIMD3<Float>(repeating: 0.01)
            boardContainer.addChild(pieceEntity)

            var target = pieceEntity.transform
            target.scale = SIMD3<Float>(repeating: 1.0)
            pieceEntity.move(
                to: target,
                relativeTo: boardContainer,
                duration: duration,
                timingFunction: .easeOut
            )

            pieces[piece.square] = pieceEntity
            pieceInfo[piece.square] = (piece.kind, piece.color)
        }

        updateCheckGlow()
    }

    /// Clears the `.failed` state and returns the scene to `.playing`
    /// without resetting the board. The incorrect move was never applied,
    /// so the player can continue solving from the current position.
    func resumePlaying() {
        guard solveState == .failed else { return }
        solveState = .playing
        onSolveStateChanged(.playing)
    }

    func reset() {
        // Dismiss any in-flight promotion picker
        if awaitingPromotion {
            clearPromotionPicker()
            onPromotionResolved()
        }

        // Clear pieces & indicators
        for entity in pieces.values { entity.removeFromParent() }
        pieces.removeAll()
        pieceInfo.removeAll()
        clearLegalMoveIndicators()

        // Reset highlighted squares back to base colors
        let oldSelected = selectedSquare
        let oldLastFrom = lastMoveFrom
        let oldLastTo   = lastMoveTo
        let oldHint     = hintSquare
        selectedSquare = nil
        legalDestinations = []
        lastMoveFrom = nil
        lastMoveTo = nil
        hintSquare = nil
        if let s = oldSelected { updateSquareColor(s) }
        if let s = oldLastFrom { updateSquareColor(s) }
        if let s = oldLastTo   { updateSquareColor(s) }
        if let s = oldHint     { updateSquareColor(s) }

        // Reset chess state
        if let position = Position(fen: puzzle.fen) {
            board = Board(position: position)
        } else {
            board = Board()
        }
        solutionIndex = 0
        opponentMoved = false
        awaitingPromotion = false
        solveState = .playing
        onSolveStateChanged(.playing)

        // Rebuild pieces from the puzzle FEN
        buildInitialPieces()

        // Replay opponent first move after a short delay
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 800_000_000)
            self.playOpponentFirstMove()
        }
    }

    // MARK: - Selection

    private func select(square: Square) {
        clearLegalMoveIndicators()
        let oldSelected = selectedSquare
        selectedSquare = square
        legalDestinations = board.legalMoves(forPieceAt: square)
        if let s = oldSelected { updateSquareColor(s) }
        updateSquareColor(square)
        showLegalMoveIndicators()
    }

    private func clearSelection() {
        clearLegalMoveIndicators()
        let old = selectedSquare
        selectedSquare = nil
        legalDestinations = []
        if let s = old { updateSquareColor(s) }
    }

    // MARK: - Move logic

    private func tryMove(from: Square, to: Square) {
        if isPromotionMove(from: from, to: to)
            && board.legalMoves(forPieceAt: from).contains(to) {
            awaitingPromotion = true
            clearSelection()
            showPromotionPicker(from: from, to: to)
            onPromotionRequired(from, to)
            return
        }
        clearSelection()
        performPlayerMove(from: from, to: to, promotion: nil)
    }

    private func performPlayerMove(from: Square, to: Square, promotion: Piece.Kind?) {
        guard solutionIndex < puzzle.playerMoves.count else { return }
        let expected = puzzle.playerMoves[solutionIndex]
        guard let (expFrom, expTo, expPromotion) = Self.parseUCI(expected) else { return }

        let matchesExpected = (from == expFrom && to == expTo && promotion == expPromotion)
        let isAlternateMate = !matchesExpected
            && solutionIndex == puzzle.playerMoves.count - 1
            && puzzle.themes.contains("mate")
            && moveDeliversCheckmate(from: from, to: to, promotion: promotion)

        if matchesExpected || isAlternateMate {
            applyMove(from: from, to: to, promotion: promotion, duration: 0.35)
            setLastMove(from: from, to: to)
            solutionIndex += 1
            onMoveResult(true)

            if solutionIndex >= puzzle.playerMoves.count {
                // Puzzle complete. Defer the solved-state transition until the
                // winning piece's slide animation (duration above) has
                // finished — firing it immediately made the SwiftUI result
                // banner's spring transition compete with RealityKit's
                // per-frame animation update on the main thread, which made
                // the final move's slide read as laggy.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    SoundManager.shared.playSuccess()
                    self.solveState = .solved
                    self.onSolveStateChanged(.solved)
                }
            } else {
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 550_000_000)
                    self.playOpponentResponse()
                }
            }
        } else {
            SoundManager.shared.playFailure()
            onWrongMove()
            onMoveResult(false)
            solveState = .failed
            onSolveStateChanged(.failed)
        }
    }

    private func moveDeliversCheckmate(from: Square, to: Square, promotion: Piece.Kind? = nil) -> Bool {
        var scratch = board
        guard let move = scratch.move(pieceAt: from, to: to) else { return false }
        if let promotion, case .promotion = scratch.state {
            scratch.completePromotion(of: move, to: promotion)
        }
        if case .checkmate = scratch.state { return true }
        return false
    }

    private func playOpponentResponse() {
        guard solutionIndex < puzzle.playerMoves.count else { return }
        let uci = puzzle.playerMoves[solutionIndex]
        guard let (from, to, promotion) = Self.parseUCI(uci) else { return }
        applyMove(from: from, to: to, promotion: promotion, duration: 0.55)
        setLastMove(from: from, to: to)
        solutionIndex += 1
    }

    // MARK: - Apply move (chess state + entity animation + sound)

    private func applyMove(from: Square, to: Square, promotion: Piece.Kind?, duration: TimeInterval) {
        let mover = board.position.piece(at: from)

        let capturedByLanding = board.position.piece(at: to) != nil
        let isEnPassant = (mover?.kind == .pawn)
            && (from.fileIndex != to.fileIndex)
            && !capturedByLanding
        let isCapture = capturedByLanding || isEnPassant
        let isCastle = (mover?.kind == .king) && abs(from.fileIndex - to.fileIndex) == 2

        SoundManager.shared.playMove(isCapture: isCapture, isCastle: isCastle)

        // Update ChessKit board so subsequent legality queries stay in sync.
        if let move = board.move(pieceAt: from, to: to) {
            if let promotion, case .promotion = board.state {
                board.completePromotion(of: move, to: promotion)
            }
        }

        animateMove(from: from, to: to, promotion: promotion, duration: duration)
        updateCheckGlow()
    }

    // MARK: - Entity animation

    private func animateMove(from: Square, to: Square, promotion: Piece.Kind?, duration: TimeInterval) {
        guard let piece = pieces[from], let info = pieceInfo[from] else { return }

        // Detect en passant BEFORE clearing the destination. A pawn moving
        // diagonally with nothing on the target square is en passant; a
        // pawn moving diagonally onto a piece is a normal capture. Checking
        // this after the destination has been cleared would misidentify
        // every diagonal pawn capture as en passant.
        let isEnPassant = info.kind == .pawn
            && from.fileIndex != to.fileIndex
            && pieces[to] == nil

        // Capture on the destination
        if let captured = pieces[to] {
            captured.removeFromParent()
            pieces[to] = nil
            pieceInfo[to] = nil
        }

        // Castling — slide the rook alongside the king
        if info.kind == .king && abs(from.fileIndex - to.fileIndex) == 2 {
            let rank = from.rankIndex
            let kingSide = to.fileIndex > from.fileIndex
            let rookFrom = Square.from(fileIndex: kingSide ? 7 : 0, rankIndex: rank)
            let rookTo   = Square.from(fileIndex: kingSide ? 5 : 3, rankIndex: rank)
            if let rook = pieces[rookFrom], let rookInfo = pieceInfo[rookFrom] {
                let destPos = Self.squarePosition(
                    file: rookTo.fileIndex,
                    rank: rookTo.rankIndex,
                    y: Self.pieceBaseY
                )
                rook.move(
                    to: Transform(translation: destPos),
                    relativeTo: boardContainer,
                    duration: duration,
                    timingFunction: .easeInOut
                )
                pieces[rookFrom] = nil
                pieceInfo[rookFrom] = nil
                pieces[rookTo] = rook
                pieceInfo[rookTo] = rookInfo
            }
        }

        // En passant — remove the pawn on the same rank as the mover, file of destination
        if isEnPassant {
            let capturedSquare = Square.from(fileIndex: to.fileIndex, rankIndex: from.rankIndex)
            if let captured = pieces[capturedSquare] {
                captured.removeFromParent()
                pieces[capturedSquare] = nil
                pieceInfo[capturedSquare] = nil
            }
        }

        let destPos = Self.squarePosition(file: to.fileIndex, rank: to.rankIndex, y: Self.pieceBaseY)
        if info.kind == .knight && !is2DMode {
            animateKnightHop(piece, to: destPos, duration: duration)
        } else {
            piece.move(
                to: Transform(translation: destPos),
                relativeTo: boardContainer,
                duration: duration,
                timingFunction: .easeInOut
            )
        }

        pieces[from] = nil
        pieceInfo[from] = nil

        if let promotion {
            Task { @MainActor in
                let promotedContainer = makePieceContainer(kind: promotion, color: info.color)
                promotedContainer.position = destPos
                promotedContainer.isEnabled = false
                boardContainer.addChild(promotedContainer)

                let promotionDelay = UInt64(duration * 1_000_000_000)
                try? await Task.sleep(nanoseconds: promotionDelay)

                piece.removeFromParent()
                promotedContainer.isEnabled = true

                pieces[to] = promotedContainer
                pieceInfo[to] = (promotion, info.color)
            }
        } else {
            pieces[to] = piece
            pieceInfo[to] = info
        }
    }

    /// Knights don't glide across the board like the other pieces — in real
    /// chess they leap. This drives the move along a convex parabolic arc
    /// instead of `Entity.move`'s flat interpolation: horizontal position
    /// eases in/out as usual, while height follows `4h·p·(1-p)`, a true
    /// parabola in terms of that same horizontal progress `p`, so the hop
    /// reads as one continuous projectile curve rather than two straight
    /// segments glued together.
    private func animateKnightHop(_ piece: Entity, to destination: SIMD3<Float>, duration: TimeInterval) {
        let start = piece.position(relativeTo: boardContainer)
        guard let scene = piece.scene, duration > 0 else {
            piece.transform.translation = destination
            return
        }

        let arcHeight = Self.squareSize * 1.6
        var elapsed: TimeInterval = 0
        var subscription: (any Cancellable)?
        subscription = scene.subscribe(to: SceneEvents.Update.self) { event in
            elapsed += event.deltaTime
            let t = Float(min(elapsed / duration, 1))
            let p = t * t * (3 - 2 * t) // smoothstep ease-in-out

            var position = start + (destination - start) * p
            position.y += arcHeight * 4 * p * (1 - p)
            piece.transform.translation = position

            if t >= 1 {
                subscription?.cancel()
                subscription = nil
            }
        }
    }

    // MARK: - Check glow

    /// Returns the square of the king currently in check (or checkmate), else nil.
    private func kingInCheckSquare() -> Square? {
        switch board.state {
        case .check(let color), .checkmate(let color):
            return board.position.pieces.first { $0.kind == .king && $0.color == color }?.square
        default:
            return nil
        }
    }

    /// Shows or hides the 3D red glow beneath the checked king, cross-fading
    /// between positions when the check moves from one king to the other.
    /// The bloom-in / shrink-out scale animation reads as a soft fade on the
    /// radial-gradient glow.
    private func updateCheckGlow() {
        let target = kingInCheckSquare()

        // Same state as before — leave the current glow untouched.
        if target == checkGlowSquare { return }

        // Fade out the old glow (if any).
        if let old = checkGlowEntity {
            checkGlowEntity = nil
            Self.fadeOutAndRemove(entity: old, in: boardContainer)
        }
        checkGlowSquare = target

        // Bloom a new glow in at the freshly-checked king's square.
        guard let square = target else { return }
        let glow = Self.makeCheckGlowEntity()
        glow.position = Self.squarePosition(
            file: square.fileIndex,
            rank: square.rankIndex,
            y: Self.boardHeight + 0.0015
        )
        glow.scale = SIMD3<Float>(repeating: 0.35)
        boardContainer.addChild(glow)
        checkGlowEntity = glow

        var scaleTarget = glow.transform
        scaleTarget.scale = SIMD3<Float>(repeating: 1.0)
        glow.move(
            to: scaleTarget,
            relativeTo: boardContainer,
            duration: 0.35,
            timingFunction: .easeOut
        )
    }

    private static func fadeOutAndRemove(
        entity: Entity,
        in parent: Entity,
        duration: TimeInterval = 0.28
    ) {
        var shrinkTarget = entity.transform
        shrinkTarget.scale = SIMD3<Float>(repeating: 0.01)
        entity.move(
            to: shrinkTarget,
            relativeTo: parent,
            duration: duration,
            timingFunction: .easeIn
        )

        Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
            entity.removeFromParent()
        }
    }

    /// A flat plane textured as a soft red glow. Uses a UV-mapped grayscale
    /// mask as the material's opacity texture — RealityKit reads the red-
    /// channel intensity of that mask as per-pixel opacity, so the plane
    /// fades smoothly from an opaque red centre to fully transparent edges
    /// (a true radial glow, not stacked discs).
    private static func makeCheckGlowEntity() -> Entity {
        let planeSize: Float = squareSize * 2.2
        let mesh = MeshResource.generatePlane(width: planeSize, depth: planeSize)

        var material = UnlitMaterial()
        material.color = .init(
            tint: UIColor(red: 1.0, green: 0.15, blue: 0.15, alpha: 1.0),
            texture: nil
        )
        if let mask = checkGlowOpacityMask() {
            material.blending = .transparent(
                opacity: .init(scale: 1.0, texture: MaterialParameters.Texture(mask))
            )
        } else {
            // Fallback: uniform semi-transparency if the mask couldn't be built.
            material.blending = .transparent(opacity: .init(floatLiteral: 0.55))
        }

        return ModelEntity(mesh: mesh, materials: [material])
    }

    @MainActor private static var cachedCheckGlowOpacityMask: TextureResource?

    /// Generates (once, cached) a grayscale radial mask for the check glow.
    /// White at the centre → black at the edges. When applied as a material
    /// opacity texture, RealityKit reads the red-channel intensity as opacity,
    /// giving a smooth alpha falloff from centre to rim.
    @MainActor
    private static func checkGlowOpacityMask() -> TextureResource? {
        if let cached = cachedCheckGlowOpacityMask { return cached }

        let size = 256
        let format = UIGraphicsImageRendererFormat.default()
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(
            size: CGSize(width: size, height: size),
            format: format
        )
        let image = renderer.image { ctx in
            let cg = ctx.cgContext
            // Solid black background — fully transparent when used as an
            // opacity mask.
            cg.setFillColor(UIColor.black.cgColor)
            cg.fill(CGRect(x: 0, y: 0, width: size, height: size))

            // White-to-black radial gradient. Locations chosen so the bright
            // core is small and the falloff is long, matching the 2D glow.
            let colors: CFArray = [
                UIColor(white: 1.00, alpha: 1.0).cgColor,
                UIColor(white: 0.85, alpha: 1.0).cgColor,
                UIColor(white: 0.45, alpha: 1.0).cgColor,
                UIColor(white: 0.15, alpha: 1.0).cgColor,
                UIColor(white: 0.00, alpha: 1.0).cgColor
            ] as CFArray
            let locations: [CGFloat] = [0.0, 0.18, 0.45, 0.75, 1.0]
            let space = CGColorSpaceCreateDeviceRGB()
            guard let gradient = CGGradient(
                colorsSpace: space,
                colors: colors,
                locations: locations
            ) else { return }
            cg.drawRadialGradient(
                gradient,
                startCenter: CGPoint(x: CGFloat(size) / 2, y: CGFloat(size) / 2),
                startRadius: 0,
                endCenter: CGPoint(x: CGFloat(size) / 2, y: CGFloat(size) / 2),
                endRadius: CGFloat(size) / 2,
                options: []
            )
        }
        guard let cgImage = image.cgImage else { return nil }
        // .raw semantic keeps the grayscale values unmodified — no color-space
        // gamma correction that would distort the mask.
        let options = TextureResource.CreateOptions(semantic: .raw)
        let texture = try? TextureResource(
            image: cgImage,
            withName: "arCheckGlowMask",
            options: options
        )
        cachedCheckGlowOpacityMask = texture
        return texture
    }

    // MARK: - Highlights

    private func setLastMove(from: Square, to: Square) {
        let oldFrom = lastMoveFrom
        let oldTo   = lastMoveTo
        lastMoveFrom = from
        lastMoveTo   = to
        if let s = oldFrom, s != from, s != to { updateSquareColor(s) }
        if let s = oldTo,   s != from, s != to { updateSquareColor(s) }
        updateSquareColor(from)
        updateSquareColor(to)
    }

    private func updateSquareColor(_ square: Square) {
        guard let entity = squareEntities[square] else { return }
        let isLight = (square.rankIndex + square.fileIndex).isMultiple(of: 2)
        let color: UIColor
        if square == selectedSquare {
            color = isLight ? Self.lightSelectedColor : Self.darkSelectedColor
        } else if square == hintSquare {
            color = isLight ? Self.lightHintColor : Self.darkHintColor
        } else if square == lastMoveFrom || square == lastMoveTo {
            color = isLight ? Self.lightLastMoveColor : Self.darkLastMoveColor
        } else {
            color = isLight ? lightSquareColor : darkSquareColor
        }
        entity.model?.materials = [SimpleMaterial(color: color, roughness: 0.5, isMetallic: false)]
    }

    // MARK: - Hint

    /// Highlights the source square of the current expected player move
    /// with a pulsing gold tint. No-op when the puzzle has no active player
    /// move (opponent hasn't played yet or puzzle is complete).
    func showHint() {
        guard opponentMoved,
              solveState == .playing,
              solutionIndex < puzzle.playerMoves.count else { return }
        let uci = puzzle.playerMoves[solutionIndex]
        guard let (from, _, _) = Self.parseUCI(uci) else { return }
        let old = hintSquare
        hintSquare = from
        if let s = old, s != from { updateSquareColor(s) }
        startHintPulse()
    }

    func clearHint() {
        stopHintPulse()
        guard let old = hintSquare else { return }
        hintSquare = nil
        updateSquareColor(old)
    }

    private func startHintPulse() {
        stopHintPulse()
        let startTime = Date()
        hintPulseTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard let self,
                      let square = self.hintSquare,
                      let entity = self.squareEntities[square] else { return }

                // Selection takes visual priority — let the standard color path
                // draw the selected tint instead of the pulse overriding it.
                if square == self.selectedSquare {
                    self.updateSquareColor(square)
                } else {
                    let t = Date().timeIntervalSince(startTime)
                    // Cosine phase 0..1..0 with a ~0.9s full cycle.
                    let phase = CGFloat(0.5 - 0.5 * cos(t * .pi / 0.45))
                    let color = self.pulsedHintColor(for: square, phase: phase)
                    entity.model?.materials = [
                        SimpleMaterial(color: color, roughness: 0.5, isMetallic: false)
                    ]
                }

                // ~30 fps — enough for smooth fade without wasting frames.
                try? await Task.sleep(nanoseconds: 33_000_000)
            }
        }
    }

    private func stopHintPulse() {
        hintPulseTask?.cancel()
        hintPulseTask = nil
    }

    /// Blends the square's base color toward its hint color by `phase` (0…1).
    private func pulsedHintColor(for square: Square, phase: CGFloat) -> UIColor {
        let isLight = (square.rankIndex + square.fileIndex).isMultiple(of: 2)
        let base = isLight ? lightSquareColor : darkSquareColor
        let hint = isLight ? Self.lightHintColor : Self.darkHintColor
        return Self.blend(from: base, to: hint, t: max(0, min(1, phase)))
    }

    private static func blend(from a: UIColor, to b: UIColor, t: CGFloat) -> UIColor {
        var ar: CGFloat = 0, ag: CGFloat = 0, ab: CGFloat = 0, aa: CGFloat = 0
        var br: CGFloat = 0, bg: CGFloat = 0, bb: CGFloat = 0, ba: CGFloat = 0
        a.getRed(&ar, green: &ag, blue: &ab, alpha: &aa)
        b.getRed(&br, green: &bg, blue: &bb, alpha: &ba)
        return UIColor(
            red:   ar + (br - ar) * t,
            green: ag + (bg - ag) * t,
            blue:  ab + (bb - ab) * t,
            alpha: aa + (ba - aa) * t
        )
    }

    // MARK: - Legal move indicators

    private func showLegalMoveIndicators() {
        clearLegalMoveIndicators()
        // 2D pieces are flat planes sitting at pieceBaseY. Placing the
        // indicator at the same Y z-fights, so tuck it just below the
        // piece plane in 2D mode — the alpha-tested plane leaves the
        // ring visible in the transparent halo around the piece silhouette,
        // matching LiveChessBoardView's piece-on-top-of-ring layering.
        let indicatorY: Float = is2DMode
            ? Self.boardHeight + 0.0015
            : Self.boardHeight + 0.002
        // The ring must render in the opaque pass so the depth test
        // reliably lets the alpha-tested piece plane above cover it on
        // the piece silhouette. An alpha<1 SimpleMaterial ends up in the
        // transparent pass, where sort/depth quirks let the ring paint on
        // top of the piece and hide it.
        let opaqueIndicatorColor = Self.indicatorColor.withAlphaComponent(1.0)
        let dotMaterial = SimpleMaterial(color: opaqueIndicatorColor, roughness: 0.4, isMetallic: false)
        let ringMaterial = SimpleMaterial(color: opaqueIndicatorColor, roughness: 0.4, isMetallic: false)

        for square in legalDestinations {
            let isCapture = pieces[square] != nil
            let indicator: Entity

            if isCapture {
                // Hollow ring around a capture square, matching LiveChessBoardView.
                indicator = Self.makeRingEntity(
                    outerRadius: Self.squareSize * 0.46,
                    innerRadius: Self.squareSize * 0.37,
                    material: ringMaterial
                )
            } else {
                // Small filled disc on empty squares.
                let mesh = MeshResource.generateCylinder(
                    height: 0.001,
                    radius: Self.squareSize * 0.15
                )
                indicator = ModelEntity(mesh: mesh, materials: [dotMaterial])
            }

            indicator.position = Self.squarePosition(
                file: square.fileIndex,
                rank: square.rankIndex,
                y: indicatorY
            )
            boardContainer.addChild(indicator)
            legalMoveIndicators.append(indicator)
        }
    }

    /// Builds a flat ring by extruding a path of two concentric circles drawn
    /// in opposite directions. The outer circle winds counter-clockwise and
    /// the inner circle winds clockwise so the nonzero-winding fill rule
    /// (which is what `MeshResource(extruding:)` applies) carves the hole
    /// out — `Path.addEllipse` alone would draw both circles the same way
    /// and produce a solid disc that hides the piece underneath in 2D mode.
    private static func makeRingEntity(outerRadius: Float, innerRadius: Float, material: RealityKit.Material) -> Entity {
        let cgPath = CGMutablePath()
        cgPath.move(to: CGPoint(x: CGFloat(outerRadius), y: 0))
        cgPath.addArc(
            center: .zero,
            radius: CGFloat(outerRadius),
            startAngle: 0,
            endAngle: 2 * .pi,
            clockwise: false
        )
        cgPath.closeSubpath()
        cgPath.move(to: CGPoint(x: CGFloat(innerRadius), y: 0))
        cgPath.addArc(
            center: .zero,
            radius: CGFloat(innerRadius),
            startAngle: 0,
            endAngle: 2 * .pi,
            clockwise: true
        )
        cgPath.closeSubpath()
        let path = Path(cgPath)

        var options = MeshResource.ShapeExtrusionOptions()
        options.extrusionMethod = .linear(depth: 0.001)

        do {
            let mesh = try MeshResource(extruding: path, extrusionOptions: options)
            let entity = ModelEntity(mesh: mesh, materials: [material])
            // Rotate so the ring lies flat on the board's XZ plane.
            entity.orientation = simd_quatf(angle: -.pi / 2, axis: SIMD3<Float>(1, 0, 0))
            return entity
        } catch {
            // Fallback for OS versions without shape extrusion: build the
            // ring from many thin boxes arranged in a circle. Still hollow,
            // so the piece underneath stays visible.
            return makeSegmentedRingEntity(
                outerRadius: outerRadius,
                innerRadius: innerRadius,
                material: material
            )
        }
    }

    /// Fallback ring builder used when `MeshResource(extruding:)` is
    /// unavailable. Approximates a ring as a fan of thin box segments so
    /// the interior stays hollow (unlike a solid cylinder).
    private static func makeSegmentedRingEntity(outerRadius: Float,
                                                innerRadius: Float,
                                                material: RealityKit.Material) -> Entity {
        let container = Entity()
        let segmentCount = 48
        let ringWidth = outerRadius - innerRadius
        let midRadius = (outerRadius + innerRadius) * 0.5
        let segmentLength = 2 * .pi * midRadius / Float(segmentCount) * 1.05
        let mesh = MeshResource.generateBox(
            size: SIMD3<Float>(segmentLength, 0.001, ringWidth)
        )
        for i in 0..<segmentCount {
            let angle = 2 * .pi * Float(i) / Float(segmentCount)
            let segment = ModelEntity(mesh: mesh, materials: [material])
            segment.position = SIMD3<Float>(
                cos(angle) * midRadius,
                0,
                sin(angle) * midRadius
            )
            segment.orientation = simd_quatf(angle: -angle, axis: SIMD3<Float>(0, 1, 0))
            container.addChild(segment)
        }
        return container
    }

    private func clearLegalMoveIndicators() {
        for e in legalMoveIndicators { e.removeFromParent() }
        legalMoveIndicators.removeAll()
    }

    // MARK: - 3D Promotion picker

    /// Displays the 4 promotion candidates as 3D pieces floating in a row
    /// directly above the promotion square. Yellow guide lines connect each
    /// piece's base to the center of the promotion square. Pieces bloom
    /// outward from the promotion square and the lines extend upward to
    /// meet each piece.
    private func showPromotionPicker(from: Square, to: Square) {
        clearPromotionPicker()

        promotionPickerFrom = from
        promotionPickerTo   = to

        let playerColor: Piece.Color = puzzle.playerIsWhite ? .white : .black

        // Float ~1.8 piece heights above the board.
        let liftY: Float = Self.squareSize * 1.8
        let pickerLocalY = Self.pieceBaseY + liftY
        promotionPickerLocalY = pickerLocalY

        let baseX = (Float(to.fileIndex) - 3.5) * Self.squareSize
        let baseZ = (3.5 - Float(to.rankIndex)) * Self.squareSize
        let spacing: Float = Self.squareSize

        let promotionSquareCenter = SIMD3<Float>(
            baseX,
            Self.boardHeight + 0.0015,
            baseZ
        )
        let lineColor = UIColor(red: 1.0, green: 0.83, blue: 0.20, alpha: 1.0)
        let lineRadius: Float = 0.0012

        let entranceDuration: TimeInterval = 0.55

        for (i, kind) in Self.promotionPickerKinds.enumerated() {
            let offsetFactor = Float(i) - 1.5
            let localX = baseX + offsetFactor * spacing
            let targetPos = SIMD3<Float>(localX, pickerLocalY, baseZ)

            // --- Piece entity ---
            let pieceEntity = makePieceContainer(kind: kind, color: playerColor)

            // Start collapsed at the promotion square, then bloom into place.
            pieceEntity.position = SIMD3<Float>(baseX, Self.pieceBaseY, baseZ)
            pieceEntity.scale    = SIMD3<Float>(repeating: 0.01)
            boardContainer.addChild(pieceEntity)

            var pieceTarget = pieceEntity.transform
            pieceTarget.translation = targetPos
            pieceTarget.scale       = SIMD3<Float>(repeating: 1.0)
            pieceEntity.move(
                to: pieceTarget,
                relativeTo: boardContainer,
                duration: entranceDuration,
                timingFunction: .easeOut
            )

            // --- Guide line ---
            let lineEntity = Self.makeLineEntity(
                from: promotionSquareCenter,
                to: targetPos,
                radius: lineRadius,
                color: lineColor
            )
            // Start with zero length along the local Y (the line axis).
            lineEntity.scale = SIMD3<Float>(1, 0.001, 1)
            boardContainer.addChild(lineEntity)

            var lineTarget = lineEntity.transform
            lineTarget.scale = SIMD3<Float>(1, 1, 1)
            lineEntity.move(
                to: lineTarget,
                relativeTo: boardContainer,
                duration: entranceDuration,
                timingFunction: .easeOut
            )

            promotionPickerEntities.append(pieceEntity)
            promotionPickerEntities.append(lineEntity)
            promotionPickerLocalPositions.append(targetPos)
            promotionPickerKindsOrdered.append(kind)
        }
    }

    /// Builds a line entity anchored at `start` with length growing toward
    /// `end`. The line is a container Entity whose local +Y axis points
    /// toward `end`, so animating its Y-scale from 0 → 1 makes the tip grow
    /// out from `start`.
    private static func makeLineEntity(from start: SIMD3<Float>,
                                       to end: SIMD3<Float>,
                                       radius: Float,
                                       color: UIColor) -> Entity {
        let vector = end - start
        let length = simd_length(vector)
        guard length > 1e-5 else { return Entity() }

        let mesh = MeshResource.generateCylinder(height: length, radius: radius)
        let material = UnlitMaterial(color: color)
        let cylinder = ModelEntity(mesh: mesh, materials: [material])
        // Offset so the cylinder's base sits at the container's origin.
        cylinder.position = SIMD3<Float>(0, length / 2, 0)

        let container = Entity()
        container.addChild(cylinder)
        container.position = start

        // Rotate container so its local +Y points toward `end`.
        let direction = vector / length
        let up = SIMD3<Float>(0, 1, 0)
        let d = simd_dot(up, direction)
        if d < 0.9999 {
            if d < -0.9999 {
                container.orientation = simd_quatf(angle: .pi, axis: SIMD3<Float>(1, 0, 0))
            } else {
                let axis  = simd_normalize(simd_cross(up, direction))
                let angle = acos(max(-1.0, min(1.0, d)))
                container.orientation = simd_quatf(angle: angle, axis: axis)
            }
        }
        return container
    }

    /// Fades out and removes all picker entities.
    /// State is cleared synchronously; entities are removed after the
    /// animation completes and `completion` is invoked on the main actor.
    private func hidePromotionPickerAnimated(duration: TimeInterval = 0.28,
                                             completion: @escaping () -> Void) {
        let entitiesToClean = promotionPickerEntities

        promotionPickerEntities.removeAll()
        promotionPickerLocalPositions.removeAll()
        promotionPickerKindsOrdered.removeAll()
        promotionPickerFrom = nil
        promotionPickerTo   = nil
        promotionPickerLocalY = 0

        for entity in entitiesToClean {
            var target = entity.transform
            target.scale = SIMD3<Float>(repeating: 0.001)
            entity.move(
                to: target,
                relativeTo: boardContainer,
                duration: duration,
                timingFunction: .easeIn
            )
        }

        Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
            for entity in entitiesToClean { entity.removeFromParent() }
            completion()
        }
    }

    /// Immediate teardown (used from `reset()`).
    private func clearPromotionPicker() {
        for entity in promotionPickerEntities { entity.removeFromParent() }
        promotionPickerEntities.removeAll()
        promotionPickerLocalPositions.removeAll()
        promotionPickerKindsOrdered.removeAll()
        promotionPickerFrom = nil
        promotionPickerTo   = nil
        promotionPickerLocalY = 0
    }

    // MARK: - Utility

    /// Returns the local-space quaternion a piece of the given kind and
    /// color must have so that it faces its opponent's side of the board.
    ///
    /// Color-based orientation means pieces never need to re-orient when
    /// they move — white always faces rank 8, black always faces rank 1.
    /// The board container's 180° flip for the black-player perspective
    /// handles the visual for both sides.
    ///
    /// The `black knight` USDZ was modeled facing the opposite direction
    /// from the other pieces, so it needs an extra 180° yaw to line up
    /// with the rest. Knights are the only visually asymmetric piece, so
    /// this discrepancy is only noticeable on them.
    private static func pieceOrientation(kind: Piece.Kind, color: Piece.Color) -> simd_quatf {
        let pitch = simd_quatf(angle: -.pi / 2, axis: SIMD3<Float>(1, 0, 0))
        var yawAngle: Float = color == .white ? .pi : 0
        if kind == .knight && color == .black {
            yawAngle += .pi
        }
        let yaw = simd_quatf(angle: yawAngle, axis: SIMD3<Float>(0, 1, 0))
        return yaw * pitch
    }

    /// Yaw for a flat 2D piece plane so its image reads right-side-up from
    /// the player's viewpoint (both own and opponent's pieces). The
    /// generated XZ plane's UV mapping puts the image's top toward -Z; the
    /// player looks toward -Z when playing white (no board flip) and
    /// toward +Z in local space when playing black (the boardContainer's
    /// 180° yaw makes world -Z map to local +Z). So all pieces share the
    /// same yaw based on player color, and opponent pieces are rendered
    /// with the same orientation as own pieces — i.e., opponent pieces
    /// appear 180° flipped compared to the color-based orientation used
    /// when each piece faced its own opponent's side.
    private static func pieceOrientation2D(playerIsWhite: Bool) -> simd_quatf {
        let yawAngle: Float = playerIsWhite ? 0 : .pi
        return simd_quatf(angle: yawAngle, axis: SIMD3<Float>(0, 1, 0))
    }

    private func isPromotionMove(from: Square, to: Square) -> Bool {
        guard let piece = board.position.piece(at: from), piece.kind == .pawn else { return false }
        return (piece.color == .white && to.rankIndex == 7)
            || (piece.color == .black && to.rankIndex == 0)
    }

    private func isPlayerPiece(_ piece: Piece) -> Bool {
        let playerColor: Piece.Color = puzzle.playerIsWhite ? .white : .black
        return piece.color == playerColor
    }

    // MARK: - Coordinate helpers

    static func squarePosition(file: Int, rank: Int, y: Float) -> SIMD3<Float> {
        let x = (Float(file) - 3.5) * squareSize
        let z = (3.5 - Float(rank)) * squareSize
        return SIMD3<Float>(x, y, z)
    }

    /// Intersect a world-space ray with a horizontal plane at `y` in the
    /// boardContainer's local coordinate system. Returns the intersection
    /// point expressed in local coordinates.
    private func intersectRayInLocal(rayOrigin: SIMD3<Float>,
                                     rayDirection: SIMD3<Float>,
                                     atLocalY y: Float) -> SIMD3<Float>? {
        let localOrigin    = boardContainer.convert(position: rayOrigin, from: nil)
        let localDirection = boardContainer.convert(direction: rayDirection, from: nil)
        guard abs(localDirection.y) > 1e-5 else { return nil }
        let t = (y - localOrigin.y) / localDirection.y
        guard t > 0 else { return nil }
        return localOrigin + localDirection * t
    }

    /// Map a local-space point (on the board's top plane) to the underlying square.
    private func squareAtLocalPoint(_ local: SIMD3<Float>) -> Square? {
        let halfBoard = Self.boardSize / 2
        let tolerance: Float = 0.005
        guard abs(local.x) <= halfBoard + tolerance,
              abs(local.z) <= halfBoard + tolerance else { return nil }
        var fileIdx = Int(floor((local.x + halfBoard) / Self.squareSize))
        var rankIdx = Int(floor((halfBoard - local.z) / Self.squareSize))
        fileIdx = max(0, min(7, fileIdx))
        rankIdx = max(0, min(7, rankIdx))
        return Square.from(fileIndex: fileIdx, rankIndex: rankIdx)
    }

    static func parseUCI(_ uci: String) -> (from: Square, to: Square, promotion: Piece.Kind?)? {
        guard uci.count >= 4 else { return nil }
        let chars   = Array(uci)
        let fromStr = String(chars[0...1])
        let toStr   = String(chars[2...3])
        guard let from = Square.from(fromStr),
              let to   = Square.from(toStr) else { return nil }

        var promotion: Piece.Kind? = nil
        if uci.count >= 5 {
            switch chars[4] {
            case "q", "Q": promotion = .queen
            case "r", "R": promotion = .rook
            case "b", "B": promotion = .bishop
            case "n", "N": promotion = .knight
            default: break
            }
        }
        return (from, to, promotion)
    }
}

// MARK: - Piece Entity Factory
enum ChessPieceEntityFactory {
    /// Cached USDZ templates keyed by asset name. Templates stay
    /// pristine — every `loadPiece` call returns a fresh clone. Any
    /// baked-in orientation quirk from a specific asset is compensated
    /// for in `pieceOrientation(kind:color:)`, not here.
    @MainActor private static var templateCache: [String: Entity] = [:]

    @MainActor
    static func loadPiece(kind: Piece.Kind, color: Piece.Color) -> Entity {
        let name = assetName(for: kind, color: color)

        let template: Entity
        if let cached = templateCache[name] {
            template = cached
        } else if let loaded = try? Entity.load(named: name) {
            templateCache[name] = loaded
            template = loaded
        } else {
            print("❌ Failed to load 3D model: \(name)")
            let fallbackMesh = MeshResource.generateBox(size: 0.02)
            let fallbackMat = SimpleMaterial(color: color == .white ? .white : .black, roughness: 0.5, isMetallic: false)
            return ModelEntity(mesh: fallbackMesh, materials: [fallbackMat])
        }

        let clone = template.clone(recursive: true)
        clone.scale *= SIMD3<Float>(repeating: 0.80)
        return clone
    }

    /// Load every piece variant into the cache during splash so puzzle
    /// transitions never stall on USDZ decoding. Yields between loads
    /// to keep the UI responsive; safe to call more than once.
    @MainActor
    static func preloadAll() async {
        let colors: [Piece.Color] = [.white, .black]
        let kinds: [Piece.Kind] = [.pawn, .rook, .knight, .bishop, .queen, .king]
        for color in colors {
            for kind in kinds {
                let name = assetName(for: kind, color: color)
                if templateCache[name] != nil { continue }
                if let entity = try? await Entity(named: name) {
                    templateCache[name] = entity
                }
                try? await Task.sleep(nanoseconds: 20_000_000)
            }
        }
    }

    private static func assetName(for kind: Piece.Kind, color: Piece.Color) -> String {
        let colorSuffix = color == .white ? "white" : "black"
        let kindName: String
        switch kind {
        case .pawn:   kindName = "pawn"
        case .rook:   kindName = "rook"
        case .knight: kindName = "knight"
        case .bishop: kindName = "bishop"
        case .queen:  kindName = "queen"
        case .king:   kindName = "king"
        }
        return "piece_\(kindName)_\(colorSuffix)"
    }
}
// MARK: - 2D Piece Entity Factory
//
// Renders each piece as a flat textured plane sized to a chess square,
// so that when the AR board is viewed from above the position reads like
// the regular 2D LiveChessBoardView but sits on the detected surface.
// The piece images are the SVG assets used by LiveChessBoardView; each
// is rasterized once into a `TextureResource` and cached for reuse.
enum Chess2DPieceEntityFactory {
    // Keyed by "<set>/<piece>" so different piece sets don't share
    // rasterized chips (which would result in wrong artwork after a set switch).
    @MainActor private static var textureCache: [String: TextureResource] = [:]
    @MainActor private static var meshCache: MeshResource?

    // Bitmap size the piece chip is rasterized to. Large enough for
    // crisp visuals even when the AR board is scaled up close to the camera.
    private static let rasterSize: CGFloat = 512

    @MainActor
    static func loadPiece(kind: Piece.Kind, color: Piece.Color, pieceSet: DS.PieceSet) -> Entity {
        let mesh = cachedMesh()
        let material = makeMaterial(kind: kind, color: color, pieceSet: pieceSet)
        return ModelEntity(mesh: mesh, materials: [material])
    }

    /// A lit, physically based material — the same kind the board squares
    /// and 3D pieces use — so the flat chip responds to the scene's real
    /// and virtual lights on its own instead of needing its brightness
    /// baked in manually. This is what makes it darken correctly when the
    /// AR lights are switched off.
    @MainActor
    static func makeMaterial(kind: Piece.Kind, color: Piece.Color, pieceSet: DS.PieceSet) -> PhysicallyBasedMaterial {
        var material = PhysicallyBasedMaterial()
        material.roughness = .init(floatLiteral: 0.6)
        material.metallic = .init(floatLiteral: 0.0)
        if let texture = cachedTexture(kind: kind, color: color, pieceSet: pieceSet) {
            // Pieces are baked on top of an opaque chip backdrop so we
            // don't rely on RealityKit's opacity texture sampling (which
            // reads the red channel — that would make dark pieces
            // invisible). Alpha only trims the plane to a circular chip.
            material.baseColor = .init(texture: MaterialParameters.Texture(texture))
            material.opacityThreshold = 0.5
        } else {
            // Fallback: uniformly tinted plane if the image asset is missing.
            let fallback: UIColor = color == .white ? .white : .black
            material.baseColor = .init(tint: fallback)
        }
        return material
    }

    /// Warm the texture cache during splash so the first mode switch is
    /// snappy. Yields between images to keep the UI responsive.
    @MainActor
    static func preloadAll(pieceSet: DS.PieceSet) async {
        let colors: [Piece.Color] = [.white, .black]
        let kinds: [Piece.Kind] = [.pawn, .rook, .knight, .bishop, .queen, .king]
        for color in colors {
            for kind in kinds {
                let key = cacheKey(kind: kind, color: color, pieceSet: pieceSet)
                if textureCache[key] != nil { continue }
                _ = cachedTexture(kind: kind, color: color, pieceSet: pieceSet)
                try? await Task.sleep(nanoseconds: 20_000_000)
            }
        }
    }

    @MainActor
    private static func cachedMesh() -> MeshResource {
        if let mesh = meshCache { return mesh }
        // Nearly full-square so the piece is clearly readable while still
        // leaving a hairline gap so adjacent pieces don't visually collide.
        let size = ARChessBoardScene.squareSize * 0.98
        let mesh = MeshResource.generatePlane(width: size, depth: size)
        meshCache = mesh
        return mesh
    }

    @MainActor
    private static func cachedTexture(kind: Piece.Kind, color: Piece.Color, pieceSet: DS.PieceSet) -> TextureResource? {
        let key = cacheKey(kind: kind, color: color, pieceSet: pieceSet)
        if let cached = textureCache[key] { return cached }
        guard let cgImage = renderChip(kind: kind, color: color, pieceSet: pieceSet) else { return nil }
        let options = TextureResource.CreateOptions(semantic: .color)
        guard let texture = try? TextureResource(image: cgImage, withName: key, options: options) else {
            return nil
        }
        textureCache[key] = texture
        return texture
    }

    /// Rasterizes the piece asset into a bitmap with transparent
    /// background. The material combines this texture with
    /// `opacityThreshold` for alpha-tested rendering, so the alpha
    /// channel is the sole source of transparency — the RGB is used
    /// as-is, keeping every piece the color of its SVG artwork.
    private static func renderChip(kind: Piece.Kind, color: Piece.Color, pieceSet: DS.PieceSet) -> CGImage? {
        let assetName = assetName(for: kind, color: color, pieceSet: pieceSet)
        guard let pieceImage = UIImage(named: assetName) else { return nil }

        let format = UIGraphicsImageRendererFormat.default()
        format.opaque = false
        format.scale = 1
        let size = CGSize(width: rasterSize, height: rasterSize)
        let renderer = UIGraphicsImageRenderer(size: size, format: format)

        let rasterized = renderer.image { _ in
            pieceImage.draw(in: CGRect(origin: .zero, size: size))
        }
        return rasterized.cgImage
    }

    private static func cacheKey(kind: Piece.Kind, color: Piece.Color, pieceSet: DS.PieceSet) -> String {
        assetName(for: kind, color: color, pieceSet: pieceSet)
    }

    /// Asset name in the "<set>/<piece>" form used by the namespaced
    /// piece folders in Assets.xcassets (e.g. "cburnett/wK").
    private static func assetName(for kind: Piece.Kind, color: Piece.Color, pieceSet: DS.PieceSet) -> String {
        let c = color == .white ? "w" : "b"
        let k: String
        switch kind {
        case .king:   k = "K"
        case .queen:  k = "Q"
        case .rook:   k = "R"
        case .bishop: k = "B"
        case .knight: k = "N"
        case .pawn:   k = "P"
        }
        return pieceSet.assetName(colorChar: c, typeChar: k)
    }
}

