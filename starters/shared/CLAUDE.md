@AGENTS.md

## Claude Code

This repository works with Claude Code. The shared skills live in `.agents/skills/`. `.claude/skills` links to that folder so Claude Code finds them.

- **Replica canvas:** the `replica-prototype` plugin adds the canvas as MCP tools. Call `open_canvas` and show the URL it returns. In the Claude desktop app, open it in the Browser pane. Anywhere else, open it in a browser. Every "canvas" or "replica-prototype" action in these instructions is a tool with the same name, and it takes `instanceId` and `input`.
- **Canvas requests:** buttons such as Publish, Fix all and Create send requests to this conversation. Each request has an ID. Call `acknowledge_canvas_request` with that ID first, then do the work.
- **Browser checks:** the Copilot app's "browser canvas" maps to the Claude desktop app's Browser pane or Claude in Chrome. If neither is available, use the Playwright MCP fallback in `.mcp.json`.
