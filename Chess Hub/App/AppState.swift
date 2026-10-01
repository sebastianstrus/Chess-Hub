import SwiftUI
import Combine

// MARK: - App State

class AppState: ObservableObject {
    @Published var hasSeenOnboarding: Bool {
        didSet { UserDefaults.standard.set(hasSeenOnboarding, forKey: "hasSeenOnboarding") }
    }
    @Published var showSplash: Bool = true
    
    @Published var soundEnabled: Bool {
        didSet {
            UserDefaults.standard.set(soundEnabled, forKey: "soundEnabled")
            SoundManager.shared.soundEnabled = soundEnabled
        }
    }
    
    @Published var failureSoundEnabled: Bool {
        didSet {
            UserDefaults.standard.set(failureSoundEnabled, forKey: "failureSoundEnabled")
            SoundManager.shared.failureSoundEnabled = failureSoundEnabled
        }
    }
    
    @Published var successSoundEnabled: Bool {
        didSet {
            UserDefaults.standard.set(successSoundEnabled, forKey: "successSoundEnabled")
            SoundManager.shared.successSoundEnabled = successSoundEnabled
        }
    }
    
    @Published var dailyReminderEnabled: Bool = false

    @Published var dailyReminderTime: Date = Date()

    @Published var boardTheme: DS.BoardTheme {
        didSet {
            UserDefaults.standard.set(boardTheme.rawValue, forKey: "boardTheme")
            SharedStorage.writeBoardTheme(boardTheme.rawValue)
            SharedStorage.reloadWidgetTimelines()
        }
    }

    @Published var pieceSet: DS.PieceSet {
        didSet {
            UserDefaults.standard.set(pieceSet.rawValue, forKey: "pieceSet")
            SharedStorage.writePieceSet(pieceSet.rawValue)
            SharedStorage.reloadWidgetTimelines()
        }
    }

    @Published var autoAdvanceEnabled: Bool {
        didSet { UserDefaults.standard.set(autoAdvanceEnabled, forKey: "autoAdvanceEnabled") }
    }

    /// Set from `.onOpenURL` when the user taps the widget or the daily
    /// puzzle notification. `RootView` observes this and presents the
    /// daily puzzle over whatever is currently on screen.
    @Published var showDailyPuzzle: Bool = false

    /// Set when the user triggers the "Open Augmented Reality" App Intent
    /// via Siri or the Shortcuts app. `RootView` observes this and presents
    /// an AR puzzle over whatever is currently on screen.
    @Published var showARPuzzle: Bool = false

    /// Set when the user triggers the "Open Puzzle Rush" App Intent via Siri
    /// or the Shortcuts app. `RootView` observes this and presents Puzzle
    /// Rush over whatever is currently on screen.
    @Published var showPuzzleRush: Bool = false

    func handleDeepLink(_ url: URL) {
        guard url.scheme == SharedStorage.deepLinkScheme else { return }
        // Accept both chesshub://daily-puzzle and chesshub:///daily-puzzle
        let target = url.host ?? url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if target == "daily-puzzle" {
            showDailyPuzzle = true
        }
    }
    
    // Toggle daily reminder with permission handling
    // Completion parameter: shouldShowAlert (true = show "go to settings" alert)
    func toggleDailyReminder(_ enabled: Bool, completion: ((Bool) -> Void)? = nil) {
        if enabled {
            // Request permission first, then enable
            NotificationManager.shared.requestPermissionAndSchedule(at: dailyReminderTime) { [weak self] granted, wasPreviouslyDenied in
                DispatchQueue.main.async {
                    if granted {
                        self?.dailyReminderEnabled = true
                        UserDefaults.standard.set(true, forKey: "dailyReminderEnabled")
                        completion?(false) // Don't show alert
                    } else {
                        self?.dailyReminderEnabled = false
                        UserDefaults.standard.set(false, forKey: "dailyReminderEnabled")
                        // Only show alert if permission was previously denied
                        completion?(wasPreviouslyDenied)
                    }
                }
            }
        } else {
            dailyReminderEnabled = false
            UserDefaults.standard.set(false, forKey: "dailyReminderEnabled")
            NotificationManager.shared.cancelDailyReminder()
            completion?(false) // Don't show alert
        }
    }
    
