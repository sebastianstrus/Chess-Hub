import Foundation
import Observation

// MARK: - Solved Filter

enum SolvedFilter: String, CaseIterable, Identifiable {
    case all
    case unsolved
    case solved

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .all:      return L( "All")
        case .unsolved: return L( "Unsolved")
        case .solved:   return L( "Solved")
        }
    }

    var icon: String {
        switch self {
        case .all:      return "square.stack.3d.up"
        case .unsolved: return "circle.dashed"
        case .solved:   return "checkmark.circle.fill"
        }
    }
}

// MARK: - Accuracy Time Range

enum AccuracyTimeRange: String, CaseIterable, Identifiable {
    case hour
    case day
    case week
    case month
    case all

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .hour:  return L( "statistics.accuracy.hour")
        case .day:   return L( "statistics.accuracy.day")
        case .week:  return L( "statistics.accuracy.week")
        case .month: return L( "statistics.accuracy.month")
        case .all:   return L( "statistics.accuracy.all")
        }
    }

    /// Lookback interval in seconds. `nil` means all-time.
    var interval: TimeInterval? {
        switch self {
        case .hour:  return 3_600
        case .day:   return 86_400
        case .week:  return 86_400 * 7
        case .month: return 86_400 * 30
        case .all:   return nil
        }
    }
}

// MARK: - Activity Granularity

enum ActivityGranularity: String, CaseIterable, Identifiable {
    case day
    case week
    case month

    var id: String { rawValue }

    /// Reuses the existing accuracy-range strings since both pickers show
    /// the same plain "Day" / "Week" / "Month" words.
    var displayName: String {
        switch self {
        case .day:   return L( "statistics.accuracy.day")
        case .week:  return L( "statistics.accuracy.week")
        case .month: return L( "statistics.accuracy.month")
        }
    }

    var calendarComponent: Calendar.Component {
        switch self {
        case .day:   return .day
        case .week:  return .weekOfYear
        case .month: return .month
        }
    }
}

// MARK: - Activity Bucket

struct ActivityBucket: Identifiable {
    let id: Date
    let date: Date
    let count: Int
}

// MARK: - Move Attempt

struct MoveAttempt: Codable {
    let date: Date
    let correct: Bool
}

// MARK: - Rating Range

enum RatingRange: String, CaseIterable, Identifiable {
    case all = "All Levels"
    case beginner = "600-1200"
    case intermediate = "1200-1600"
    case advanced = "1600-2000"
    case expert = "2000-2400"
    case master = "2400-2800"
    case grandmaster = "2800+"

    var id: String { rawValue }

    var range: ClosedRange<Int> {
        switch self {
        case .all: return 0...9999
        case .beginner: return 600...1200
        case .intermediate: return 1200...1600
        case .advanced: return 1600...2000
        case .expert: return 2000...2400
        case .master: return 2400...2800
        case .grandmaster: return 2800...9999
        }
    }

    func contains(_ rating: Int) -> Bool {
        range.contains(rating)
    }

    var displayName: String {
        switch self {
        case .all: return L( "All Levels")
        default: return rawValue
        }
    }

    var icon: String {
        switch self {
        case .all: return "square.grid.2x2"
        case .beginner: return "leaf.fill"
        case .intermediate: return "star.fill"
        case .advanced: return "flame"
        case .expert: return "flame.fill"
        case .master: return "crown.fill"
        case .grandmaster: return "trophy.fill"
        }
    }
}

// MARK: - PuzzleStore

@Observable
class PuzzleStore {

    // MARK: State
    private(set) var puzzles: [Puzzle] = []
    private(set) var isLoading = true

    private(set) var solvedIDs: Set<String> = []
    private(set) var favoriteIDs: Set<String> = []
    private(set) var recentlySolvedIDs: [String] = []

    /// Per-day count of puzzles solved for the first time, keyed by a
    /// "yyyy-MM-dd" day string in the device's current calendar. Unlike
    /// `moveAttempts`/`hintUses`, this is never pruned — it backs the
    /// activity chart, which lets the user scroll arbitrarily far back
    /// through their entire solving history.
    private(set) var dailySolvedCounts: [String: Int] = [:]

    /// Rolling window of individual move attempts (kept for ~last 31 days) used
    /// to compute accuracy across recent time windows.
    private(set) var moveAttempts: [MoveAttempt] = []

