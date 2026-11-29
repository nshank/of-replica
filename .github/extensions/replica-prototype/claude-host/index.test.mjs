import assert from "node:assert/strict"
import { mkdtemp, readFile, rm } from "node:fs/promises"
import os from "node:os"
import path from "node:path"
import { PassThrough } from "node:stream"
import { describe, it } from "node:test"

import {
  CanvasError,
  acknowledgeRequest,
  createClaudeHost,
  readRequestQueue,
  serveMcp,
  takeQueuedRequests,
} from "./index.mjs"

async function temporary(t) {
  const directory = await mkdtemp(path.join(os.tmpdir(), "replica-claude-host-"))
  t.after(() => rm(directory, { recursive: true, force: true }))
  return directory
}

function canvas(overrides = {}) {
  const calls = []
  return {
    calls,
    options: {
      id: "replica-prototype",
      displayName: "Replica prototype",
      description: "Preview a prototype.",
      inputSchema: { type: "object", properties: { prototypeUrl: { type: "string" } } },
      actions: [
        {
          name: "connect_prototype",
          description: "Connect a server.",
          inputSchema: {
            type: "object",
            required: ["prototypeUrl"],
            properties: { prototypeUrl: { type: "string" } },
          },
          handler: async (ctx) => {
            calls.push(["connect_prototype", ctx])
            return { connected: true }
          },
        },
        {
          name: "refresh_status",
          handler: async () => {
            throw new CanvasError("status_failed", "Hub is unavailable.")
          },
        },
      ],
      open: async (ctx) => {
        calls.push(["open", ctx])
        return { url: "http://127.0.0.1:1234/?document=x", status: "Ready to connect" }
      },
      onClose: async (ctx) => {
        calls.push(["close", ctx])
      },
      ...overrides,
    },
  }
}

async function setup(t, options = {}) {
  const dataDirectory = await temporary(t)
  const repositoryPath = await temporary(t)
  const notifications = []
  const host = createClaudeHost({
    dataDirectory,
    repositoryPath,
    skills: ["replica-publish-prototype"],
    notify: (method, params) => notifications.push({ method, params }),
    ...options,
  })
  const { options: canvasOptions, calls } = canvas()
  const session = await host.sdk.joinSession({ canvases: [host.sdk.createCanvas(canvasOptions)] })
  return { host, session, calls, notifications, dataDirectory, repositoryPath }
}

function text(result) {
  return JSON.parse(result.content[0].text)
}