    // Update reminder time
    func updateReminderTime(_ time: Date) {
        dailyReminderTime = time
        if let encoded = try? JSONEncoder().encode(time) {
            UserDefaults.standard.set(encoded, forKey: "dailyReminderTime")
        }
        // Reschedule with new time if reminder is enabled
        if dailyReminderEnabled {
            NotificationManager.shared.requestPermissionAndSchedule(at: time) { _, _ in }
        }
    }

    init() {
        self.hasSeenOnboarding = UserDefaults.standard.bool(forKey: "hasSeenOnboarding")
        
        // Sound is enabled by default
        if UserDefaults.standard.object(forKey: "soundEnabled") == nil {
            self.soundEnabled = true
            UserDefaults.standard.set(true, forKey: "soundEnabled")
        } else {
            self.soundEnabled = UserDefaults.standard.bool(forKey: "soundEnabled")
        }
        
        // Failure sound is enabled by default
        if UserDefaults.standard.object(forKey: "failureSoundEnabled") == nil {
            self.failureSoundEnabled = true
            UserDefaults.standard.set(true, forKey: "failureSoundEnabled")
        } else {
            self.failureSoundEnabled = UserDefaults.standard.bool(forKey: "failureSoundEnabled")
        }
        
        // Success sound is enabled by default
        if UserDefaults.standard.object(forKey: "successSoundEnabled") == nil {
            self.successSoundEnabled = true
            UserDefaults.standard.set(true, forKey: "successSoundEnabled")
        } else {
            self.successSoundEnabled = UserDefaults.standard.bool(forKey: "successSoundEnabled")
        }
        
        // Daily reminder time - default to 9:00 AM
        if let data = UserDefaults.standard.data(forKey: "dailyReminderTime"),
           let decoded = try? JSONDecoder().decode(Date.self, from: data) {
            self.dailyReminderTime = decoded
        } else {
            // Create default time: 9:00 AM
            var components = DateComponents()
            components.hour = 9
            components.minute = 0
            self.dailyReminderTime = Calendar.current.date(from: components) ?? Date()
        }
        
        // Daily reminder is disabled by default (user must opt-in)
        self.dailyReminderEnabled = UserDefaults.standard.bool(forKey: "dailyReminderEnabled")

        // Board theme - default to Wood (matches the previous hardcoded look)
        if let raw = UserDefaults.standard.string(forKey: "boardTheme"),
           let theme = DS.BoardTheme(rawValue: raw) {
            self.boardTheme = theme
        } else {
            self.boardTheme = .wood
        }

        // Piece set - default to cburnett (the previous hardcoded look)
        if let raw = UserDefaults.standard.string(forKey: "pieceSet"),
           let set = DS.PieceSet(rawValue: raw) {
            self.pieceSet = set
        } else {
            self.pieceSet = .cburnett
        }

        // Auto-advance is disabled by default (user must opt-in)
        self.autoAdvanceEnabled = UserDefaults.standard.bool(forKey: "autoAdvanceEnabled")

        // Seed shared storage so the widget reflects the current theme.
        SharedStorage.writeBoardTheme(self.boardTheme.rawValue)
        SharedStorage.writePieceSet(self.pieceSet.rawValue)

        // Sync with SoundManager
        SoundManager.shared.soundEnabled = soundEnabled
        SoundManager.shared.failureSoundEnabled = failureSoundEnabled
        SoundManager.shared.successSoundEnabled = successSoundEnabled
        
        // Request permission and schedule reminder if enabled
        if dailyReminderEnabled {
            NotificationManager.shared.requestPermissionAndSchedule(at: dailyReminderTime) { _, _ in }
        }

        // Route the "Open Daily Puzzle" App Intent (Siri / Shortcuts) through
        // the same presentation path used by the widget deep link.
        NotificationCenter.default.addObserver(
            forName: .openDailyPuzzleIntent,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.showDailyPuzzle = true
        }

        // Route the "Open Augmented Reality" App Intent (Siri / Shortcuts).
        NotificationCenter.default.addObserver(
            forName: .openARPuzzleIntent,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.showARPuzzle = true
        }

        // Route the "Open Puzzle Rush" App Intent (Siri / Shortcuts).
        NotificationCenter.default.addObserver(
            forName: .openPuzzleRushIntent,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.showPuzzleRush = true
        }
    }
}

