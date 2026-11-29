// Claude Code entry point: serves the Replica prototype canvas as MCP tools over stdio.
import { readFile } from "node:fs/promises"
import path from "node:path"

import { createClaudeHost, pluginDataDirectory, serveMcp } from "./claude-host/index.mjs"
import { registerPrototypeCanvas } from "./register-prototype-canvas/index.mjs"

const manifest = JSON.parse(
  await readFile(new URL("./.claude-plugin/plugin.json", import.meta.url), "utf8"),
)
// Publish and share preferences live under COPILOT_HOME; keep Claude Code's in the plugin data.
process.env.COPILOT_HOME ||= path.join(pluginDataDirectory(), "home")
const host = createClaudeHost({
  repositoryPath: process.env.CLAUDE_PROJECT_DIR || process.cwd(),
  skills: ["replica-publish-prototype", "replica-pick-and-polish", "review-hub-feedback"],
})
// Logs go to stderr; stdout carries only MCP messages.
console.log = console.error
serveMcp(host, { name: "replica", version: manifest.version })
await registerPrototypeCanvas(host.sdk, undefined, undefined, { manageProcess: true })
process.stdin.once("end", () => process.kill(process.pid, "SIGTERM"))
