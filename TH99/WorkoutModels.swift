import Foundation
import UIKit

// MARK: - Muscle Groups

/// The 7 muscle groups for data tracking
enum MuscleGroup: String, CaseIterable, Codable {
    case back = "back1"
    case chest = "chest2"
    case shoulder = "shoulder3"
    case tricep = "tricep4"
    case bicep = "bicep5"
    case ab = "ab6"
    case quad = "quad7"
    
    /// Exercises that work this muscle group
    var exercises: [Exercise] {
        switch self {
        case .back: return [.pull, .row]
        case .chest: return [.press, .fly]
        case .shoulder: return [.raise]
        case .tricep: return [.dip, .extend]
        case .bicep: return [.hammer, .curl]
        case .ab: return [.crunch]
        case .quad: return [.squat, .kick]
        }
    }
    
    /// Display order for data screen
    static var displayOrder: [MuscleGroup] {
        [.back, .chest, .shoulder, .tricep, .bicep, .ab, .quad]
    }
}

// MARK: - Exercise Types

/// All 12 exercises in the app
enum Exercise: String, CaseIterable, Codable {
    // Chest/Bicep
    case press, hammer, fly, curl
    // Back/Tricep
    case pull, dip, row, extend
    // Quad/Shoulder/Ab
    case squat, raise, crunch, kick
    
    /// Asset name for current exercise text
    var currentNameAsset: String {
        "current_exercise_name_\(rawValue)_text"
    }
    
    /// Asset name for current exercise visual
    var currentVisualAsset: String {
        "current_exercise_visual_\(rawValue)_image"
    }
    
    /// Asset name for next exercise text
    var nextNameAsset: String {
        "next_exercise_name_\(rawValue)_text"
    }
    
    /// Which muscle group this exercise belongs to
    var muscleGroup: MuscleGroup {
        switch self {
        case .pull, .row: return .back
        case .press, .fly: return .chest
        case .raise: return .shoulder
        case .dip, .extend: return .tricep
        case .hammer, .curl: return .bicep
        case .crunch: return .ab
        case .squat, .kick: return .quad
        }
    }
}

// MARK: - Workout Types

/// The three workout types
enum WorkoutType: String, CaseIterable, Codable {
    case chestBicep = "chest_bicep"
    case backTricep = "back_tricep"
    case quadShoulderAb = "quad_shoulder_ab"
    
    /// Exercise sequence for this workout (always fixed order)
    var exercises: [Exercise] {
        switch self {
        case .chestBicep:
            return [.press, .hammer, .fly, .curl]
        case .backTricep:
            return [.pull, .dip, .row, .extend]
        case .quadShoulderAb:
            return [.squat, .raise, .crunch, .kick]
        }
    }
    
    /// Which buttons trigger this workout
    var buttons: [String] {
        switch self {
        case .chestBicep:
            return ["one", "four"]
        case .backTricep:
            return ["two", "five"]
        case .quadShoulderAb:
            return ["three", "six"]
        }
    }
}

// MARK: - Saved Reps

/// Stores the rep values from a completed exercise for persistence
struct SavedReps: Codable {
    let rep1: Int
    let rep2: Int
    let rep3: Int
    
    init(rep1: Int, rep2: Int, rep3: Int) {
        self.rep1 = rep1
        self.rep2 = rep2
        self.rep3 = rep3
    }
    
    var tuple: (rep1: Int, rep2: Int, rep3: Int) {
        (rep1, rep2, rep3)
    }
}

// MARK: - Set State

/// State of a single set (rep entry)
enum SetState: String, Codable {
    case wait      // Crimson - inactive
    case setting   // Orange - currently being set
    case confirmed // White - locked in
}

// MARK: - Entry Phase

/// Which value the user is currently editing
enum EntryPhase: Codable, Equatable {
    case weight
    case rep1
    case rep2
    case rep3
    case allConfirmed
}

// MARK: - Exercise State