// MARK: - Root View

struct RootView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        ZStack {
            if appState.showSplash {
                SplashView()
                    .transition(.opacity)
                    .zIndex(2)
            } else if !appState.hasSeenOnboarding {
                OnboardingView()
                    .transition(.asymmetric(
                        insertion: .opacity,
                        removal: .move(edge: .leading).combined(with: .opacity)
                    ))
                    .zIndex(1)
            } else {
                MainTabView()
                    .transition(.opacity)
                    .zIndex(0)
            }
        }
        .animation(.easeInOut(duration: 0.6), value: appState.showSplash)
        .animation(.easeInOut(duration: 0.5), value: appState.hasSeenOnboarding)
        .fullScreenCover(isPresented: $appState.showDailyPuzzle) {
            DailyPuzzleDeepLinkDestination()
        }
        .fullScreenCover(isPresented: $appState.showARPuzzle) {
            ARPuzzleDeepLinkDestination()
        }
        .fullScreenCover(isPresented: $appState.showPuzzleRush) {
            PuzzleRushDeepLinkDestination()
        }
    }
}

// MARK: - Daily Puzzle Deep Link Destination

/// Presented modally when the user opens the app via the widget tap or
/// the daily puzzle notification. Waits for `PuzzleStore` to finish
/// loading and then shows the daily puzzle inside its own navigation
/// stack.
struct DailyPuzzleDeepLinkDestination: View {
    @Environment(PuzzleStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if let puzzle = store.dailyPuzzle {
                    PuzzleSolverView(puzzle: puzzle)
                } else {
                    ZStack {
                        DS.Colors.background.ignoresSafeArea()
                        ProgressView()
                            .tint(DS.Colors.gold)
                    }
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .foregroundColor(DS.Colors.textSecondary)
                    }
                }
            }
        }
    }
}

// MARK: - AR Puzzle Deep Link Destination

/// Presented modally when the user triggers the "Open Augmented Reality"
/// App Intent via Siri or the Shortcuts app. Picks a random unsolved
/// puzzle (same selection logic as `ARPuzzleCard`) once the store has
/// finished loading, then shows it in AR. `PuzzleARView` manages its own
/// dismiss control, so no extra chrome is needed here.
struct ARPuzzleDeepLinkDestination: View {
    @Environment(PuzzleStore.self) private var store
    @State private var puzzle: Puzzle?

    var body: some View {
        Group {
            if let puzzle {
                PuzzleARView(puzzle: puzzle)
            } else {
                ZStack {
                    DS.Colors.background.ignoresSafeArea()
                    ProgressView()
                        .tint(DS.Colors.gold)
                }
            }
        }
        .onAppear { pickPuzzleIfNeeded() }
        .onChange(of: store.puzzles.count) { _, _ in pickPuzzleIfNeeded() }
    }

    private func pickPuzzleIfNeeded() {
        guard puzzle == nil else { return }
        let unsolved = store.puzzles.filter { !store.isSolved($0.id) }
        puzzle = unsolved.randomElement() ?? store.puzzles.randomElement()
    }
}

// MARK: - Puzzle Rush Deep Link Destination

/// Presented modally when the user triggers the "Open Puzzle Rush" App
/// Intent via Siri or the Shortcuts app. `PuzzleRushView` manages its own
/// navigation stack and dismiss control, so it can be shown as-is.
struct PuzzleRushDeepLinkDestination: View {
    @Environment(PuzzleStore.self) private var store

    var body: some View {
        PuzzleRushView(store: store)
    }
}
