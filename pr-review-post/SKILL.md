---
name: pr-review-post
description: Post a PR review on GitHub as an actionable comment that stands on its own - the problem shown in screenshots, a checklist of what to change, and what's already fine - with screenshots hosted on an orphan review-assets branch so they render without any shared page. Use when asked to "post the review", "comment on the PR", "publish the UI review on the PR", "make the suggestions actionable", or after a UI/local run of a PR whose findings the author must act on. Pairs with the repo's own UI review steps (run it on snapshot data, screenshot checks) and with measure-first.
---

# PR review post

The author must be able to act on the comment alone: no link they can't open, no essay. One comment per PR, holding only that PR's items.

## Format

```markdown
## UI review: what to change

<One line: what was run (head sha, data, how the stand-in behaves) so the result can be reproduced.>

### The problem
<One or two sentences: what the user sees go wrong, in their words ("Restore as v13" overwrites v12).>

| 1. Before | 2. <action> | 3. After |
|---|---|---|
| ![before](<asset url>) | ![step](<asset url>) | ![after](<asset url>) |

Cause: <the mechanism, one line, file and function>. <Measured impact: number, source, date.>

### To do
- [ ] **<Imperative, the change itself.>** <One sentence of how, naming the function, endpoint or file.>
- [ ] **<Next.>** …
- [ ] **Delete what's no longer needed:** <names>.   (when the fix makes code obsolete)

### Already fine
<What passed: snap.mjs --check widths, phone fit, the parts that work. Optional small image.>
```

Rules:
- **To do items are checkboxes**, each one action, bold lead in the imperative, one sentence after. No "consider", no "maybe": say what to do. Cross-repo work (another service, migrations) is its own item, saying where it goes and what approvals it needs.
- **Every claim has its number or its source**: measured count with source and date (measure-first), or the file and function. No adjectives in place of numbers.
- **Screenshots only for what's visible**, same data and viewport, before → after. Three images at most in the table, plus one optional phone shot.
- **A change to a flow gets a GIF, not a screenshot**: fewer clicks, a step removed, a form that now starts filled, something that moves. Put a `Now | Proposed` GIF pair in the table (see *GIFs and videos*). A change to text or layout only stays a still image.
- **Suggestions on an approved PR say so**: `Non-blocking suggestions` in the heading, and each item links the commit on a `<you>/prN-suggestions` branch the author can cherry-pick.
- **Items for the PR they belong to.** In a stack, put each item on the lowest PR it concerns, and reference the other PR by number for shared decisions.
- **Already fine** is short and always present: it tells the author what not to touch.
- Plain words, no em-dash asides, no mentions of people with a bare `@`.

## Short comments

Every comment other than the checklist stays short: the formal review body, a note after a local run, a follow-up. Two lines at most:

```markdown
**Blocking:** Restore overwrites the live version instead of adding one. The backend's PUT is an in-place `UPDATE … WHERE id = ?`, so restoring v11 over v12 loses v12.

What to change: [checklist](<link to the checklist comment>).
```

```markdown
Ran it locally: the card and history look good. Two things to fix: a save is credited to the next version, and the saved date shows a day late.

Screenshots and what to change: [checklist](<link>).
```

- Line 1: the point. Optional bold label (`**Blocking:**`), then what's wrong and why, with one number or one mechanism. What works comes first when there is something.
- Line 2: a link to the checklist. Nothing else: no headings, no bullets, no repeated details.
- Leave out a detail that doesn't change what the author does. If it does, it goes in the checklist, not here.

## GIFs and videos

Record the flow twice, the PR head (Now) and the suggestion (Proposed), with the same data, viewport, steps and pace. Then the only difference in the two GIFs is the change.

1. **Record** with Playwright `recordVideo` (1440 wide), on local synthetic data. When a page needs data, mock its `/api/**` with `page.route` in the shape of the tests' fixtures. Never record staging or prod.
2. **Emphasise the change** with `scripts/rec-helpers.mjs`:
   - `caption(page, "Now: weight → Preview split → Save split")` puts a bar above the page or dialog naming the step. End on the count ("Saved in 2 clicks").
   - `act(page, locator, fn)` outlines the element about to be used in orange, pauses, acts, then removes the outline.
   - `cursor(page)` draws a cursor that grows on click, because the video doesn't record the real one.
   - Pause about 0.5 s before and 0.9 s after each action, so the eye lands before anything moves.
3. **Convert**: `scripts/togif.sh in.webm out.gif [start] [end] [crop w:h:x:y]` gives 8 fps, 800 px wide, with a palette pass. Crop to the region that changes, keep each GIF to 4–12 s and under about 2 MB (cut colours with `max_colors` if needed), and trim dead time at both ends.
4. **Check**: extract a few frames (`ffmpeg -ss 4 -i out.gif -frames:v 1 f.png`) and look at them. The caption must be readable and the outlined element visible.
5. **Video** (`.mp4`/`.webm`) only for a walkthrough over 15 s. GitHub renders GIFs inline from the assets branch, while a video has to be dragged into the comment by hand.

In the comment, put a GIF pair in a two-column table: `| Now (3 clicks) | Proposed (2 clicks) |`, with the count in the header so the gain reads without playing it.

## Hosting screenshots (GitHub CLI can't attach images)

Push them to an orphan branch holding only the PNGs. It carries no workflow files, so no CI runs. Images render for anyone with repo access.

```sh
B=review-assets/<topic>          # e.g. review-assets/pca-235-236
T=$( { for f in <dir>/*.png; do printf '100644 blob %s\t%s\n' "$(git hash-object -w "$f")" "$(basename "$f")"; done; } | git mktree )
C=$(printf 'docs(review): screenshots for the #<a>/#<b> UI review\n\n- Not code: referenced from PR comments only\n' | git commit-tree "$T")
git -c credential.helper='!gh auth git-credential' push -q https://github.com/<org>/<repo>.git "${C}:refs/heads/${B}"
```

- In zsh write `"${C}:refs/..."`: a bare `$C:r` is a history modifier and silently breaks the refspec.
- Image URL: `https://github.com/<org>/<repo>/blob/<branch>/<file>.png?raw=true`. Phone shots: `<img width="240" src="…">`.
- Adding to an existing assets branch: keep its files by building the tree from `git ls-tree "$P"` (minus the names you replace) plus the new blobs, and commit with `-p "$P"`.
- Link images by commit sha (`/blob/<sha>/<file>.png?raw=true`), not by branch. Then re-pushing a fixed image doesn't silently change comments that are already posted.
- Tell the user the branch exists and how to delete it: `git push origin --delete <branch>`.

## Posting

1. Write each body to the scratchpad, then `gh pr comment <n> --body-file <file>`.
2. A formal "Request changes" only when the user asks for it.
3. If a review page (Artifact) exists too, it's a companion: the PR comment never depends on it being shared.
4. One full comment per PR. If earlier comments from this review are on the PR, shorten each to its one-line point plus a link to the checklist comment (`gh api -X PATCH repos/<o>/<r>/issues/comments/<id>`; review bodies: `gh api -X PUT repos/<o>/<r>/pulls/<n>/reviews/<id>`).
5. Report the comment URLs back.
