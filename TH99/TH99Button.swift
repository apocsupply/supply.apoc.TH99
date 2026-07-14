import SwiftUI

/// A tactile button component with calculator-style press feedback
struct TH99Button: View {
    let config: ButtonConfig
    let scale: CGFloat
    @ObservedObject var workoutManager: WorkoutManager
    
    /// Current visual state (neutral vs pushed)
    @State private var visualState: ButtonVisualState = .neutral
    
    /// Timer to ensure minimum press duration for visual feedback
    @State private var pressTimer: Timer?
    
    /// Track if we're waiting for minimum press duration
    @State private var isWaitingForMinDuration = false
    
    /// Minimum duration (in seconds) for pushed state to be visible
    private let minPressDuration: TimeInterval = 0.07 // 70ms
    
    /// Whether this numbered button is for a future day (not yet available)
    private var isFutureButton: Bool {
        guard config.type == .numbered else { return false }
        return workoutManager.isButtonFuture(config.id)
    }
    
    /// Whether the data button should be disabled (not enough data)
    private var isDataButtonDisabled: Bool {
        guard config.id == "data" else { return false }
        return !workoutManager.isDataScreenAvailable
    }
    
    /// Whether this button is currently disabled (future button or data without enough data)
    private var isButtonDisabled: Bool {
        isFutureButton || isDataButtonDisabled
    }
    
    var body: some View {
        Image(imageName)
            .resizable()
            .frame(
                width: config.width * scale,
                height: config.height * scale
            )
            .fixedSize()
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        handlePressStart()
                    }
                    .onEnded { value in
                        let bounds = CGRect(
                            origin: .zero,
                            size: CGSize(
                                width: config.width * scale,
                                height: config.height * scale
                            )
                        )
                        handlePressEnd(shouldExecute: bounds.contains(value.location))
                    }
            )
            // Disable hit testing for disabled buttons (more reliable than conditional gesture)
            .allowsHitTesting(!isButtonDisabled)
            .accessibilityElement()
            .accessibilityLabel(accessibilityLabel)
            .accessibilityValue(accessibilityValue)
            .accessibilityAddTraits(.isButton)
            .accessibilityRespondsToUserInteraction(!isButtonDisabled)
            .accessibilityAction {
                guard !isButtonDisabled else { return }
                executeAction()
            }
    }
    
    /// Whether this numbered button is in "on" state (completed this week)
    private var isOn: Bool {
        guard config.type == .numbered else { return false }
        return workoutManager.isButtonOn(config.id)
    }
    
    /// Computes the correct image asset name based on button state
    private var imageName: String {
        let stateSuffix: String
        
        switch config.type {
        case .numbered:
            // Future buttons always show pushed_off
            if isFutureButton {
                stateSuffix = "pushed_off"
            } else {
                // Normal numbered buttons have on/off variants
                let toggleSuffix = isOn ? "on" : "off"
                switch visualState {
                case .neutral:
                    stateSuffix = "neutral_\(toggleSuffix)"
                case .pushed:
                    stateSuffix = "pushed_\(toggleSuffix)"
                }
            }
            
        case .simple:
            // Data button shows pushed when disabled (not enough data)
            if isDataButtonDisabled {
                stateSuffix = "pushed"
            } else {
                // Simple buttons just have neutral/pushed
                switch visualState {
                case .neutral:
                    stateSuffix = "neutral"
                case .pushed:
                    stateSuffix = "pushed"
                }
            }
        }
        
        return "\(config.name)_\(stateSuffix)"
    }
    
    /// Handle the start of a press
    private func handlePressStart() {
        guard visualState != .pushed else { return }
        guard !isFutureButton else { return }  // Extra safety
        guard !isDataButtonDisabled else { return }  // Extra safety
        
        // Play sound and haptic for active button press
        AudioManager.shared.playButtonSound()
        HapticManager.shared.strongVibration()
        
        // Immediately show pushed state
        visualState = .pushed
        
        // Start timer for minimum duration
        isWaitingForMinDuration = true
        pressTimer?.invalidate()
        pressTimer = Timer.scheduledTimer(withTimeInterval: minPressDuration, repeats: false) { _ in
            Task { @MainActor in
                isWaitingForMinDuration = false
            }
        }
    }
    
    /// Handle the end of a press
    private func handlePressEnd(shouldExecute: Bool) {
        guard !isFutureButton else { return }  // Extra safety
        guard !isDataButtonDisabled else { return }  // Extra safety
        
        if shouldExecute {
            executeAction()
        }
        
        if isWaitingForMinDuration {
            // Wait for minimum duration before returning to neutral
            pressTimer?.invalidate()
            pressTimer = Timer.scheduledTimer(withTimeInterval: minPressDuration, repeats: false) { _ in
                Task { @MainActor in
                    visualState = .neutral
                    isWaitingForMinDuration = false
                }
            }
        } else {
            // Minimum duration has passed, return immediately
            visualState = .neutral
        }
    }
    
    /// Execute the button's action
    private func executeAction() {
        // Check if data screen is active - handle differently
        if workoutManager.dataScreenState.isActive {
            executeDataScreenAction()
            return
        }
        
        switch config.id {
        case "one", "two", "three", "four", "five", "six":
            // Numbered buttons - show workout status or start workout
            // Pressing a numbered button also closes data screen
            workoutManager.closeDataScreen()
            if workoutManager.canStartWorkout(buttonId: config.id) {
                workoutManager.startWorkout(buttonId: config.id)
            }
            
        case "plus":
            workoutManager.increment()
            
        case "minus":
            workoutManager.decrement()
            
        case "confirm":
            workoutManager.confirm()
            
        case "skip":
            workoutManager.skip()
            
        case "data":
            workoutManager.handleDataButtonPress()
            
        default:
            break
        }
    }
    
    /// Execute button action when data screen is active
    private func executeDataScreenAction() {
        switch config.id {
        case "one", "two", "three", "four", "five", "six":
            // Numbered buttons close data screen and show workout
            workoutManager.closeDataScreen()
            if workoutManager.canStartWorkout(buttonId: config.id) {
                workoutManager.startWorkout(buttonId: config.id)
            }
            
        case "plus":
            workoutManager.incrementDataWeeks()
            
        case "minus":
            workoutManager.decrementDataWeeks()
            
        case "confirm":
            workoutManager.resetDataWeeks()
            
        case "skip":
            // Skip does nothing on data screen
            break
            
        case "data":
            // Pressing data while data screen is open does nothing
            break
            
        default:
            break
        }
    }

    private var accessibilityLabel: String {
        switch config.id {
        case "one": return "Workout one"
        case "two": return "Workout two"
        case "three": return "Workout three"
        case "four": return "Workout four"
        case "five": return "Workout five"
        case "six": return "Workout six"
        case "plus": return "Increase"
        case "minus": return "Decrease"
        case "confirm": return "Confirm"
        case "skip": return "Skip or go back"
        case "data": return "Workout statistics"
        default: return config.id
        }
    }

    private var accessibilityValue: String {
        if isButtonDisabled {
            return "Unavailable"
        }
        if config.type == .numbered {
            return isOn ? "Completed" : "Available"
        }
        return ""
    }
}

#Preview {
    ContentView()
}
