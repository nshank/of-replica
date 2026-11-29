import type { Meta, StoryObj } from "@storybook/react-vite"

import { authenticatedHeaderData } from "@/storybook/fixtures/authenticated-header"
import { githubEmpty, githubPrototype } from "@/storybook/fixtures/repositories"

import { ReviewersPage } from "."
import type { ReviewersPageData } from "./types"

const data: ReviewersPageData = {
  ...authenticatedHeaderData,
  analyticsLabel: "Analytics",
  analyticsPath: "/repositories/2001/analytics",
  reviewersLabel: "Reviewers",
  reviewersPath: "/repositories/2001/reviewers",
  securityAuditLabel: "Security audit",
  securityAuditPath: "/repositories/2001/security_audit",
  alert: null,
  notice: null,
  collapseNavigationLabel: "Collapse sidebar",
  expandNavigationLabel: "Expand sidebar",
  navigationLabel: "Repository navigation",
  newPrototypeLabel: "Create",
  newPrototypePath: "/repositories/2001/new",
  prototypesLabel: "Prototypes",
  prototypesPath: "/repositories/2001",
  repositories: [githubPrototype, githubEmpty],
  repositoryMenuLabel: "Repositories",
  repositorySelectorLabel: "Choose repository. github/prototype selected",
  selectedRepositoryId: "2001",
  selectedSection: "reviewers",
  enabled: true,
  allowedDomain: "example.org",
  createPath: "/repositories/2001/reviewers/entries",
  reviewers: [
    {
      id: "1",
      email: "ada@example.org",
      addedBy: "octocat",
      addedAt: "2026-11-20T15:00:00Z",
      lastSignedInAt: "2026-11-28T09:30:00Z",
      removePath: "/repositories/2001/reviewers/entries/1",
    },
    {
      id: "2",
      email: "grace@example.org",
      addedBy: "octocat",
      addedAt: "2026-11-27T10:00:00Z",
      lastSignedInAt: null,
      removePath: "/repositories/2001/reviewers/entries/2",
    },
  ],
  copy: {
    heading: "Reviewers",
    description:
      "People on this list can sign in with their example.org Google account, without a GitHub account, to view this repository's prototypes and comment on them.",
    access:
      "Reviewers can view prototypes, comment, reply, and react. They cannot publish, register prototypes, manage share links, or change settings. Removing someone takes effect on their next page load.",
    limits:
      "Reviewers don't get inbox notifications and can't be @mentioned yet. Their comments are not used for Learnings.",
    disabledHeading: "Google sign-in is off",
    disabledDescription:
      "A Hub operator turns it on by setting REPLICA_GOOGLE_CLIENT_ID, REPLICA_GOOGLE_CLIENT_SECRET, and REPLICA_GOOGLE_ALLOWED_DOMAIN. See docs/google-sign-in.md.",
    list: "People",
    empty: "No reviewers yet.",
    emailLabel: "Email address (example.org)",
    emailPlaceholder: "name@example.org",
    add: "Add reviewer",
    remove: "Remove",
    removeConfirm: "Remove this reviewer's access?",
    addedBy: "Added by",
    neverSignedIn: "Hasn't signed in yet",
    lastSignedIn: "Last signed in",
  },
}

const meta = {
  title: "Hub/Pages/Repository/Reviewers",
  component: ReviewersPage,
  parameters: { layout: "fullscreen" },
  args: { data },
} satisfies Meta<typeof ReviewersPage>

export default meta
type Story = StoryObj<typeof meta>

export const WithReviewers: Story = {}

export const Empty: Story = {
  args: { data: { ...data, reviewers: [] } },
}

export const Added: Story = {
  args: {
    data: {
      ...data,
      notice:
        "grace@example.org can now sign in with Google and review this repository's prototypes.",
    },
  },
}

export const OutsideDomain: Story = {
  args: { data: { ...data, alert: "Email must be an address at example.org" } },
}

export const GoogleSignInOff: Story = {
  args: { data: { ...data, enabled: false, allowedDomain: null, reviewers: [] } },
}