/// State of a single exercise within a workout
struct ExerciseState: Codable {
    let exercise: Exercise
    var weight: Int
    var weightConfirmed: Bool
    var weightModified: Bool  // True if user changed weight with +/- buttons
    var rep1: Int
    var rep1State: SetState
    var rep2: Int
    var rep2State: SetState
    var rep3: Int
    var rep3State: SetState
    var justWentBack: Bool = false  // True if the last action was "go back" (prevents consecutive go-backs)
    
    /// Current entry phase based on state
    var entryPhase: EntryPhase {
        if !weightConfirmed {
            return .weight
        } else if rep1State != .confirmed {
            return .rep1
        } else if rep2State != .confirmed {
            return .rep2
        } else if rep3State != .confirmed {
            return .rep3
        } else {
            return .allConfirmed
        }
    }
    
    /// Progress bar asset name
    var progressAsset: String {
        if !weightConfirmed {
            return "rep_progress_wait_wait_wait"
        }
        
        let s1 = rep1State == .confirmed ? "confirm" : (rep1State == .setting ? "set" : "wait")
        let s2 = rep2State == .confirmed ? "confirm" : (rep2State == .setting ? "set" : "wait")
        let s3 = rep3State == .confirmed ? "confirm" : (rep3State == .setting ? "set" : "wait")
        
        return "rep_progress_\(s1)_\(s2)_\(s3)"
    }
    
    /// Initialize with default values
    init(exercise: Exercise, weight: Int = 0, savedReps: (rep1: Int, rep2: Int, rep3: Int)? = nil) {
        self.exercise = exercise
        self.weight = weight
        self.weightConfirmed = false
        self.weightModified = false
        self.rep1 = savedReps?.rep1 ?? 0
        self.rep1State = .wait
        self.rep2 = savedReps?.rep2 ?? 0
        self.rep2State = .wait
        self.rep3 = savedReps?.rep3 ?? 0
        self.rep3State = .wait
        self.justWentBack = false
    }
}

// MARK: - Workout Session State

/// State of an active workout session
enum WorkoutSessionState: Codable {
    case idle                           // No workout active
    case active(WorkoutSession)         // Workout in progress
    case finished(buttonId: String)     // Workout completed
    case missed                         // Scheduled workout was missed
}

/// An active workout session
struct WorkoutSession: Codable {
    let workoutType: WorkoutType
    let buttonId: String                // Which button started this workout
    var exerciseQueue: [ExerciseState]  // Current exercise order (can be reordered by skip)
    var currentExerciseIndex: Int
    var hasSkipped: Bool = false        // True if user has skipped any exercise
    var sessionID: UUID?
    var scheduledDate: Date?
    var workoutWeekStart: Date?
    var restTimerStartDate: Date?
    var restTimerPhase: EntryPhase?
    
    /// Current exercise being performed
    var currentExercise: ExerciseState {
        get { exerciseQueue[currentExerciseIndex] }
        set { exerciseQueue[currentExerciseIndex] = newValue }
    }
    
    /// Next exercise (if any)
    var nextExercise: Exercise? {
        let nextIndex = currentExerciseIndex + 1
        guard nextIndex < exerciseQueue.count else { return nil }
        return exerciseQueue[nextIndex].exercise
    }
    
    /// Progress indicator (first, second, third, or nil for last)
    var progressIndicator: String? {
        switch currentExerciseIndex {
        case 0: return "next_exercise_progress_first_exercise"
        case 1: return "next_exercise_progress_second_exercise"
        case 2: return "next_exercise_progress_third_exercise"
        default: return nil
        }
    }
    
    /// Is this the last exercise?
    var isLastExercise: Bool {
        currentExerciseIndex == exerciseQueue.count - 1
    }
    
    /// Has the user started this workout? (modified weight, confirmed weight, or skipped)
    var hasStarted: Bool {
        // Skipping counts as starting
        if hasSkipped {
            return true
        }
        // Check if any exercise has been modified or confirmed
        for exercise in exerciseQueue {
            if exercise.weightModified || exercise.weightConfirmed {
                return true
            }
        }
        return false
    }
    
