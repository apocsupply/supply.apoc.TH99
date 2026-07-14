import SwiftUI

struct ContentView: View {
    /// Canvas dimensions matching Figma design (iPhone 13 @3x)
    private let canvasWidth: CGFloat = 1170
    private let canvasHeight: CGFloat = 2532

    /// Central workout state manager
    @StateObject private var workoutManager = WorkoutManager()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        GeometryReader { geometry in
            let scale = min(
                geometry.size.width / canvasWidth,
                geometry.size.height / canvasHeight
            )
            let contentWidth = canvasWidth * scale
            let contentHeight = canvasHeight * scale
            let originX = (geometry.size.width - contentWidth) / 2
            let originY = (geometry.size.height - contentHeight) / 2

            ZStack(alignment: .topLeading) {
                Image("background")
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(
                        width: geometry.size.width,
                        height: geometry.size.height
                    )
                    .clipped()
                    .accessibilityHidden(true)

                ZStack(alignment: .topLeading) {
                    if workoutManager.dataScreenState.isActive {
                        DataScreenView(workoutManager: workoutManager, scale: scale)
                    } else {
                        WorkoutScreenView(workoutManager: workoutManager, scale: scale)
                    }

                    ForEach(ButtonConfig.all) { config in
                        TH99Button(config: config, scale: scale, workoutManager: workoutManager)
                            .offset(
                                x: config.x * scale,
                                y: config.y * scale
                            )
                    }

                    Image(workoutManager.streakAssetName)
                        .resizable()
                        .frame(
                            width: StreakElements.streak.width * scale,
                            height: StreakElements.streak.height * scale
                        )
                        .offset(
                            x: StreakElements.streak.x * scale,
                            y: StreakElements.streak.y * scale
                        )
                        .allowsHitTesting(false)
                        .accessibilityLabel("Workout streak")
                        .accessibilityValue("\(workoutManager.streakState.count)")

                    RestTimerView(restTimer: workoutManager.restTimer, scale: scale)

                    Image("reflection")
                        .resizable()
                        .frame(
                            width: ScreenElements.reflection.width * scale,
                            height: ScreenElements.reflection.height * scale
                        )
                        .offset(
                            x: ScreenElements.reflection.x * scale,
                            y: ScreenElements.reflection.y * scale
                        )
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                .frame(width: contentWidth, height: contentHeight, alignment: .topLeading)
                .offset(x: originX, y: originY)
            }
            .frame(
                width: geometry.size.width,
                height: geometry.size.height,
                alignment: .topLeading
            )
        }
        .ignoresSafeArea()
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                workoutManager.refreshForCurrentDate()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            workoutManager.refreshForCurrentDate()
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            workoutManager.refreshForCurrentDate()
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
            workoutManager.refreshForCurrentDate()
        }
    }
}

private struct RestTimerView: View {
    @ObservedObject var restTimer: RestTimerState
    let scale: CGFloat

    var body: some View {
        Image(restTimer.assetName)
            .resizable()
            .frame(
                width: TimerElements.timer.width * scale,
                height: TimerElements.timer.height * scale
            )
            .offset(
                x: TimerElements.timer.x * scale,
                y: TimerElements.timer.y * scale
            )
            .allowsHitTesting(false)
            .accessibilityLabel("Rest timer")
            .accessibilityValue("\(restTimer.elapsedSeconds) seconds")
    }
}

#Preview {
    ContentView()
}
