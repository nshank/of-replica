# Share prototypes on Vercel

Vercel can build, host and collect comments on your prototypes, so your team can review them without running Replica Hub. Each prototype branch you push gets its own preview link. Teammates open it, sign in with Vercel and leave comments pinned to parts of the page.

```text
prototype branch
  -> git push
  -> Vercel builds the branch
  -> preview link for that branch
       |
       +-- sign-in with Vercel
       +-- comments on the page
```

Replica works the same way on your computer: you still build prototypes with Claude Code and the Replica canvas. Only sharing and feedback move to Vercel.

## Choose Vercel or Hub

| | Vercel | Replica Hub |
| --- | --- | --- |
| Hosting | Vercel runs everything. No server, domain or database. | Your organization runs a Linux server with a dedicated domain and wildcard HTTPS. |
| Building prototypes | Vercel builds every pushed branch. | A GitHub Actions workflow builds each branch and Hub imports it. |
| Who can view | Your Vercel team, people you invite, or anyone with a share link. | People with access to the GitHub repository, or anyone with a share link. |
| Comments | Vercel Comments, pinned to elements or screenshots, with threads and notifications. Commenters need a free Vercel account. | Hub comments, pinned to elements or highlighted regions, with replies and reactions. Reviewers sign in with GitHub or Google. |
| Options panel | Not available. Each preview shows the prototype's default options. | Reviewers can change options in Hub. |
| Canvas and Claude | Claude pushes the branch and returns the Vercel link. The canvas's Hub features, such as **Publish** and Hub comments, are not available. | Canvas **Publish**, Hub comments in the canvas, and `/review-hub-feedback`. |

Choose Vercel when you want feedback this week without arranging a server. You can move to Hub later; the same repository works with both.

## What you need