    /// All-time counters kept independently so the "all time" accuracy stays
    /// accurate even after old attempts are pruned from the rolling window.
    private(set) var allTimeCorrectMoves: Int = 0
    private(set) var allTimeTotalMoves: Int = 0

    /// Rolling window of hint usages (kept for ~last 31 days) used to compute
    /// hints used across recent time windows.
    private(set) var hintUses: [Date] = []

    /// All-time hint counter kept independently so the "all time" hints stat
    /// stays accurate even after old entries are pruned from the rolling window.
    private(set) var allTimeHintsUsed: Int = 0

    /// Total number of puzzles solved through the AR view. Counts every
    /// successful completion (including replays), not just unique puzzles.
    private(set) var arSolvedCount: Int = 0

    /// Total number of puzzles solved through the large interactive daily
    /// puzzle widget. Mirrored from the App Group so widget-side solves
    /// are reflected without requiring the app to be foregrounded first.
    private(set) var widgetSolvedCount: Int = 0

    /// The puzzle chosen as today's daily. Cached in memory so views observe
    /// changes; persisted via App Group storage so the widget stays in sync.
    private(set) var dailyPuzzle: Puzzle?

    /// Start-of-day date on which today's daily puzzle was solved. `nil`
    /// means the current daily has not been solved. Tracked separately from
    /// `solvedIDs` so a puzzle solved in another context (library, rush)
    /// doesn't make the daily appear pre-solved when the rotation reuses it.
    private(set) var dailyPuzzleSolvedDate: Date?

    /// Cached total counts per lichess theme key — computed once when puzzles load.
    private var themeCounts: [String: Int] = [:]

    /// Cached solved counts per lichess theme key. Rebuilt when puzzles load
    /// and updated incrementally on markSolved / resetProgress so the
    /// statistics view doesn't re-scan every puzzle per category row.
    private var solvedThemeCounts: [String: Int] = [:]

    /// Bridges solved puzzles, recently-solved order, and favorites with
    /// the paired iPhone/Watch app. Move accuracy, hints, and AR/widget
    /// counters stay device-local by design.
    private let connectivity = WatchConnectivityManager.shared

    /// Timestamp of the most recent local "reset progress". Broadcast
    /// alongside solved/favorite state so the paired device can tell a
    /// reset apart from an ordinary sync and wipe its own shared solved
    /// state too, instead of re-merging the old solved set back in.
    private var sharedStatsResetAt: Date?

    // Rating filter
    var ratingFilter: RatingRange = .all

    // Solved filter
    var solvedFilter: SolvedFilter = .all

    // MARK: Init
    init() {
        loadProgress()
        load()

        connectivity.addContextHandler { [weak self] context in
            DispatchQueue.main.async {
                self?.mergeRemoteContext(context)
            }
        }
        connectivity.activate()
        broadcastSharedStats()
    }

    /// Theme keys a puzzle counts toward, including the synthetic
    /// "otherEndgame" / "otherMiddlegame" catch-all keys when the puzzle is
    /// tagged with that phase but has no more specific recognized motif.
    /// Used to keep `themeCounts` / `solvedThemeCounts` in sync with the
    /// exclusive filtering `puzzles(forTheme:)` applies for those two cases.
    private static let dayKeyFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private static func dayKey(for date: Date) -> String {
        dayKeyFormatter.string(from: date)
    }

    private static func effectiveThemeKeys(for puzzle: Puzzle) -> [String] {
        var keys = puzzle.themes
        let specificKeys = PuzzleTheme.specificTacticalKeys
        let isSpecific = !Set(keys).isDisjoint(with: specificKeys)
        if !isSpecific {
            if keys.contains("endgame") { keys.append("otherEndgame") }
            if keys.contains("middlegame") { keys.append("otherMiddlegame") }
        }
        return keys
    }

    /// Rebuilds `solvedThemeCounts` from scratch against the current
    /// `puzzles` and `solvedIDs`. Used after a Watch Connectivity merge
    /// (rather than incrementing counts one theme at a time) so a batch
    /// of newly-merged solves can't double count.
    private func recomputeSolvedThemeCounts() {
        var counts: [String: Int] = [:]
        for puzzle in puzzles where solvedIDs.contains(puzzle.id) {
            for theme in Self.effectiveThemeKeys(for: puzzle) {
                counts[theme, default: 0] += 1
            }
        }
        solvedThemeCounts = counts
    }

