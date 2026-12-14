"""Exercise the built CLI against an isolated event bus."""
import json
import subprocess
import sys
import tempfile
from pathlib import Path


def check(binary, directory):
    def run(*args, code=0):
        process = subprocess.run(
            [binary, *args, "--dir", directory], capture_output=True, text=True, timeout=8
        )
        assert process.returncode == code, (args, process.returncode, process.stderr)
        return process.stdout

    def watches():
        return json.loads(run("watch", "list", "--json"))

    run("simulate-complete", "--state", "running", code=2)
    run("watch", "add", "--agent", "--project", "Atlas", code=2)
    run("watch", "add", "--webhook", "bad", code=2)
    run("wait", "--timeout", "nan", code=2)
    run("wait", "--timeout", "0", code=124)
    assert watches() == []

    run("simulate-complete", "--project", "Atlas", "--commit", "aaa", "--state", "failed")
    failure = json.loads(run("status", "--json"))["builds"][0]
    assert not json.loads(run("status", "--json", "--active"))["builds"]
    assert json.loads(run("errors", "--run", failure["id"], "--json"))["runID"] == failure["id"]
    run("logs", "--run", failure["id"], "--branch", "other", code=1)
    event = json.loads(run("wait", "--commit", "aaa", "--timeout", "1", code=1))
    assert event["diagnostics"]["runID"] == failure["id"]
    assert watches() == []

    run("simulate-complete", "--project", "Atlas", "--commit", "bbb")
    success = json.loads(run("status", "--json"))["builds"][0]
    run("errors", "--run", success["id"], "--json", code=1)
    run("wait", "--commit", "bbb", "--timeout", "0")
    assert watches() == []
    state_file = Path(directory) / "state.json"
    state = json.loads(state_file.read_text())
    state["projectFreshness"] = {success["projectID"]: {
        "projectID": success["projectID"], "lastCheckedAt": state["updatedAt"],
        "source": success["source"], "staleReason": "cached",
    }}
    state["computeBudget"] = {
        "cycleStart": state["updatedAt"], "nextReset": state["updatedAt"],
        "updatedAt": state["updatedAt"], "budgetHours": 25, "usedSeconds": 100, "totalRuns": 1,
    }
    state_file.write_text(json.dumps(state))
    assert json.loads(run("status", "--json"))["computeBudget"]["usedSeconds"] == 100
    run("wait", "--commit", "bbb", "--timeout", "0", code=124)
    assert watches() == []

    rule = json.loads(run("watch", "add", "--agent", "Demo", "--persistent"))
    assert watches() == [rule]
    run("watch", "remove", rule["id"])
    run("watch", "remove", rule["id"], code=1)
    run("watch", "add", "--agent", "Demo")
    run("watch", "clear")
    assert not watches()


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as root:
        check(sys.argv[1], root)
    print("CLI checks passed.")
