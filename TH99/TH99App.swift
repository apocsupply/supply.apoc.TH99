import SwiftUI
import UserNotifications

/// App Delegate to handle notification callbacks
class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil) -> Bool {
        // Set ourselves as the notification delegate
        UNUserNotificationCenter.current().delegate = self
        return true
    }
    
    // Handle notifications when app is in foreground
    // We suppress the banner since we play sounds directly in the app
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        // Don't show banner/sound for timer notifications when app is in foreground
        // (the app plays sounds directly via AVAudioPlayer)
        let id = notification.request.identifier
        if TH99NotificationIdentifier.timerIDs.contains(id) {
            // Suppress notification when in foreground - app handles it directly
            completionHandler([])
        } else {
            // For any other notifications, show them normally
            completionHandler([.banner, .sound])
        }
    }
    
    // Handle notification taps (optional, but good to have)
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        // User tapped on notification - just open the app (default behavior)
        completionHandler()
    }
}

@main
struct TH99App: App {
    // Connect the AppDelegate
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .ignoresSafeArea()
        }
    }
}
