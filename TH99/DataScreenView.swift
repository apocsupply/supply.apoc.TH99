import SwiftUI

/// Displays the data/statistics screen with weekly comparisons
struct DataScreenView: View {
    @ObservedObject var workoutManager: WorkoutManager
    let scale: CGFloat
    
    var body: some View {
        Group {
            // Body visual (static anatomical illustration)
            screenElement(asset: "data_body", element: DataScreenElements.body)
            
            // Selection controls: "Last X Weeks"
            lastElement
            xWeeksElement
            weeksElement
            
            // Statistics for all 7 muscle groups
            ForEach(MuscleGroup.displayOrder, id: \.rawValue) { muscle in
                statisticElement(for: muscle)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilitySummary)
    }

    private var accessibilitySummary: String {
        let weeks = workoutManager.dataScreenState.selectedWeeks
        let values = MuscleGroup.displayOrder.map { muscle -> String in
            if let percentage = workoutManager.goldenCalculator.percentageChange(
                for: muscle,
                weeksAgo: weeks
            ) {
                return "\(muscle.rawValue) \(percentage) percent"
            }
            return "\(muscle.rawValue) unavailable"
        }
        return "Statistics for \(weeks) weeks ago. \(values.joined(separator: ", "))"
    }
    
    // MARK: - Selection Elements
    
    /// "Last" indicator - shows yes/no for increase
    private var lastElement: some View {
        let canIncrease = workoutManager.dataScreenState.canIncrease(
            maxAvailable: workoutManager.goldenCalculator.maxWeeksAvailable
        )
        let asset = canIncrease ? "data_selection_last_yes_increase" : "data_selection_last_no_increase"
        
        return screenElement(asset: asset, element: DataScreenElements.last)
    }
    
    /// X weeks number display
    private var xWeeksElement: some View {
        let weeks = workoutManager.dataScreenState.selectedWeeks
        let asset = "data_selection_x_\(weeks)"
        
        return screenElement(asset: asset, element: DataScreenElements.xWeeks)
    }
    
    /// "Weeks" indicator - shows yes/no for decrease
    private var weeksElement: some View {
        let canDecrease = workoutManager.dataScreenState.canDecrease
        let asset = canDecrease ? "data_selection_weeks_yes_decrease" : "data_selection_weeks_no_decrease"
        
        return screenElement(asset: asset, element: DataScreenElements.weeks)
    }
    
    // MARK: - Statistics Elements
    
    /// Statistic display for a muscle group
    private func statisticElement(for muscle: MuscleGroup) -> some View {
        let weeksAgo = workoutManager.dataScreenState.selectedWeeks
        let calculator = workoutManager.goldenCalculator
        let element = DataScreenElements.statistic(for: muscle)
        
        return Group {
            if let asset = calculator.percentageAssetName(for: muscle, weeksAgo: weeksAgo) {
                screenElement(asset: asset, element: element)
            }
        }
    }
    
    // MARK: - Helper
    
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

#Preview {
    ContentView()
}
