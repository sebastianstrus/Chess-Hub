import SwiftUI
import ARKit
import RealityKit
import ChessKit

// MARK: - Puzzle AR View

struct PuzzleARView: View {
    let puzzle: Puzzle
    @Environment(\.dismiss) private var dismiss
    @State private var boardPlaced = false
    @State private var surfaceDetected = false

    var body: some View {
        ZStack {
            ARBoardContainerView(
                puzzle: puzzle,
                boardPlaced: $boardPlaced,
                surfaceDetected: $surfaceDetected
            )
            .ignoresSafeArea()

            VStack {
                instructionBanner
                    .padding(.horizontal, DS.Spacing.lg)
                    .padding(.top, DS.Spacing.md)
                Spacer()
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("AR View")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(DS.Colors.textPrimary)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .foregroundColor(DS.Colors.textSecondary)
                }
            }
        }
    }

    @ViewBuilder
    private var instructionBanner: some View {
        let (iconName, message): (String, String) = {
            if !surfaceDetected {
                return ("viewfinder", "Move your device to detect a horizontal surface")
            } else if !boardPlaced {
                return ("hand.tap.fill", "Tap on the surface to place the chess board")
            } else {
                return ("checkmark.circle.fill", "Walk around to view the position from any angle")
            }
        }()

        HStack(spacing: DS.Spacing.sm) {
            Image(systemName: iconName)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(DS.Colors.gold)
            Text(message)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(DS.Colors.textPrimary)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .padding(DS.Spacing.md)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: DS.Radius.md))
        .overlay(RoundedRectangle(cornerRadius: DS.Radius.md).strokeBorder(DS.Colors.border, lineWidth: 1))
    }
}

// MARK: - ARView Container

private struct ARBoardContainerView: UIViewRepresentable {
    let puzzle: Puzzle
    @Binding var boardPlaced: Bool
    @Binding var surfaceDetected: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(puzzle: puzzle, boardPlaced: $boardPlaced, surfaceDetected: $surfaceDetected)
    }

    func makeUIView(context: Context) -> ARView {
        let arView = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)

        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal]
        config.environmentTexturing = .automatic
        if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
            config.sceneReconstruction = .mesh
        }
        arView.session.run(config, options: [])
        arView.session.delegate = context.coordinator

        let tap = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleTap(_:))
        )
        arView.addGestureRecognizer(tap)

        context.coordinator.arView = arView
        return arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {}

    static func dismantleUIView(_ uiView: ARView, coordinator: Coordinator) {
        uiView.session.pause()
    }

    // MARK: - Coordinator

    final class Coordinator: NSObject, ARSessionDelegate {
        private let puzzle: Puzzle
        @Binding private var boardPlaced: Bool
        @Binding private var surfaceDetected: Bool

        weak var arView: ARView?
        private var boardAnchor: AnchorEntity?
        private var scene: ARChessBoardScene?

        init(puzzle: Puzzle, boardPlaced: Binding<Bool>, surfaceDetected: Binding<Bool>) {
            self.puzzle = puzzle
            self._boardPlaced = boardPlaced
            self._surfaceDetected = surfaceDetected
        }

        // MARK: Session delegate

        func session(_ session: ARSession, didAdd anchors: [ARAnchor]) {
            if anchors.contains(where: { $0 is ARPlaneAnchor }) {
                Task { @MainActor in
                    if !self.surfaceDetected { self.surfaceDetected = true }
                }
            }
        }

        // MARK: Tap handling

        @objc func handleTap(_ recognizer: UITapGestureRecognizer) {
            guard let arView else { return }
            let location = recognizer.location(in: arView)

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

        private func placeBoard(at transform: simd_float4x4, in arView: ARView) {
            boardAnchor?.removeFromParent()

            let anchor = AnchorEntity(world: transform)

            // Orient the anchor so that the +Z axis points toward the camera,
            // matching the perspective of the on-screen 2D board.
            if let cameraTransform = arView.session.currentFrame?.camera.transform {
                let cameraPosition = simd_make_float3(cameraTransform.columns.3)
                let boardPosition = simd_make_float3(transform.columns.3)
                let direction = cameraPosition - boardPosition
                let yaw = atan2(direction.x, direction.z)
                anchor.orientation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
            }

            let scene = ARChessBoardScene(puzzle: puzzle)
            anchor.addChild(scene.root)
            arView.scene.addAnchor(anchor)
            boardAnchor = anchor
            self.scene = scene

            Task { @MainActor in
                if !self.boardPlaced { self.boardPlaced = true }
                try? await Task.sleep(nanoseconds: 800_000_000)
                self.scene?.playOpponentFirstMove()
            }
        }
    }
}

