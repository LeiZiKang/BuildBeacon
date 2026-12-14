import Foundation

/// A successful empty result removes old rows. Only failed projects retain cached rows.
struct ProviderBatch: Sendable {
    struct Disappeared: Error {}

    var runs: [CloudBuildRun] = []
    var failures: [String: Error] = [:]
    var successes = 0

    func values() throws -> [CloudBuildRun] {
        if successes == 0, let error = failures.values.first { throw error }
        return runs
    }

    static func collect<Item: Sendable>(
        _ items: [Item],
        id: (Item) -> String,
        fetch: @escaping @Sendable (Item) async throws -> [CloudBuildRun]
    ) async throws -> ProviderBatch {
        try Task.checkCancellation()
        return try await withThrowingTaskGroup(of: (String, Result<[CloudBuildRun], Error>).self) { tasks in
            for item in items {
                let key = id(item)
                tasks.addTask {
                    do { return (key, .success(try await fetch(item))) }
                    catch { return (key, .failure(error)) }
                }
            }
            var batch = ProviderBatch()
            for try await (key, result) in tasks {
                try Task.checkCancellation()
                switch result {
                case .success(let rows):
                    batch.successes += 1
                    batch.runs += rows
                case .failure(let error) where error is Disappeared:
                    continue
                case .failure(let error):
                    batch.failures[key] = error
                }
            }
            return batch
        }
    }
}
