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
3. **Write the `.d2`.** Start from `references/example.d2`, an animated flow built the way D2's own `docs/examples/canary-rollback.d2` is (verified: aspect 1.39, lint clean). Size things as in Proportions below. Pin `layout-engine` and `theme` in `vars.d2-config` so every render matches.
4. **Icons.** Search the catalog, never invent a path: `scripts/icon.sh search postgres` lists paths from `references/icons.txt` (1480: `aws/` 778, `azure/` 262, `dev/` 123 tech logos, `gcp/` 109, `essentials/` 100, plus `infra/`, `tech/`, `social/`, `emotions/`). `scripts/icon.sh url <path>` prints the URL for `icon:`. Hosted icons need network at render time; for a committed diagram run `scripts/icon.sh fetch <path> <dir>` and use `icon: ./icons/x.svg`. A standalone picture is `shape: image`.
   **Not in the catalog** (checked 2026-12-03): ClickHouse, Supabase, Linear, Argo CD, Terraform. Use a labelled plain box or a logo file the user provides. Do not substitute a look-alike (a Postgres elephant on ClickHouse reads as a fact).
5. **Check, then look.**
   ```sh
   d2 fmt x.d2 && d2 validate x.d2     # add --max-warnings 0 to be strict
   scripts/proportions.sh x.d2         # canvas, aspect, shape count, node size, warnings
   d2 x.d2 x.png                       # then Read the PNG and look at it (animated files: use storyboard, below)
   ```
   Fix what you see: overlapping labels, an edge crossing a container, an icon covering a label, text too small at the size it will be shown. Try `--layout tala` (bundled; best for containers and for steps, the pick in the example), `elk` (strict left-to-right order, big graphs) and `dagre` (simple flat graphs); `d2 layout` lists them.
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

## Proportions

Measured on D2's own examples, 2026-12-03: 365 diagrams with d2 0.10.1 from `d2lang/d2` (`docs/examples`, 29 files), `d2lang/d2-docs` (the Dagre/ELK/TALA gallery, 22 renders of 8 diagrams; 78 bespoke and 212 tour snippets; 22 blog TALA diagrams). Two failed to render, so 363 were measured. Reproduce with `scripts/proportions.sh` on any file.

| What | D2's gallery (16 renders of 6 non-sequence diagrams + Stripe) | Rule |
|---|---|---|
| Canvas aspect (w/h) | 0.78 to 2.38, median 1.46 (its 6 sequence-diagram renders are 0.44 and 0.82) | Aim for 1.2 to 1.8. Under 0.5 or over 3 is a defect: reshape, don't just flip `direction`. D2 shows strips (3.1 to 5.7) only in 2 to 5 node animation clips and one 10-cell array |
| Shapes per board | 8 to 42, median 15 (blog: median 20) | 5 to 15. Over about 25, split with `layers` |
| Node size | median 227x98, min 142x66 | Never below 140x64. Same-role nodes share one size through a `classes` entry with `width`/`height` |
| Node / canvas width | median 0.09 | Nodes read at about 1/10 of the canvas width; if they look tiny, you have too many columns or too much margin |
| Canvas margin `pad` | 17 of the 29 repo examples set it: 20 to 42 | Default is 100, which makes small diagrams look lost. Use `pad: 24` for videos, slides, GIFs |
| Font | 15 to 24 in nodes (most 16 to 20), 28 for the title in `canary-rollback` | Set `style.font-size`; the default is small once the canvas is scaled down |

What their well-proportioned examples do, and ours did not:

- **Fixed canvas, all nodes on the root board.** `steps` only change values (opacity, fill, text, `animated`), they do not add nodes. Adding a node in a step makes the root board a different shape from the last one, and the canvas is sized for the largest, so early frames are mostly empty.
- **Title and status banner are part of the layout**: `title: "..." {shape: text; near: top-center; style.font-size: 28}` and a banner `{near: bottom-center; width: ...}` whose text changes per step with two short lines. A soft root `style.fill` frames the canvas.
- **Wrap, don't stretch.** A pipeline of 4 or more peers becomes a strip. Put them in `grid-columns: 2` (first key decides whether cells fill by column or by row: check the frame), as in `references/example.d2`, or split into `layers`.
- **Short labels**: 1 to 3 words on edges, at most two short lines in a node. Give every node a size that fits its longest line.
- **Icons need room.** An `icon` on a node sits over the label when the node is under about 100px tall, and always overlaps the label on a `cylinder`. Use height 100 or more, or `shape: image` for a standalone picture. Do not give a fixed `width`/`height` to `shape: person` (it stretches).
- **Readable motion.** `d2 lint --motion` gives the reading time each caption needs (about 3.3 to 4 s for two lines); set `animate-interval` above it, and keep `animate-duration` well below `animate-interval` (the interval includes the transition).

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
- A file with `steps`, `scenarios` or `animate-interval` cannot export to `.png` ("--animate-interval can only be used when exporting to SVG, GIF, MP4, or WebM"): use `d2 storyboard x.d2 sb.png`, or `--target ''` for the root board alone.
- D2's own agent skill (`skills/d2` in the `d2lang/d2` repo) tracks the dev branch. Check its keys against the installed version: `title` and `description` inside `d2-config` are rejected by 0.10.1. Its review checklist (thin strip, tiny labels, equal-loudness clutter) agrees with this skill.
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
