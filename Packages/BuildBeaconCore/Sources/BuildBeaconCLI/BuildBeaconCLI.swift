import BuildBeaconCore
import Foundation

@main
struct BuildBeaconCLI {
    static func main() async {
        let args = Array(CommandLine.arguments.dropFirst())
        guard let command = args.first else {
            printUsage()
            Foundation.exit(0)
        }
        let rest = Array(args.dropFirst())

        validateOptions(command, rest)
        switch command {
        case "status":
            runStatus(args: rest)
        case "errors", "logs":
            runErrors(args: rest)
        case "wait":
            Foundation.exit(await runWait(args: rest))
        case "watch":
            runWatch(args: rest)
        case "simulate-complete":
            await runSimulateComplete(args: rest)
        case "-h", "--help", "help":
            printUsage()
        default:
            fputs("Unknown command: \(command)\n\n", stderr)
            printUsage()
            Foundation.exit(2)
        }
    }

    // MARK: - status

    private static func runStatus(args: [String]) {
        let bus = makeBus(from: args)
        let jsonOut = hasFlag("--json", in: args)
        let activeOnly = hasFlag("--active", in: args)

        guard let snapshot = bus.readSnapshot() else {
            if jsonOut {
                printJSON(BeaconStateSnapshot(updatedAt: Date(timeIntervalSince1970: 0), builds: []))
            } else {
                print("No snapshot found at \(bus.stateFileURL.path). Start BuildBeacon.app to sync.")
            }
            return
        }

        let runs = activeOnly ? snapshot.builds.filter(\.state.isActive) : snapshot.builds
        let freshness = snapshot.projectFreshness ?? [:]
        if jsonOut {
            let filtered = BeaconStateSnapshot(
                updatedAt: snapshot.updatedAt,
                builds: runs,
                projectFreshness: snapshot.projectFreshness, computeBudget: snapshot.computeBudget
            )
            printJSON(filtered)
            return
        }

        let summary = DashboardSummary.from(runs: runs, freshness: freshness)
        print("BuildBeacon · \(summary.headline) (updated \(snapshot.updatedAt.formatted()))")
        for run in runs {
            let num = run.buildNumber.map { "#\($0)" } ?? "—"
            let sha = run.shortSHA ?? "—"
            let branch = run.branch ?? "—"
            let projectMeta = freshness[run.projectID]
            let staleTag = projectMeta?.isStale == true
                ? "[STALE:\(projectMeta?.staleReason?.badgeLabel ?? "Stale")] "
                : ""
            let sourceTag = run.source == .githubActions ? "[Actions] " : ""
            print("  \(staleTag)\(sourceTag)[\(run.state.rawValue.uppercased())] \(run.projectName) · \(run.workflowName) \(num) (\(branch) @ \(sha)) · \(run.formattedDuration())")
            if run.state == .failed,
               let summary = run.failureSummary ?? bus.readDiagnostics(forRunID: run.id)?.oneLineSummary,
               !summary.isEmpty {
                print("    ↳ \(summary)")
            }
        }
    }

    // MARK: - wait

