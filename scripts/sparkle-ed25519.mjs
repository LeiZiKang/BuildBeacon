#!/usr/bin/env node
// Sign or verify the exact bytes served by a Sparkle enclosure.
import crypto from "node:crypto";
import fs from "node:fs";
import { parseArgs } from "node:util";

function decode(value, label, sizes) {
  const text = value?.trim() ?? "";
  const bytes = Buffer.from(text, "base64");
  if (!sizes.includes(bytes.length) || bytes.toString("base64") !== text) {
    throw new Error(`Expected base64 ${label} (${sizes.join(" or ")} bytes)`);
  }
  return bytes;
}

function loadPublicKey(options) {
  let key = options["public-key"];
  if (key === undefined) {
    const plist = options["info-plist"] ?? new URL("../Apps/macOS/Resources/Info.plist", import.meta.url);
    key = fs.readFileSync(plist, "utf8").match(/<key>SUPublicEDKey<\/key>\s*<string>([^<]+)<\/string>/)?.[1];
    if (!key) throw new Error("Missing SUPublicEDKey in Info.plist");
  }
  const pubBytes = decode(key, "SUPublicEDKey", [32]);
  return crypto.createPublicKey({
    format: "der", type: "spki",
    key: Buffer.concat([Buffer.from("302a300506032b6570032100", "hex"), pubBytes]),
  });
}

function sign(archive, keyFile) {
  const key = keyFile === undefined ? process.env.SPARKLE_ED_PRIVATE_KEY : fs.readFileSync(keyFile, "utf8");
  const raw = decode(key, "private key from --key-file or SPARKLE_ED_PRIVATE_KEY", [32, 64]);
  const privateKey = crypto.createPrivateKey({
    format: "der", type: "pkcs8",
    key: Buffer.concat([Buffer.from("302e020100300506032b657004220420", "hex"), raw.subarray(0, 32)]),
  });
  return crypto.sign(null, archive, privateKey);
}

function main() {
  const [command, ...args] = process.argv.slice(2);
  if (command !== "sign" && command !== "verify") {
    throw new Error("Usage: sparkle-ed25519.mjs sign|verify --archive FILE [--key-file FILE | --signature BASE64]");
  }
  const flags = ["archive", "info-plist", "public-key", "expected-sha256", command === "sign" ? "key-file" : "signature"];
  const { values } = parseArgs({ args, options: Object.fromEntries(flags.map(name => [name, { type: "string" }])) });
  if (!values.archive || !fs.statSync(values.archive, { throwIfNoEntry: false })?.isFile()) {
    throw new Error("Missing or invalid --archive file");
  }
  const archive = fs.readFileSync(values.archive);
  const expected = values["expected-sha256"];
  if (expected !== undefined && crypto.createHash("sha256").update(archive).digest("hex") !== expected.toLowerCase()) {
    throw new Error("Archive SHA-256 mismatch");
  }
  const publicKey = loadPublicKey(values);
  const signature = command === "sign"
    ? sign(archive, values["key-file"])
    : decode(values.signature, "--signature", [64]);
  if (!crypto.verify(null, archive, publicKey, signature)) {
    throw new Error("Ed25519 signature does not match archive and SUPublicEDKey");
  }
  if (command === "sign") {
    console.log(`sparkle:edSignature="${signature.toString("base64")}" length="${archive.length}"`);
  } else {
    console.log("Sparkle Ed25519 signature verified.");
  }
}

try {
  main();
} catch (error) {
  // Argument parser errors can include raw input. Never echo those values.
  console.error("Sparkle:", error.code?.startsWith("ERR_PARSE_ARGS") ? "Invalid arguments" : error.message);
  process.exitCode = 1;
}
