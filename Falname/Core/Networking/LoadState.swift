import Foundation

/// Generic async load state used by every feature view model.
enum LoadState<Value> {
    case idle
    case loading
    case success(Value)
    case failure(String)

    var value: Value? {
        if case let .success(v) = self { return v }
        return nil
    }

    var isLoading: Bool {
        if case .loading = self { return true }
        return false
    }

    var errorMessage: String? {
        if case let .failure(m) = self { return m }
        return nil
    }
}