    // MARK: - Queries

    func puzzles(forTheme theme: PuzzleTheme) -> [Puzzle] {
        var filtered: [Puzzle]

        if theme == .favorites {
            filtered = puzzles.filter { favoriteIDs.contains($0.id) }
        } else if theme == .otherEndgame || theme == .otherMiddlegame {
            let phaseKey = theme == .otherEndgame ? "endgame" : "middlegame"
            let specificKeys = PuzzleTheme.specificTacticalKeys
            filtered = puzzles.filter {
                $0.themes.contains(phaseKey) && Set($0.themes).isDisjoint(with: specificKeys)
            }
        } else {
            filtered = puzzles.filter { $0.themes.contains(theme.lichessKey) }
        }
        
        // Apply rating filter
        if ratingFilter != .all {
            filtered = filtered.filter { ratingFilter.contains($0.rating) }
        }

        // Apply solved filter
        switch solvedFilter {
        case .all:
            break
        case .unsolved:
            filtered = filtered.filter { !solvedIDs.contains($0.id) }
        case .solved:
            filtered = filtered.filter { solvedIDs.contains($0.id) }
        }

        return filtered
    }

    func count(forTheme theme: PuzzleTheme) -> Int {
        puzzles(forTheme: theme).count
    }
    
    func totalCount(forTheme theme: PuzzleTheme) -> Int {
        if theme == .favorites {
            return favoriteIDs.count
        }
        return themeCounts[theme.lichessKey] ?? 0
    }

    func solvedCount(forTheme theme: PuzzleTheme) -> Int {
        if theme == .favorites {
            return favoriteIDs.intersection(solvedIDs).count
        }
        return solvedThemeCounts[theme.lichessKey] ?? 0
    }

    var totalPuzzles: Int { puzzles.count }
    
    var allFavorites: [Puzzle] {
        puzzles.filter { favoriteIDs.contains($0.id) }
    }
    
    var recentlySolved: [Puzzle] {
        let puzzleDict = Dictionary(uniqueKeysWithValues: puzzles.map { ($0.id, $0) })
        return recentlySolvedIDs.prefix(20).compactMap { puzzleDict[$0] }
    }
    
    func nextPuzzle(after currentPuzzle: Puzzle, in theme: PuzzleTheme?) -> Puzzle? {
        guard let theme = theme else { return nil }
        
        let puzzlesInTheme = puzzles(forTheme: theme)
        guard let currentIndex = puzzlesInTheme.firstIndex(where: { $0.id == currentPuzzle.id }) else {
            return puzzlesInTheme.first
        }
        
        // Find next unsolved puzzle in the list
        let remainingPuzzles = puzzlesInTheme.suffix(from: currentIndex + 1)
        if let nextUnsolved = remainingPuzzles.first(where: { !solvedIDs.contains($0.id) }) {
            return nextUnsolved
        }
        
        // If no unsolved puzzles after current, wrap to beginning
        return puzzlesInTheme.first(where: { !solvedIDs.contains($0.id) })
    }

    func isSolved(_ id: String) -> Bool { solvedIDs.contains(id) }
    func isFavorite(_ id: String) -> Bool { favoriteIDs.contains(id) }

    func puzzle(byID id: String) -> Puzzle? {
        let trimmed = id.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return puzzles.first { $0.id.caseInsensitiveCompare(trimmed) == .orderedSame }
    }

    // MARK: - Mutations

    func markSolved(_ id: String) {
        let (inserted, _) = solvedIDs.insert(id)
        if inserted, let puzzle = puzzles.first(where: { $0.id == id }) {
            for theme in Self.effectiveThemeKeys(for: puzzle) {
                solvedThemeCounts[theme, default: 0] += 1
            }
        }
        if inserted {
            dailySolvedCounts[Self.dayKey(for: Date()), default: 0] += 1
        }

        // Remove if already in list (to avoid duplicates)
        recentlySolvedIDs.removeAll { $0 == id }
        // Add to beginning of list
        recentlySolvedIDs.insert(id, at: 0)
        // Keep only last 100 (we show 20, but store more for safety)
        if recentlySolvedIDs.count > 100 {
            recentlySolvedIDs = Array(recentlySolvedIDs.prefix(100))
        }
        
        saveProgress()

        // If the user just solved today's daily puzzle, record today's date
        // so the "Completed today" state is bound to the daily flow rather
        // than the global solved set. Also refresh the widget.
        if let daily = dailyPuzzle, daily.id == id {
            let today = Calendar.current.startOfDay(for: Date())
            dailyPuzzleSolvedDate = today
            UserDefaults.standard.set(today, forKey: dailySolvedDateKey)
            SharedStorage.writeDailySolvedDate(today)
            SharedStorage.reloadWidgetTimelines()
        }
    }

