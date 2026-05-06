import ApplicationServices
import Foundation

final class DisplayReconfigurationObserver: @unchecked Sendable {
    private let onChange: @MainActor @Sendable () -> Void

    init(onChange: @escaping @MainActor @Sendable () -> Void) {
        self.onChange = onChange
        let pointer = Unmanaged.passUnretained(self).toOpaque()
        CGDisplayRegisterReconfigurationCallback(Self.callback, pointer)
    }

    deinit {
        let pointer = Unmanaged.passUnretained(self).toOpaque()
        CGDisplayRemoveReconfigurationCallback(Self.callback, pointer)
    }

    private static let callback: CGDisplayReconfigurationCallBack = { _, flags, userInfo in
        guard flags.contains(.addFlag) || flags.contains(.removeFlag) || flags.contains(.setModeFlag),
              let userInfo else {
            return
        }
        let observer = Unmanaged<DisplayReconfigurationObserver>.fromOpaque(userInfo).takeUnretainedValue()
        Task { @MainActor in
            observer.onChange()
        }
    }
}
