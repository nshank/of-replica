import { PersonAddIcon } from "@primer/octicons-react"
import { Button, FormControl, Heading, Text, TextInput } from "@primer/react-brand/esm"

import { HubAlert } from "@components/hub-alert"
import { RepositoryWorkspace } from "@features/repository-workspace"

import type { ReviewersPageData } from "./types"
import "./styles.css"

function formatDate(value: string) {
  return new Date(value).toLocaleDateString(undefined, {
    year: "numeric",
    month: "short",
    day: "numeric",
  })
}

/** Lets repository administrators list the Google addresses that may review prototypes. */
export function ReviewersPage({ data }: { data: ReviewersPageData }) {
  const copy = data.copy

  return (
    <RepositoryWorkspace data={data}>
      <div className="reviewers-page">
        <header className="repository-page-header reviewers-page__header">
          <Heading as="h1" size="6">
            {copy.heading}
          </Heading>
        </header>

        <div className="reviewers-page__content">
          {data.alert ? <HubAlert title={data.alert} variant="critical" /> : null}
          {data.notice ? <HubAlert title={data.notice} variant="success" /> : null}

          {!data.enabled ? (
            <section className="reviewers-page__disabled">
              <Heading as="h2" size="5">
                {copy.disabledHeading}
              </Heading>
              <Text as="p">{copy.disabledDescription}</Text>
            </section>
          ) : (
            <>
              <Text as="p" className="reviewers-page__description">
                {copy.description}
              </Text>
              <Text as="p" className="reviewers-page__note">
                {copy.access}
              </Text>
              <Text as="p" className="reviewers-page__note">
                {copy.limits}
              </Text>

              <form action={data.createPath} method="post" className="reviewers-page__add">
                <input type="hidden" name="authenticity_token" value={data.authenticityToken} />
                <FormControl id="reviewer-email" required fullWidth>
                  <FormControl.Label>{copy.emailLabel}</FormControl.Label>
                  <TextInput
                    type="email"
                    name="reviewer[email]"
                    autoComplete="off"
                    maxLength={254}
                    placeholder={copy.emailPlaceholder}
                    required
                  />
                </FormControl>
                <Button
                  type="submit"
                  variant="primary"
                  leadingVisual={<PersonAddIcon size={16} aria-hidden="true" />}
                >
                  {copy.add}
                </Button>
              </form>

              <Heading as="h2" size="5">
                {copy.list}
              </Heading>
              {data.reviewers.length === 0 ? (
                <Text as="p">{copy.empty}</Text>
              ) : (
                <ul className="reviewers-page__list">
                  {data.reviewers.map((reviewer) => (
                    <li key={reviewer.id} className="reviewers-page__item">
                      <div className="reviewers-page__person">
                        <Text as="p" weight="semibold">
                          {reviewer.email}
                        </Text>
                        <Text as="p" size="100" className="reviewers-page__meta">
                          {reviewer.lastSignedInAt
                            ? `${copy.lastSignedIn} ${formatDate(reviewer.lastSignedInAt)}`
                            : copy.neverSignedIn}
                          {reviewer.addedBy ? ` · ${copy.addedBy} @${reviewer.addedBy}` : null}
                        </Text>
                      </div>
                      <form
                        action={reviewer.removePath}
                        method="post"
                        onSubmit={(event) => {
                          if (!window.confirm(copy.removeConfirm)) event.preventDefault()
                        }}
                      >
                        <input type="hidden" name="_method" value="delete" />
                        <input
                          type="hidden"
                          name="authenticity_token"
                          value={data.authenticityToken}
                        />
                        <Button
                          type="submit"
                          variant="subtle"
                          size="small"
                          aria-label={`${copy.remove} ${reviewer.email}`}
                        >
                          {copy.remove}
                        </Button>
                      </form>
                    </li>
                  ))}
                </ul>
              )}
            </>
          )}
        </div>
      </div>
    </RepositoryWorkspace>
  )
}