    /// Reverts today's daily puzzle back to unsolved, undoing the credit
    /// `markSolved` gave it (if any) so the puzzle library, favorites, and
    /// stats all agree with the widget's reset state. Triggered when the
    /// again-button in the interactive widget resets the daily puzzle.
    /// Move-accuracy history is left untouched — it's a record of attempts
    /// actually made, not something a "solve again" reset should erase.
    private func unmarkDailyPuzzleSolved() {
        dailyPuzzleSolvedDate = nil
        UserDefaults.standard.removeObject(forKey: dailySolvedDateKey)
        SharedStorage.writeDailySolvedDate(nil)

        guard let daily = dailyPuzzle, solvedIDs.contains(daily.id) else { return }
        solvedIDs.remove(daily.id)
        for theme in Self.effectiveThemeKeys(for: daily) {
            if let count = solvedThemeCounts[theme] {
                solvedThemeCounts[theme] = max(0, count - 1)
            }
        }
        recentlySolvedIDs.removeAll { $0 == daily.id }
        saveProgress()
    }

    /// Marks a puzzle solved and credits it to the AR-mode counter. Every
    /// successful completion counts — replaying an already-solved puzzle in
    /// AR still increments the stat since it reflects AR engagement, not
    /// unique progression.
    func markSolvedInAR(_ id: String) {
        arSolvedCount += 1
        UserDefaults.standard.set(arSolvedCount, forKey: arSolvedCountKey)
        markSolved(id)
    }

    func recordMoveAttempt(correct: Bool) {
        let attempt = MoveAttempt(date: Date(), correct: correct)
        moveAttempts.append(attempt)
        allTimeTotalMoves += 1
        if correct { allTimeCorrectMoves += 1 }

        // Keep the rolling window bounded: prune anything older than 31 days.
        let cutoff = Date().addingTimeInterval(-86_400 * 31)
        if let firstFresh = moveAttempts.firstIndex(where: { $0.date >= cutoff }),
           firstFresh > 0 {
            moveAttempts.removeFirst(firstFresh)
        }

        saveMoveAttempts()
    }

    /// Returns (correctMoves, totalMoves) within the given time range.
    func accuracy(in range: AccuracyTimeRange) -> (correct: Int, total: Int) {
        guard let interval = range.interval else {
            return (allTimeCorrectMoves, allTimeTotalMoves)
        }
        let cutoff = Date().addingTimeInterval(-interval)
        var correct = 0
        var total = 0
        for attempt in moveAttempts where attempt.date >= cutoff {
            total += 1
            if attempt.correct { correct += 1 }
        }
        return (correct, total)
    }

    /// Records a single hint usage. Only the first tap of a progressive hint
    /// chain should invoke this — subsequent taps that just reveal more of the
    /// same hint don't count as additional uses.
    func recordHintUsed() {
        hintUses.append(Date())
        allTimeHintsUsed += 1

        // Keep the rolling window bounded: prune anything older than 31 days.
        let cutoff = Date().addingTimeInterval(-86_400 * 31)
        if let firstFresh = hintUses.firstIndex(where: { $0 >= cutoff }),
           firstFresh > 0 {
            hintUses.removeFirst(firstFresh)
        }

        saveHintUses()
    }

    /// Returns the number of hints used within the given time range.
    func hintsUsed(in range: AccuracyTimeRange) -> Int {
        guard let interval = range.interval else { return allTimeHintsUsed }
        let cutoff = Date().addingTimeInterval(-interval)
        return hintUses.reduce(into: 0) { count, date in
            if date >= cutoff { count += 1 }
        }
    }

