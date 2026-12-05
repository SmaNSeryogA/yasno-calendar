import LocalAuthentication
import OSLog
import Security
import SwiftUI

@MainActor
final class AppLock: ObservableObject {
    enum Method {
        case system, passcode
    }

    enum Failure: Equatable {
        case cancelled, unavailable, passcodeMissing

        var message: LocalizedStringKey {
            switch self {
            case .cancelled: return "Вход отменён. Можно попробовать снова или ввести код‑пароль."
            case .unavailable: return "Не удалось подтвердить вход. Попробуйте снова."
            case .passcodeMissing: return "На iPhone нет код‑пароля. Включите его в настройках iPhone или снимите блокировку «Ясно»."
            }
        }
    }

    @Published private(set) var unlocked = false
    @Published private(set) var busy = false
    @Published private(set) var failure: Failure?
    private var context: LAContext?
    private var prompted = false
    private let logger = Logger(subsystem: "ru.yasno.calendar", category: "AppLock")

    func seal() {
        context?.invalidate()
        context = nil
        unlocked = false
        busy = false
        failure = nil
        prompted = false
    }

    func requestAutomatically() async {
        guard !unlocked, !prompted, !busy else { return }
        await authenticate()
    }

    func authenticate(_ method: Method = .system, enabling: Bool = false) async {
        guard !busy else { return }
        prompted = true
        failure = nil
        busy = true
        let attempt = LAContext()
        attempt.localizedFallbackTitle = String(localized: "Ввести код‑пароль")
        context = attempt
        defer {
            if context === attempt {
                busy = false
                context = nil
            }
        }

        var policyError: NSError?
        guard attempt.canEvaluatePolicy(.deviceOwnerAuthentication, error: &policyError) else {
            record(policyError)
            return
        }

        let reason = enabling ? String(localized: "Подтвердите включение блокировки.")
                              : String(localized: "Подтвердите вход в календарь.")
        do {
            let success: Bool
            switch method {
            case .system:
                // iOS offers the passcode when Face ID is unavailable or the user chooses it.
                success = try await attempt.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
            case .passcode:
                var accessError: Unmanaged<CFError>?
                guard let access = SecAccessControlCreateWithFlags(nil, kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly,
                                                                   .devicePasscode, &accessError) else {
                    if let error = accessError?.takeRetainedValue() {
                        let code = CFErrorGetCode(error)
                        logger.error("Could not create passcode constraint: \(code, privacy: .public)")
                    }
                    failure = .unavailable
                    return
                }
                success = try await attempt.evaluateAccessControl(access, operation: .useItem, localizedReason: reason)
            }
            guard context === attempt else { return }
            if success {
                unlocked = true
            } else {
                record(nil)
            }
        } catch {
            guard context === attempt else { return }
            record(error)
        }
    }

    func recoverIfPasscodeRemoved(settings: ThemeStore) {
        guard failure == .passcodeMissing, !busy else { return }
        var error: NSError?
        guard !LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: &error),
              error?.domain == LAError.errorDomain, error?.code == LAError.Code.passcodeNotSet.rawValue else {
            return
        }
        settings.lockEnabled = false
        seal()
    }

    private func record(_ error: Error?) {
        let nsError = error.map { $0 as NSError }
        let code = nsError?.domain == LAError.errorDomain ? nsError.flatMap { LAError.Code(rawValue: $0.code) } : nil
        logger.notice("Local authentication did not complete: \(nsError?.code ?? 0, privacy: .public)")
        switch code {
        case .passcodeNotSet: failure = .passcodeMissing
        case .userCancel, .userFallback, .systemCancel, .appCancel: failure = .cancelled
        default: failure = .unavailable
        }
    }
}

struct YasnoLockedView: View {
    @EnvironmentObject private var settings: ThemeStore
    @EnvironmentObject private var lock: AppLock
    @Environment(\.yasnoColors) private var colors

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Image(systemName: "lock.shield")
                    .font(.largeTitle)
                    .foregroundStyle(colors.accent.color)
                    .accessibilityHidden(true)
                Text("Календарь закрыт")
                    .font(.title2.bold())
                if let failure = lock.failure {
                    Text(failure.message)
                        .foregroundStyle(colors.secondaryText.color)
                        .multilineTextAlignment(.center)
                }
                if lock.failure == .passcodeMissing {
                    Button("Снять блокировку «Ясно»", role: .destructive) {
                        lock.recoverIfPasscodeRemoved(settings: settings)
                    }
                }
                Button {
                    Task { await lock.authenticate() }
                } label: {
                    Text("Разблокировать")
                        .foregroundStyle(colors.onAccent.color)
                }
                .buttonStyle(.borderedProminent)
                .tint(colors.accent.color)
                Button("Ввести код‑пароль") {
                    Task { await lock.authenticate(.passcode) }
                }
                if lock.busy {
                    ProgressView()
                }
            }
            .disabled(lock.busy)
            .padding(32)
            .frame(maxWidth: 440)
            .frame(maxWidth: .infinity)
        }
        .safeAreaPadding(.top, 40)
        .background(colors.background.color.ignoresSafeArea())
        .foregroundStyle(colors.text.color)
    }
}