// MARK: - AR Chess Board Scene

/// Owns the 3D representation of the puzzle position and can animate moves
/// on it. Tracks piece entities per square so we can slide the setup move
/// (opponent's first move) from origin to destination, matching the
/// animation played by the on-screen 2D board.
@MainActor
private final class ARChessBoardScene {
    let root = Entity()
    private let puzzle: Puzzle

    private var pieces: [Square: ModelEntity] = [:]
    private var pieceInfo: [Square: (kind: Piece.Kind, color: Piece.Color)] = [:]
    private var squareEntities: [Square: ModelEntity] = [:]

    // Physical dimensions in metres
    static let boardSize: Float   = 0.30
    static let squareSize: Float  = boardSize / 8
    static let boardHeight: Float = 0.006
    static let pieceBaseY: Float  = boardHeight + 0.002

    init(puzzle: Puzzle) {
        self.puzzle = puzzle
        buildBase()
        buildSquares()
        buildCoordinateLabels()
        buildInitialPieces()

        // If the player is black, rotate the whole board 180° so that the
        // player's pieces sit on the side closer to the camera.
        if !puzzle.playerIsWhite {
            root.orientation = simd_quatf(angle: .pi, axis: SIMD3<Float>(0, 1, 0))
        }
    }

    // MARK: - Static geometry

    /// Extra border (per side) around the 8×8 grid. Wide enough to hold the
    /// coordinate labels comfortably.
    private static let borderPadding: Float = 0.030

    private func buildBase() {
        let baseColor = UIColor(red: 0.08, green: 0.06, blue: 0.05, alpha: 1.0)
        let material = SimpleMaterial(color: baseColor, roughness: 0.6, isMetallic: false)
        let mesh = MeshResource.generateBox(
            size: SIMD3<Float>(Self.boardSize + Self.borderPadding, Self.boardHeight, Self.boardSize + Self.borderPadding)
        )
        let base = ModelEntity(mesh: mesh, materials: [material])
        base.position = SIMD3<Float>(0, Self.boardHeight / 2, 0)
        root.addChild(base)
    }

