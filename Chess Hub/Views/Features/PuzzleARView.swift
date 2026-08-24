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
        
        arView.renderOptions = [
            .disablePersonOcclusion,
            .disableDepthOfField
        ]
        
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
    private let boardContainer = Entity()
    private let puzzle: Puzzle

    private var pieces: [Square: Entity] = [:]
    private var pieceInfo: [Square: (kind: Piece.Kind, color: Piece.Color)] = [:]
    private var squareEntities: [Square: ModelEntity] = [:]

    static let boardSize: Float   = 0.30
    static let squareSize: Float  = boardSize / 8
    static let boardHeight: Float = 0.006
    static let pieceBaseY: Float  = boardHeight + 0.002

    init(puzzle: Puzzle) {
        self.puzzle = puzzle
        
        root.addChild(boardContainer)
        
        buildBase()
        buildSquares()
        buildCoordinateLabels()
        buildInitialPieces()

        if !puzzle.playerIsWhite {
            boardContainer.orientation = simd_quatf(angle: .pi, axis: SIMD3<Float>(0, 1, 0))
        }
    }

    // MARK: - Static geometry
    private static let borderPadding: Float = 0.030

    private func buildBase() {
        let baseColor = UIColor(red: 0.08, green: 0.06, blue: 0.05, alpha: 1.0)
        let material = SimpleMaterial(color: baseColor, roughness: 0.6, isMetallic: false)
        let mesh = MeshResource.generateBox(
            size: SIMD3<Float>(Self.boardSize + Self.borderPadding, Self.boardHeight, Self.boardSize + Self.borderPadding)
        )
        let base = ModelEntity(mesh: mesh, materials: [material])
        base.position = SIMD3<Float>(0, Self.boardHeight / 2, 0)
        boardContainer.addChild(base)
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
        let material = UnlitMaterial(color: UIColor(red: 0.94, green: 0.86, blue: 0.62, alpha: 1.0))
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
            let rawEntity = ChessPieceEntityFactory.loadPiece(kind: piece.kind, color: piece.color)
            
            let pieceEntity = Entity()
            pieceEntity.addChild(rawEntity)

            let pitch = simd_quatf(angle: -.pi / 2, axis: SIMD3<Float>(1, 0, 0))
            
            let pieceYaw: Float = (piece.color == .white) ? .pi : 0
            let yaw = simd_quatf(angle: pieceYaw, axis: SIMD3<Float>(0, 1, 0))
            
            rawEntity.orientation = yaw * pitch
            
            pieceEntity.position = Self.squarePosition(
                file: piece.square.fileIndex,
                rank: piece.square.rankIndex,
                y: Self.pieceBaseY
            )
            
            boardContainer.addChild(pieceEntity)
            
            pieces[piece.square] = pieceEntity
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

        // Capture
        if let captured = pieces[to] {
            captured.removeFromParent()
            pieces[to] = nil
            pieceInfo[to] = nil
        }

        // Castling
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

        let destPos = Self.squarePosition(file: to.fileIndex, rank: to.rankIndex, y: Self.pieceBaseY)
        piece.move(
            to: Transform(translation: destPos),
            relativeTo: boardContainer,
            duration: duration,
            timingFunction: .easeInOut
        )

        pieces[from] = nil
        pieceInfo[from] = nil

        if let promotion {
            Task { @MainActor in
                let rawPromoted = ChessPieceEntityFactory.loadPiece(kind: promotion, color: info.color)
                
                let promotedContainer = Entity()
                promotedContainer.addChild(rawPromoted)
                
                let pitch = simd_quatf(angle: .pi / 2, axis: SIMD3<Float>(1, 0, 0))
                let pieceYaw: Float = (info.color == .white) ? .pi : 0
                let yaw = simd_quatf(angle: pieceYaw, axis: SIMD3<Float>(0, 1, 0))
                rawPromoted.orientation = yaw * pitch
                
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

    // MARK: - Last-move highlight
    private func highlightLastMove(from: Square, to: Square) {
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
    @MainActor
        static func loadPiece(kind: Piece.Kind, color: Piece.Color) -> Entity {
            let name = assetName(for: kind, color: color)
            
            do {
                let entity = try Entity.load(named: name)
                entity.scale *= SIMD3<Float>(repeating: 0.80)
                
                return entity
            } catch {
                print("❌ Failed to load 3D model: \(name) — error: \(error)")
                let fallbackMesh = MeshResource.generateBox(size: 0.02)
                let fallbackMat = SimpleMaterial(color: color == .white ? .white : .black, roughness: 0.5, isMetallic: false)
                return ModelEntity(mesh: fallbackMesh, materials: [fallbackMat])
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