    private static func runWait(args: [String]) async -> Int32 {
        let bus = makeBus(from: args)
        let project = flagValue("--project", in: args)
        let commit = flagValue("--commit", in: args)
        let branch = flagValue("--branch", in: args)
        let agent = flagValue("--agent", in: args) ?? "CLI Agent"
        guard let timeoutSec = Double(flagValue("--timeout", in: args) ?? "1800"),
              timeoutSec.isFinite, timeoutSec >= 0, timeoutSec < Double(Int.max) else {
            fputs("Invalid timeout. Use a non-negative number of seconds.\n", stderr)
            return 2
        }
        var seenEventCount = bus.readEvents().count
        let started = ContinuousClock.now
        let startTime = Date()

        let rule = AgentWatchRule(
            agentLabel: agent,
            project: project,
            branch: branch,
            commitPrefix: commit,
            oneShot: true
        )

        // Register a temporary watch so BuildBeacon's UI displays that an agent is waiting on this build.
        do { try bus.addWatch(rule) }
        catch {
            fputs("Failed to register watch: \(error.localizedDescription)\n", stderr)
            return 1
        }
        defer { _ = try? bus.removeWatch(id: rule.id) }

        repeat {
            let events = bus.readEvents()
            let snapshot = bus.readSnapshot()
            let hasActiveMatch = snapshot?.builds.contains { $0.state.isActive && rule.matches($0) } == true
            if events.count < seenEventCount { seenEventCount = 0 }
            if events.count > seenEventCount {
                let fresh = events[seenEventCount...]
                seenEventCount = events.count
                // A fast workflow can finish while CI for the same commit is still running.
                if (commit == nil || !hasActiveMatch),
                   let match = fresh.first(where: { !$0.build.state.isActive && rule.matches($0.build) }) {
                    let enriched: AgentBuildEvent
                    if match.diagnostics == nil, match.build.state == .failed,
                       let diag = bus.readDiagnostics(forRunID: match.build.id) {
                        enriched = AgentBuildEvent(
                            event: match.event,
                            emittedAt: match.emittedAt,
                            build: match.build,
                            previousState: match.previousState,
                            matchedWatchID: match.matchedWatchID,
                            matchedAgentLabel: match.matchedAgentLabel,
                            diagnostics: diag
                        )
                    } else {
                        enriched = match
                    }
                    printJSON(enriched)
                    return enriched.build.state == .succeeded ? 0 : 1
                }
            }

            // Fallback to state.json in case BuildBeacon.app restarted or the build finished
            // between two idle polls without an intermediate `running` transition.
            if let snapshot, !hasActiveMatch,
               let terminal = snapshot.builds.first(where: { run in
                   guard !run.state.isActive, rule.matches(run),
                         snapshot.projectFreshness?[run.projectID]?.isStale != true else { return false }
                   if commit != nil { return true }
                   let doneAt = run.finishedAt ?? run.createdAt
                   return doneAt >= startTime.addingTimeInterval(-5)
               }) {
                let diagnostics = terminal.state == .failed ? bus.readDiagnostics(forRunID: terminal.id) : nil
                let fallbackEvent = AgentBuildEvent(
                    emittedAt: Date(),
                    build: terminal,
                    previousState: .running,
                    matchedWatchID: rule.id,
                    matchedAgentLabel: agent,
                    diagnostics: diagnostics
                )
                printJSON(fallbackEvent)
                return terminal.state == .succeeded ? 0 : 1
            }

            let remaining = Duration.seconds(timeoutSec) - (ContinuousClock.now - started)
            if remaining <= .zero { break }
            try? await Task.sleep(for: min(remaining, .milliseconds(250)))
        } while !Task.isCancelled

        fputs("Timed out after \(timeoutSec)s waiting for a matching build.\n", stderr)
        return 124
    }

    // MARK: - watch

    private static func runWatch(args: [String]) {
        let bus = makeBus(from: args)
        guard let sub = args.first else {
            fputs("Usage: buildbeacon watch <add|list|remove|clear> [options]\n", stderr)
            Foundation.exit(2)
        }
        let rest = Array(args.dropFirst())

        switch sub {
        case "add":
            let agent = flagValue("--agent", in: rest) ?? "Agent"
            let project = flagValue("--project", in: rest)
            let branch = flagValue("--branch", in: rest)
            let commit = flagValue("--commit", in: rest)
            let webhook = flagValue("--webhook", in: rest).flatMap(URL.init(string:))
            let cmd = flagValue("--cmd", in: rest)
            let persistent = hasFlag("--persistent", in: rest)

            let rule = AgentWatchRule(
                agentLabel: agent,
                project: project,
                branch: branch,
                commitPrefix: commit,
                webhookURL: webhook,
                shellCommand: cmd,
                oneShot: !persistent
            )
            do {
                try bus.addWatch(rule)
                printJSON(rule)
            } catch {
                fputs("Failed to save watch: \(error.localizedDescription)\n", stderr)
                Foundation.exit(1)
            }

        case "list":
            let watches: [AgentWatchRule]
            do { watches = try bus.readWatches() } catch { failWatch(error) }
            if hasFlag("--json", in: rest) {
                printJSON(watches)
                return
            }
            if watches.isEmpty {
                print("No active agent watches.")
                return
            }
            for w in watches {
                let target = [w.project, w.branch, w.commitPrefix].compactMap { $0 }.joined(separator: " / ")
                print("  \(w.id) · \(w.agentLabel) -> \(target.isEmpty ? "any build" : target) (\(w.oneShot ? "one-shot" : "persistent"))")
            }

        case "remove":
            guard let id = rest.first else {
                fputs("Usage: buildbeacon watch remove <watch-id>\n", stderr)
                Foundation.exit(2)
            }
            do {
                guard try bus.removeExistingWatch(id: id) else {
                    fputs("Watch not found.\n", stderr)
                    Foundation.exit(1)
                }
            } catch { failWatch(error) }
            print("Removed watch \(id).")

        case "clear":
            do { try bus.saveWatches([]) } catch { failWatch(error) }
            print("Cleared all watches.")

        default:
            fputs("Unknown watch subcommand: \(sub)\n", stderr)
            Foundation.exit(2)
        }
    }

    // MARK: - simulate-complete (for testing agent hooks locally)