    /// Initialize a new workout session
    init(
        workoutType: WorkoutType,
        buttonId: String,
        savedWeights: [Exercise: Int],
        savedReps: [Exercise: (rep1: Int, rep2: Int, rep3: Int)],
        now: Date = Date(),
        calendar: Calendar = .current
    ) {
        self.workoutType = workoutType
        self.buttonId = buttonId
        self.currentExerciseIndex = 0
        self.sessionID = UUID()
        self.scheduledDate = calendar.startOfDay(for: now)
        self.workoutWeekStart = WeeklyCompletionState.currentWorkoutWeekStart(now: now, calendar: calendar)
        self.restTimerStartDate = nil
        self.restTimerPhase = nil
        self.exerciseQueue = workoutType.exercises.map { exercise in
            ExerciseState(
                exercise: exercise,
                weight: savedWeights[exercise] ?? 0,
                savedReps: savedReps[exercise]
            )
        }
    }
}

// MARK: - Button Completion State

/// Tracks which buttons are completed for the current workout week
/// Workout week starts on Tuesday (not calendar week)
struct WeeklyCompletionState: Codable {
    var completedButtons: Set<String>
    var workoutWeekStart: Date  // The Tuesday that started this workout week
    
    init() {
        self.completedButtons = []
        self.workoutWeekStart = Self.currentWorkoutWeekStart()
    }
    
