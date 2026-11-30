import SwiftUI
import AVFoundation

@main
struct SpellthingsApp: App {
    init() {
        // Let spoken words and sound effects play even when the silent switch is on.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    var body: some Scene {
        WindowGroup {
            WebAppView()
                .ignoresSafeArea()
                .background(Color("Background").ignoresSafeArea())
        }
    }
}
