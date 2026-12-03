---
name: d2-diagrams
description: Draw architecture diagrams, flows, sequence diagrams, ER/SQL tables and short animations or videos with D2 (d2lang.com, CLI `d2`), using its hosted icon library (AWS, Azure, GCP, dev tools, essentials) to understand and document our own systems and other people's work (repos, PRs, vendor docs, papers). Use when asked to "diagram", "draw the architecture", "map how X works", "document this flow", "animate this flow", "make a video/GIF explaining X", "sequence diagram", or to put icons in a diagram. Not for math (manim-skill), UI micro-animation (whimsical-frontend) or a full PR review page (pr-mechanism-page, which can embed the SVGs).
---

# D2 diagrams

D2 is text in, picture out: the `.d2` file is the source of truth, the SVG/PNG/GIF/MP4 is a build output. Same file, same pixels, so a diagram stays reviewable in a diff and can be re-rendered when the system changes.

## Check the tools first

```sh
d2 --version      # 0.10+ has mp4/webm/gif, `storyboard`, `lint --motion`
ffmpeg -version   # 5.1+ with libx264 (mp4) or libvpx-vp9 (webm); not needed for svg/png/gif
```

## Steps

1. **Read the source, don't recall it.** Our systems: the vault `domu-suit/docs/` (`00-index.md`, one note per repo), then the repo itself; the repo wins when they disagree. Other people's work: the repo, PR, doc or paper, opened and read. Write the link and date into the diagram (see Rules).
2. **Pick the form.** Flow or architecture: boxes and edges, containers for boundaries. Calls over time: `shape: sequence-diagram`. Tables and keys: `shape: sql-table`. A set of components: `grid-columns`. A story with an order (request path, deploy, incident): `steps`, then export a video or GIF.
3. **Write the `.d2`.** Start from `references/example.d2` (verified to render). Pin `layout-engine` and `theme` in `vars.d2-config` so every render matches.
4. **Icons.** Search the catalog, never invent a path: `scripts/icon.sh search postgres` lists paths from `references/icons.txt` (1480: `aws/` 778, `azure/` 262, `dev/` 123 tech logos, `gcp/` 109, `essentials/` 100, plus `infra/`, `tech/`, `social/`, `emotions/`). `scripts/icon.sh url <path>` prints the URL for `icon:`. Hosted icons need network at render time; for a committed diagram run `scripts/icon.sh fetch <path> <dir>` and use `icon: ./icons/x.svg`. A standalone picture is `shape: image`.
   **Not in the catalog** (checked 2026-12-03): ClickHouse, Supabase, Linear, Argo CD, Terraform. Use a labelled plain box or a logo file the user provides. Do not substitute a look-alike (a Postgres elephant on ClickHouse reads as a fact).
5. **Check, then look.**
   ```sh
   d2 fmt x.d2 && d2 validate x.d2     # add --max-warnings 0 to be strict
   d2 x.d2 x.png                       # then Read the PNG and look at it
   ```
   Fix what you see: overlapping labels, an edge crossing a container, an icon hiding a label, text too small at the size it will be shown. Compare `--layout elk` (tidy layered graphs; the pick in the example) with `dagre`; `d2 layout` lists engines.
6. **Animate when order matters.** Put the story in `steps:` (each step builds on the previous), set `animate-interval` (ms per board) and `animate-duration` (ms of transition) in `vars.d2-config`, and mark moving traffic with `style.animated: true` on edges.
   ```sh
   d2 x.d2 x.svg                     # animated SVG: embeds in HTML and Obsidian, no ffmpeg
   d2 x.d2 x.gif                     # loops; short, for a Slack or PR comment
   d2 x.d2 x.mp4 --video-size 1920x1080 --animate-progress   # walkthrough video
   d2 lint --motion x.d2             # timeline and readability problems, with line numbers
   d2 storyboard x.d2 sb.png         # every frame in one PNG with timestamps
   ```
   Read the storyboard PNG to check the animation; "compiled successfully" does not say the frames are right.
7. **Save the source next to what it explains**: `name.d2` and `name.svg` (plus `icons/` if fetched) beside the note, PR page or doc. In the Obsidian vault embed with `![[name.svg]]`; existing Mermaid blocks stay unless asked. Nothing generated goes into this skills repo.

## D2 you will use

```d2
direction: right                          # right | down | left | up
a: API { shape: rectangle }               # shapes: cylinder, person, queue, cloud, document, hexagon, package, text, image
grp: Cluster { a; b }                     # container; children are grp.a
a -> b: label                             # -> <- <-> --
(a -> b)[0].style.stroke-dash: 4          # style an edge by index
classes: { store: { shape: cylinder } }   # then:  db: DB { class: store }
t: { shape: sql-table; id: int {constraint: primary-key} }
seq: { shape: sequence-diagram; a -> b: call; b -> a: reply }
g: { grid-columns: 3; a; b; c }
note: "text" { near: top-right }          # pin a label to the canvas
# boards: layers = fresh base, scenarios = copy of base with changes, steps = each builds on the previous
steps: { one: { a -> b }; two: { b -> c } }
```

Themes: `d2 themes`; `--theme 200` is dark; `--sketch` gives a hand-drawn look (good for a proposal, leave it off for as-built). Docs: https://d2lang.com/tour/intro, `man d2`.

## Gotchas

- Use the hyphen names: `theme` (not `theme-id`), `sql-table`, `primary-key`, `sequence-diagram` (message groups are `shape: edge-group`). The underscore forms still render but warn and go away in D2 1.0.
- A step builds on the root board, so anything declared at the root is on screen from the first frame. Declare a node inside the step where it should appear to get an entrance animation.
- Icon URLs with spaces or commas must be percent-encoded (`icon.sh url` does it); plain `/` is fine.
- Rendering a `.d2` you did not write (from a PR or a stranger): add `--allow-local-files=false`.
- Video exports stop at `--timeout` (default 120 s).
- Text export (`x.txt`) renders with ELK and suits plain boxes only.

## Rules

- **Facts only.** Every box and edge comes from something you read. Put `source: <link or repo path>, <date>` in the title or a corner note. What you could not confirm is drawn dashed and labelled `(unverified)`, neither omitted nor drawn solid.
- **Ours vs others'.** Label whose system it is. For someone else's work, draw the mechanism as they describe it and mark your own inferences separately.
- **No secrets or customer data.** No keys, no private hostnames beyond what the repo docs already state, no real caller names or transcript text. Synthetic names ("Acme Loans") in examples.
- **Numbers carry their source.** A latency, count or share on a label states source, sample and date (`measure-first`), or is left out.
- **Small beats complete.** One diagram answers one question; split with `layers` or separate files rather than draw 40 boxes. Aim for under about 15 nodes per board, each with a label a newcomer understands.
- `d2 mcp` runs a D2 MCP server for clients that want it; this workflow does not need it.
