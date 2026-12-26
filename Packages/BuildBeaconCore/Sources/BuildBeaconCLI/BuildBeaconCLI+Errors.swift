import BuildBeaconCore
import Foundation

extension BuildBeaconCLI {
    static func runErrors(args: [String]) {
        let bus = makeBus(from: args)
        let project = flagValue("--project", in: args)
        let branch = flagValue("--branch", in: args)
        let commit = flagValue("--commit", in: args)
        let runID = flagValue("--run", in: args)
        let jsonOut = hasFlag("--json", in: args)

        let matcher = AgentWatchRule(
            agentLabel: "CLI",
            project: project,
            branch: branch,
            commitPrefix: commit
        )

        let current = bus.readSnapshot()?.builds ?? []
        if let runID {
            if let run = current.first(where: { $0.id == runID }) {
                guard run.state == .failed, matcher.matches(run) else {
                    emitNoFailedBuild(jsonOut: jsonOut, filterHint: "run \(runID)")
                    Foundation.exit(1)
                }
                if let cached = bus.readDiagnostics(forRunID: runID) {
                    emitDiagnostics(cached, jsonOut: jsonOut)
                } else {
                    emitFallbackDiagnostics(for: run, jsonOut: jsonOut)
                }
                return
            }
            if let cached = bus.readDiagnostics(forRunID: runID),
               matchesDiagnostics(cached, project: project, branch: branch, commit: commit) {
                emitDiagnostics(cached, jsonOut: jsonOut)
                return
            }
            emitNoFailedBuild(jsonOut: jsonOut, filterHint: "run \(runID)")
            Foundation.exit(1)
        }

        if !current.isEmpty {
            let failedRuns = current
                .filter { $0.state == .failed && matcher.matches($0) }
                .sorted { ($0.finishedAt ?? $0.createdAt) > ($1.finishedAt ?? $1.createdAt) }

            if let target = failedRuns.first {
                if let cached = bus.readDiagnostics(forRunID: target.id) {
                    emitDiagnostics(cached, jsonOut: jsonOut)
                } else {
                    emitFallbackDiagnostics(for: target, jsonOut: jsonOut)
                }
                return
            }
        }

        // Fall back to cached diagnostics on disk in case the failed run aged out of state.json.
        let cachedList = bus.readAllDiagnostics().values
            .filter { diag in
                !current.contains { $0.id == diag.runID } && matchesDiagnostics(diag, project: project, branch: branch, commit: commit)
            }
            .sorted { $0.fetchedAt > $1.fetchedAt }

        if let cached = cachedList.first {
            emitDiagnostics(cached, jsonOut: jsonOut)
            return
        }

        let hint = [project, branch, commit].compactMap { $0 }.joined(separator: " / ")
        emitNoFailedBuild(jsonOut: jsonOut, filterHint: hint.isEmpty ? nil : hint)
        Foundation.exit(1)
    }

    private static func matchesDiagnostics(
        _ diag: BuildFailureDiagnostics,
        project: String?,
        branch: String?,
        commit: String?
    ) -> Bool {
        if let project, !project.isEmpty {
            let needle = project.lowercased()
            if diag.source == .githubActions, needle.contains("/") {
                // The cache stores a display name and run URL, but no project ID.
                let slug = GitHubActionsProvider.repoFullName(fromProjectID: needle)
                let path = diag.webURL?.pathComponents.dropFirst().prefix(2).joined(separator: "/")
                let name = GitHubActionsProvider.repoFullName(fromProjectID: diag.projectName.lowercased())
                guard path?.lowercased() == slug || name == slug else { return false }
            } else if !diag.projectName.lowercased().contains(needle) {
                return false
            }
        }
        if let branch, !branch.isEmpty {
            guard diag.branch?.lowercased() == branch.lowercased() else { return false }
        }
        if let commit, !commit.isEmpty {
            guard let sha = diag.commitSHA?.lowercased(), sha.hasPrefix(commit.lowercased()) else { return false }
        }
        return true
    }

    private static func emitDiagnostics(_ diagnostics: BuildFailureDiagnostics, jsonOut: Bool) {
        if jsonOut {
            printJSON(diagnostics)
        } else {
            print(diagnostics.formattedReport)
        }
    }

    private static func emitFallbackDiagnostics(for run: CloudBuildRun, jsonOut: Bool) {
        let fallback = BuildFailureDiagnostics(
            runID: run.id,
            projectName: run.projectName,
            workflowName: run.workflowName,
            buildNumber: run.buildNumber,
            branch: run.branch,
            commitSHA: run.commitSHA,
            webURL: run.webURL,
            fetchedAt: Date(),
            source: run.source,
            rawSummary: run.failureSummary
        )
        if jsonOut {
            printJSON(fallback)
        } else {
            print(fallback.formattedReport)
            if fallback.rawSummary == nil {
                print("\nHint: Ensure BuildBeacon.app is running with an App Store Connect API key (or gh CLI) so failure details are cached automatically.")
            }
        }
    }

    private static func emitNoFailedBuild(jsonOut: Bool, filterHint: String?) {
        if jsonOut {
            print(#"{"error":"no_matching_failed_build"}"#)
        } else if let filterHint {
            fputs("No failed build found matching \(filterHint).\n", stderr)
        } else {
            fputs("No failed builds found in ~/.buildbeacon/state.json or diagnostics cache.\n", stderr)
        }
    }
}
