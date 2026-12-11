import BuildBeaconCore
import SwiftUI

private let fixedDetailPreviewNow = Date(timeIntervalSince1970: 1_765_000_000)

@MainActor
private func detailPreviewStore(run: CloudBuildRun) -> BuildMonitorStore {
    let store = BuildMonitorStore.previewActive(now: fixedDetailPreviewNow)
    if !store.builds.contains(where: { $0.id == run.id }) {
        store.builds.insert(run, at: 0)
    }
    store.buildDetailsByRunID[run.id] = SampleBuildFixtures.buildDetail(for: run, now: fixedDetailPreviewNow)
    return store
}

#Preview("Build Detail · Running GitHub Actions") {
    let run = SampleBuildFixtures.githubActionsDemoRun(now: fixedDetailPreviewNow)
    BuildDetailView(
        run: run,
        store: detailPreviewStore(run: run),
        backLabel: "All Projects",
        liveTick: false,
        fixedNow: fixedDetailPreviewNow,
        onBack: {},
        onOpenProjectHistory: {}
    )
    .frame(width: 680, height: 640)
}

#Preview("Build Detail · Failed Xcode Cloud") {
    let run = SampleBuildFixtures.activeBoard(now: fixedDetailPreviewNow).first { $0.state == .failed }!
    BuildDetailView(
        run: run,
        store: detailPreviewStore(run: run),
        backLabel: "Loom Camera",
        liveTick: false,
        fixedNow: fixedDetailPreviewNow,
        onBack: {}
    )
    .frame(width: 680, height: 700)
}

#Preview("Build Detail · Succeeded with Warning") {
    let run = SampleBuildFixtures.activeBoard(now: fixedDetailPreviewNow).first { $0.state == .succeeded }!
    BuildDetailView(
        run: run,
        store: detailPreviewStore(run: run),
        backLabel: "Kestrel Notes",
        liveTick: false,
        fixedNow: fixedDetailPreviewNow,
        onBack: {}
    )
    .frame(width: 680, height: 600)
}
