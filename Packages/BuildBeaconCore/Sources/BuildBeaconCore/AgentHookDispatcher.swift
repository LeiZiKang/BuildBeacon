import Foundation

/// Global opt-in agent notification hooks configured in Settings.
public struct AgentHooksConfig: Codable, Equatable, Sendable {
    public var enabled: Bool
    public var globalWebhookURL: String
    public var allowShellHooks: Bool
    public var globalShellCommand: String

    public init(
        enabled: Bool = true,
        globalWebhookURL: String = "",
        allowShellHooks: Bool = false,
        globalShellCommand: String = ""
    ) {
        self.enabled = enabled
        self.globalWebhookURL = globalWebhookURL
        self.allowShellHooks = allowShellHooks
        self.globalShellCommand = globalShellCommand
    }

    public var parsedGlobalWebhook: URL? {
        let trimmed = globalWebhookURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" else {
            return nil
        }
        return url
    }
}

/// Summary of what a dispatch pass delivered.
public struct HookDispatchSummary: Equatable, Sendable {
    public let eventsLogged: Int
    public let webhooksSent: Int
    public let shellHooksRun: Int
    public let retiredWatchIDs: [String]
}

/// Dispatches build completion events to `~/.buildbeacon/events.jsonl`, targeted agent watches,
/// and optional global webhooks or shell commands.
public final class AgentHookDispatcher: Sendable {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    @discardableResult
    public func dispatch(
        completions: [BuildCompletionEvent],
        bus: AgentEventBus,
        config: AgentHooksConfig,
        now: Date = Date()
    ) async -> HookDispatchSummary {
        guard !completions.isEmpty else {
            return HookDispatchSummary(eventsLogged: 0, webhooksSent: 0, shellHooksRun: 0, retiredWatchIDs: [])
        }

        var watches = bus.loadWatches()
        var retiredIDs = Set<String>()
        var eventsLogged = 0
        var webhooksSent = 0
        var shellHooksRun = 0

        for completion in completions {
            let matchingWatches = watches.filter { $0.matches(completion.build) }
            let primaryWatch = matchingWatches.first
            let cachedDiagnostics = completion.build.state == .failed
                ? bus.readDiagnostics(forRunID: completion.build.id)
                : nil
            let baseEvent = AgentBuildEvent(
                emittedAt: now,
                build: completion.build,
                previousState: completion.previousState,
                matchedWatchID: primaryWatch?.id,
                matchedAgentLabel: primaryWatch?.agentLabel,
                diagnostics: cachedDiagnostics
            )

            // Always append to local JSONL so `buildbeacon wait` wakes up even if global hooks are disabled.
            if (try? bus.appendEvent(baseEvent)) != nil {
                eventsLogged += 1
            }

            guard config.enabled else { continue }

            // 1. Targeted agent watches (each owning a specific project / branch / commit).
            for watch in matchingWatches {
                let targetedEvent = AgentBuildEvent(
                    emittedAt: now,
                    build: completion.build,
                    previousState: completion.previousState,
                    matchedWatchID: watch.id,
                    matchedAgentLabel: watch.agentLabel,
                    diagnostics: cachedDiagnostics
                )
                if let url = watch.webhookURL {
                    if await postWebhook(url: url, event: targetedEvent) {
                        webhooksSent += 1
                    }
                }
                if config.allowShellHooks, let cmd = watch.shellCommand {
                    if await runShellHook(command: cmd, event: targetedEvent) {
                        shellHooksRun += 1
                    }
                }
                if watch.oneShot {
                    retiredIDs.insert(watch.id)
                }
            }

            // 2. Global webhook / shell hook.
            if let globalURL = config.parsedGlobalWebhook {
                if await postWebhook(url: globalURL, event: baseEvent) {
                    webhooksSent += 1
                }
            }
            let globalCmd = config.globalShellCommand.trimmingCharacters(in: .whitespacesAndNewlines)
            if config.allowShellHooks && !globalCmd.isEmpty {
                if await runShellHook(command: globalCmd, event: baseEvent) {
                    shellHooksRun += 1
                }
            }
        }

        if !retiredIDs.isEmpty {
            watches.removeAll { retiredIDs.contains($0.id) }
            try? bus.saveWatches(watches)
        }

        return HookDispatchSummary(
            eventsLogged: eventsLogged,
            webhooksSent: webhooksSent,
            shellHooksRun: shellHooksRun,
            retiredWatchIDs: Array(retiredIDs).sorted()
        )
    }

