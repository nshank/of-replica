import type { RepositoryWorkspaceData } from "@features/repository-workspace/types"

export interface Reviewer {
  id: string
  email: string
  addedBy: string | null
  addedAt: string
  lastSignedInAt: string | null
  removePath: string
}

export interface ReviewersPageData extends RepositoryWorkspaceData {
  authenticityToken: string
  alert: string | null
  notice: string | null
  enabled: boolean
  allowedDomain: string | null
  createPath: string
  reviewers: Reviewer[]
  copy: {
    heading: string
    description: string
    access: string
    limits: string
    disabledHeading: string
    disabledDescription: string
    list: string
    empty: string
    emailLabel: string
    emailPlaceholder: string
    add: string
    remove: string
    removeConfirm: string
    addedBy: string
    neverSignedIn: string
    lastSignedIn: string
  }
}
