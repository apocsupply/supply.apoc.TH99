import AVFoundation
import UIKit
import UserNotifications

enum TH99NotificationIdentifier {
    static let timer90 = "supply.apoc.TH99.timer.90"
    static let timer120 = "supply.apoc.TH99.timer.120"
    static let timerIDs = [timer90, timer120]
    static let legacyTimerIDs = ["th99.timer.90", "th99.timer.120"]
}

/// Manages all audio playback for the app
@MainActor
class AudioManager: NSObject, @preconcurrency AVAudioPlayerDelegate {
    static let shared = AudioManager()
    
    private var buttonAudioPlayer: AVAudioPlayer?
    private var timerAudioPlayer: AVAudioPlayer?
    private var currentButtonSoundIndex = 1  // Cycles 1-13
    private var hasRequestedNotificationPermission = false
    
    private override init() {
        super.init()
        setupAudioSession()
        
        // Observe app lifecycle to handle foreground sounds
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleInterruption),
            name: AVAudioSession.interruptionNotification,
            object: nil
        )
    }
    
    /// Request permission for local notifications (needed for background timer sounds)
    private func requestNotificationPermission() {
        guard !hasRequestedNotificationPermission else { return }
        hasRequestedNotificationPermission = true
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.sound, .alert]) { granted, error in
            if granted {
                print("TH99: Notification permission granted")
            } else if let error = error {
                print("TH99: Notification permission error: \(error)")
            }
        }
    }
    
    /// Configure audio session to play in background and duck other audio
    private func setupAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            // Use playback category to:
            // - Play audio when phone is locked or app is in background
            // - Play on silent mode
            // - duckOthers: temporarily lower music volume while our sound plays
            try session.setCategory(.playback, mode: .default, options: [.duckOthers])
        } catch {
            print("Failed to setup audio session: \(error)")
        }
    }
    
    /// Handle audio session interruptions (e.g., phone call)
    @objc private func handleInterruption(notification: Notification) {
        guard let userInfo = notification.userInfo,
              let typeValue = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: typeValue) else {
            return
        }
        
        switch type {
        case .began:
            // Interruption began - audio will be paused automatically
            break
        case .ended:
            // Interruption ended - reactivate session and resume if needed
            if let optionsValue = userInfo[AVAudioSessionInterruptionOptionKey] as? UInt {
                let options = AVAudioSession.InterruptionOptions(rawValue: optionsValue)
                if options.contains(.shouldResume) {
                    do {
                        try AVAudioSession.sharedInstance().setActive(true)
                    } catch {
                        print("Failed to reactivate audio session: \(error)")
                    }
                }
            }
        @unknown default:
            break
        }
    }
    
    /// Play the next button sound in the cycle (1-13)
    func playButtonSound() {
        let soundName = "button\(currentButtonSoundIndex)time"
        buttonAudioPlayer = playSound(named: soundName)
        
        // Cycle to next sound
        currentButtonSoundIndex += 1
        if currentButtonSoundIndex > 13 {
            currentButtonSoundIndex = 1
        }
    }
    
    /// Play the 90-second timer warning sound (immediate, for foreground)
    func playTimer90Sound() {
        timerAudioPlayer = playSound(named: "timer90")
    }
    
    /// Play the 120-second timer warning sound (immediate, for foreground)
    func playTimer120Sound() {
        timerAudioPlayer = playSound(named: "timer120")
    }
    
    /// Schedule timer sounds as local notifications (works in background)
    /// - Parameters:
    ///   - seconds90: seconds until 90s sound should play
    ///   - seconds120: seconds until 120s sound should play
    func scheduleTimerNotifications(seconds90: TimeInterval, seconds120: TimeInterval) {
        let center = UNUserNotificationCenter.current()
        requestNotificationPermission()
        
        // Cancel any existing timer notifications first
        cancelTimerNotifications()
        
        // Schedule 90-second notification
        if seconds90 > 0 {
            let content90 = UNMutableNotificationContent()
            content90.title = "Rest Timer"
            content90.body = "90 seconds"
            content90.sound = UNNotificationSound(named: UNNotificationSoundName("timer90.caf"))
            content90.interruptionLevel = .timeSensitive
            
            let trigger90 = UNTimeIntervalNotificationTrigger(timeInterval: seconds90, repeats: false)
            let request90 = UNNotificationRequest(
                identifier: TH99NotificationIdentifier.timer90,
                content: content90,
                trigger: trigger90
            )
            
            center.add(request90) { error in
                if let error = error {
                    print("TH99: Failed to schedule 90s notification: \(error)")
                }
            }
        }
        
        // Schedule 120-second notification
        if seconds120 > 0 {
            let content120 = UNMutableNotificationContent()
            content120.title = "Rest Timer"
            content120.body = "120 seconds - Time to lift!"
            content120.sound = UNNotificationSound(named: UNNotificationSoundName("timer120.caf"))
            content120.interruptionLevel = .timeSensitive
            
            let trigger120 = UNTimeIntervalNotificationTrigger(timeInterval: seconds120, repeats: false)
            let request120 = UNNotificationRequest(
                identifier: TH99NotificationIdentifier.timer120,
                content: content120,
                trigger: trigger120
            )
            
            center.add(request120) { error in
                if let error = error {
                    print("TH99: Failed to schedule 120s notification: \(error)")
                }
            }
        }
    }
    
    /// Cancel all scheduled timer notifications
    func cancelTimerNotifications() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(
            withIdentifiers: TH99NotificationIdentifier.timerIDs
                + TH99NotificationIdentifier.legacyTimerIDs
        )
    }
    
    /// Play a sound file by name
    private func playSound(named name: String) -> AVAudioPlayer? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "caf") else {
            print("Sound file not found: \(name).caf")
            return nil
        }
        
        do {
            // Reactivate audio session to ensure it's ready
            try AVAudioSession.sharedInstance().setActive(true)
            
            let newPlayer = try AVAudioPlayer(contentsOf: url)
            newPlayer.delegate = self
            newPlayer.prepareToPlay()
            newPlayer.play()
            return newPlayer
        } catch {
            print("Failed to play sound \(name): \(error)")
            return nil
        }
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        if player === buttonAudioPlayer {
            buttonAudioPlayer = nil
        }
        if player === timerAudioPlayer {
            timerAudioPlayer = nil
        }
        deactivateAudioSessionIfIdle()
    }

    private func deactivateAudioSessionIfIdle() {
        guard buttonAudioPlayer?.isPlaying != true,
              timerAudioPlayer?.isPlaying != true else {
            return
        }
        do {
            try AVAudioSession.sharedInstance().setActive(
                false,
                options: .notifyOthersOnDeactivation
            )
        } catch {
            print("Failed to deactivate audio session: \(error)")
        }
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
}
