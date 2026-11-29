import Observation
import SwiftUI

/// The stack of pushed screens, shared so sheets and the scanner can open things.
@MainActor
@Observable
final class Navigator {
    var path: [Route] = []

    func open(_ route: Route) { path.append(route) }
    func popToRoot() { path.removeAll() }
    func pop() { if !path.isEmpty { path.removeLast() } }
}
