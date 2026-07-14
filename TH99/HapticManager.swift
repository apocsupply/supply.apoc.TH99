import UIKit

/// Manages haptic feedback for the app
@MainActor
class HapticManager {
    static let shared = HapticManager()
    
    private let impactGenerator = UIImpactFeedbackGenerator(style: .heavy)
    
    private init() {
        // Prepare the generator for immediate use
        impactGenerator.prepare()
    }
    
    /// Trigger a strong vibration for button presses
    func strongVibration() {
        impactGenerator.impactOccurred(intensity: 1.0)
        // Re-prepare for next use
        impactGenerator.prepare()
    }
}
