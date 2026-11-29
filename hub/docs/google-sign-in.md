# Google sign-in for reviewers

Reviewers can view prototypes and comment without a GitHub account. They sign in with their Google Workspace account. Each repository's administrators decide who can review it by adding email addresses to the repository's **Reviewers** list.

Creators still sign in with GitHub, because prototypes are GitHub branches that GitHub Actions builds. Nothing about GitHub sign-in, GitHub permissions, or Hub administration changes when Google sign-in is turned on.

```text
Reviewer clicks "Sign in with Google"
  -> Google confirms the account and its verified address in your Workspace domain
  -> Hub admits the address only if at least one repository lists it
  -> the reviewer can read every repository that lists the address, and nothing else
```

## What reviewers can do

| Reviewers can | Reviewers cannot |
| --- | --- |
| Sign in to Hub and open the repositories that list them | Create, publish, register, or rename prototypes |
| View prototypes and every Build | Create or manage share links |
| Start comments, reply, react, edit or delete their own comments | Connect the Replica canvas or use canvas APIs |
| Mark conversations read or unread, resolve and reopen them | Open Analytics, Learnings, Reviewers, or security pages |
|  | Become Hub administrators |

Reviewers have the same access as a GitHub user with **Read** permission on the repository. Two features don't support them yet:

- **Notifications and mentions.** Reviewers don't get inbox notifications and can't be @mentioned. GitHub users are still notified when a reviewer replies in their conversation or reacts to their comment.
- **Learnings.** Comments written by reviewers are not sent to Learnings.

## Turn it on

You need a Hub deployment that is already running, and permission to create OAuth clients in Google Cloud for your Workspace.

1. **Create the OAuth client.** In [Google Cloud Console](https://console.cloud.google.com/), choose or create a project owned by your Workspace organization.
   1. Open **Google Auth Platform → Branding** (older consoles: **OAuth consent screen**). Set the app name to your Hub's name and choose **Internal** as the audience. Internal limits sign-in to accounts in your Workspace.
   2. Open **Clients → Create client**. Choose **Web application**.
   3. Under **Authorized redirect URIs**, add exactly `https://<your Hub address>/auth/google/callback`, for example `https://replica.example.org/auth/google/callback`. Leave **Authorized JavaScript origins** empty.
   4. Save, then copy the client ID and client secret.
2. **Configure Hub.** Add three settings to the deployment's private `.env` file or platform environment, not to a prototype repository:

   ```text
   REPLICA_GOOGLE_CLIENT_ID=1234567890-abc.apps.googleusercontent.com
   REPLICA_GOOGLE_CLIENT_SECRET=GOCSPX-...
   REPLICA_GOOGLE_ALLOWED_DOMAIN=example.org
   ```

   Hub refuses to start if only some of them are set, or if the domain isn't a single domain name. Reviewers must have a verified address in exactly this domain.
3. **Restart Hub.** With the Compose bundle, run `./replica down`, then `./replica up`. This keeps deployment data. On another platform, restart every Hub web and background process with the same settings.
4. **Add reviewers.** A repository administrator opens the repository in Hub, chooses **Reviewers** in the sidebar, and adds email addresses. The page only appears for people with GitHub **Admin** permission on the repository, and only while Google sign-in is configured.
5. **Check it.** In a private browser window, open Hub, choose **Reviewer? Sign in with Google**, and sign in as a listed reviewer. Then check that an unlisted address is refused.

## Add and remove reviewers

- Each change rechecks the administrator's GitHub permission live and adds a `repository_reviewer.add` or `repository_reviewer.remove` record to the repository's security audit.
- Addresses are stored in lowercase. Only addresses in `REPLICA_GOOGLE_ALLOWED_DOMAIN` can be added. A repository can list up to 500 reviewers.
- A reviewer's access is checked on every request. Removing an address takes effect on that person's next page load. Their earlier comments stay, attributed to them.
- Google accounts are matched by Google's permanent account ID, not by address. If someone's Workspace address changes, add the new address.

## Turn it off

Remove the three settings and restart Hub. The **Sign in with Google** button disappears, existing reviewer sessions stop working on their next request, and the reviewer lists stay saved in case you turn it back on.

To remove one person from every repository at once, for example when they leave your organization, suspend them in Google Workspace so they can't sign in again, and remove their address from each repository's **Reviewers** page. To end every Hub session immediately, use [session revocation](session-revocation.md).

## Security notes

- Hub uses the OAuth authorization code flow with PKCE, a one-use `state` and `nonce`, and a 15-minute limit, all kept in the encrypted session cookie, like GitHub sign-in.
- Hub checks the ID token's signature against Google's published keys, its issuer, audience, expiry, `email_verified`, and the `hd` (hosted domain) claim. It stores the Google account ID, address, name and picture URL, never Google tokens.
- Reviewer permissions never call GitHub, and reviewers can't become Hub administrators: every administrator check still requires a GitHub identity.
- Sign-in uses the same rate limits as GitHub sign-in. Hub's content security policy allows form submissions to `https://accounts.google.com` only when Google sign-in is configured.