    /// Returns zero-filled activity buckets for the given granularity,
    /// spanning from the first recorded solve to today (oldest first) so
    /// the activity chart can scroll back through the user's entire
    /// history rather than a fixed recent window.
    func activity(granularity: ActivityGranularity) -> [ActivityBucket] {
        let calendar = Calendar.current
        let entries: [(date: Date, count: Int)] = dailySolvedCounts.compactMap { key, count in
            Self.dayKeyFormatter.date(from: key).map { ($0, count) }
        }
        guard let first = entries.map(\.date).min() else { return [] }
        let today = calendar.startOfDay(for: Date())

        func bucketStart(for date: Date) -> Date {
            switch granularity {
            case .day:
                return calendar.startOfDay(for: date)
            case .week:
                return calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date))!
            case .month:
                return calendar.date(from: calendar.dateComponents([.year, .month], from: date))!
            }
        }

        var counts: [Date: Int] = [:]
        for entry in entries {
            counts[bucketStart(for: entry.date), default: 0] += entry.count
        }

        var buckets: [ActivityBucket] = []
        var cursor = bucketStart(for: first)
        let end = bucketStart(for: today)
        while cursor <= end {
            buckets.append(ActivityBucket(id: cursor, date: cursor, count: counts[cursor] ?? 0))
            cursor = calendar.date(byAdding: granularity.calendarComponent, value: 1, to: cursor)!
        }
        return buckets
    }

    func toggleFavorite(_ id: String) {
        if favoriteIDs.contains(id) {
            favoriteIDs.remove(id)
        } else {
            favoriteIDs.insert(id)
        }
        saveFavorites()
    }

    func resetProgress() {
        solvedIDs.removeAll()
        solvedThemeCounts.removeAll()
        recentlySolvedIDs.removeAll()
        dailySolvedCounts.removeAll()
        moveAttempts.removeAll()
        allTimeCorrectMoves = 0
        allTimeTotalMoves = 0
        hintUses.removeAll()
        allTimeHintsUsed = 0
        arSolvedCount = 0
        widgetSolvedCount = 0
        UserDefaults.standard.removeObject(forKey: arSolvedCountKey)
        UserDefaults.standard.removeObject(forKey: hintUsesKey)
        UserDefaults.standard.removeObject(forKey: allTimeHintsUsedKey)
        SharedStorage.writeWidgetSolvedCount(0)
        dailyPuzzleSolvedDate = nil
        UserDefaults.standard.removeObject(forKey: dailySolvedDateKey)
        SharedStorage.writeDailySolvedDate(nil)
        // Wipe the interactive widget's saved position + solved flag so the
        // daily puzzle returns to its starting position after a reset.
        SharedStorage.writeWidgetPuzzleProgress(nil)
        // Stamp and broadcast a reset timestamp so the paired device wipes
        // its shared solved state too, instead of re-merging the old
        // solved set back in on its next sync.
        sharedStatsResetAt = Date()
        UserDefaults.standard.set(sharedStatsResetAt, forKey: sharedStatsResetAtKey)
        saveProgress()
        saveMoveAttempts()
        SharedStorage.reloadWidgetTimelines()
    }

    // MARK: - Stats

    var totalSolved: Int { solvedIDs.count }
    var totalFavorites: Int { favoriteIDs.count }
    
    // MARK: - Daily Puzzle

    var isDailyPuzzleSolved: Bool {
        guard let solved = dailyPuzzleSolvedDate else { return false }
        return Calendar.current.isDate(solved, inSameDayAs: Date())
    }

    /// Ensures `dailyPuzzle` reflects today's puzzle. If the cached snapshot
    /// is from a previous day (or missing), picks a new one — preferring
    /// puzzles the user has not yet solved, falling back to any puzzle when
    /// all have been solved — and publishes it to shared storage so the
    /// widget updates too. Safe to call repeatedly; a no-op when nothing
    /// needs to change.
    func refreshDailyPuzzleIfNeeded() {
        guard !puzzles.isEmpty else { return }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        // Reuse the stored snapshot if it still represents today.
        if let snapshot = SharedStorage.readDailyPuzzle(),
           calendar.isDate(snapshot.date, inSameDayAs: today),
           let existing = puzzles.first(where: { $0.id == snapshot.id }) {
            if dailyPuzzle?.id != existing.id {
                dailyPuzzle = existing
            }
            return
        }

        // A new day (or first launch): pick a new daily.
        let unsolved = puzzles.filter { !solvedIDs.contains($0.id) }
        let pool = unsolved.isEmpty ? puzzles : unsolved
        guard !pool.isEmpty else { return }

        let referenceDate = calendar.date(from: DateComponents(year: 2024, month: 1, day: 1))!
        let daysSinceReference = calendar.dateComponents([.day], from: referenceDate, to: today).day ?? 0
        let index = abs(daysSinceReference) % pool.count
        let selected = pool[index]

        dailyPuzzle = selected

        // A new day starts unsolved regardless of prior state.
        dailyPuzzleSolvedDate = nil
        UserDefaults.standard.removeObject(forKey: dailySolvedDateKey)
        SharedStorage.writeDailySolvedDate(nil)

        let snapshot = DailyPuzzleSnapshot(
            id: selected.id,
            fen: selected.fen,
            rating: selected.rating,
            playerIsWhite: selected.playerIsWhite,
            date: today,
            moves: selected.moves,
            themes: selected.themes
        )
        let previous = SharedStorage.readDailyPuzzle()
        SharedStorage.writeDailyPuzzle(snapshot)
        if previous != snapshot {
            // A new daily puzzle invalidates any prior interactive widget progress.
            SharedStorage.writeWidgetPuzzleProgress(nil)
            SharedStorage.reloadWidgetTimelines()
        }
    }

    // MARK: - Load JSON

    private func load() {
        guard let url = Bundle.main.url(forResource: "puzzles_test", withExtension: "json"),
              let data = try? Data(contentsOf: url) else {
            isLoading = false
            return
        }
        DispatchQueue.global(qos: .userInitiated).async {
            let decoded = (try? JSONDecoder().decode([Puzzle].self, from: data)) ?? []
            var counts: [String: Int] = [:]
            for puzzle in decoded {
                for theme in Self.effectiveThemeKeys(for: puzzle) {
                    counts[theme, default: 0] += 1
                }
            }
            DispatchQueue.main.async {
                self.puzzles = decoded
                self.themeCounts = counts
                // Recomputed against the current `solvedIDs` (rather than a
                // snapshot captured before this async decode started) so a
                // Watch Connectivity merge that lands mid-load isn't lost.
                self.recomputeSolvedThemeCounts()
                self.isLoading = false
                self.refreshDailyPuzzleIfNeeded()
                // `dailyPuzzle` is only available once the JSON has decoded,
                // so run sync here too — otherwise a cold launch after a
                // widget-side completion would never credit the stats.
                self.syncFromSharedStorage()
            }
        }
    }

    // MARK: - Persistence

    private let solvedKey   = "solvedPuzzleIDs"
    private let favoritesKey = "favoritePuzzleIDs"
    private let recentlySolvedKey = "recentlySolvedPuzzleIDs"
    private let dailySolvedCountsKey = "dailySolvedCounts"
    private let dailySolvedDateKey = "dailyPuzzleSolvedDate"
    private let moveAttemptsKey = "moveAttempts"
    private let allTimeCorrectKey = "allTimeCorrectMoves"
    private let allTimeTotalKey = "allTimeTotalMoves"
    private let arSolvedCountKey = "arSolvedCount"
    private let hintUsesKey = "hintUses"
    private let allTimeHintsUsedKey = "allTimeHintsUsed"
    private let dailyResetSeenKey = "dailyPuzzleResetSeenAt"
    private let sharedStatsResetAtKey = "sharedStatsResetAt"

    private func saveProgress() {
        UserDefaults.standard.set(Array(solvedIDs), forKey: solvedKey)
        UserDefaults.standard.set(recentlySolvedIDs, forKey: recentlySolvedKey)
        if let data = try? JSONEncoder().encode(dailySolvedCounts) {
            UserDefaults.standard.set(data, forKey: dailySolvedCountsKey)
        }
        // Mirror solved IDs into the App Group so the widget can read them.
        SharedStorage.writeSolvedIDs(solvedIDs)
        broadcastSharedStats()
    }

    private func saveMoveAttempts() {
        if let data = try? JSONEncoder().encode(moveAttempts) {
            UserDefaults.standard.set(data, forKey: moveAttemptsKey)
        }
        UserDefaults.standard.set(allTimeCorrectMoves, forKey: allTimeCorrectKey)
        UserDefaults.standard.set(allTimeTotalMoves, forKey: allTimeTotalKey)
    }

    private func saveHintUses() {
        if let data = try? JSONEncoder().encode(hintUses) {
            UserDefaults.standard.set(data, forKey: hintUsesKey)
        }
        UserDefaults.standard.set(allTimeHintsUsed, forKey: allTimeHintsUsedKey)
    }

    private func loadProgress() {
        solvedIDs   = Set(UserDefaults.standard.stringArray(forKey: solvedKey) ?? [])
        favoriteIDs = Set(UserDefaults.standard.stringArray(forKey: favoritesKey) ?? [])
        recentlySolvedIDs = UserDefaults.standard.stringArray(forKey: recentlySolvedKey) ?? []

        if let data = UserDefaults.standard.data(forKey: dailySolvedCountsKey),
           let decoded = try? JSONDecoder().decode([String: Int].self, from: data) {
            dailySolvedCounts = decoded
        }

        // Take the more recent of local vs App Group. The widget only writes
        // to the App Group, so ignoring it here would drop a widget-side
        // completion; blindly overwriting the App Group with the local
        // value below would clobber it.
        let localDate = UserDefaults.standard.object(forKey: dailySolvedDateKey) as? Date
        let widgetDate = SharedStorage.readDailySolvedDate()
        dailyPuzzleSolvedDate = Self.moreRecent(localDate, widgetDate)

        if let data = UserDefaults.standard.data(forKey: moveAttemptsKey),
           let decoded = try? JSONDecoder().decode([MoveAttempt].self, from: data) {
            moveAttempts = decoded
        }
        allTimeCorrectMoves = UserDefaults.standard.integer(forKey: allTimeCorrectKey)
        allTimeTotalMoves = UserDefaults.standard.integer(forKey: allTimeTotalKey)
        arSolvedCount = UserDefaults.standard.integer(forKey: arSolvedCountKey)

        if let data = UserDefaults.standard.data(forKey: hintUsesKey),
           let decoded = try? JSONDecoder().decode([Date].self, from: data) {
            hintUses = decoded
        }
        allTimeHintsUsed = UserDefaults.standard.integer(forKey: allTimeHintsUsedKey)
        widgetSolvedCount = SharedStorage.readWidgetSolvedCount()

        // Keep the App Group copies in sync on launch so the widget reflects
        // the current solved state even before the user solves anything new.
        SharedStorage.writeSolvedIDs(solvedIDs)
        if dailyPuzzleSolvedDate != localDate {
            UserDefaults.standard.set(dailyPuzzleSolvedDate, forKey: dailySolvedDateKey)
        }
        if dailyPuzzleSolvedDate != widgetDate {
            SharedStorage.writeDailySolvedDate(dailyPuzzleSolvedDate)
        }
    }

    private static func moreRecent(_ a: Date?, _ b: Date?) -> Date? {
        switch (a, b) {
        case let (a?, b?): return a > b ? a : b
        case let (a?, nil): return a
        case let (nil, b?): return b
        case (nil, nil): return nil
        }
    }

    /// Pulls widget-side completion state into the local model. Call when
    /// the app returns to the foreground and after puzzles finish loading
    /// so a puzzle solved inside the widget reflects immediately on
    /// `HomeView` and in the statistics.
    func syncFromSharedStorage() {
        // Refresh the widget-solved counter first — it's incremented in the
        // extension process, so the in-memory value can lag until the app
        // gets a chance to re-read the App Group value.
        widgetSolvedCount = SharedStorage.readWidgetSolvedCount()

        // Pick up an explicit "solve again" reset from the interactive
        // widget's again-button. This is tracked as its own timestamp
        // (rather than folded into the solved-date comparison below)
        // because a reset needs to move state backward to unsolved, which
        // "whichever date is newer wins" can't express.
        if let resetAt = SharedStorage.readDailyPuzzleResetAt() {
            let lastSeen = UserDefaults.standard.object(forKey: dailyResetSeenKey) as? Date
            if lastSeen == nil || resetAt > lastSeen! {
                UserDefaults.standard.set(resetAt, forKey: dailyResetSeenKey)
                // Only unsolve if the reset was for *today's* daily — a
                // stale signal from a previous day (e.g. the app wasn't
                // opened before the daily rotated) shouldn't touch the
                // puzzle that's current now.
                if Calendar.current.isDate(resetAt, inSameDayAs: Date()) {
                    unmarkDailyPuzzleSolved()
                }
            }
        }

        guard let widgetDate = SharedStorage.readDailySolvedDate() else { return }

        // Update the local date if the widget's is newer.
        let localDate = dailyPuzzleSolvedDate
        if localDate == nil || widgetDate > (localDate ?? .distantPast) {
            dailyPuzzleSolvedDate = widgetDate
            UserDefaults.standard.set(widgetDate, forKey: dailySolvedDateKey)
        }

        // If today's daily was solved inside the widget but hasn't been
        // credited to the local stats/solved set, do so now. Keying off
        // `solvedIDs` (not a date comparison) covers cold launch, where
        // `loadProgress` has already mirrored the widget date into the
        // local one and a date-based guard would return early.
        guard Calendar.current.isDate(widgetDate, inSameDayAs: Date()),
              let daily = dailyPuzzle,
              !solvedIDs.contains(daily.id) else { return }

        let userMoveCount = (daily.playerMoves.count + 1) / 2
        for _ in 0..<userMoveCount {
            recordMoveAttempt(correct: true)
        }
        markSolved(daily.id)
    }

    private func saveFavorites() {
        UserDefaults.standard.set(Array(favoriteIDs), forKey: favoritesKey)
        broadcastSharedStats()
    }

    // MARK: - Watch Connectivity

    /// Re-pushes the current solved/favorite/premium snapshot to the paired
    /// device. Called on every local mutation, but also worth calling when
    /// the app returns to the foreground: if the paired device was
    /// unreachable during the last mutation, this nudges a fresh exchange
    /// (and an instant message, not just the throttled application context)
    /// as soon as both sides are active again.
    func broadcastSharedStats() {
        connectivity.send(solvedIDs: solvedIDs, recentlySolvedIDs: recentlySolvedIDs, favoriteIDs: favoriteIDs, resetAt: sharedStatsResetAt)
    }

    /// Merges a snapshot pushed by the paired device. Solved puzzles and
    /// favorites are merged as a set union — once solved or favorited on
    /// either device, it stays that way on both — so there's no "newest
    /// wins" conflict to resolve. `recentlySolvedIDs` gets the same
    /// treatment: only puzzles genuinely new to this device are spliced
    /// in (in the sender's order), so it doesn't reorder solves this
    /// device already knows about.
    private func mergeRemoteContext(_ context: [String: Any]) {
        // A reset on the paired device needs to move shared state
        // *backward* (back to unsolved), which "keep whichever side has
        // more" can't express — so it's tracked as its own timestamp,
        // mirroring how the interactive widget's "solve again" reset is
        // handled via `dailyPuzzleResetAtKey` in `SharedStorage`.
        if let remoteResetAt = context[WatchConnectivityManager.resetAtKey] as? Date,
           sharedStatsResetAt == nil || remoteResetAt > sharedStatsResetAt! {
            sharedStatsResetAt = remoteResetAt
            UserDefaults.standard.set(remoteResetAt, forKey: sharedStatsResetAtKey)
            solvedIDs.removeAll()
            solvedThemeCounts.removeAll()
            recentlySolvedIDs.removeAll()
            saveProgress()
        }

        let remoteSolved = Set(context[WatchConnectivityManager.solvedIDsKey] as? [String] ?? [])
        let remoteFavorites = Set(context[WatchConnectivityManager.favoriteIDsKey] as? [String] ?? [])
        let remoteRecent = context[WatchConnectivityManager.recentlySolvedIDsKey] as? [String] ?? []

        let newlySolved = remoteSolved.subtracting(solvedIDs)
        let newlyFavorited = remoteFavorites.subtracting(favoriteIDs)
        guard !newlySolved.isEmpty || !newlyFavorited.isEmpty else { return }

        if !newlySolved.isEmpty {
            solvedIDs.formUnion(newlySolved)
            recomputeSolvedThemeCounts()
            // The paired device doesn't transmit per-solve dates, so these
            // are attributed to today (the day the merge happens) rather
            // than whenever they were actually solved on the other device.
            dailySolvedCounts[Self.dayKey(for: Date()), default: 0] += newlySolved.count

            for id in remoteRecent.reversed() where newlySolved.contains(id) {
                recentlySolvedIDs.removeAll { $0 == id }
                recentlySolvedIDs.insert(id, at: 0)
            }
            if recentlySolvedIDs.count > 100 {
                recentlySolvedIDs = Array(recentlySolvedIDs.prefix(100))
            }
            saveProgress()
        }

        if !newlyFavorited.isEmpty {
            favoriteIDs.formUnion(newlyFavorited)
            saveFavorites()
        }
    }
}
