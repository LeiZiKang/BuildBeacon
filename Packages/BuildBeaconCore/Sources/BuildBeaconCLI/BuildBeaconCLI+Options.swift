import Foundation

extension BuildBeaconCLI {
    static func failWatch(_ error: Error) -> Never {
        fputs("Watch operation failed: \(error.localizedDescription)\n", stderr)
        Foundation.exit(1)
    }

    static func validateOptions(_ command: String, _ args: [String]) {
        var values: Set<String> = ["--dir"]
        var switches: Set<String> = []
        let match = ["--project", "--commit", "--branch"]
        var index = 0
        switch command {
        case "status": switches = ["--json", "--active"]
        case "errors", "logs":
            values.formUnion(match + ["--run"])
            switches = ["--json"]
        case "wait": values.formUnion(match + ["--agent", "--timeout"])
        case "simulate-complete":
            values.formUnion(match + ["--state", "--workflow", "--build", "--webhook"])
            switches = ["--allow-shell"]
        case "watch":
            index = 1
            switch args.first {
            case "add":
                values.formUnion(match + ["--agent", "--webhook", "--cmd"])
                switches = ["--persistent"]
            case "list": switches = ["--json"]
            case "remove":
                if args.count < 2 || args[1].hasPrefix("--") { invalid("watch remove") }
                index = 2
            case "clear": break
            default: return
            }
        default: return
        }
        var seen = Set<String>()
        while index < args.count {
            let flag = args[index]
            guard seen.insert(flag).inserted else { invalid(flag) }
            index += 1
            if switches.contains(flag) { continue }
            guard values.contains(flag), index < args.count, !args[index].hasPrefix("--"),
                  !args[index].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { invalid(flag) }
            if flag == "--webhook" {
                guard let url = URL(string: args[index]), url.host != nil,
                      ["http", "https"].contains(url.scheme?.lowercased() ?? "") else { invalid(flag) }
            }
            index += 1
        }
    }

    private static func invalid(_ flag: String) -> Never {
        fputs("Invalid option or missing value for \(flag). See buildbeacon --help.\n", stderr)
        Foundation.exit(2)
    }
}
