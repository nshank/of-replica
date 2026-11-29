# Use Replica with Claude Code

This copy of Replica runs on [Claude Code](https://code.claude.com/docs) with your Claude account instead of the GitHub Copilot app. The starters, skills, Replica canvas, publishing and Hub comments all work the same way. What changes is how you install the plugin and where the canvas appears.

## What you need

- **Claude Code**, signed in with your Claude account. The Claude desktop app is the closest match to the Copilot app because it can show the canvas in its Browser pane beside the chat. The terminal and IDE versions also work and show the canvas in a browser tab.
- **Git**, and **Node.js with npm** at the version in the starter's `package.json`.
- **macOS or Linux.**
- For hosted publishing and comments, the same Hub, GitHub App and workflow setup as upstream. See [shared hosting](prototype-environment.md).

Viewing or reviewing a published prototype in Hub doesn't need Claude or Copilot.

## 1. Create a prototype repository

Run the installer in a folder that isn't inside this repository:

```sh
curl -fLSs https://raw.githubusercontent.com/nshank/of-replica/main/scripts/install-starter.sh -o install-starter.sh
```

```sh
bash install-starter.sh --list
```

```sh
bash install-starter.sh --starter minimal my-prototype
```

The new repository includes everything Claude Code needs:

| File | What it does |
| --- | --- |
| `CLAUDE.md` | Loads `AGENTS.md` and explains how the canvas maps to Claude Code tools. |
| `.claude/skills` | A link to `.agents/skills`, so Claude Code finds the shared Replica skills. |
| `.claude/settings.json` | Registers this repository as the `replica` plugin marketplace, enables `replica-prototype@replica`, and runs `npm ci` at session start when `node_modules` is missing. |
| `.mcp.json` | Adds the Playwright MCP server as the browser-check fallback. |

To use an existing repository, copy those four items into it.

## 2. Install the Replica plugin

Open the repository in Claude Code and trust the folder when asked. Claude Code then offers to install `replica-prototype@replica` from the marketplace in `.claude/settings.json`. Accept it, then start a new session so the plugin's tools load.

To install it yourself instead, run these commands in a terminal, outside a Claude Code session:

```sh
claude plugin marketplace add nshank/of-replica
```

```sh
claude plugin install replica-prototype@replica
```

Run `/plugin` in Claude Code to check that it's installed and enabled.

## 3. Open the canvas

Ask Claude:

```text
Start the app and open it in the Replica canvas.
```

Claude starts the dev server and calls the plugin's `open_canvas` tool. The tool returns a local URL for the canvas: your running prototype with the Replica toolbar (Pick & polish, Options, Edit details, Publish and Share). In the Claude desktop app, Claude opens that URL in the Browser pane. Elsewhere it gives you the link, or opens your default browser if you ask.

The canvas URL contains a private token. It only works on your computer, and it stops working when the Claude Code session ends. Don't share it. To share a prototype, publish it to Hub.

## 4. Let canvas buttons talk to Claude

Some canvas buttons send a request to your conversation: **Publish**, **Fix all** and **Fix selected** in Pick & polish, **Create** on the new-prototype form, **Improve context**, and **Fix with Claude** or **Diagnose with Claude**. There are two ways those requests reach Claude.

**Right away, with channels (recommended).** Start Claude Code with the plugin's channel turned on:

```sh
claude --dangerously-load-development-channels plugin:replica-prototype@replica
```

Claude Code asks you to confirm, because channels are a research preview and this plugin isn't on Anthropic's approved list. Channels need a claude.ai sign-in or a Claude Console API key. They don't work in `claude -p` or the Agent SDK. On a Team or Enterprise plan, an admin may need to turn channels on.

**With your next message, without channels.** The request waits, and your next message to Claude delivers it, even a one-word "go". The Publish button shows **Waiting for Claude** until then.

Either way, each request has an ID. Claude calls `acknowledge_canvas_request` first so the same request isn't carried out twice.

## 5. Build, publish and review

Everything else follows the starter's guides:

- `REPLICA.md` covers setup, the canvas preflight, Options, connecting to Hub and publishing.
- `REPLICA-AGENTS.md` covers how Claude should work: task scope, browser checks, publishing rules.
- `/setup-skills` drafts guidance from your design system, as in the [local prototyping guide](local-prototyping.md#5-add-your-teams-guidance).

Claude can use every canvas action as a tool, with the same names the Copilot docs use: `connect_prototype`, `validate_controls`, `get_controls_status`, `reload_preview`, `inspect_live`, `click_prototype`, `refresh_status`, `report_publish_result`, `update_metadata`, `improvement_batch`, `improvement_results`, and the Hub comment tools such as `list_repository_comment_summaries` and `reply_to_comment`. Each takes `instanceId` (optional when one canvas is open) and `input`.

## Reviewers without GitHub accounts

Creators need GitHub accounts, because prototypes are GitHub branches. People who only view and comment can sign in to Hub with their Google Workspace account instead. A Hub operator turns this on, and each repository's administrators list the reviewers' addresses on a **Reviewers** page. See [Google sign-in for reviewers](../hub/docs/google-sign-in.md).

## Team learnings

If your repository is connected to a Hub that has accepted [learnings](../hub/docs/learnings.md), the plugin's prompt hook adds them to each message you send, the same way the Copilot extension did. It never sends your prompt to Hub, waits at most three seconds, and never blocks a message.

Hub itself still uses Copilot to suggest new learnings from review comments. That part is off unless a Hub administrator connects Copilot, and nothing else in Replica depends on it.

## How this differs from the Copilot app

| Copilot app | Claude Code |
| --- | --- |
| **+ → Canvas** opens the Replica canvas in a built-in panel. | Claude calls `open_canvas`. You see the canvas in the desktop app's Browser pane or a browser tab. |
| Canvas buttons post straight into the chat. | Requests arrive right away with channels, or with your next message without them. |
| `copilot plugin install replica-prototype@replica` | `claude plugin install replica-prototype@replica`, or accept the offer when you trust the folder. |
| Session setup in `.github/github-app.yml`. | Session setup in `.claude/settings.json`. |
| The browser canvas does browser checks. | The Browser pane or Claude in Chrome does browser checks. Playwright MCP is the fallback. |

## Troubleshooting

- **Claude doesn't have the canvas tools.** Run `/plugin` and check that `replica-prototype@replica` is enabled, then start a new session. Run `/mcp` to check that the `replica` server connected.
- **A canvas button seems to do nothing.** Without channels, send any message to deliver the request. With channels, check that you started Claude Code with the channel flag and confirmed the prompt.
- **The canvas link stopped working.** The canvas closes with the Claude Code session. Ask Claude to open it again.
- **Where plugin data lives.** Canvas state, queued requests and publish preferences are in Claude Code's plugin data folder (`~/.claude/plugins/data/`). Hub sign-in and comment state are in `~/.config/replica/`, as with the Copilot plugin.

For contributors working on the plugin itself, load your checkout directly:

```sh
claude --plugin-dir .github/extensions/replica-prototype
```
