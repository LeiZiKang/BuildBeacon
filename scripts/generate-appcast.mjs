#!/usr/bin/env node
/**
 * Generate or update Sparkle 2 `docs/appcast.xml` for BuildBeacon from release metadata & CHANGELOG.md.
 * Zero dependencies. Used automatically by `.github/workflows/release.yml`.
 */
import fs from "node:fs";
import path from "node:path";

function parseArgs(argv) {
  const out = {};
  for (let i = 0; i < argv.length; i += 1) {
    const key = argv[i];
    if (key.startsWith("--")) {
      out[key.slice(2)] = argv[i + 1];
      i += 1;
    }
  }
  return out;
}

function escapeXml(str) {
  return String(str)
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;");
}

function extractReleaseNotesHtml(changelogPath, version) {
  if (!fs.existsSync(changelogPath)) {
    return `<p>BuildBeacon ${escapeXml(version)}</p>`;
  }
  const lines = fs.readFileSync(changelogPath, "utf8").split(/\r?\n/);
  let capturing = false;
  const bullets = [];
  for (const line of lines) {
    const heading = line.match(/^## \[([^\]]+)\]/);
    if (heading) {
      if (capturing) break;
      const ver = heading[1].replace(/^v/, "");
      if (ver === version.replace(/^v/, "")) {
        capturing = true;
      }
      continue;
    }
    if (!capturing) continue;
    const bullet = line.match(/^\s*-\s+(.*)$/);
    if (bullet) {
      const cleaned = bullet[1]
        .replaceAll("&", "&amp;")
        .replaceAll("<", "&lt;")
        .replaceAll(">", "&gt;")
        .replace(/\*\*([^*]+)\*\*/g, "<strong>$1</strong>")
        .replace(/`([^`]+)`/g, "<code>$1</code>");
      bullets.push(`<li>${cleaned}</li>`);
    }
  }
  if (!bullets.length) {
    return `<p>BuildBeacon ${escapeXml(version)} release.</p>`;
  }
  return `<ul>${bullets.join("")}</ul>`.replaceAll("]]>", "]]]]><![CDATA[>");
}

const args = parseArgs(process.argv.slice(2));
const version = (args.version || "").replace(/^v/, "");
const build = args.build || "1";
const zipUrl = args["zip-url"] || "";
const length = args.length || "0";
const edSignature = args["ed-signature"] || "";
const pubDate = args["pub-date"] || new Date().toUTCString();
const outPath = path.resolve(args.out || "docs/appcast.xml");
const changelogPath = path.resolve(args.changelog || "CHANGELOG.md");

if (!version || !zipUrl || !edSignature) {
  console.error("Usage: generate-appcast.mjs --version X.Y.Z --build N --zip-url URL --length BYTES --ed-signature SIG [--out docs/appcast.xml]");
  process.exit(1);
}

const notesHtml = extractReleaseNotesHtml(changelogPath, version);
const newItem = `    <item>
      <title>Version ${escapeXml(version)}</title>
      <pubDate>${escapeXml(pubDate)}</pubDate>
      <sparkle:version>${escapeXml(build)}</sparkle:version>
      <sparkle:shortVersionString>${escapeXml(version)}</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>15.0</sparkle:minimumSystemVersion>
      <link>https://github.com/LeiZiKang/BuildBeacon/releases/tag/v${escapeXml(version)}</link>
      <description><![CDATA[${notesHtml}]]></description>
      <enclosure
        url="${escapeXml(zipUrl)}"
        sparkle:edSignature="${escapeXml(edSignature)}"
        length="${escapeXml(length)}"
        type="application/octet-stream"
      />
    </item>`;

let existingItems = [];
if (fs.existsSync(outPath)) {
  const existingXml = fs.readFileSync(outPath, "utf8");
  const matches = existingXml.match(/<item>[\s\S]*?<\/item>/g) || [];
  existingItems = matches
    .filter((block) => !block.includes(`<sparkle:shortVersionString>${version}</sparkle:shortVersionString>`))
    .slice(0, 9)
    .map((block) => block.split("\n").map((l) => (l.startsWith("    ") ? l : `    ${l}`)).join("\n"));
}

const xml = `<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle" xmlns:dc="http://purl.org/dc/elements/1.1/">
  <channel>
    <title>BuildBeacon Releases</title>
    <link>https://leizikang.github.io/BuildBeacon/</link>
    <description>Signed Sparkle 2 automatic updates for BuildBeacon (macOS 15+).</description>
    <language>en</language>
${[newItem, ...existingItems].join("\n")}
  </channel>
</rss>
`;

fs.mkdirSync(path.dirname(outPath), { recursive: true });
fs.writeFileSync(outPath, xml, "utf8");
console.log(`Updated ${outPath} with BuildBeacon v${version} (build ${build}).`);
