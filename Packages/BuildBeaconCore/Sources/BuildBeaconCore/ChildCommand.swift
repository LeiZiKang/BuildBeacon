import Foundation

/// Cancellation and timeout race exit and pipe EOF. Exactly one of them owns the continuation.
final class ChildCommand: @unchecked Sendable {
    private let lock = NSLock()
    private let process = Process()
    private var completion: CheckedContinuation<Data, Error>?
    private var timer: DispatchWorkItem?
    private var stdout = Data()
    private var stderr = Data()
    private var cancelled = false

    static func run(
        _ executable: String, arguments: [String], timeout: TimeInterval = 30,
        environment: [String: String]? = nil, captureOutput: Bool = true
    ) async throws -> Data {
        let command = ChildCommand()
        command.process.executableURL = URL(fileURLWithPath: executable)
        command.process.arguments = arguments
        // Leave the default environment intact so gh can locate its configuration.
        if let environment {
            command.process.environment = environment
        }
        return try await withTaskCancellationHandler {
            try Task.checkCancellation()
            return try await withCheckedThrowingContinuation { continuation in
                command.start(continuation, timeout: timeout, captureOutput: captureOutput)
            }
        } onCancel: {
            command.lock.withLock { command.cancelled = true }
            command.finish(.failure(CancellationError()), terminate: true)
        }
    }

    private func start(_ continuation: CheckedContinuation<Data, Error>, timeout: TimeInterval, captureOutput: Bool) {
        let output = Pipe()
        let errors = Pipe()
        process.standardInput = FileHandle.nullDevice
        if captureOutput {
            process.standardOutput = output
            process.standardError = errors
        } else {
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
        }

        let readers = DispatchGroup()
        readers.enter()
        let deadline = DispatchWorkItem { [weak self] in
            let error = GitHubChecksError.commandFailed("Command timed out after \(timeout)s")
            self?.finish(.failure(error), terminate: true)
        }
        process.terminationHandler = { [weak self] child in
            guard let self else { return }
            // A descendant may inherit a pipe. Keep the deadline armed until both reads finish.
            readers.notify(queue: .global()) { [self] in
                if child.terminationStatus == 0 {
                    finish(.success(lock.withLock { stdout }))
                } else {
                    let text = lock.withLock { String(decoding: stderr, as: UTF8.self) }
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    finish(.failure(GitHubChecksError.commandFailed(text.isEmpty ? "exit \(child.terminationStatus)" : text)))
                }
            }
        }
        defer { readers.leave() }
        do {
            try lock.withLock {
                if cancelled { throw CancellationError() }
                try process.run()
                completion = continuation
                timer = deadline
            }
        } catch {
            process.terminationHandler = nil
            continuation.resume(throwing: error)
            return
        }
        if timeout > 0 {
            DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: deadline)
        }
        guard captureOutput else { return }
        for (pipe, isError) in [(output, false), (errors, true)] {
            DispatchQueue.global().async(group: readers) { [self] in
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                lock.withLock {
                    if isError { stderr = data } else { stdout = data }
                }
            }
        }
    }

    private func finish(_ result: Result<Data, Error>, terminate: Bool = false) {
        let continuation = lock.withLock {
            defer { completion = nil }
            timer?.cancel()
            timer = nil
            return completion
        }
        guard let continuation else { return }
        if terminate && process.isRunning { process.terminate() }
        continuation.resume(with: result)
    }
}
