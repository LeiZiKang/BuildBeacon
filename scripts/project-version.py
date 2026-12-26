"""Read the native Xcode project version or bump both configurations together."""
import argparse
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile


def project_settings(path):
    # Swift's Linux plutil cannot convert OpenStep projects. Read just the
    # project configuration list and its referenced settings in Xcode's text format.
    if sys.platform != "darwin" or not shutil.which("plutil"):
        text = path.read_text(encoding="utf-8")
        configs = re.search(r'/\* Build configuration list for PBXProject [^*]+\*/\s*=\s*\{'
                            r'\s*isa = XCConfigurationList;\s*buildConfigurations = \(([^)]+)\);', text)
        if not configs:
            raise SystemExit("Missing project configuration list")
        for key in re.findall(r"^\s*([A-F0-9]{24})\b", configs[1], re.MULTILINE):
            block = re.search(rf"^\s*{key} [^\n]*= \{{\s*isa = XCBuildConfiguration;"
                              r"\s*buildSettings = \{(.*?)\n\s*\};", text, re.MULTILINE | re.DOTALL)
            if not block:
                raise SystemExit(f"Missing settings for {key}")
            pairs = re.findall(r'^\s*(MARKETING_VERSION|CURRENT_PROJECT_VERSION)\s*=\s*"?([0-9.]+)"?\s*;', block[1], re.MULTILINE)
            if len(pairs) != 2:
                raise SystemExit(f"Expected two version settings for {key}")
            yield key, dict(pairs)
        return

    project = json.loads(subprocess.check_output(["plutil", "-convert", "json", "-o", "-", str(path)]))
    objects = project["objects"]
    root = objects[project["rootObject"]]
    configs = objects[root["buildConfigurationList"]]["buildConfigurations"]
    for key in configs:
        yield objects[key]["name"], objects[key]["buildSettings"]


def read_version(path):
    configs = list(project_settings(path))
    versions = set()
    for name, settings in configs:
        version = settings.get("MARKETING_VERSION", "")
        build = settings.get("CURRENT_PROJECT_VERSION", "")
        if not re.fullmatch(r"[0-9]+(?:\.[0-9]+){0,2}", version) or not re.fullmatch(r"[0-9]+", build):
            raise SystemExit(f"Invalid or missing version in {name}")
        versions.add((version, build))
    if len(versions) != 1:
        raise SystemExit("Expected consistent version settings across project configurations")
    return *versions.pop(), len(configs)


def bump(path, version, build, count):
    # Keep the project's comments, ordering and whitespace intact.
    text = path.read_text(encoding="utf-8")
    for key, value in [("MARKETING_VERSION", version), ("CURRENT_PROJECT_VERSION", build)]:
        pattern = rf'^([ \t]*{key}[ \t]*=[ \t]*)"?[0-9.]+"?([ \t]*;)'
        text, changes = re.subn(pattern, rf"\g<1>{value}\g<2>", text, flags=re.MULTILINE)
        if changes != count:
            raise SystemExit(f"Unexpected number of {key} assignments, refusing to rewrite the project")
    with tempfile.TemporaryDirectory(dir=path.parent) as directory:
        candidate = Path(directory) / path.name
        candidate.write_text(text, encoding="utf-8")
        if read_version(candidate) != (version, build, count):
            raise SystemExit("Version check failed after updating build settings")
        shutil.copymode(path, candidate)
        candidate.replace(path)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("project", type=Path)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--expect", help="Check the release version and print its build number")
    mode.add_argument("--bump", help="Set the release version and increment the build number")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()
    current, build, count = read_version(args.project)
    if args.expect is not None:
        if args.expect != current:
            parser.error(f"Expected version {args.expect}, found {current}")
    else:
        if not re.fullmatch(r"[0-9]+(?:\.[0-9]+){0,2}", args.bump):
            parser.error("Expected a numeric release version such as 1.2.3")
        build = str(int(build) + 1)
        if not args.dry_run:
            bump(args.project, args.bump, build, count)
    print(build)


if __name__ == "__main__":
    main()
