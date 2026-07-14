import SwiftUI

/// Central manager for workout state and persistence
@MainActor
class WorkoutManager: ObservableObject {
    
    // MARK: - Published State
    
    @Published var sessionState: WorkoutSessionState = .idle
    @Published var weeklyCompletion: WeeklyCompletionState
    @Published var savedWeights: [Exercise: Int]
    @Published var savedReps: [Exercise: (rep1: Int, rep2: Int, rep3: Int)]
    @Published var workoutHistory: WorkoutHistory
    @Published var dataScreenState: DataScreenState = DataScreenState()
    @Published var streakState: StreakState
    
    /// Rest timer for tracking time between sets
    let restTimer: RestTimerState
    
    /// Today's assigned button (nil for Friday/data day)
    @Published private(set) var todayButton: String?
    
    /// Whether today is a rest/data day (Friday)
    @Published private(set) var isDataDay: Bool
    
    /// Current weekday (1 = Sunday, 7 = Saturday)
    @Published private(set) var currentWeekday: Int
    
    // MARK: - Private
    
    private let userDefaults: UserDefaults
    private let now: () -> Date
    private let calendar: Calendar
    private var currentDayStart: Date
    private let weightsKey = "savedWeights"
    private let repsKey = "savedReps"
    private let weeklyKey = "weeklyCompletion"
    private let sessionKey = "activeSession"
    private let historyKey = "workoutHistory"
    private let streakKey = "streakState"

