import Foundation

/// Configuration for each button including position and dimensions
struct ButtonConfig: Identifiable {
    let id: String
    let name: String
    let x: CGFloat
    let y: CGFloat
    let width: CGFloat
    let height: CGFloat
    let type: ButtonType
    
    /// All button configurations based on Figma exports
    /// Coordinates are for 1170×2532 canvas (iPhone 13 @3x)
    static let all: [ButtonConfig] = [
        // Row 1: Numbered buttons 1-3 and data
        ButtonConfig(id: "one", name: "one", x: 109, y: 491, width: 232, height: 232, type: .numbered),
        ButtonConfig(id: "two", name: "two", x: 349, y: 491, width: 232, height: 232, type: .numbered),
        ButtonConfig(id: "three", name: "three", x: 589, y: 491, width: 232, height: 232, type: .numbered),
        ButtonConfig(id: "data", name: "data", x: 829, y: 491, width: 232, height: 232, type: .simple),
        
        // Row 2: Numbered buttons 4-6 and skip
        ButtonConfig(id: "four", name: "four", x: 109, y: 731, width: 232, height: 232, type: .numbered),
        ButtonConfig(id: "five", name: "five", x: 349, y: 731, width: 232, height: 232, type: .numbered),
        ButtonConfig(id: "six", name: "six", x: 589, y: 731, width: 232, height: 232, type: .numbered),
        ButtonConfig(id: "skip", name: "skip", x: 829, y: 731, width: 232, height: 232, type: .simple),
        
        // Bottom row: Plus, Confirm, Minus
        ButtonConfig(id: "plus", name: "plus", x: 109, y: 2191, width: 352, height: 232, type: .simple),
        ButtonConfig(id: "confirm", name: "confirm", x: 469, y: 2191, width: 232, height: 232, type: .simple),
        ButtonConfig(id: "minus", name: "minus", x: 709, y: 2191, width: 352, height: 232, type: .simple),
    ]
}
