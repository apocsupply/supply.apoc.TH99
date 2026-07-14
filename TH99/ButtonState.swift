import Foundation

/// Represents the visual state of a button
enum ButtonVisualState {
    case neutral
    case pushed
}

/// Represents whether a numbered button is on or off
enum ButtonToggleState {
    case off
    case on
}

/// Defines the type of button for asset loading
enum ButtonType {
    /// Numbered buttons (1-6) that have on/off states
    case numbered
    /// Simple buttons (data, skip, confirm, plus, minus) without on/off states
    case simple
}
