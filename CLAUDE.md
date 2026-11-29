@AGENTS.md

## Claude Code

This repository is a Claude Code port of `github/replica`. The Claude Code plugin lives beside the Copilot extension in `.github/extensions/replica-prototype/`:

- `.claude-plugin/plugin.json`: the Claude Code plugin manifest. It registers the `replica` MCP server and its channel.
- `claude-server.mjs` and `claude-host/`: run the existing canvas through a small stand-in for the Copilot canvas SDK and expose each canvas action as an MCP tool.
- `hooks/` and `claude-hooks/`: the `UserPromptSubmit` hook that delivers queued canvas requests and Hub learnings.
- The repository root's `.claude-plugin/marketplace.json` makes this repository the `replica` marketplace.

Edit `.mts` sources and regenerate `.mjs` with `npm run extension:modules:build` in `hub/`. The user guide is [docs/claude-code.md](docs/claude-code.md). Keep the Copilot extension working too: don't remove `extension.mjs`, `plugin.json` or `.github/plugin/marketplace.json`.
