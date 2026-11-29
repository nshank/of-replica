import assert from "node:assert/strict"
import { execFile } from "node:child_process"
import { mkdtemp, rm } from "node:fs/promises"
import os from "node:os"
import path from "node:path"
import { describe, it } from "node:test"
import { fileURLToPath } from "node:url"
import { promisify } from "node:util"

import { createClaudeHost } from "../../claude-host/index.mjs"
import { userPromptSubmitContext } from "./index.mjs"

async function temporary(t) {
  const directory = await mkdtemp(path.join(os.tmpdir(), "replica-claude-hook-"))
  t.after(() => rm(directory, { recursive: true, force: true }))
  return directory
}

async function queued(t) {
  const dataDirectory = await temporary(t)
  const repositoryPath = await temporary(t)
  const configDirectory = await temporary(t)
  const host = createClaudeHost({ dataDirectory, repositoryPath })
  await host.sdk.joinSession({ canvases: [] })
  return { host, dataDirectory, repositoryPath, configDirectory }
}

describe("userPromptSubmitContext", () => {
  it("adds nothing when no request waits and no Hub is configured", async (t) => {
    const { dataDirectory, repositoryPath, configDirectory } = await queued(t)
    assert.equal(
      await userPromptSubmitContext(
        { session_id: "s1", cwd: repositoryPath },
        { dataDirectory, learnings: { directory: configDirectory } },
      ),
      null,
    )
  })

  it("delivers a waiting canvas request for this checkout exactly once", async (t) => {
    const { host, dataDirectory, repositoryPath, configDirectory } = await queued(t)
    const id = await host.session.send({ prompt: "Use the /replica-publish-prototype skill." })
    const options = { dataDirectory, learnings: { directory: configDirectory } }

    const other = await temporary(t)
    assert.equal(await userPromptSubmitContext({ session_id: "s1", cwd: other }, options), null)

    const context = await userPromptSubmitContext(
      { session_id: "s1", cwd: repositoryPath },
      options,
    )
    assert.match(context, new RegExp(`Request ID: ${id}`))
    assert.match(context, /replica-publish-prototype/)
    assert.equal(
      await userPromptSubmitContext({ session_id: "s1", cwd: repositoryPath }, options),
      null,
    )
  })

  it("prints Claude Code hook output from the plugin entry point", async (t) => {
    const { host, dataDirectory, repositoryPath } = await queued(t)
    await host.session.send({ prompt: "Fix all notes." })
    const entry = fileURLToPath(new URL("../../hooks/user-prompt-submit.mjs", import.meta.url))
    const child = promisify(execFile)(process.execPath, [entry], {
      env: { ...process.env, CLAUDE_PLUGIN_DATA: dataDirectory, HOME: await temporary(t) },
    })
    child.child.stdin.end(JSON.stringify({ session_id: "s1", cwd: repositoryPath, prompt: "go" }))
    const { stdout } = await child
    const output = JSON.parse(stdout)
    assert.equal(output.hookSpecificOutput.hookEventName, "UserPromptSubmit")
    assert.match(output.hookSpecificOutput.additionalContext, /Fix all notes\./)
  })
})