    /// Get the Tuesday that starts the current workout week
    static func currentWorkoutWeekStart(
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Date {
        let weekday = calendar.component(.weekday, from: now)
        
        // Calculate days since last Tuesday
        // weekday: 1=Sun, 2=Mon, 3=Tue, 4=Wed, 5=Thu, 6=Fri, 7=Sat
        let daysSinceTuesday: Int
        if weekday >= 3 {
            // Tuesday (3) through Saturday (7)
            daysSinceTuesday = weekday - 3
        } else {
            // Sunday (1) or Monday (2) - Tuesday was last week
            daysSinceTuesday = weekday + 4  // Sun=5, Mon=6
        }
        
        return calendar.date(byAdding: .day, value: -daysSinceTuesday, to: calendar.startOfDay(for: now))!
    }
    
    /// Check if state needs to be reset for a new workout week (Tuesday)
    @discardableResult
    mutating func resetIfNewWeek(
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Bool {
        let currentWeekStart = Self.currentWorkoutWeekStart(now: now, calendar: calendar)
        
        // If we're in a new workout week, reset
        if currentWeekStart > workoutWeekStart {
            completedButtons = []
            workoutWeekStart = currentWeekStart
            return true
        }
        return false
    }
    
    /// Mark a button as completed
    mutating func markCompleted(_ buttonId: String) {
        completedButtons.insert(buttonId)
    }
    
    /// Check if a button is completed
    func isCompleted(_ buttonId: String) -> Bool {
        completedButtons.contains(buttonId)
    }
}

// MARK: - Screen Element Configuration

/// Configuration for a screen element with position and size
struct ScreenElement {
    let x: CGFloat      // X position from left edge (from filename W value)
    let y: CGFloat      // Y position from top edge (from filename H value)
    let width: CGFloat  // Actual image width in pixels
    let height: CGFloat // Actual image height in pixels
}

/// All screen element configurations
/// Positions: extracted from filenames (WxxxHyyy format)
/// Sizes: measured from actual image files
struct ScreenElements {
    static let canvasWidth: CGFloat = 1170
    static let canvasHeight: CGFloat = 2532
    
    // Reflection (topmost layer) - filename: (W109H971), size: 952×1212
    static let reflection = ScreenElement(x: 109, y: 971, width: 952, height: 1212)
    
    // Current exercise name - filename: (W191H1053), size: 282×146
    static let currentExerciseName = ScreenElement(x: 191, y: 1053, width: 282, height: 146)
    
    // Finish/Miss images - same position but LARGER size: 788×1048 (covers most of screen)
    static let finishMissImage = ScreenElement(x: 191, y: 1053, width: 788, height: 1048)
    
    // Current exercise visual - filename: (W191H1434), size: 506×667
    static let currentExerciseVisual = ScreenElement(x: 191, y: 1434, width: 506, height: 667)
    
    // Weight display - filename: (W191H1199), size: 313×235
    static let weight = ScreenElement(x: 191, y: 1199, width: 313, height: 235)
    
    // Rep displays - measured size: 174×155 each
    static let rep1 = ScreenElement(x: 805, y: 1434, width: 174, height: 155)
    static let rep2 = ScreenElement(x: 805, y: 1690, width: 174, height: 155)
    static let rep3 = ScreenElement(x: 805, y: 1946, width: 174, height: 155)
    
    // Rep progress bar - filename: (W697H1434), size: 108×667
    static let repProgress = ScreenElement(x: 697, y: 1434, width: 108, height: 667)
    
    // Arrow - filename: (W557H1192), size: 88×80
    static let arrow = ScreenElement(x: 557, y: 1192, width: 88, height: 80)
    
    // Next exercise name - filename: (W697H1053), size: 282×146
    static let nextExerciseName = ScreenElement(x: 697, y: 1053, width: 282, height: 146)
    
    // End text (last exercise indicator) - same position but TALLER: 282×381
    static let endText = ScreenElement(x: 697, y: 1053, width: 282, height: 381)
    
    // Next exercise progress - filename: (W697H1199), size: 282×235
    static let nextExerciseProgress = ScreenElement(x: 697, y: 1199, width: 282, height: 235)
}

// MARK: - Streak State

/// Tracks the workout streak
struct StreakState: Codable {
    var count: Int = 0                    // Current streak count (0-99)
    var lastCompletedDate: Date? = nil    // Date of last completed workout
    var lastCheckedDate: Date? = nil      // Last date we checked for missed workouts
    var lastCompletedSessionID: UUID? = nil
    
    /// Day abbreviations for streak display
    static func dayAbbreviation(for weekday: Int) -> String {
        switch weekday {
        case 1: return "SU"
        case 2: return "MO"
        case 3: return "TU"
        case 4: return "WE"
        case 5: return "TH"
        case 6: return "FR"
        case 7: return "SA"
        default: return "MO"
        }
    }
    
    /// Get the asset name for current streak display
    func assetName(for weekday: Int) -> String {
        let day = Self.dayAbbreviation(for: weekday)
        let number = String(format: "%02d", min(count, 99))
        return "streak_\(day)_\(number)"
    }
    
    /// Check if a workout was missed and reset streak if needed
    /// Call this on app launch to detect missed days
    mutating func checkForMissedWorkouts(
        now: Date = Date(),
        calendar: Calendar = .current
    ) {
        let today = calendar.startOfDay(for: now)
        
        // If we've already checked today, skip
        if let lastChecked = lastCheckedDate,
           calendar.isDate(lastChecked, inSameDayAs: today) {
            return
        }
        
        // Mark that we checked today
        lastCheckedDate = today
        
        // If no previous completed workout, nothing to check
        guard let lastCompleted = lastCompletedDate else {
            return
        }
        
        let lastCompletedDay = calendar.startOfDay(for: lastCompleted)
        
        // If last completed was today, no missed days
        if calendar.isDate(lastCompletedDay, inSameDayAs: today) {
            return
        }
        
        // Check each day between last completed and today
        var checkDate = calendar.date(byAdding: .day, value: 1, to: lastCompletedDay)!
        
        while checkDate < today {
            let checkWeekday = calendar.component(.weekday, from: checkDate)
            
            // Friday (6) is a rest day - doesn't break streak
            if checkWeekday != 6 {
                // This was a workout day that was missed - reset streak
                count = 0
                return
            }
            
            checkDate = calendar.date(byAdding: .day, value: 1, to: checkDate)!
        }
        
        // Check if TODAY is a missed workout day (if it's past and not completed)
        // This is handled by the workout completion logic, not here
    }
    
    /// Increment streak after completing a workout
    mutating func incrementStreak(sessionID: UUID? = nil, completedAt: Date = Date()) {
        if let sessionID, lastCompletedSessionID == sessionID {
            return
        }
        count = min(count + 1, 99)
        lastCompletedDate = completedAt
        lastCompletedSessionID = sessionID
    }
}

// MARK: - Streak Screen Element

/// Screen element for streak counter
struct StreakElements {
    // Position from filename: (W101H101), actual size: 484×382
    static let streak = ScreenElement(x: 101, y: 101, width: 484, height: 382)
}

// MARK: - Timer Screen Element

/// Screen element for rest timer
struct TimerElements {
    // Position from filename: (W585H101), actual size: 484×382
    static let timer = ScreenElement(x: 585, y: 101, width: 484, height: 382)
}

// MARK: - Rest Timer State

/// Tracks the rest timer between sets
@MainActor
class RestTimerState: ObservableObject {
    @Published var isRunning: Bool = false
    @Published var elapsedSeconds: Int = 0
    
    nonisolated(unsafe) private var timer: Timer?
    private var startTime: Date?  // Track actual start time for accurate background calculation
    private var timerStartedForPhase: EntryPhase? = nil  // Track which phase started the timer
    private var hasPlayed90Sound: Bool = false  // Track if 90s sound played this cycle
    private var hasPlayed120Sound: Bool = false  // Track if 120s sound played this cycle
    private let now: () -> Date
    private let isApplicationActive: () -> Bool

    init(
        now: @escaping () -> Date = Date.init,
        isApplicationActive: (() -> Bool)? = nil
    ) {
        self.now = now
        self.isApplicationActive = isApplicationActive ?? {
            UIApplication.shared.applicationState == .active
        }
    }
    
    /// Get the asset name based on elapsed time
    var assetName: String {
        switch elapsedSeconds {
        case 0..<10: return "timer_0_to_10"
        case 10..<20: return "timer_10_to_20"
        case 20..<30: return "timer_20_to_30"
        case 30..<40: return "timer_30_to_40"
        case 40..<50: return "timer_40_to_50"
        case 50..<60: return "timer_50_to_60"
        case 60..<70: return "timer_60_to_70"
        case 70..<80: return "timer_70_to_80"
        case 80..<90: return "timer_80_to_90"
        case 90..<100: return "timer_90_to_100"
        case 100..<110: return "timer_100_to_110"
        case 110..<120: return "timer_110_to_120"
        default: return "timer_120_to"
        }
    }
    
    /// Start the timer (called when rep1 or rep2 is confirmed)
    func startTimer(forPhase phase: EntryPhase) {
        // If timer was already started for this phase (re-confirm after edit), don't restart
        if timerStartedForPhase == phase && isRunning {
            return
        }
        
        // Reset and start
        stopTimer()
        startTime = now()
        elapsedSeconds = 0
        isRunning = true
        timerStartedForPhase = phase
        hasPlayed90Sound = false
        hasPlayed120Sound = false
        
        // Schedule local notifications for background sound playback
        // These will fire even when the app is in background or device is locked
        scheduleRemainingNotifications()
        
        // Use a timer that calculates actual elapsed time (works correctly even after background)
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, let start = self.startTime else { return }
                
                // Calculate actual elapsed time from start (handles background correctly)
                let actualElapsed = max(0, Int(self.now().timeIntervalSince(start)))
                self.elapsedSeconds = actualElapsed
                
                // Handle 90-second threshold
                if actualElapsed >= 90 && !self.hasPlayed90Sound {
                    self.hasPlayed90Sound = true
                    if self.isApplicationActive() {
                        AudioManager.shared.playTimer90Sound()
                    }
                }
                
                // Handle 120-second threshold
                if actualElapsed >= 120 && !self.hasPlayed120Sound {
                    self.hasPlayed120Sound = true
                    if self.isApplicationActive() {
                        AudioManager.shared.playTimer120Sound()
                    }
                }
            }
        }
        // Add timer to common run loop mode to ensure it runs during UI interactions
        if let timer {
            RunLoop.main.add(timer, forMode: .common)
        }
    }