- **A prototype repository on GitHub**, GitLab or Bitbucket, created from a Replica starter. New starters include `vercel.json`, which tells Vercel how to build them. For an older repository, see [Add Vercel to an existing repository](#add-vercel-to-an-existing-repository).
- **A Vercel team** with permission to connect that repository. Vercel's free Hobby plan is for personal, non-commercial use, so use a paid team for work prototypes. Check with whoever approves new tools in your organization.
- **Vercel accounts for reviewers.** Anyone can open a share link, but leaving comments needs a free Vercel account.

## 1. Connect the repository to Vercel

Do this once for each prototype repository.

1. In Vercel, choose **Add New → Project**.
2. Import your prototype repository. If it is not listed, give Vercel's GitHub app access to it. Don't import the Replica repository itself: if Vercel lists folders such as `starters/minimal` and `hub`, you picked Replica instead of your prototype.
3. Leave **Framework Preset**, build command and output directory as Vercel shows them. The settings come from the repository's `vercel.json`.
4. Choose **Deploy**.

Vercel builds the default branch (`main`) as the project's production deployment. Prototype branches become preview deployments.

## 2. Decide who can view

Vercel protects preview deployments with **Vercel Authentication** by default: only members of your Vercel team can open them. Keep that on and choose how you add other reviewers:

- **Invite people:** open a preview, choose **Share** in the Vercel toolbar and invite reviewers by email. They sign in with a Vercel account and can comment. They do not join your team.
- **Share a link:** in the same **Share** dialog, create a link for anyone who has it. Viewers do not need to sign in; commenters do. You can set links to expire or revoke them later.

Avoid turning Deployment Protection off. Prototypes should use sample data only, but an unprotected preview is public and can be found by anyone with its address.

Change these settings in the project's **Settings → Deployment Protection**.

## 3. Publish a prototype

Push a prototype branch. Vercel builds it in about a minute and adds a link to the commit and pull request on GitHub.

With Claude Code, ask:

```text
Commit my prototype changes on this branch, push it, and give me the Vercel preview link for the pushed commit.
```

Each preview has two kinds of link:

| Link | Opens |
| --- | --- |
| **Branch link**, such as `my-prototypes-git-checkout-redesign-acme.vercel.app` | The latest build of that branch. Share this one for reviews. |
| **Deployment link**, one per commit | That exact build, which never changes. Use it to point at a specific version. |

Vercel opens the page at `/`. To send reviewers to a different start page, add its route to the link. For example, Minimal's start page in `.prototype` is `/#/activity`, so share `https://…vercel.app/#/activity`.

## 4. Collect feedback

Reviewers open the preview link and sign in to Vercel. The Vercel toolbar appears at the bottom of the page:

1. Choose **Comment**, then click the part of the page you want to discuss.
2. Write the comment. Mention teammates with `@` to notify them.
3. Reply in the thread, then resolve it when the change is made.

Authors see new comments in the toolbar, in the Vercel dashboard and by email. You can also send them to Slack. Comments stay with the branch, so reviewers see the conversation again after you push changes.

To bring feedback into Claude, copy the comments into the conversation, or ask Claude to read the preview link while you share the comment text.

## Add Vercel to an existing repository

Repositories created before this guide don't have `vercel.json`. Copy this file into the repository root, commit it to the default branch, then follow [step 1](#1-connect-the-repository-to-vercel):

```json
{
  "$schema": "https://openapi.vercel.sh/vercel.json",
  "framework": null,
  "installCommand": "npm ci",
  "buildCommand": "npm run build",
  "outputDirectory": "dist",
  "rewrites": [{ "source": "/((?!assets/).*)", "destination": "/index.html" }],
  "headers": [
    {
      "source": "/assets/(.*)",
      "headers": [{ "key": "Cache-Control", "value": "public, max-age=31536000, immutable" }]
    }
  ]
}
```

What it does:

- **`framework`, `installCommand`, `buildCommand`, `outputDirectory`:** build with the repository's own `npm run build` and publish the `dist` folder. Every Replica starter builds into `dist`. Turning off framework detection stops Vercel from guessing a different output folder.
- **`rewrites`:** send page routes, such as `/projects/42`, to the app. Without it, refreshing a page other than `/` shows Vercel's 404 page in apps that use ordinary URLs, such as CoreAI Sandbox.
- **`headers`:** let browsers keep the built JavaScript and CSS, whose file names change on every build.

## Deploy without connecting Git

To try Vercel before connecting a repository, deploy from your computer with the Vercel command-line tool. Run this in the prototype repository and follow the sign-in prompts:

```sh
npx vercel deploy
```

It uploads your local files, builds them on Vercel and prints a preview link. It is useful for a quick test, but connected repositories are easier to share because every push updates the branch link.

## Troubleshooting

| Problem | Fix |
| --- | --- |
| The build fails with an `engine` or Node.js version error | Vercel takes the Node.js version from `engines.node` in `package.json`, and the starter asks for Node.js 24 or 26. If Vercel rejects that range, change it to `"24.x"` and redeploy. |
| Vercel's import screen lists several folders, such as `starters/minimal`, `starters/coreai` and `hub` | You picked the Replica repository, which holds the starter templates and Hub. Close the screen and import your prototype repository instead. It shows as a single app at the repository root. |
| Refreshing a page shows a 404 | Check that `vercel.json` is in the repository root and has the `rewrites` entry above. |
| The page is blank and the browser console shows missing files | Leave **Output Directory** unset in Vercel so `vercel.json` decides it, and check that `npm run build` creates `dist/index.html` locally. |
| Installing packages fails | Packages from a private registry need a token. Add it as an environment variable in **Settings → Environment Variables** and reference it from the repository's `.npmrc`. Never commit the token. |
| Reviewers see a Vercel sign-in page | That is Deployment Protection. Invite them or send a share link, as described in [step 2](#2-decide-who-can-view). |
| The **Comment** button is missing | Comments appear on preview deployments, not production. Share a branch link rather than the production address. Check that comments are enabled in the project's settings. |

## Related guides

- [Use Replica with Claude Code](claude-code.md) to build prototypes locally.
- [Create your first local prototype](local-prototyping.md) to start from a starter.
- [Set up shared hosting and team feedback](prototype-environment.md) to run Replica Hub instead.
