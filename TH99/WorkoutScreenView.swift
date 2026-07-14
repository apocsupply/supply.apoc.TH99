import SwiftUI

/// Displays the workout screen elements (exercise info, weight, reps, etc.)
struct WorkoutScreenView: View {
    @ObservedObject var workoutManager: WorkoutManager
    let scale: CGFloat
    
    var body: some View {
        // Use Group instead of ZStack so elements join the parent's coordinate system
        Group {
            switch workoutManager.sessionState {
            case .idle:
                // No workout active - show nothing
                EmptyView()
                
            case .active(let session):
                activeWorkoutView(session: session)
                
            case .finished:
                finishedView()
                
            case .missed:
                missedView()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilitySummary)
    }

    private var accessibilitySummary: String {
        switch workoutManager.sessionState {
        case .idle:
            return "No workout selected"
        case .finished:
            return "Workout complete"
        case .missed:
            return "Workout missed"
        case .active(let session):
            let exercise = session.currentExercise
            return "\(exercise.exercise.rawValue), weight \(exercise.weight), repetitions \(exercise.rep1), \(exercise.rep2), \(exercise.rep3)"
        }
    }
    
    // MARK: - Active Workout View
    
    @ViewBuilder
    private func activeWorkoutView(session: WorkoutSession) -> some View {
        let exercise = session.currentExercise
        
        // Current exercise name
        screenElement(
            asset: exercise.exercise.currentNameAsset,
            element: ScreenElements.currentExerciseName
        )
        
        // Current exercise visual
        screenElement(
            asset: exercise.exercise.currentVisualAsset,
            element: ScreenElements.currentExerciseVisual
        )
        
        // Weight display
        weightElement(exercise: exercise)
        
        // Rep 1
        repElement(
            value: exercise.rep1,
            state: exercise.rep1State,
            element: ScreenElements.rep1
        )
        
        // Rep 2
        repElement(
            value: exercise.rep2,
            state: exercise.rep2State,
            element: ScreenElements.rep2
        )
        
        // Rep 3
        repElement(
            value: exercise.rep3,
            state: exercise.rep3State,
            element: ScreenElements.rep3
        )
        
        // Progress bar
        screenElement(
            asset: exercise.progressAsset,
            element: ScreenElements.repProgress
        )
        
        // Arrow
        screenElement(
            asset: "screen_arrow",
            element: ScreenElements.arrow
        )
        
        // Next exercise name
        if let nextExercise = session.nextExercise {
            screenElement(
                asset: nextExercise.nextNameAsset,
                element: ScreenElements.nextExerciseName
            )
        } else {
            // End text is larger than normal next exercise name
            screenElement(
                asset: "next_exercise_name_end_text",
                element: ScreenElements.endText
            )
        }
        
        // Next exercise progress (1/4, 2/4, 3/4)
        if let progressAsset = session.progressIndicator {
            screenElement(
                asset: progressAsset,
                element: ScreenElements.nextExerciseProgress
            )
        }
    }
    
    // MARK: - Weight Element
    
    @ViewBuilder
    private func weightElement(exercise: ExerciseState) -> some View {
        let valueString = String(format: "%02d", exercise.weight)
        let suffix = exercise.weightConfirmed ? "confirm" : "set"
        let asset = "weight_\(valueString)_\(suffix)"
        
        screenElement(asset: asset, element: ScreenElements.weight)
    }
    
    // MARK: - Rep Element
    
    @ViewBuilder
    private func repElement(value: Int, state: SetState, element: ScreenElement) -> some View {
        // Shared rep assets - positioned differently for rep1/2/3
        let valueString = String(format: "%02d", value)
        let suffix: String = {
            switch state {
            case .wait:
                return "wait"
            case .setting:
                return "set"
            case .confirmed:
                return "confirm"
            }
        }()
        let asset = "rep_\(valueString)_\(suffix)"
        
        screenElement(asset: asset, element: element)
    }
    
    // MARK: - Finished View
    
    @ViewBuilder
    private func finishedView() -> some View {
        // Finish image is larger than normal exercise name - uses its own element size
        screenElement(
            asset: "current_exercise_name_finish_image",
            element: ScreenElements.finishMissImage
        )
    }
    
    // MARK: - Missed View
    
    @ViewBuilder
    private func missedView() -> some View {
        // Miss image is larger than normal exercise name - uses its own element size
        screenElement(
            asset: "current_exercise_name_miss_image",
            element: ScreenElements.finishMissImage
        )
    }
    
    // MARK: - Helper
    
    /// Renders a screen element at its designated position
    /// Uses the same positioning approach as buttons for consistency
    @ViewBuilder
    private func screenElement(asset: String, element: ScreenElement) -> some View {
        Image(asset)
            .resizable()
            .frame(
                width: element.width * scale,
                height: element.height * scale
            )
            .fixedSize()
            .offset(
                x: element.x * scale,
                y: element.y * scale
            )
    }
}
