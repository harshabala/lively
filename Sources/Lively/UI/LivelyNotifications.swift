import Foundation

extension Notification.Name {
    /// Posted when the welcome sheet asks to open a first-video file picker.
    static let livelyRequestFirstVideoPick = Notification.Name("livelyRequestFirstVideoPick")

    /// Posted to open the full workspace window.
    /// `userInfo?["tab"]` is `"displays"`, `"library"`, or `"settings"`.
    static let livelyOpenWorkspace = Notification.Name("livelyOpenWorkspace")

    /// Posted to present the Add Video sheet from any surface.
    static let livelyPresentAddVideo = Notification.Name("livelyPresentAddVideo")
}