    private func buildSquares() {
        let lightColor = UIColor(red: 0.94, green: 0.85, blue: 0.71, alpha: 1.0)
        let darkColor  = UIColor(red: 0.71, green: 0.53, blue: 0.39, alpha: 1.0)
        let lightMat = SimpleMaterial(color: lightColor, roughness: 0.5, isMetallic: false)
        let darkMat  = SimpleMaterial(color: darkColor,  roughness: 0.5, isMetallic: false)

        let squareThickness: Float = 0.001
        let squareMesh = MeshResource.generateBox(
            size: SIMD3<Float>(Self.squareSize * 0.98, squareThickness, Self.squareSize * 0.98)
        )

        for rank in 0..<8 {
            for file in 0..<8 {
                let isLight = (rank + file).isMultiple(of: 2)
                let material = isLight ? lightMat : darkMat
                let square = ModelEntity(mesh: squareMesh, materials: [material])
                square.position = Self.squarePosition(
                    file: file,
                    rank: rank,
                    y: Self.boardHeight + squareThickness / 2
                )
                root.addChild(square)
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

        // Files (a–h) along the front (rank 1, +Z) and back (rank 8, -Z) edges.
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

        // Ranks (1–8) down the left (a-file, -X) and right (h-file, +X) edges.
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

    /// Adds a text label lying flat on the board's border, rotated around Y so
    /// that it is readable from the edge it sits next to.
    private func addFlatLabel(text: String, position: SIMD3<Float>, yaw: Float, fontSize: CGFloat) {
        let mesh = MeshResource.generateText(
            text,
            extrusionDepth: 0.0002,
            font: .systemFont(ofSize: fontSize, weight: .bold),
            containerFrame: .zero,
            alignment: .center,
            lineBreakMode: .byTruncatingTail
        )
        let material = UnlitMaterial(color: UIColor(red: 0.94, green: 0.86, blue: 0.62, alpha: 1.0))
        let textEntity = ModelEntity(mesh: mesh, materials: [material])
        // Text is generated with its origin at the lower-left of the baseline;
        // shift it so that the mesh centre lies on the container's origin.
        textEntity.position = -mesh.bounds.center

        let container = Entity()
        container.addChild(textEntity)
        // Lay text flat (originally in XY plane) onto the board's XZ plane,
        // then yaw it around Y so the reader sees it right-way-up from
        // whichever edge it is placed on.
        let layFlat = simd_quatf(angle: -.pi / 2, axis: SIMD3<Float>(1, 0, 0))
        let yawRot  = simd_quatf(angle: yaw,      axis: SIMD3<Float>(0, 1, 0))
        container.orientation = yawRot * layFlat
        container.position = position

        root.addChild(container)
    }

    // MARK: - Initial pieces (from FEN, BEFORE opponent's first move)

    private func buildInitialPieces() {
        guard let position = Position(fen: puzzle.fen) else { return }
        for piece in position.pieces {
            let entity = ChessPieceEntityFactory.build(kind: piece.kind, color: piece.color)
            entity.position = Self.squarePosition(
                file: piece.square.fileIndex,
                rank: piece.square.rankIndex,
                y: Self.pieceBaseY
            )
            root.addChild(entity)
            pieces[piece.square] = entity
            pieceInfo[piece.square] = (piece.kind, piece.color)
        }
    }

    // MARK: - Move animation

    func playOpponentFirstMove(duration: TimeInterval = 0.55) {
        guard let (from, to, promotion) = Self.parseUCI(puzzle.opponentFirstMove) else { return }
        animateMove(from: from, to: to, promotion: promotion, duration: duration)
        highlightLastMove(from: from, to: to)
    }

    private func animateMove(from: Square, to: Square, promotion: Piece.Kind?, duration: TimeInterval) {
        guard let piece = pieces[from], let info = pieceInfo[from] else { return }

        // Capture: remove the piece already sitting on the destination square.
        if let captured = pieces[to] {
            captured.removeFromParent()
            pieces[to] = nil
            pieceInfo[to] = nil
        }

        // Castling: king moves 2 squares horizontally; also slide the rook.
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
                    relativeTo: root,
                    duration: duration,
                    timingFunction: .easeInOut
                )
                pieces[rookFrom] = nil
                pieceInfo[rookFrom] = nil
                pieces[rookTo] = rook
                pieceInfo[rookTo] = rookInfo
            }
        }

        // En passant: diagonal pawn move to an empty destination captures
        // the pawn behind the destination square.
        if info.kind == .pawn
            && from.fileIndex != to.fileIndex
            && pieces[to] == nil {
            let capturedSquare = Square.from(fileIndex: to.fileIndex, rankIndex: from.rankIndex)
            if let captured = pieces[capturedSquare] {
                captured.removeFromParent()
                pieces[capturedSquare] = nil
                pieceInfo[capturedSquare] = nil
            }
        }

        // Slide the moving piece from its origin to its destination.
        let destPos = Self.squarePosition(file: to.fileIndex, rank: to.rankIndex, y: Self.pieceBaseY)
        piece.move(
            to: Transform(translation: destPos),
            relativeTo: root,
            duration: duration,
            timingFunction: .easeInOut
        )

        pieces[from] = nil
        pieceInfo[from] = nil

        if let promotion {
            // Swap the pawn model for the promoted piece once the slide finishes.
            let promoted = ChessPieceEntityFactory.build(kind: promotion, color: info.color)
            promoted.position = destPos
            promoted.isEnabled = false
            root.addChild(promoted)
            pieces[to] = promoted
            pieceInfo[to] = (promotion, info.color)

            let promotionDelay = UInt64(duration * 1_000_000_000)
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: promotionDelay)
                piece.removeFromParent()
                promoted.isEnabled = true
            }
        } else {
            pieces[to] = piece
            pieceInfo[to] = info
        }
    }

    // MARK: - Last-move highlight

    private func highlightLastMove(from: Square, to: Square) {
        // Repaint the involved squares in-place so the board stays perfectly
        // flat — matches the muted highlight the 2D LiveChessBoardView uses
        // (#CDD16E on light squares, #AAAA44 on dark squares).
        let lightHighlight = SimpleMaterial(
            color: UIColor(red: 0.804, green: 0.820, blue: 0.431, alpha: 1.0),
            roughness: 0.5,
            isMetallic: false
        )
        let darkHighlight = SimpleMaterial(
            color: UIColor(red: 0.667, green: 0.667, blue: 0.267, alpha: 1.0),
            roughness: 0.5,
            isMetallic: false
        )

        for square in [from, to] {
            guard let entity = squareEntities[square] else { continue }
            let isLight = (square.rankIndex + square.fileIndex).isMultiple(of: 2)
            entity.model?.materials = [isLight ? lightHighlight : darkHighlight]
        }
    }

    // MARK: - Helpers

    static func squarePosition(file: Int, rank: Int, y: Float) -> SIMD3<Float> {
        // Map a-file → -X, h-file → +X
        // Map rank 1 → +Z (near camera), rank 8 → -Z (far)
        let x = (Float(file) - 3.5) * squareSize
        let z = (3.5 - Float(rank)) * squareSize
        return SIMD3<Float>(x, y, z)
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

private enum ChessPieceEntityFactory {
    static let squareSize: Float = ARChessBoardScene.squareSize

    static func build(kind: Piece.Kind, color: Piece.Color) -> ModelEntity {
        let container = ModelEntity()
        let material = pieceMaterial(for: color)

        // Common base: small disc pedestal.
        let baseHeight: Float = 0.004
        let baseRadius: Float = squareSize * 0.36
        let baseMesh = MeshResource.generateCylinder(height: baseHeight, radius: baseRadius)
        let base = ModelEntity(mesh: baseMesh, materials: [material])
        base.position = SIMD3<Float>(0, baseHeight / 2, 0)
        container.addChild(base)

        let body = buildPieceBody(kind: kind, material: material, startY: baseHeight)
        container.addChild(body)

        return container
    }

    private static func pieceMaterial(for color: Piece.Color) -> SimpleMaterial {
        let uiColor: UIColor = color == .white
            ? UIColor(red: 0.97, green: 0.95, blue: 0.90, alpha: 1.0)
            : UIColor(red: 0.14, green: 0.13, blue: 0.12, alpha: 1.0)
        return SimpleMaterial(color: uiColor, roughness: 0.35, isMetallic: false)
    }

    private static func buildPieceBody(kind: Piece.Kind, material: SimpleMaterial, startY: Float) -> Entity {
        let container = Entity()

        switch kind {
        case .pawn:
            let stemH: Float = 0.014
            let stem = ModelEntity(
                mesh: .generateCylinder(height: stemH, radius: squareSize * 0.14),
                materials: [material]
            )
            stem.position = SIMD3<Float>(0, startY + stemH / 2, 0)
            container.addChild(stem)

            let headR: Float = squareSize * 0.18
            let head = ModelEntity(mesh: .generateSphere(radius: headR), materials: [material])
            head.position = SIMD3<Float>(0, startY + stemH + headR * 0.6, 0)
            container.addChild(head)

        case .rook:
            let bodyH: Float = 0.024
            let body = ModelEntity(
                mesh: .generateBox(size: SIMD3<Float>(squareSize * 0.46, bodyH, squareSize * 0.46), cornerRadius: 0.002),
                materials: [material]
            )
            body.position = SIMD3<Float>(0, startY + bodyH / 2, 0)
            container.addChild(body)

            let postH: Float = 0.006
            let postSize: Float = squareSize * 0.12
            let postMesh = MeshResource.generateBox(size: SIMD3<Float>(postSize, postH, postSize))
            for dx in [Float(-1), 1] {
                for dz in [Float(-1), 1] {
                    let post = ModelEntity(mesh: postMesh, materials: [material])
                    let offset = squareSize * 0.17
                    post.position = SIMD3<Float>(dx * offset, startY + bodyH + postH / 2, dz * offset)
                    container.addChild(post)
                }
            }

        case .knight:
            let bodyH: Float = 0.020
            let body = ModelEntity(
                mesh: .generateBox(size: SIMD3<Float>(squareSize * 0.36, bodyH, squareSize * 0.42), cornerRadius: 0.003),
                materials: [material]
            )
            body.position = SIMD3<Float>(0, startY + bodyH / 2, 0)
            container.addChild(body)

            let headH: Float = 0.012
            let head = ModelEntity(
                mesh: .generateBox(size: SIMD3<Float>(squareSize * 0.30, headH, squareSize * 0.20), cornerRadius: 0.002),
                materials: [material]
            )
            head.position = SIMD3<Float>(0, startY + bodyH + headH / 2, squareSize * 0.10)
            container.addChild(head)

        case .bishop:
            let coneH: Float = 0.030
            let cone = ModelEntity(
                mesh: .generateCone(height: coneH, radius: squareSize * 0.20),
                materials: [material]
            )
            cone.position = SIMD3<Float>(0, startY + coneH / 2, 0)
            container.addChild(cone)

            let ballR: Float = squareSize * 0.08
            let ball = ModelEntity(mesh: .generateSphere(radius: ballR), materials: [material])
            ball.position = SIMD3<Float>(0, startY + coneH + ballR * 0.4, 0)
            container.addChild(ball)

        case .queen:
            let bodyH: Float = 0.028
            let body = ModelEntity(
                mesh: .generateCylinder(height: bodyH, radius: squareSize * 0.20),
                materials: [material]
            )
            body.position = SIMD3<Float>(0, startY + bodyH / 2, 0)
            container.addChild(body)

            let crownR: Float = squareSize * 0.16
            let crown = ModelEntity(mesh: .generateSphere(radius: crownR), materials: [material])
            crown.position = SIMD3<Float>(0, startY + bodyH + crownR * 0.5, 0)
            container.addChild(crown)

        case .king:
            let bodyH: Float = 0.030
            let body = ModelEntity(
                mesh: .generateCylinder(height: bodyH, radius: squareSize * 0.20),
                materials: [material]
            )
            body.position = SIMD3<Float>(0, startY + bodyH / 2, 0)
            container.addChild(body)

            let armThickness: Float = 0.004
            let armLength: Float = squareSize * 0.20
            let vertical = ModelEntity(
                mesh: .generateBox(size: SIMD3<Float>(armThickness, armLength, armThickness)),
                materials: [material]
            )
            vertical.position = SIMD3<Float>(0, startY + bodyH + armLength / 2, 0)
            container.addChild(vertical)

            let horizontal = ModelEntity(
                mesh: .generateBox(size: SIMD3<Float>(armLength * 0.7, armThickness, armThickness)),
                materials: [material]
            )
            horizontal.position = SIMD3<Float>(0, startY + bodyH + armLength * 0.75, 0)
            container.addChild(horizontal)
        }

        return container
    }
}
