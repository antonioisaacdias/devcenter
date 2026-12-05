import DevCenterCore
import SwiftUI

extension ContainerRuntimeError {
    /// User-facing text; Core never builds display strings.
    var localizedText: LocalizedStringKey {
        switch self {
        case .colimaNotInstalled:
            return "Colima is not installed"
        case .colimaTimedOut:
            return "Colima did not respond"
        case .colimaFailed(let exitCode):
            return "Colima failed (exit code \(Int(exitCode)))"
        case .dockerUnreachable:
            return "Docker is not responding"
        case .dockerRejected(let statusCode, let message):
            return "Docker error \(statusCode): \(message)"
        case .invalidResponse:
            return "Unexpected response from Docker"
        }
    }
}