    private static func decodePersisted<Value: Decodable>(
        _ type: Value.Type,
        from userDefaults: UserDefaults,
        key: String,
        now: Date
    ) -> Value? {
        guard let data = userDefaults.data(forKey: key) else { return nil }
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            let quarantineKey = "\(key).corrupt.\(Int(now.timeIntervalSince1970))"
            userDefaults.set(data, forKey: quarantineKey)
            userDefaults.removeObject(forKey: key)
            print("TH99: Discarded invalid \(key) data: \(error)")
            return nil
        }
    }
    
    // Timer for 0.67-second hold after all confirmed
    private var completionTimer: Timer?
    
    // MARK: - Day to Button Mapping
    
    /// Button ID to weekday mapping
    /// - "six" → Monday (2)
    /// - "one" → Tuesday (3)
    /// - "two" → Wednesday (4)
    /// - "three" → Thursday (5)
    /// - "four" → Saturday (7)
    /// - "five" → Sunday (1)
    private static let buttonToWeekday: [String: Int] = [
        "six": 2,    // Monday
        "one": 3,    // Tuesday
        "two": 4,    // Wednesday
        "three": 5,  // Thursday
        "four": 7,   // Saturday
        "five": 1    // Sunday
    ]
    
    /// Returns the button ID for a given weekday
    private static func buttonForWeekday(_ weekday: Int) -> String? {
        switch weekday {
        case 2: return "six"    // Monday
        case 3: return "one"    // Tuesday
        case 4: return "two"    // Wednesday
        case 5: return "three"  // Thursday
        case 6: return nil      // Friday (rest/data day)
        case 7: return "four"   // Saturday
        case 1: return "five"   // Sunday
        default: return nil
        }
    }
    
    /// Check if a button's scheduled day has passed (workout was missed)
    func isButtonMissed(_ buttonId: String) -> Bool {
        // If already completed, not missed
        if weeklyCompletion.isCompleted(buttonId) {
            return false
        }
        
        // Get the weekday this button is scheduled for
        guard let buttonWeekday = Self.buttonToWeekday[buttonId] else {
            return false
        }
        
        // Check if that day has passed within the WORKOUT week (starts Tuesday)
        let buttonDayOrder = Self.workoutWeekOrder(buttonWeekday)
        let todayOrder = Self.workoutWeekOrder(currentWeekday)
        
        return buttonDayOrder < todayOrder
    }
    
    /// Check if a button's scheduled day is in the future (not yet available)
    func isButtonFuture(_ buttonId: String) -> Bool {
        // Get the weekday this button is scheduled for
        guard let buttonWeekday = Self.buttonToWeekday[buttonId] else {
            return false
        }
        
        // Check if that day is after today within the WORKOUT week
        let buttonDayOrder = Self.workoutWeekOrder(buttonWeekday)
        let todayOrder = Self.workoutWeekOrder(currentWeekday)
        
        return buttonDayOrder > todayOrder
    }
    
    /// Convert weekday to workout week order (Tuesday = 0, Monday = 6)
    /// Workout week: Tue(0), Wed(1), Thu(2), Fri(3), Sat(4), Sun(5), Mon(6)
    private static func workoutWeekOrder(_ weekday: Int) -> Int {
        switch weekday {
        case 3: return 0  // Tuesday
        case 4: return 1  // Wednesday
        case 5: return 2  // Thursday
        case 6: return 3  // Friday (rest day)
        case 7: return 4  // Saturday
        case 1: return 5  // Sunday
        case 2: return 6  // Monday
        default: return 0
        }
    }
    
    // MARK: - Init
    
    init(
        userDefaults: UserDefaults = .standard,
        now: @escaping () -> Date = Date.init,
        calendar: Calendar = .autoupdatingCurrent,
        autoInitialize: Bool = true
    ) {
        self.userDefaults = userDefaults
        self.now = now
        self.calendar = calendar
        self.restTimer = RestTimerState(now: now)

        // Determine today's info
        let currentDate = now()
        let weekday = calendar.component(.weekday, from: currentDate)
        self.currentDayStart = calendar.startOfDay(for: currentDate)
        self.currentWeekday = weekday
        self.todayButton = Self.buttonForWeekday(weekday)
        self.isDataDay = (weekday == 6) // Friday
        
        // Load saved weights
        if let weights = Self.decodePersisted(
            [Exercise: Int].self,
            from: userDefaults,
            key: weightsKey,
            now: currentDate
        ) {
            self.savedWeights = weights
        } else {
            self.savedWeights = [:]
        }
        
        // Load saved reps
        if let reps = Self.decodePersisted(
            [Exercise: SavedReps].self,
            from: userDefaults,
            key: repsKey,
            now: currentDate
        ) {
            self.savedReps = reps.mapValues { $0.tuple }
        } else {
            self.savedReps = [:]
        }
        
        // Load weekly completion state
        if var state = Self.decodePersisted(
            WeeklyCompletionState.self,
            from: userDefaults,
            key: weeklyKey,
            now: currentDate
        ) {
            state.resetIfNewWeek(now: currentDate, calendar: calendar)
            self.weeklyCompletion = state
        } else {
            self.weeklyCompletion = WeeklyCompletionState()
        }
        
        // Load workout history
        if let history = Self.decodePersisted(
            WorkoutHistory.self,
            from: userDefaults,
            key: historyKey,
            now: currentDate
        ) {
            self.workoutHistory = history
        } else {
            self.workoutHistory = WorkoutHistory()
        }
        
        // Load streak state
        if var streak = Self.decodePersisted(
            StreakState.self,
            from: userDefaults,
            key: streakKey,
            now: currentDate
        ) {
            // Check for missed workouts since last app launch
            streak.checkForMissedWorkouts(now: currentDate, calendar: calendar)
            self.streakState = streak
        } else {
            self.streakState = StreakState()
        }
        
        saveWeeklyCompletion()
        saveStreak()
        
        // Debug: print loaded reps
        print("TH99: Loaded \(savedReps.count) saved rep entries")
        
        // Populate savedReps from workout history for exercises that don't have saved reps yet
        // This ensures backwards compatibility with workouts completed before rep memory was added
        populateSavedRepsFromHistory()
        
        // Debug: Show data status
        print("TH99: Workout history has \(workoutHistory.completedWeeksCount) completed weeks")
        print("TH99: Data screen available: \(isDataScreenAvailable)")
        
        // Auto-start today's workout
        if autoInitialize {
            initializeTodayWorkout()
        }
    }

    /// Refresh date-derived state after midnight, time-zone changes, or scene activation.
    func refreshForCurrentDate() {
        let currentDate = now()
        let newDayStart = calendar.startOfDay(for: currentDate)
        let dayChanged = !calendar.isDate(currentDayStart, inSameDayAs: newDayStart)
        currentDayStart = newDayStart

        currentWeekday = calendar.component(.weekday, from: currentDate)
        todayButton = Self.buttonForWeekday(currentWeekday)
        isDataDay = currentWeekday == 6

        let weekChanged = weeklyCompletion.resetIfNewWeek(now: currentDate, calendar: calendar)
        streakState.checkForMissedWorkouts(now: currentDate, calendar: calendar)
        saveWeeklyCompletion()
        saveStreak()

        if dayChanged || weekChanged {
            completionTimer?.invalidate()
            completionTimer = nil
            restTimer.resetTimer()
            initializeTodayWorkout()
        }
    }
    
    /// Initialize the workout state for today
    private func initializeTodayWorkout() {
        // Check for saved session first (resume after app kill)
        if let savedState = loadSavedSession() {
            // Validate the saved session is still relevant
            switch savedState {
            case .active(var session):
                // Only restore if it's for today's button and not already completed
                if validateSavedSession(&session) {
                    sessionState = .active(session)
                    saveSession()

                    if session.currentExercise.entryPhase == .allConfirmed {
                        startCompletionTimer()
                    } else if let startedAt = session.restTimerStartDate,
                              let phase = session.restTimerPhase {
                        restTimer.restoreTimer(startedAt: startedAt, phase: phase)
                    }
                    return
                }
            case .finished, .missed:
                // These states are transient, don't restore
                break
            case .idle:
                break
            }
            // Clear invalid saved session
            clearSavedSession()
        }
        
        // Friday is data day
        guard !isDataDay else {
            if isDataScreenAvailable {
                // Enough data - show data screen by default
                openDataScreen()
            } else {
                // Not enough data yet - show miss image
                sessionState = .missed
            }
            return
        }
        
        guard let buttonId = todayButton else {
            sessionState = .idle
            return
        }
        
        // Check if already completed today's workout
        if weeklyCompletion.isCompleted(buttonId) {
            sessionState = .finished(buttonId: buttonId)
            return
        }
        
        // Start today's workout
        forceStartWorkout(buttonId: buttonId)
    }

    private func validateSavedSession(_ session: inout WorkoutSession) -> Bool {
        let currentDate = now()
        let expectedWeekStart = WeeklyCompletionState.currentWorkoutWeekStart(
            now: currentDate,
            calendar: calendar
        )

        guard session.buttonId == todayButton,
              !weeklyCompletion.isCompleted(session.buttonId),
              let scheduledDate = session.scheduledDate,
              calendar.isDate(scheduledDate, inSameDayAs: currentDate),
              let savedWeekStart = session.workoutWeekStart,
              calendar.isDate(savedWeekStart, inSameDayAs: expectedWeekStart),
              session.exerciseQueue.indices.contains(session.currentExerciseIndex),
              session.exerciseQueue.count == session.workoutType.exercises.count,
              Set(session.exerciseQueue.map(\.exercise)) == Set(session.workoutType.exercises),
              session.workoutType.buttons.contains(session.buttonId) else {
            return false
        }

        if session.sessionID == nil {
            session.sessionID = UUID()
        }
        return true
    }
    
    // MARK: - Persistence
    
    private func saveWeights() {
        encodePersisted(savedWeights, key: weightsKey)
    }
    
    private func saveReps() {
        let codableReps = savedReps.mapValues { SavedReps(rep1: $0.rep1, rep2: $0.rep2, rep3: $0.rep3) }
        encodePersisted(codableReps, key: repsKey)
    }
    
    /// Populate savedReps from workout history for exercises that don't have saved reps
    /// This ensures backwards compatibility with workouts completed before rep memory was added
    private func populateSavedRepsFromHistory() {
        var updated = false
        
        // Get all records sorted by date (newest first)
        let sortedRecords = workoutHistory.records.sorted { $0.completedDate > $1.completedDate }
        
        // For each exercise type, find the most recent completed workout if we don't have saved reps
        for exercise in Exercise.allCases {
            if savedReps[exercise] != nil {
                continue // Already have saved reps for this exercise
            }
            
            // Find the most recent completed record for this exercise
            for record in sortedRecords {
                if let exerciseRecord = record.exercises.first(where: { $0.exercise == exercise }) {
                    savedReps[exercise] = (
                        rep1: exerciseRecord.rep1,
                        rep2: exerciseRecord.rep2,
                        rep3: exerciseRecord.rep3
                    )
                    updated = true
                    print("TH99: Populated saved reps for \(exercise.rawValue) from history: \(exerciseRecord.rep1), \(exerciseRecord.rep2), \(exerciseRecord.rep3)")
                    break
                }
            }
        }
        
        if updated {
            saveReps()
            print("TH99: Updated saved reps from workout history")
        }
    }
    
    private func saveWeeklyCompletion() {
        encodePersisted(weeklyCompletion, key: weeklyKey)
    }
    
    private func saveSession() {
        encodePersisted(sessionState, key: sessionKey)
    }
    
    private func loadSavedSession() -> WorkoutSessionState? {
        guard let data = userDefaults.data(forKey: sessionKey) else {
            return nil
        }
        do {
            return try JSONDecoder().decode(WorkoutSessionState.self, from: data)
        } catch {
            let quarantineKey = "\(sessionKey).corrupt.\(Int(now().timeIntervalSince1970))"
            userDefaults.set(data, forKey: quarantineKey)
            userDefaults.removeObject(forKey: sessionKey)
            print("TH99: Discarded invalid saved session: \(error)")
            return nil
        }
    }
    
    private func clearSavedSession() {
        userDefaults.removeObject(forKey: sessionKey)
    }
    
    private func saveHistory() {
        encodePersisted(workoutHistory, key: historyKey)
    }
    
    private func saveStreak() {
        encodePersisted(streakState, key: streakKey)
    }

    private func encodePersisted<Value: Encodable>(_ value: Value, key: String) {
        do {
            userDefaults.set(try JSONEncoder().encode(value), forKey: key)
        } catch {
            print("TH99: Failed to save \(key): \(error)")
        }
    }
    
    // MARK: - Button Actions
    
    /// Handle numbered button press - shows appropriate view based on state
    func handleButtonPress(buttonId: String) {
        guard Self.buttonToWeekday[buttonId] != nil,
              !isButtonFuture(buttonId) else {
            return
        }

        // If a workout has been started (weight modified/confirmed), can't switch
        if case .active(let session) = sessionState {
            if session.hasStarted {
                return  // Locked into current workout
            }
        }
        
        // Check button state and show appropriate view
        if weeklyCompletion.isCompleted(buttonId) {
            // Already completed - show finish
            sessionState = .finished(buttonId: buttonId)
        } else if isButtonMissed(buttonId) {
            // Day passed without completion - show miss
            sessionState = .missed
        } else {
            // Available to do - show/start workout
            forceStartWorkout(buttonId: buttonId)
        }
    }
    
    /// Force start a workout (internal use)
    private func forceStartWorkout(buttonId: String) {
        // Determine workout type from button
        let workoutType: WorkoutType
        switch buttonId {
        case "one", "four":
            workoutType = .chestBicep
        case "two", "five":
            workoutType = .backTricep
        case "three", "six":
            workoutType = .quadShoulderAb
        default:
            return
        }
        
        let session = WorkoutSession(
            workoutType: workoutType,
            buttonId: buttonId,
            savedWeights: savedWeights,
            savedReps: savedReps,
            now: now(),
            calendar: calendar
        )
        
        // Debug: show loaded values for this workout
        for exerciseState in session.exerciseQueue {
            let e = exerciseState.exercise
            print("TH99: Starting \(e.rawValue) - weight: \(exerciseState.weight), reps: \(exerciseState.rep1)/\(exerciseState.rep2)/\(exerciseState.rep3)")
        }
        
        sessionState = .active(session)
        saveSession()
    }
    
    /// Start a workout from a numbered button (legacy, calls handleButtonPress)
    func startWorkout(buttonId: String) {
        handleButtonPress(buttonId: buttonId)
    }
    
    /// Increment the current value (weight or rep)
    func increment() {
        guard case .active(var session) = sessionState else { return }
        
        var exercise = session.currentExercise
        
        switch exercise.entryPhase {
        case .weight:
            exercise.weight = min(99, exercise.weight + 1)
            exercise.weightModified = true  // Mark as started
        case .rep1:
            exercise.rep1 = min(99, exercise.rep1 + 1)
        case .rep2:
            exercise.rep2 = min(99, exercise.rep2 + 1)
        case .rep3:
            exercise.rep3 = min(99, exercise.rep3 + 1)
        case .allConfirmed:
            return
        }
        
        session.currentExercise = exercise
        sessionState = .active(session)
        saveSession()
    }
    
    /// Decrement the current value (weight or rep)
    func decrement() {
        guard case .active(var session) = sessionState else { return }
        
        var exercise = session.currentExercise
        
        switch exercise.entryPhase {
        case .weight:
            exercise.weight = max(0, exercise.weight - 1)
            exercise.weightModified = true  // Mark as started
        case .rep1:
            exercise.rep1 = max(0, exercise.rep1 - 1)
        case .rep2:
            exercise.rep2 = max(0, exercise.rep2 - 1)
        case .rep3:
            exercise.rep3 = max(0, exercise.rep3 - 1)
        case .allConfirmed:
            return
        }
        
        session.currentExercise = exercise
        sessionState = .active(session)
        saveSession()
    }
    
    /// Confirm the current value and move to next phase
    func confirm() {
        guard case .active(var session) = sessionState else { return }
        
        var exercise = session.currentExercise
        
        // Reset the "just went back" flag - user can go back again after confirming
        exercise.justWentBack = false
        
        switch exercise.entryPhase {
        case .weight:
            exercise.weightConfirmed = true
            exercise.rep1State = .setting
            // Save weight for future sessions
            savedWeights[exercise.exercise] = exercise.weight
            saveWeights()
            
        case .rep1:
            exercise.rep1State = .confirmed
            exercise.rep2State = .setting
            // Start rest timer (for rest between rep1 and rep2)
            session.restTimerStartDate = now()
            session.restTimerPhase = .rep1
            restTimer.startTimer(forPhase: .rep1)
            
        case .rep2:
            exercise.rep2State = .confirmed
            exercise.rep3State = .setting
            // Reset and start rest timer (for rest between rep2 and rep3)
            session.restTimerStartDate = now()
            session.restTimerPhase = .rep2
            restTimer.startTimer(forPhase: .rep2)
            
        case .rep3:
            exercise.rep3State = .confirmed
            // Reset timer to default state
            session.restTimerStartDate = nil
            session.restTimerPhase = nil
            restTimer.resetTimer()
            // All confirmed - start timer for exercise completion
            session.currentExercise = exercise
            sessionState = .active(session)
            saveSession()
            startCompletionTimer()
            return
            
        case .allConfirmed:
            return
        }
        
        session.currentExercise = exercise
        sessionState = .active(session)
        saveSession()
    }
    
    /// Skip button has dual purpose:
    /// 1. Before weight confirmed: Move exercise to end of queue
    /// 2. After weight confirmed: Go back one step to re-edit (not allowed consecutively)
    func skip() {
        guard case .active(var session) = sessionState else { return }
        
        var exercise = session.currentExercise
        
        // If weight is NOT confirmed yet, use original skip behavior (move to end)
        if !exercise.weightConfirmed {
            // Can't skip if weight has been modified (user started adjusting)
            guard !exercise.weightModified else { return }
            
            // Can't skip if only one exercise left or already on last
            guard session.exerciseQueue.count > 1 else { return }
            guard session.currentExerciseIndex < session.exerciseQueue.count - 1 else { return }
            
            // Mark workout as started (can't switch to other days after skipping)
            session.hasSkipped = true
            
            // Remove current exercise and append to end
            let skippedExercise = session.exerciseQueue.remove(at: session.currentExerciseIndex)
            session.exerciseQueue.append(skippedExercise)
            
            // currentExerciseIndex stays the same (now points to what was next)
            sessionState = .active(session)
            saveSession()
            return
        }
        
        // Weight is confirmed - use "go back" behavior
        // Can't go back twice in a row (must confirm something first)
        guard !exercise.justWentBack else { return }
        
        // Cancel any pending completion timer (important for allConfirmed phase)
        completionTimer?.invalidate()
        completionTimer = nil
        
        // Go back one step based on current phase
        switch exercise.entryPhase {
        case .weight:
            // Already at weight, nothing to go back to
            return
            
        case .rep1:
            // Go back to weight
            exercise.weightConfirmed = false
            exercise.rep1State = .wait
            
        case .rep2:
            // Go back to rep1
            exercise.rep1State = .setting
            exercise.rep2State = .wait
            
        case .rep3:
            // Go back to rep2
            exercise.rep2State = .setting
            exercise.rep3State = .wait
            
        case .allConfirmed:
            // Go back to rep3
            exercise.rep3State = .setting
        }
        
        // Mark that we just went back (prevents consecutive go-backs)
        exercise.justWentBack = true
        session.currentExercise = exercise
        sessionState = .active(session)
        saveSession()
    }
    
    // MARK: - Completion Timer
    
    private func startCompletionTimer() {
        completionTimer?.invalidate()
        completionTimer = Timer.scheduledTimer(withTimeInterval: 0.67, repeats: false) { [weak self] _ in
            Task { @MainActor in
                self?.completeCurrentExercise()
            }
        }
    }
    
    private func completeCurrentExercise() {
        guard case .active(var session) = sessionState else { return }
        
        if session.isLastExercise {
            // Workout complete - save to history
            saveCompletedWorkout(session: session)
            
            let buttonId = session.buttonId
            weeklyCompletion.markCompleted(buttonId)
            saveWeeklyCompletion()
            
            // Increment streak
            streakState.incrementStreak(
                sessionID: session.sessionID,
                completedAt: now()
            )
            saveStreak()
            
            clearSavedSession()  // Clear saved session - workout is done
            sessionState = .finished(buttonId: buttonId)
        } else {
            // Move to next exercise
            session.currentExerciseIndex += 1
            // Reset rep STATES for new exercise (but keep pre-filled values from savedReps)
            session.exerciseQueue[session.currentExerciseIndex].rep1State = .wait
            session.exerciseQueue[session.currentExerciseIndex].rep2State = .wait
            session.exerciseQueue[session.currentExerciseIndex].rep3State = .wait
            session.exerciseQueue[session.currentExerciseIndex].weightConfirmed = false
            sessionState = .active(session)
            saveSession()  // Save progress to resume after app restart
        }
    }
    
    /// Save completed workout to history
    private func saveCompletedWorkout(session: WorkoutSession) {
        let completedAt = now()
        
        // Convert exercise states to completed records
        let exerciseRecords = session.exerciseQueue.map { exerciseState in
            CompletedExerciseRecord(
                exercise: exerciseState.exercise,
                weight: exerciseState.weight,
                rep1: exerciseState.rep1,
                rep2: exerciseState.rep2,
                rep3: exerciseState.rep3,
                date: completedAt,
                buttonId: session.buttonId
            )
        }
        
        let workoutRecord = CompletedWorkoutRecord(
            buttonId: session.buttonId,
            workoutType: session.workoutType,
            exercises: exerciseRecords,
            completedDate: completedAt,
            sessionID: session.sessionID
        )
        
        workoutHistory.addRecord(workoutRecord)
        saveHistory()
        
        // Save reps for each exercise (for pre-filling next workout)
        for exerciseState in session.exerciseQueue {
            savedReps[exerciseState.exercise] = (
                rep1: exerciseState.rep1,
                rep2: exerciseState.rep2,
                rep3: exerciseState.rep3
            )
            print("TH99: Saving reps for \(exerciseState.exercise.rawValue): \(exerciseState.rep1), \(exerciseState.rep2), \(exerciseState.rep3)")
        }
        saveReps()
        print("TH99: Saved \(savedReps.count) exercise rep entries")
    }
    
    /// Return to idle state (from finish or missed)
    func returnToIdle() {
        sessionState = .idle
    }
    
    // MARK: - Button State Helpers
    
    /// Check if a numbered button should show "on" state (completed this week)
    func isButtonOn(_ buttonId: String) -> Bool {
        return weeklyCompletion.isCompleted(buttonId)
    }
    
    /// Check if a numbered button can be pressed
    /// False if a workout has been started (weight modified/confirmed)
    func canStartWorkout(buttonId: String) -> Bool {
        guard Self.buttonToWeekday[buttonId] != nil,
              !isButtonFuture(buttonId) else {
            return false
        }
        if case .active(let session) = sessionState {
            return !session.hasStarted
        }
        return true
    }
    
    // MARK: - Data Screen
    
    /// Golden number calculator for current history
    var goldenCalculator: GoldenNumberCalculator {
        GoldenNumberCalculator(history: workoutHistory)
    }
    
    /// Current streak asset name for display
    var streakAssetName: String {
        streakState.assetName(for: currentWeekday)
    }
    
    /// Whether data screen is available (at least 2 weeks of data)
    var isDataScreenAvailable: Bool {
        goldenCalculator.isDataScreenAvailable
    }
    
    /// Open the data screen
    func openDataScreen() {
        // Can only open if data is available and workout hasn't started
        guard isDataScreenAvailable else { return }
        
        if case .active(let session) = sessionState {
            if session.hasStarted { return }
        }
        
        dataScreenState.isActive = true
        dataScreenState.resetToDefault(maxAvailable: goldenCalculator.maxWeeksAvailable)
    }
    
    /// Close the data screen
    func closeDataScreen() {
        dataScreenState.isActive = false
    }
    
    /// Increment weeks selection on data screen
    func incrementDataWeeks() {
        guard dataScreenState.isActive else { return }
        let max = goldenCalculator.maxWeeksAvailable
        if dataScreenState.canIncrease(maxAvailable: max) {
            dataScreenState.selectedWeeks += 1
        }
    }
    
    /// Decrement weeks selection on data screen
    func decrementDataWeeks() {
        guard dataScreenState.isActive else { return }
        if dataScreenState.canDecrease {
            dataScreenState.selectedWeeks -= 1
        }
    }
    
    /// Reset weeks to default on data screen (Confirm button)
    func resetDataWeeks() {
        guard dataScreenState.isActive else { return }
        dataScreenState.resetToDefault(maxAvailable: goldenCalculator.maxWeeksAvailable)
    }
    
    /// Handle data button press
    func handleDataButtonPress() {
        // If data screen is already open, do nothing
        if dataScreenState.isActive { return }
        
        // Can't open if not available (requires at least 2 weeks of workout data)
        guard isDataScreenAvailable else {
            print("Data screen not available: only \(workoutHistory.completedWeeksCount) weeks of data (need 2+)")
            return
        }
        
        // Can't open if workout has started
        if case .active(let session) = sessionState {
            if session.hasStarted { return }
        }
        
        openDataScreen()
    }
    
    // MARK: - Debug/Testing
    
    /// Reset all saved data (for testing purposes)
    /// Call this to clear all weights, completion status, history, and streak
    func resetAllData() {
        completionTimer?.invalidate()
        completionTimer = nil
        restTimer.resetTimer()

        userDefaults.removeObject(forKey: weightsKey)
        userDefaults.removeObject(forKey: repsKey)
        userDefaults.removeObject(forKey: weeklyKey)
        userDefaults.removeObject(forKey: sessionKey)
        userDefaults.removeObject(forKey: historyKey)
        userDefaults.removeObject(forKey: streakKey)
        
        savedWeights = [:]
        savedReps = [:]
        weeklyCompletion = WeeklyCompletionState()
        sessionState = .idle
        workoutHistory = WorkoutHistory()
        streakState = StreakState()
        dataScreenState = DataScreenState()
        
        // Re-initialize today's workout
        initializeTodayWorkout()
        
        print("All data has been reset")
    }
}