    /// Restore a persisted rest timer after process termination.
    func restoreTimer(startedAt: Date, phase: EntryPhase) {
        stopTimer()
        startTime = startedAt
        timerStartedForPhase = phase
        elapsedSeconds = max(0, Int(now().timeIntervalSince(startedAt)))
        hasPlayed90Sound = elapsedSeconds >= 90
        hasPlayed120Sound = elapsedSeconds >= 120
        isRunning = true
        scheduleRemainingNotifications()

        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, let start = self.startTime else { return }
                let actualElapsed = max(0, Int(self.now().timeIntervalSince(start)))
                self.elapsedSeconds = actualElapsed
                if actualElapsed >= 90 && !self.hasPlayed90Sound {
                    self.hasPlayed90Sound = true
                    if self.isApplicationActive() {
                        AudioManager.shared.playTimer90Sound()
                    }
                }
                if actualElapsed >= 120 && !self.hasPlayed120Sound {
                    self.hasPlayed120Sound = true
                    if self.isApplicationActive() {
                        AudioManager.shared.playTimer120Sound()
                    }
                }
            }
        }
        if let timer {
            RunLoop.main.add(timer, forMode: .common)
        }
    }

    private func scheduleRemainingNotifications() {
        let seconds90 = max(0, 90 - elapsedSeconds)
        let seconds120 = max(0, 120 - elapsedSeconds)
        AudioManager.shared.scheduleTimerNotifications(
            seconds90: TimeInterval(seconds90),
            seconds120: TimeInterval(seconds120)
        )
    }
    
    /// Reset timer to default state (called when rep3 is confirmed)
    func resetTimer() {
        stopTimer()
        startTime = nil
        elapsedSeconds = 0
        timerStartedForPhase = nil
        hasPlayed90Sound = false
        hasPlayed120Sound = false
        
        // Cancel any scheduled notifications
        AudioManager.shared.cancelTimerNotifications()
    }
    
    /// Stop the timer without resetting elapsed time
    private func stopTimer() {
        timer?.invalidate()
        timer = nil
        isRunning = false
        
        // Cancel notifications when timer stops
        AudioManager.shared.cancelTimerNotifications()
    }
    
    deinit {
        timer?.invalidate()
        Task { @MainActor in
            AudioManager.shared.cancelTimerNotifications()
        }
    }
}