    private static func runSimulateComplete(args: [String]) async {
        let bus = makeBus(from: args)
        let project = flagValue("--project", in: args) ?? "Kestrel Notes"
        let workflow = flagValue("--workflow", in: args) ?? "Archive - iOS & TestFlight"
        let branch = flagValue("--branch", in: args) ?? "main"
        let commit = flagValue("--commit", in: args) ?? "a91f4c2"
        let stateRaw = flagValue("--state", in: args) ?? "succeeded"
        guard let state = BuildState(rawValue: stateRaw.lowercased()), !state.isActive else {
            fputs("Expected succeeded, failed or canceled.\n", stderr)
            Foundation.exit(2)
        }
        let buildNum = Int(flagValue("--build", in: args) ?? "42") ?? 42
        let webhook = flagValue("--webhook", in: args) ?? ""
        let allowShell = hasFlag("--allow-shell", in: args)

        let now = Date()
        let baseBuild = CloudBuildRun(
            id: "sim-\(UUID().uuidString.prefix(8))",
            projectID: "sim-\(project.lowercased())",
            projectName: project,
            workflowName: workflow,
            buildNumber: buildNum,
            state: state,
            branch: branch,
            commitSHA: commit,
            commitMessage: "Simulated build completion via buildbeacon CLI",
            startedAt: now.addingTimeInterval(-142),
            finishedAt: now,
            createdAt: now.addingTimeInterval(-150),
            webURL: URL(string: "https://appstoreconnect.apple.com"),
            source: .appStoreConnect
        )

        let build: CloudBuildRun
        if state == .failed {
            let sampleDiag = SampleBuildFixtures.failureDiagnostics(for: baseBuild, now: now)
            try? bus.writeDiagnostics(sampleDiag)
            build = baseBuild.withFailureSummary(sampleDiag.oneLineSummary)
        } else {
            build = baseBuild
        }

        try? bus.writeSnapshot(builds: [build], updatedAt: now)
        let dispatcher = AgentHookDispatcher()
        let config = AgentHooksConfig(
            enabled: true,
            globalWebhookURL: webhook,
            allowShellHooks: allowShell
        )
        let summary = await dispatcher.dispatch(
            completions: [BuildCompletionEvent(build: build, previousState: .running)],
            bus: bus,
            config: config,
            now: now
        )
        print("Dispatched \(summary.eventsLogged) event(s), \(summary.webhooksSent) webhook(s), \(summary.shellHooksRun) shell hook(s), retired \(summary.retiredWatchIDs.count) watch(es).")
    }

    // MARK: - Arg & JSON Helpers

    static func makeBus(from args: [String]) -> AgentEventBus {
        if let dir = flagValue("--dir", in: args) {
            return AgentEventBus(baseDirectory: URL(fileURLWithPath: dir, isDirectory: true))
        }
        return AgentEventBus()
    }

    static func flagValue(_ flag: String, in args: [String]) -> String? {
        guard let idx = args.firstIndex(of: flag), idx + 1 < args.count else { return nil }
        return args[idx + 1]
    }

    static func hasFlag(_ flag: String, in args: [String]) -> Bool {
        args.contains(flag)
    }

    static func printJSON<T: Encodable>(_ value: T) {
        guard let data = try? AgentEventBus.makeEncoder(pretty: true).encode(value),
              let str = String(data: data, encoding: .utf8) else {
            return
        }
        print(str)
    }

    private static func printUsage() {
        print("""
        buildbeacon — CLI & Agent Wakeup Companion for BuildBeacon

        COMMANDS:
          status [--json] [--active] [--dir <path>]
              Read the latest non-secret build snapshot written by BuildBeacon.app.

          errors [--project <name>] [--branch <branch>] [--commit <sha>] [--run <id>] [--json] [--dir <path>]
              Print compact compiler errors, failed tests, and failed actions for a failed build
              from ~/.buildbeacon/diagnostics/ without opening a browser or touching ASC keys.
              (Alias: logs)

          wait [--project <name>] [--commit <sha>] [--branch <branch>] [--agent <label>] [--timeout <sec>] [--dir <path>]
              Block until a matching Xcode Cloud or GitHub Actions build finishes, print JSON
              (including failure diagnostics when failed), and exit 0 (succeeded) or 1 (failed/canceled).
              Run as a background task from any coding agent for zero-token reactive wakeup.

          watch add --agent <label> [--project <name>] [--commit <sha>] [--branch <branch>] [--webhook <url>] [--cmd <shell>] [--persistent]
          watch list [--json]
          watch remove <id>
          watch clear
              Manage targeted completion watchers. Each subcommand accepts --dir <path>.

          simulate-complete --project <name> [--commit <sha>] [--state succeeded|failed] [--allow-shell] [--dir <path>]
              Emit a synthetic completion event (with sample diagnostics when failed) to test
              agent waits, error inspection, webhooks, and shell hooks locally.
        """)
    }
}
