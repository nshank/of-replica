export interface HomeIndexPageData {
  alert: string | null
  authenticityToken: string
  badge: string
  badgeAlternate: string
  description: string
  footerNote: string
  /** Present only when the deployment configured Google sign-in for reviewers. */
  googleSignInLabel?: string | null
  googleSignInPath?: string | null
  heading: string
  localMode: boolean
  notice: string | null
  pageTitle: string
  pauseAnimationLabel: string
  resumeAnimationLabel: string
  signInLabel: string
  signInPath: string
}