describe("createClaudeHost", () => {
  it("gives the canvas a persistent workspace, the checkout and the bundled skills", async (t) => {
    const { session, repositoryPath, dataDirectory } = await setup(t)
    assert.equal(session.workingDirectory, repositoryPath)
    assert.ok(session.workspacePath.startsWith(path.join(dataDirectory, "workspaces")))
    assert.deepEqual(await session.rpc.skills.list(), {
      skills: [
        {
          name: "replica-publish-prototype",
          commandName: "replica-publish-prototype",
          enabled: true,
        },
      ],
    })
  })

  it("lists open, close, acknowledge and every canvas action as tools", async (t) => {
    const { host } = await setup(t)
    const tools = host.tools()
    assert.deepEqual(
      tools.map((tool) => tool.name),
      [
        "open_canvas",
        "close_canvas",
        "acknowledge_canvas_request",
        "connect_prototype",
        "refresh_status",
      ],
    )
    const connect = tools.find((tool) => tool.name === "connect_prototype")
    assert.deepEqual(connect.inputSchema.required, ["input"])
    assert.equal(connect.inputSchema.properties.input.required[0], "prototypeUrl")
    const refresh = tools.find((tool) => tool.name === "refresh_status")
    assert.equal(refresh.inputSchema.properties.input, undefined)
  })

  it("opens the canvas with the checkout and routes actions to the open instance", async (t) => {
    const { host, calls, repositoryPath } = await setup(t)
    const opened = await host.call("open_canvas", {
      input: { prototypeUrl: "http://localhost:5173/" },
    })
    assert.equal(opened.isError, undefined)
    assert.equal(text(opened).url, "http://127.0.0.1:1234/?document=x")
    assert.equal(calls[0][1].session.workingDirectory, repositoryPath)
    assert.deepEqual(calls[0][1].input, { prototypeUrl: "http://localhost:5173/" })

    const connected = await host.call("connect_prototype", {
      input: { prototypeUrl: "http://localhost:5174/" },
    })
    assert.deepEqual(text(connected), { connected: true })
    assert.equal(calls[1][1].instanceId, text(opened).instanceId)
    assert.equal(calls[1][1].actionName, "connect_prototype")

    await host.call("close_canvas", {})
    assert.equal(calls[2][0], "close")
  })

  it("reports canvas errors with their code instead of throwing", async (t) => {
    const { host } = await setup(t)
    const result = await host.call("refresh_status", {})
    assert.equal(result.isError, true)
    assert.equal(result.content[0].text, "status_failed: Hub is unavailable.")
    assert.equal((await host.call("missing_tool", {})).isError, true)
  })

  it("queues a canvas request, pushes it to the channel and delivers it once", async (t) => {
    const { host, session, notifications } = await setup(t)
    const id = await session.send({ prompt: "Use the /replica-publish-prototype skill." })
    assert.match(id, /^[0-9a-f-]{36}$/)
    assert.equal(notifications.at(-1).method, "notifications/claude/channel")
    assert.equal(notifications.at(-1).params.meta.request_id, id)
    assert.match(notifications.at(-1).params.content, /acknowledge_canvas_request/)
    assert.match(notifications.at(-1).params.content, /replica-publish-prototype/)
    assert.equal((await readRequestQueue(host.queueFile)).length, 1)

    assert.deepEqual(text(await host.call("acknowledge_canvas_request", { requestId: id })), {
      acknowledged: true,
      requestId: id,
    })
    assert.deepEqual(await readRequestQueue(host.queueFile), [])
    assert.equal(await acknowledgeRequest(host.queueFile, id), false)
  })

  it("hands unacknowledged requests to the prompt hook and drops stale ones", async (t) => {
    const { host, session } = await setup(t)
    await session.send({ prompt: "first" })
    await session.send({ prompt: "second" })
    const later = Date.now() + 1000
    assert.deepEqual(
      (await takeQueuedRequests(host.queueFile, later)).map((request) => request.prompt),
      ["first", "second"],
    )
    assert.deepEqual(await takeQueuedRequests(host.queueFile, later), [])

    await session.send({ prompt: "old" })
    assert.deepEqual(await takeQueuedRequests(host.queueFile, Date.now() + 2 * 86_400_000), [])
  })
})

describe("serveMcp", () => {
  it("answers initialize, lists tools after registration and calls them", async (t) => {
    const dataDirectory = await temporary(t)
    const repositoryPath = await temporary(t)
    const host = createClaudeHost({ dataDirectory, repositoryPath })
    const input = new PassThrough()
    const output = new PassThrough()
    const lines = []
    output.on("data", (chunk) => lines.push(...chunk.toString().trim().split("\n")))
    const server = serveMcp(host, { input, output, version: "9.9.9" })
    function send(message) {
      input.write(`${JSON.stringify(message)}\n`)
    }

    send({ jsonrpc: "2.0", id: 1, method: "initialize", params: { protocolVersion: "2025-06-18" } })
    send({ jsonrpc: "2.0", method: "notifications/initialized" })
    send({ jsonrpc: "2.0", id: 2, method: "tools/list" })
    await new Promise((resolve) => setImmediate(resolve))
    // The canvas registers after Claude Code may already have asked for tools.
    await host.sdk.joinSession({ canvases: [canvas().options] })
    send({ jsonrpc: "2.0", id: 3, method: "tools/call", params: { name: "open_canvas" } })
    send({ jsonrpc: "2.0", id: 4, method: "unknown/method" })
    await new Promise((resolve) => setTimeout(resolve, 50))
    await server.idle()

    const messages = lines.map((line) => JSON.parse(line))
    function byId(id) {
      return messages.find((message) => message.id === id)
    }
    assert.deepEqual(byId(1).result.capabilities, {
      tools: { listChanged: true },
      experimental: { "claude/channel": {} },
    })
    assert.equal(byId(1).result.serverInfo.version, "9.9.9")
    assert.ok(byId(2).result.tools.some((tool) => tool.name === "open_canvas"))
    assert.equal(JSON.parse(byId(3).result.content[0].text).status, "Ready to connect")
    assert.equal(byId(4).error.code, -32601)
    assert.ok(messages.some((message) => message.method === "notifications/tools/list_changed"))

    await host.session.send({ prompt: "Publish." })
    const pushed = lines.map((line) => JSON.parse(line)).at(-1)
    assert.equal(pushed.method, "notifications/claude/channel")
    assert.ok((await readFile(host.queueFile, "utf8")).includes("Publish."))
  })
})
