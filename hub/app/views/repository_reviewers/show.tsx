import { usePageData } from "@hooks/use-page-data"
import { useRepositoryInbox } from "@hooks/use-repository-inbox"
import { ReviewersPage } from "@pages/reviewers-page"
import type { ReviewersPageData } from "@pages/reviewers-page/types"

/** Adapts authorized Rails page data for the repository's reviewer list. */
export default function RepositoryReviewersShowView() {
  return <ReviewersPage data={useRepositoryInbox(usePageData<ReviewersPageData>())} />
}
