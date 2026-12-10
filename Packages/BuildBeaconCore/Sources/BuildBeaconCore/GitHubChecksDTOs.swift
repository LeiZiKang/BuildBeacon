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

        struct GHApp: Decodable {
            let slug: String?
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
