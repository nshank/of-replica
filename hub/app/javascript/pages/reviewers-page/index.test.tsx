import { ThemeProvider } from "@primer/react-brand/esm"
import { fireEvent, render, screen, within } from "@testing-library/react"
import { afterEach, describe, expect, it, vi } from "vitest"

import { ReviewersPage } from "."
import story, { Empty, GoogleSignInOff } from "./stories"
import type { ReviewersPageData } from "./types"

function renderPage(data: ReviewersPageData) {
  return render(
    <ThemeProvider>
      <ReviewersPage data={data} />
    </ThemeProvider>,
  )
}

describe("ReviewersPage()", () => {
  afterEach(() => {
    vi.restoreAllMocks()
  })

  it("adds a reviewer by email with only the address and CSRF proof", () => {
    const data = story.args.data
    renderPage(data)

    const input = screen.getByRole("textbox", { name: /Email address \(example\.org\)/ })
    expect(input).toHaveAttribute("type", "email")
    expect(input).toHaveAttribute("name", "reviewer[email]")
    expect(input).toBeRequired()
    const form = screen.getByRole("button", { name: "Add reviewer" }).closest("form")
    expect(form).toHaveAttribute("action", "/repositories/2001/reviewers/entries")
    expect(form).toHaveAttribute("method", "post")
    expect(form?.querySelector('[name="authenticity_token"]')).toHaveValue("storybook-token")
  })

  it("lists reviewers with their sign-in state and a confirmed remove action", () => {
    const data = story.args.data
    const { container } = renderPage(data)

    const list = container.querySelector<HTMLElement>(".reviewers-page__list")!
    const items = within(list).getAllByRole("listitem")
    expect(items).toHaveLength(2)
    expect(within(items[0]!).getByText("ada@example.org")).toBeInTheDocument()
    expect(within(items[0]!).getByText(/Last signed in/)).toBeInTheDocument()
    expect(within(items[1]!).getByText(/Hasn't signed in yet/)).toBeInTheDocument()

    const remove = screen.getByRole("button", { name: "Remove grace@example.org" })
    const form = remove.closest("form")!
    expect(form).toHaveAttribute("action", "/repositories/2001/reviewers/entries/2")
    expect(form.querySelector('[name="_method"]')).toHaveValue("delete")

    const confirm = vi.spyOn(window, "confirm").mockReturnValue(false)
    const submitted = fireEvent.submit(form)
    expect(confirm).toHaveBeenCalledWith("Remove this reviewer's access?")
    expect(submitted).toBe(false)
  })

  it("says when nobody is listed yet", () => {
    renderPage(Empty.args!.data!)
    expect(screen.getByText("No reviewers yet.")).toBeInTheDocument()
  })

  it("explains how to turn Google sign-in on instead of offering the form", () => {
    renderPage(GoogleSignInOff.args!.data!)
    expect(screen.getByRole("heading", { name: "Google sign-in is off" })).toBeInTheDocument()
    expect(screen.queryByRole("button", { name: "Add reviewer" })).not.toBeInTheDocument()
  })
})
