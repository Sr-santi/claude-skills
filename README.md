# Claude skills

My personal skills for [Claude Code](https://code.claude.com/docs). Each folder is one skill: a `SKILL.md` Claude reads when a request matches its description, plus the references and scripts it points to.

| Skill | What it does | Needs |
|---|---|---|
| [whimsical-frontend](whimsical-frontend/SKILL.md) | Animation, style and CSS techniques from Josh W. Comeau's tutorials: springy hovers, pushable buttons, sparkles, layered shadows, gradients, frosted glass, reduced motion and more. | nothing |
| [pr-mechanism-page](pr-mechanism-page/SKILL.md) | A visual page that explains the mechanism a PR (or a stack of PRs) proposes, compares it with published references, and backs it with local simulations on synthetic data. Includes a reference library and sandbox scripts. | `git`, `gh`; Docker for SQL sandboxes; Python 3 for `power.py`; Chrome for screenshots |
| [d2-diagrams](d2-diagrams/SKILL.md) | Architecture diagrams, flows, sequence diagrams and short animated SVG/GIF/MP4 explainers with [D2](https://d2lang.com), using its 1,480 hosted icons (AWS, Azure, GCP, dev tools). Includes an icon catalog and a search/fetch script. | `d2`; `ffmpeg` 5.1+ for video |
| [capacity-model](capacity-model/SKILL.md) | How far a service scales and which settings keep resources growing linearly or slower with traffic: trace traffic into pools and queries, fit Little's law, Erlang C, USL and square-root staffing to measured numbers, prove the invariants in Lean, simulate on a local Postgres, and publish a report with equations, plots and a PDF. | Python 3; `lean` for the proofs; Docker + Node for simulations; Playwright for the PDF |
| [system-thinking](system-thinking/SKILL.md) | A system as stocks, flows and feedback loops: the scarcest resource, reinforcing and balancing loops, converging or diverging regime, delays, the limit where more resources stop helping, the leverage point and its side effects, and a safety margin. Checked with Lean, Stateright and a stock-and-flow simulation; drawn with D2. | Python 3; `lean`; `cargo` for Stateright; `d2` |

## Install

### As a plugin (recommended)

In Claude Code, install one or both:

```
/plugin install whimsical-frontend --marketplace Sr-santi/claude-skills
/plugin install pr-mechanism-page --marketplace Sr-santi/claude-skills
/plugin install d2-diagrams --marketplace Sr-santi/claude-skills
/plugin install capacity-model --marketplace Sr-santi/claude-skills
/plugin install system-thinking --marketplace Sr-santi/claude-skills
```

On Claude Code older than 2.1.275, add the marketplace first:

```
/plugin marketplace add Sr-santi/claude-skills
/plugin install whimsical-frontend@sr-santi-skills
```

`/plugin marketplace update sr-santi-skills` pulls new versions. Plugin skills are namespaced, for example `/whimsical-frontend:whimsical-frontend`.

### As plain skills

Copy a skill folder into your personal skills directory:

```sh
git clone https://github.com/Sr-santi/claude-skills.git /tmp/claude-skills
cp -R /tmp/claude-skills/whimsical-frontend ~/.claude/skills/
```

Or into `.claude/skills/` inside a project to share it with that repo. Restart Claude Code after adding skills.

## Use

Ask in your own words; the description in each `SKILL.md` decides when it loads. For example:

- *"Make this button feel more alive, like Josh Comeau's site."* → `whimsical-frontend`
- *"Make an artifact to understand what PR #42 changes, with before/after plots."* → `pr-mechanism-page`
- *"Draw how an upload becomes a score, and animate it."* → `d2-diagrams`
- *"We keep getting connection timeouts at peak; what do we need for 10x traffic?"* → `capacity-model`
- *"Why does adding pods not help? Find the bottleneck and the leverage point."* → `system-thinking`

Or call one directly with `/whimsical-frontend` (`/whimsical-frontend:whimsical-frontend` when installed as a plugin).

### pr-mechanism-page scripts

Run from the skill folder; none of them touch a real service.

| Script | Does |
|---|---|
| `scripts/sandbox_pg.sh up <file.sql ...>` / `sql` / `down` | Throwaway Postgres + pgvector with `--network none`; applies each migration twice to check it is idempotent. |
| `python3 scripts/power.py --p0 0.85 --p1 0.75` | How many judged samples a comparison needs (Monte Carlo + Wilson interval), no data required. |
| `scripts/screenshot.sh page.html out.png [width] [height]` | Headless Chrome screenshot of a page. Uses the macOS Chrome path; set `CHROME=/path/to/chrome` elsewhere. |

## Develop

This repo is my `~/.claude/skills` folder, so Claude Code loads every skill in it directly. Only skills whitelisted in `.gitignore` are published; others stay local. To publish a new skill:

1. Add a `!/<name>/` line to `.gitignore`.
2. Add a plugin entry for it in `.claude-plugin/marketplace.json` and a row above.
3. Check with `claude plugin validate .`

## Credits

`whimsical-frontend` is an unofficial study guide to the work of [Josh W. Comeau](https://www.joshwcomeau.com/). The ideas and values are his; each section links to the article it comes from. Read the originals, and see his courses [CSS for JavaScript Developers](https://css-for-js.dev/) and [Whimsical Animations](https://whimsy.joshwcomeau.com/). Not affiliated with or endorsed by him.

## License

[MIT](LICENSE). It covers the skills' own text and scripts; the articles and courses linked under Credits stay their authors'.
