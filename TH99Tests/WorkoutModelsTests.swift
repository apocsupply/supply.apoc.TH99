import XCTest
@testable import TH99

@MainActor
final class WorkoutModelsTests: XCTestCase {
    private final class ClockBox {
        var date: Date

        init(_ date: Date) {
            self.date = date
        }
    }

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(
            year: year,
            month: month,
            day: day,
            hour: hour
        ))!
    }

    private func defaults() -> UserDefaults {
        let suite = "TH99Tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    private func record(
        completedAt: Date,
        value: Int,
        sessionID: UUID = UUID()
    ) -> CompletedWorkoutRecord {
        CompletedWorkoutRecord(
            buttonId: "two",
            workoutType: .backTricep,
            exercises: [
                CompletedExerciseRecord(
                    exercise: .pull,
                    weight: value,
                    rep1: 1,
                    rep2: 0,
                    rep3: 0,
                    date: completedAt,
                    buttonId: "two"
                )
            ],
            completedDate: completedAt,
            sessionID: sessionID
        )
    }

    func testWeeklyCompletionResetsAtTuesdayBoundary() {
        let monday = date(2026, 7, 13)
        let tuesday = date(2026, 7, 14)
        var state = WeeklyCompletionState()
        state.workoutWeekStart = WeeklyCompletionState.currentWorkoutWeekStart(
            now: monday,
            calendar: calendar
        )
        state.markCompleted("six")

        XCTAssertTrue(state.resetIfNewWeek(now: tuesday, calendar: calendar))
        XCTAssertTrue(state.completedButtons.isEmpty)
    }

    func testManagerRefreshesDateDerivedStateWithoutRelaunch() {
        let clock = ClockBox(date(2026, 7, 13))
        let manager = WorkoutManager(
            userDefaults: defaults(),
            now: { clock.date },
            calendar: calendar
        )
        XCTAssertEqual(manager.currentWeekday, 2)
        XCTAssertEqual(manager.todayButton, "six")

        clock.date = date(2026, 7, 14)
        manager.refreshForCurrentDate()

        XCTAssertEqual(manager.currentWeekday, 3)
        XCTAssertEqual(manager.todayButton, "one")
    }

    func testStaleSavedSessionIsDiscarded() throws {
        let currentDate = date(2026, 7, 14)
        let oldDate = date(2026, 7, 7)
        let defaults = defaults()
        let stale = WorkoutSession(
            workoutType: .chestBicep,
            buttonId: "one",
            savedWeights: [:],
            savedReps: [:],
            now: oldDate,
            calendar: calendar
        )
        defaults.set(
            try JSONEncoder().encode(WorkoutSessionState.active(stale)),
            forKey: "activeSession"
        )

        let manager = WorkoutManager(
            userDefaults: defaults,
            now: { currentDate },
            calendar: calendar
        )

        guard case .active(let restored) = manager.sessionState else {
            return XCTFail("Expected a fresh Tuesday session")
        }
        XCTAssertTrue(calendar.isDate(restored.scheduledDate!, inSameDayAs: currentDate))
        XCTAssertNotEqual(restored.sessionID, stale.sessionID)
    }

    func testMalformedSavedSessionIsDiscarded() throws {
        let currentDate = date(2026, 7, 14)
        let defaults = defaults()
        var malformed = WorkoutSession(
            workoutType: .chestBicep,
            buttonId: "one",
            savedWeights: [:],
            savedReps: [:],
            now: currentDate,
            calendar: calendar
        )
        malformed.exerciseQueue = []
        defaults.set(
            try JSONEncoder().encode(WorkoutSessionState.active(malformed)),
            forKey: "activeSession"
        )

        let manager = WorkoutManager(
            userDefaults: defaults,
            now: { currentDate },
            calendar: calendar
        )

        guard case .active(let restored) = manager.sessionState else {
            return XCTFail("Expected malformed state to be replaced")
        }
        XCTAssertEqual(restored.exerciseQueue.count, 4)
        XCTAssertEqual(restored.currentExerciseIndex, 0)
    }

    func testRestTimerElapsedTimeIsRestoredWithSession() throws {
        let currentDate = date(2026, 7, 14)
        let defaults = defaults()
        var session = WorkoutSession(
            workoutType: .chestBicep,
            buttonId: "one",
            savedWeights: [:],
            savedReps: [:],
            now: currentDate,
            calendar: calendar
        )
        session.currentExercise.weightConfirmed = true
        session.currentExercise.rep1State = .confirmed
        session.currentExercise.rep2State = .setting
        session.restTimerStartDate = currentDate.addingTimeInterval(-35)
        session.restTimerPhase = .rep1
        defaults.set(
            try JSONEncoder().encode(WorkoutSessionState.active(session)),
            forKey: "activeSession"
        )

        let manager = WorkoutManager(
            userDefaults: defaults,
            now: { currentDate },
            calendar: calendar
        )

        XCTAssertTrue(manager.restTimer.isRunning)
        XCTAssertEqual(manager.restTimer.elapsedSeconds, 35)
        manager.restTimer.resetTimer()
    }

    func testAllConfirmedSessionCompletesAfterRestore() async throws {
        let currentDate = date(2026, 7, 14)
        let defaults = defaults()
        var session = WorkoutSession(
            workoutType: .chestBicep,
            buttonId: "one",
            savedWeights: [:],
            savedReps: [:],
            now: currentDate,
            calendar: calendar
        )
        session.currentExerciseIndex = session.exerciseQueue.count - 1
        session.currentExercise.weightConfirmed = true
        session.currentExercise.rep1State = .confirmed
        session.currentExercise.rep2State = .confirmed
        session.currentExercise.rep3State = .confirmed
        defaults.set(
            try JSONEncoder().encode(WorkoutSessionState.active(session)),
            forKey: "activeSession"
        )

        let manager = WorkoutManager(
            userDefaults: defaults,
            now: { currentDate },
            calendar: calendar
        )
        try await Task.sleep(for: .seconds(1))

        XCTAssertEqual(manager.workoutHistory.records.count, 1)
        XCTAssertTrue(manager.weeklyCompletion.isCompleted("one"))
        XCTAssertEqual(manager.streakState.count, 1)
    }

    func testWeeklyStatisticAveragesTwoWorkoutsAndUsesOneWhenMissing() {
        let week = date(2026, 7, 14, hour: 0)
        var history = WorkoutHistory()
        history.addRecord(record(completedAt: date(2026, 7, 14), value: 20))
        XCTAssertEqual(history.goldenNumber(for: .back, inWeekStarting: week), 20)

        history.addRecord(record(completedAt: date(2026, 7, 18), value: 40))
        XCTAssertEqual(history.goldenNumber(for: .back, inWeekStarting: week), 30)
    }

    func testEmptyWeekInterpolatesNearestWorkoutOnEachSide() {
        let emptyWeek = date(2026, 7, 14, hour: 0)
        var history = WorkoutHistory()
        history.addRecord(record(completedAt: date(2026, 7, 13), value: 20))
        history.addRecord(record(completedAt: date(2026, 7, 22), value: 40))

        XCTAssertEqual(
            history.closestGoldenNumber(for: .back, around: emptyWeek),
            30
        )
    }

    func testEmptyWeekWithoutBothSidesIsUnavailable() {
        let emptyWeek = date(2026, 7, 14, hour: 0)
        var history = WorkoutHistory()
        history.addRecord(record(completedAt: date(2026, 7, 13), value: 20))

        XCTAssertNil(history.closestGoldenNumber(for: .back, around: emptyWeek))
    }

    func testHistoryRejectsDuplicateSessionRecords() {
        let sessionID = UUID()
        var history = WorkoutHistory()
        history.addRecord(record(
            completedAt: date(2026, 7, 14),
            value: 20,
            sessionID: sessionID
        ))
        history.addRecord(record(
            completedAt: date(2026, 7, 14),
            value: 20,
            sessionID: sessionID
        ))

        XCTAssertEqual(history.records.count, 1)
    }
}
