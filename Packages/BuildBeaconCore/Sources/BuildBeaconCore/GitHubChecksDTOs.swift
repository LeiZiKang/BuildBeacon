import Foundation

struct GHRepoEntry: Decodable {
    let nameWithOwner: String
    let name: String
    let defaultBranchRef: BranchRef?

    struct BranchRef: Decodable {
        let name: String
    }
}

struct GHCommitRef: Decodable {
    let sha: String
}

struct GHCheckRunsResponse: Decodable {
    let check_runs: [GHCheckRun]

    struct GHCheckRun: Decodable {
        let id: Int
        let name: String
        let head_sha: String
        let status: String
        let conclusion: String?
        let started_at: String?
        let completed_at: String?
        let details_url: String?
        let app: GHApp?
        let output: GHCheckOutput?

        struct GHApp: Decodable {
            let slug: String?
        }

        struct GHCheckOutput: Decodable {
            let title: String?
            let summary: String?
            let text: String?
        }
    }
}

struct GHCheckSuitesResponse: Decodable {
    let check_suites: [GHCheckSuite]

    struct GHCheckSuite: Decodable {
        let id: Int
        let head_branch: String?
        let head_sha: String
        let status: String
        let conclusion: String?
        let created_at: String?
        let updated_at: String?
        let app: GHSuiteApp?
        let head_commit: GHHeadCommit?

        struct GHSuiteApp: Decodable {
            let slug: String?
            let name: String?
        }

        struct GHHeadCommit: Decodable {
            let message: String?
        }
    }
}

extension GitHubChecksProvider {
    static func locateGHExecutable() -> String? {
        let candidates = ["/opt/homebrew/bin/gh", "/usr/local/bin/gh", "/usr/bin/gh"]
        return candidates.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    func runProcess(
        executable: String,
        arguments: [String],
        timeout: TimeInterval = 30
    ) async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: executable)
            process.arguments = arguments

            let stdoutPipe = Pipe()
            let stderrPipe = Pipe()
            process.standardOutput = stdoutPipe
            process.standardError = stderrPipe
            process.standardInput = FileHandle.nullDevice

            final class State: @unchecked Sendable {
                let lock = NSLock()
                var finished = false
                var timedOut = false
                var outData = Data()
                var errData = Data()
                var timeoutWork: DispatchWorkItem?
                let continuation: CheckedContinuation<Data, Error>

                init(continuation: CheckedContinuation<Data, Error>) {
                    self.continuation = continuation
                }

                func resumeOnce(_ result: Result<Data, Error>) {
                    lock.lock()
                    let shouldResume = !finished
                    finished = true
                    let work = timeoutWork
                    timeoutWork = nil
                    lock.unlock()
                    work?.cancel()
                    if shouldResume {
                        continuation.resume(with: result)
                    }
                }

                func cancelTimeout() {
                    lock.lock()
                    let work = timeoutWork
                    timeoutWork = nil
                    lock.unlock()
                    work?.cancel()
                }
            }
            let state = State(continuation: continuation)

            let ioGroup = DispatchGroup()
            let readQueue = DispatchQueue(label: "buildbeacon.process.io", attributes: .concurrent)

            let timeoutWork = DispatchWorkItem {
                state.lock.lock()
                let alreadyDone = state.finished
                if !alreadyDone { state.timedOut = true }
                state.lock.unlock()
                if !alreadyDone {
                    if process.isRunning {
                        process.terminate()
                    }
                    state.resumeOnce(.failure(GitHubChecksError.commandFailed("Command timed out after \(Int(timeout.rounded(.up)))s")))
                }
            }
            state.timeoutWork = timeoutWork

            process.terminationHandler = { proc in
                state.cancelTimeout()
                ioGroup.notify(queue: readQueue) {
                    state.lock.lock()
                    let timedOut = state.timedOut
                    let outData = state.outData
                    let errData = state.errData
                    state.lock.unlock()

                    if timedOut {
                        state.resumeOnce(.failure(GitHubChecksError.commandFailed("Command timed out after \(Int(timeout.rounded(.up)))s")))
                    } else if proc.terminationStatus == 0 {
                        state.resumeOnce(.success(outData))
                    } else {
                        let msg = String(data: errData, encoding: .utf8)?
                            .trimmingCharacters(in: .whitespacesAndNewlines)
                        let fallback = (msg?.isEmpty == false) ? msg! : "exit \(proc.terminationStatus)"
                        state.resumeOnce(.failure(GitHubChecksError.commandFailed(fallback)))
                    }
                }
            }

            // Enter ioGroup before launching so terminationHandler can never notify before reads begin.
            ioGroup.enter()
            ioGroup.enter()

            do {
                try process.run()
            } catch {
                state.cancelTimeout()
                ioGroup.leave()
                ioGroup.leave()
                state.resumeOnce(.failure(error))
                return
            }

            // Drain stdout and stderr concurrently so outputs exceeding the 64 KB macOS pipe buffer never deadlock.
            readQueue.async {
                let data = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
                state.lock.lock()
                state.outData = data
                state.lock.unlock()
                ioGroup.leave()
            }

            readQueue.async {
                let data = stderrPipe.fileHandleForReading.readDataToEndOfFile()
                state.lock.lock()
                state.errData = data
                state.lock.unlock()
                ioGroup.leave()
            }

            if timeout > 0 {
                readQueue.asyncAfter(deadline: .now() + timeout, execute: timeoutWork)
            }
        }
    }

    static func parseISO8601(_ raw: String?) -> Date? {
        guard let raw, !raw.isEmpty else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: raw)
    }
}
