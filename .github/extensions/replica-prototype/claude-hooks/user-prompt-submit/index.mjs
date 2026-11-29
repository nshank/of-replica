import path from "node:path"
import { mkdir, readFile, rename, writeFile } from "node:fs/promises"
import { randomUUID } from "node:crypto"
import {
  pluginDataDirectory,
  requestQueueFile,
  requestText,
  takeQueuedRequests,
} from "../../claude-host/index.mjs"
import { createLearningsHook, hasLearningsHubOrigin } from "../../create-learnings-hook/index.mjs"
import { readHubObject } from "../../read-hub-object/index.mjs"
// How many sessions' learnings state the hook keeps between prompts.
const SESSIONS = 100
/**
 * Builds the context Claude Code adds to a submitted prompt: canvas requests waiting for this
 * checkout (clicks such as Publish that no channel delivered), then approved team learnings
 * from the repository's Hub. It never blocks or fails the prompt.
 */
export async function userPromptSubmitContext(input, options = {}) {
  const repositoryPath = typeof input.cwd === "string" && input.cwd ? input.cwd : process.cwd()
  const sessionId = typeof input.session_id === "string" ? input.session_id : "default"
  const dataDirectory = options.dataDirectory ?? pluginDataDirectory()
  const parts = []
  try {
    const requests = await takeQueuedRequests(
      requestQueueFile(dataDirectory, repositoryPath),
      options.now,
    )
    for (const request of requests) parts.push(requestText(request))
  } catch (error) {
    console.error("Could not read queued Replica canvas requests:", error)
  }
  try {
    if (await hasLearningsHubOrigin(repositoryPath, options.learnings)) {
      const stateFile = path.join(dataDirectory, "learnings-sessions.json")
      const sessions = await readSessions(stateFile)
      const hook = createLearningsHook({ ...options.learnings, sessions })
      const result = await hook({ sessionId, workingDirectory: repositoryPath })
      await writeSessions(stateFile, sessions)
      if (result?.additionalContext) parts.push(result.additionalContext)
    }
  } catch (error) {
    console.error("Could not add Replica learnings:", error)
  }
  return parts.length ? parts.join("\n\n") : null
}
async function readSessions(file) {
  const sessions = new Map()
  try {
    const value = JSON.parse(await readFile(file, "utf8"))
    if (Array.isArray(value))
      for (const entry of value) {
        if (!Array.isArray(entry)) continue
        const [sessionId, saved] = entry
        const recall = readHubObject(saved)
        if (
          typeof sessionId === "string" &&
          typeof recall?.started === "number" &&
          typeof recall.used === "number" &&
          (recall.given === undefined || typeof recall.given === "string")
        )
          sessions.set(sessionId, {
            started: recall.started,
            used: recall.used,
            given: recall.given,
          })
      }
  } catch {
    // A missing or unreadable file means no session has had learnings yet.
  }
  return sessions
}
async function writeSessions(file, sessions) {
  await mkdir(path.dirname(file), { recursive: true, mode: 0o700 })
  const temporary = `${file}.${process.pid}.${randomUUID()}.tmp`
  await writeFile(temporary, JSON.stringify([...sessions].slice(-SESSIONS)), { mode: 0o600 })
  await rename(temporary, file)
}
async function readStdin() {
  let text = ""
  process.stdin.setEncoding("utf8")
  for await (const chunk of process.stdin) text += chunk
  return text
}
/** Reads the hook input from stdin and prints Claude Code's hook output. */
export async function runUserPromptSubmitHook() {
  let input = {}
  try {
    input = readHubObject(JSON.parse(await readStdin())) ?? {}
  } catch {
    // Without input, the hook still checks the current directory.
  }
  const context = await userPromptSubmitContext(input)
  if (!context) return
  process.stdout.write(
    JSON.stringify({
      hookSpecificOutput: { hookEventName: "UserPromptSubmit", additionalContext: context },
    }),
  )
}