// MARK: - Data Screen Elements

/// Screen element configurations for data screen
struct DataScreenElements {
    // Body visual - filename: (W191H1053), actual size: 578×902
    static let body = ScreenElement(x: 191, y: 1053, width: 578, height: 902)
    
    // Selection: "Last" - filename: (W191H1955), actual size: 274×146
    static let last = ScreenElement(x: 191, y: 1955, width: 274, height: 146)
    
    // Selection: X weeks number - filename: (W507H1955), actual size: 155×146
    static let xWeeks = ScreenElement(x: 507, y: 1955, width: 155, height: 146)
    
    // Selection: "Weeks" - filename: (W705H1955), actual size: 274×146
    static let weeks = ScreenElement(x: 705, y: 1955, width: 274, height: 146)
    
    // Statistics - filename: (W801H1097), actual size: 178×64
    // Each stat is positioned at x=801, y varies per muscle group
    static func statistic(for muscle: MuscleGroup) -> ScreenElement {
        // Calculate y position based on muscle index (stacked vertically)
        let baseY: CGFloat = 1097
        let height: CGFloat = 64
        let spacing: CGFloat = 58  // Adjusted for visual layout
        
        guard let index = MuscleGroup.displayOrder.firstIndex(of: muscle) else {
            return ScreenElement(x: 801, y: baseY, width: 178, height: height)
        }
        
        let y = baseY + CGFloat(index) * (height + spacing)
        return ScreenElement(x: 801, y: y, width: 178, height: height)
    }
}

// MARK: - Historical Workout Data

/// A completed exercise record for data persistence
struct CompletedExerciseRecord: Codable {
    let exercise: Exercise
    let weight: Int
    let rep1: Int
    let rep2: Int
    let rep3: Int
    let date: Date
    let buttonId: String  // Which button (one-six) triggered this workout
    
    /// Calculate the exercise's contribution to golden number
    var goldenContribution: Int {
        weight * (rep1 + rep2 + rep3)
    }
}