    /// Sends a synthetic completion event to verify local webhooks, shell hooks, and `buildbeacon wait`.
    public func sendTestEvent(bus: AgentEventBus, config: AgentHooksConfig) async -> HookDispatchSummary {
        let now = Date()
        let sample = CloudBuildRun(
            id: "test-\(UUID().uuidString.prefix(8))",
            projectID: "proj-test",
            projectName: "Kestrel Notes",
            workflowName: "Archive - iOS & TestFlight",
            buildNumber: 99,
            state: .succeeded,
            branch: "main",
            commitSHA: "deadbeef1234",
            commitMessage: "Synthetic test event from BuildBeacon Settings",
            startedAt: now.addingTimeInterval(-185),
            finishedAt: now,
            createdAt: now.addingTimeInterval(-195),
            webURL: URL(string: "https://appstoreconnect.apple.com"),
            source: .appStoreConnect
        )
        return await dispatch(
            completions: [BuildCompletionEvent(build: sample, previousState: .running)],
            bus: bus,
            config: config,
            now: now
        )
    }

    private func postWebhook(url: URL, event: AgentBuildEvent) async -> Bool {
        guard let body = try? AgentEventBus.makeEncoder(pretty: false).encode(event) else { return false }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = body
        request.timeoutInterval = 10
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(event.event, forHTTPHeaderField: "X-BuildBeacon-Event")
        if let agent = event.matchedAgentLabel {
            request.setValue(agent, forHTTPHeaderField: "X-BuildBeacon-Agent")
        }
        do {
            let (_, response) = try await session.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            return (200..<300).contains(status)
        } catch {
            return false
        }
    }

    private func runShellHook(command: String, event: AgentBuildEvent) async -> Bool {
        let jsonString: String
        if let data = try? AgentEventBus.makeEncoder(pretty: false).encode(event),
           let str = String(data: data, encoding: .utf8) {
            jsonString = str
        } else {
            jsonString = "{}"
        }

        return await withCheckedContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/zsh")
            process.arguments = ["-c", command]

            var env = ProcessInfo.processInfo.environment
            env["BUILDBEACON_EVENT"] = event.event
            env["BUILDBEACON_PROJECT"] = event.build.projectName
            env["BUILDBEACON_WORKFLOW"] = event.build.workflowName
            env["BUILDBEACON_STATE"] = event.build.state.rawValue
            env["BUILDBEACON_PREVIOUS_STATE"] = event.previousState.rawValue
            env["BUILDBEACON_BRANCH"] = event.build.branch ?? ""
            env["BUILDBEACON_COMMIT"] = event.build.commitSHA ?? ""
            env["BUILDBEACON_BUILD_NUMBER"] = event.build.buildNumber.map(String.init) ?? ""
            env["BUILDBEACON_URL"] = event.build.webURL?.absoluteString ?? ""
            env["BUILDBEACON_AGENT"] = event.matchedAgentLabel ?? ""
            env["BUILDBEACON_FAILURE_SUMMARY"] = event.diagnostics?.oneLineSummary ?? event.build.failureSummary ?? ""
            env["BUILDBEACON_JSON"] = jsonString
            process.environment = env

            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            process.terminationHandler = { proc in
                continuation.resume(returning: proc.terminationStatus == 0)
            }

            do {
                try process.run()
            } catch {
                continuation.resume(returning: false)
            }
        }
    }
}
