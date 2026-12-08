import CoreMotion
import Combine
import Foundation

/// The device's attitude, and the one thing this piece asks of it.
///
/// Two facts about Core Motion decide how this file is written, and both are
/// about review rather than about physics:
///
///   * `isDeviceMotionAvailable` is **false in the iOS Simulator**, and it is
///     false on a Mac running the app through Mac Catalyst. Apple's own
///     documentation lists CMMotionManager as iOS / iPadOS / Mac Catalyst /
///     visionOS / watchOS — there is no native macOS. A reviewer on either of
///     those would reach the last chapter and find a screen that can never
///     resolve. `available` is published so the view can take the other path
///     instead of hanging.
///
///   * A screenshot run cannot rotate a phone. The capture beats drive
///     `override(roll:pitch:)` directly, which is why the property is writable
///     from the view layer rather than private.
///
/// One `CMMotionManager` per app, per Apple's own note: more than one instance
/// degrades the update rate. This is the only one.
final class TiltSensor: ObservableObject {

    /// False on the Simulator and on Mac Catalyst. The chapter reads this and
    /// switches to the fallback rather than waiting forever for an angle.
    @Published private(set) var available: Bool = false

    /// Capture only: report no sensor on a device that has one. The fallback
    /// path is otherwise unreachable in CI, because the Simulator already takes
    /// it for every run — so without this there is no way to prove the two
    /// paths differ, or to photograph the real-device path at all.
    func forceUnavailable() {
        forced = true
        available = false
        stop()
    }

    /// Capture only: the other half of the same problem.
    ///
    /// The Simulator reports no motion, so every CI run of the third chapter
    /// takes the fallback — which means the one frame the chapter is about (the
    /// sentence, at an angle, resolved) could never be photographed, and the
    /// only picture of that chapter was a grey blur with an apology under it.
    /// With this, a capture beat can put the chapter on the real path with a
    /// fixed attitude and photograph it there.
    ///
    /// `start()` is skipped while forced, so nothing tries to open a device
    /// motion session that does not exist.
    func forceAvailable() {
        forced = true
        available = true
    }

    /// Degrees. Roll is the long edge tilting, pitch is the top edge lifting.
    @Published private(set) var roll: Double = 0
    @Published private(set) var pitch: Double = 0

    /// Set by a capture beat. Non-nil freezes the sensor and stands in for a
    /// rotation the screenshot run cannot perform.
    @Published private(set) var override: (roll: Double, pitch: Double)?

    private let manager = CMMotionManager()

    /// Set by either `force…` above: a capture run has decided the answer to
    /// "does this device have a sensor", so the manager must not be asked.
    private var forced = false

    /// Thirty hertz is plenty: the eye resolves a slow drift, and the aim has to
    /// be slow to be hard.
    private let interval: TimeInterval = 1.0 / 30.0

    /// What the view should read. The override wins when it is set.
    var current: (roll: Double, pitch: Double) {
        if let override { return override }
        return (roll, pitch)
    }

    init() {
        available = manager.isDeviceMotionAvailable
    }

    func start() {
        guard available, !forced, !manager.isDeviceMotionActive else { return }
        manager.deviceMotionUpdateInterval = interval
        // Two parameters, not one. `startDeviceMotionUpdates(to:withHandler:)`
        // hands back `(CMDeviceMotion?, Error?)`; a single-argument closure
        // here compiles in the author's head and nowhere else.
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let self, let motion else { return }
            // `attitude` is in radians; the whole scene thinks in degrees.
            self.roll = motion.attitude.roll * 180.0 / .pi
            self.pitch = motion.attitude.pitch * 180.0 / .pi
        }
    }

    func stop() {
        guard manager.isDeviceMotionActive else { return }
        manager.stopDeviceMotionUpdates()
    }

    /// Capture only: stand in for a rotation, as if the phone were held at
    /// these angles. Used by the `-tilt` launch argument so the aimed frame
    /// exists without a hand on the device.
    func override(roll: Double, pitch: Double) {
        override = (roll, pitch)
    }
}