/// A completed workout record
struct CompletedWorkoutRecord: Codable {
    let buttonId: String
    let workoutType: WorkoutType
    let exercises: [CompletedExerciseRecord]
    let completedDate: Date
    let sessionID: UUID?
    
    /// Get the workout week start date (Tuesday) for this record
    var workoutWeekStart: Date {
        let calendar = Calendar.current
        let weekday = calendar.component(.weekday, from: completedDate)
        
        let daysSinceTuesday: Int
        if weekday >= 3 {
            daysSinceTuesday = weekday - 3
        } else {
            daysSinceTuesday = weekday + 4
        }
        
        return calendar.date(byAdding: .day, value: -daysSinceTuesday, to: calendar.startOfDay(for: completedDate))!
    }
}

/// Historical workout data storage
struct WorkoutHistory: Codable {
    var records: [CompletedWorkoutRecord]
    
    init() {
        self.records = []
    }
    
    /// Add a completed workout
    mutating func addRecord(_ record: CompletedWorkoutRecord) {
        if let sessionID = record.sessionID,
           records.contains(where: { $0.sessionID == sessionID }) {
            return
        }
        records.append(record)
    }
    
    /// Get all unique workout week start dates, sorted newest first
    func uniqueWeekStarts() -> [Date] {
        let weeks = Set(records.map { $0.workoutWeekStart })
        return weeks.sorted(by: >)
    }
    
    /// Get number of completed weeks (weeks with at least one workout)
    var completedWeeksCount: Int {
        uniqueWeekStarts().count
    }
    
    /// Get records for a specific workout week
    func records(forWeekStarting weekStart: Date) -> [CompletedWorkoutRecord] {
        let calendar = Calendar.current
        return records.filter { record in
            calendar.isDate(record.workoutWeekStart, inSameDayAs: weekStart)
        }
    }
    
    /// Get exercise records for a specific muscle group in a week
    func exerciseRecords(for muscle: MuscleGroup, inWeekStarting weekStart: Date) -> [CompletedExerciseRecord] {
        let weekRecords = records(forWeekStarting: weekStart)
        var exerciseRecords: [CompletedExerciseRecord] = []
        
        for workout in weekRecords {
            for exercise in workout.exercises {
                if muscle.exercises.contains(exercise.exercise) {
                    exerciseRecords.append(exercise)
                }
            }
        }
        
        return exerciseRecords
    }
    
    /// Calculate golden number for a muscle group in a specific week
    func goldenNumber(for muscle: MuscleGroup, inWeekStarting weekStart: Date) -> Int? {
        let values = workoutGoldenNumbers(for: muscle, inWeekStarting: weekStart)
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / values.count
    }

    /// Per-workout values for a muscle. A week with one workout uses that workout;
    /// a week with two workouts averages the two in `goldenNumber`.
    func workoutGoldenNumbers(for muscle: MuscleGroup, inWeekStarting weekStart: Date) -> [Int] {
        records(forWeekStarting: weekStart).compactMap { workout in
            let matching = workout.exercises.filter { muscle.exercises.contains($0.exercise) }
            guard !matching.isEmpty else { return nil }
            return matching.reduce(0) { $0 + $1.goldenContribution }
        }
    }
    
    /// Get the closest golden number for a muscle from adjacent weeks
    func closestGoldenNumber(for muscle: MuscleGroup, around weekStart: Date, excluding: Date? = nil) -> Int? {
        let calendar = Calendar.current
        let weekEnd = calendar.date(byAdding: .day, value: 7, to: weekStart) ?? weekStart

        let eligible = records.compactMap { workout -> (Date, Int)? in
            if let excluding,
               calendar.isDate(workout.workoutWeekStart, inSameDayAs: excluding) {
                return nil
            }
            let matching = workout.exercises.filter { muscle.exercises.contains($0.exercise) }
            guard !matching.isEmpty else { return nil }
            return (workout.completedDate, matching.reduce(0) { $0 + $1.goldenContribution })
        }

        let before = eligible
            .filter { $0.0 < weekStart }
            .max { $0.0 < $1.0 }
        let after = eligible
            .filter { $0.0 >= weekEnd }
            .min { $0.0 < $1.0 }

        guard let before, let after else { return nil }
        return (before.1 + after.1) / 2
    }
}

// MARK: - Golden Number Calculator

/// Calculates golden numbers and percentage changes for data screen
struct GoldenNumberCalculator {
    let history: WorkoutHistory
    
    /// Calculate the current week's golden number for a muscle
    func currentWeekGoldenNumber(for muscle: MuscleGroup) -> Int? {
        let currentWeekStart = WeeklyCompletionState.currentWorkoutWeekStart()
        
        // Get this week's records
        if let gn = history.goldenNumber(for: muscle, inWeekStarting: currentWeekStart), gn > 0 {
            return gn
        }
        
        // If no workouts this week, interpolate only when data exists on both sides.
        return history.closestGoldenNumber(for: muscle, around: currentWeekStart)
    }
    
    /// Calculate golden number for X weeks ago
    func goldenNumber(for muscle: MuscleGroup, weeksAgo: Int) -> Int? {
        let calendar = Calendar.current
        let currentWeekStart = WeeklyCompletionState.currentWorkoutWeekStart()
        
        guard let targetWeekStart = calendar.date(byAdding: .weekOfYear, value: -weeksAgo, to: currentWeekStart) else {
            return nil
        }
        
        // Try to get direct golden number for that week
        if let gn = history.goldenNumber(for: muscle, inWeekStarting: targetWeekStart), gn > 0 {
            return gn
        }
        
        // If both workouts were missed, average the nearest workout on each side.
        return history.closestGoldenNumber(for: muscle, around: targetWeekStart)
    }
    
    /// Calculate percentage change between current and X weeks ago
    /// Returns nil if data unavailable
    func percentageChange(for muscle: MuscleGroup, weeksAgo: Int) -> Int? {
        guard let current = currentWeekGoldenNumber(for: muscle),
              let past = goldenNumber(for: muscle, weeksAgo: weeksAgo),
              past > 0 else {
            return nil
        }
        
        let change = Double(current - past) / Double(past) * 100
        return Int(change.rounded())
    }
    
    /// Get asset name for percentage (shared assets, positioned per muscle)
    func percentageAssetName(for muscle: MuscleGroup, weeksAgo: Int) -> String? {
        guard let percentage = percentageChange(for: muscle, weeksAgo: weeksAgo) else {
            return nil
        }
        
        // Clamp to -99 to +99
        let clamped = max(-99, min(99, percentage))
        
        if clamped == 0 {
            return "data_statistics_same"
        } else if clamped > 0 {
            return "data_statistics_plus\(clamped)percent"
        } else {
            return "data_statistics_minus\(abs(clamped))percent"
        }
    }
    
    /// Maximum weeks available for comparison (at least 2)
    var maxWeeksAvailable: Int {
        let calendar = Calendar.current
        let current = WeeklyCompletionState.currentWorkoutWeekStart()
        let oldest = history.uniqueWeekStarts().min() ?? current
        let span = calendar.dateComponents([.weekOfYear], from: oldest, to: current).weekOfYear ?? 0
        return min(52, max(2, span))
    }
    
    /// Whether data screen is available (at least 2 weeks of data)
    var isDataScreenAvailable: Bool {
        history.completedWeeksCount >= 2
    }
}

// MARK: - Data Screen State

/// State for the data screen
struct DataScreenState: Codable {
    var isActive: Bool = false
    var selectedWeeks: Int = 4  // Default to 4 weeks
    
    /// Reset to default weeks selection
    mutating func resetToDefault(maxAvailable: Int) {
        if maxAvailable >= 4 {
            selectedWeeks = 4
        } else if maxAvailable >= 3 {
            selectedWeeks = 3
        } else {
            selectedWeeks = 2
        }
    }
    
    /// Can increase weeks?
    func canIncrease(maxAvailable: Int) -> Bool {
        selectedWeeks < maxAvailable
    }
    
    /// Can decrease weeks?
    var canDecrease: Bool {
        selectedWeeks > 2
    }
}
