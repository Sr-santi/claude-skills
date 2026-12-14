---
name: capacity-model
description: Model how a service scales under load and which configuration keeps resources growing linearly or slower with traffic - trace each unit of traffic (a call, an order, a job) into requests, queue jobs and database statements, inventory pods, pools, queues, autoscalers and limits, fit queueing models (Little's law, Erlang C, USL, square-root staffing) to measured numbers, prove the invariants in Lean, run small local simulations, and publish an engineering report with equations, plots, diagrams and a proposed configuration. Use when alerts or incidents point at saturation (connection timeouts, queue backlogs, slow webhooks), when asked "how far does this scale", "what do we need for 10x traffic", "which pool/worker/autoscaling settings", "model the system", "capacity plan", or to extend an existing capacity model to a new provider or path.
---

# Capacity model

The question is always the same: **which resource saturates first, what happens past it, and which settings make cost grow at most linearly with traffic.** The answer is a report a team can act on, where every number states its source, sample and date, and every estimate says it is one.

If a `*.local.md` file sits next to this one, read it first: it holds where this organisation's configs, logs and last baseline live (kept out of the public repo).

Rules that hold throughout:

- **Read-only on production.** Aggregates only (counts, percentiles per hour), never customer text or ids. No load tests against shared environments; simulate locally.
- **Measure, don't assume.** When a number can't be had from here, write "not measured" and the query that would give it; it goes in the "data requested" list.
- **Verify what agents report.** Explore agents find paths fast and misread some. Open the cited lines yourself for every claim a conclusion rests on, and mark the rest "from code search, unverified".
- **Window.** Use the hours when traffic is real (e.g. the business day in UTC). Night hours dilute every rate.

## 1. Frame it

Write down the trigger (which alerts, which days), the unit of traffic, and the goal in one sentence: "resources vs traffic linear or less; callers never wait forever". List the providers or entry paths: each one is modelled separately and summed on shared resources.

## 2. Inventory the limits

From the deployment repo, the code and the infra (not from memory):

- Per service: replicas (fixed, HPA, KEDA trigger, min/max), per-pod pool size, worker concurrency, timeouts.
- Shared: database `max_connections`, server-side pooler slots, DB logins per service, queue caps and memory per job, rate limits.
- Vendor-side capacity (hosted agents, telephony): where the real value lives, and whether it was found.

Build the **budget table**: worst case (every pod at max × pool) per DB login, against the database limit. Flag config that the service never reads.

## 3. Trace one unit of traffic

For each path, fill the checklist in `references/model.md` (event, per unit, inline or queued, pool, statements, slow parts inside the slot, deadline, retries, scaling, admission). Split the code reading across parallel Explore agents, one per repo or path; then verify the key lines yourself. Prefer a test or bench that counts statements over an estimate.

Draw it with the `d2-diagrams` skill: one pipeline diagram (unit → requests → pools → database) and the control loop today vs proposed (retries, overflow paths, autoscaler).

## 4. Measure

- Logs (every line kept) for rates and counts per hour; traces only for shapes, and only after checking the sampling rule (`queueing.py sample`).
- The team's own measurements (tickets, PRs, config comments): cite them, don't re-derive.
- Correlate with incident channels: timeline of alerts vs the hours measured.
- Keep every query or script so the numbers can be re-run; note the day and hours.

## 5. Model

Apply the eight equations in `references/model.md`. Start with ρ per pool at peak; find the knee (Erlang C) and the concurrency optimum (USL); compute the queue fill time; count retry and overflow amplification; then R(m) for 2×, 10× traffic. The conclusion usually is: **cut work per unit first** (it is the slope), **bound waits** (admission, deadlines that stop work), **keep concurrency near N\***, add spare capacity only where it grows as √load.

```sh
python3 -I scripts/queueing.py usl 100:240 160:200     # N* and X* from measured points
python3 -I scripts/queueing.py erlang c=3 a=2.1 h=0.2   # wait near the knee
python3 -I scripts/queueing.py fill q=50000 in=400 out=250
python3 -I scripts/queueing.py check                    # self-check
```

**Lean.** Copy `references/Capacity.lean` next to the analysis. It states units as natural numbers and proves what must hold for every input: saturation means an unbounded backlog, every deadline is crossed, retries add at most (1+f+f²)×, more clients never add server capacity, one newcomer can tip a shared pool. Add measured instances as `example … := by decide`. Run `lean Capacity.lean`; report the axioms printed and that there is no `sorry`. Say what it leaves out (randomness, contention: those come from 5 and 6).

## 6. Simulate small

Shape, not levels: a throwaway Postgres in Docker and `scripts/pool_sim.mjs` (N pods, each with its own postgres.js pool; a transaction admitted after its acquire deadline does no work).

```sh
docker run -d --name capsim-pg -e POSTGRES_PASSWORD=sim -p 127.0.0.1:55432:5432 --cpus 1 --memory 512m postgres:16
npm i postgres   # in a scratch folder
node pool_sim.mjs pods=4 conns=2 holdMs=100 rate=56 seconds=20   # one JSON line: rho, timeouts/1k, p50/p95/p99
```

Sweep ρ from 0.3 to 1.2 at fixed total connections and different pod × pool shapes; add a PgBouncer container in transaction mode to test a shared server pool. Report parameters as `pods, conns, holdMs, rate, seconds`, and which production number each one was scaled from. Only replay a whole day hour by hour when the hourly rates come from unsampled counts.

For rules about order of events (overflow switches with hysteresis, "never processed twice", "stop work once the caller left"), propose a model checker (e.g. Stateright in Rust) rather than more simulation.

## 7. Report

Copy `assets/report-template.html` (datasheet style, KaTeX equations with symbol/meaning/unit tables, an SVG chart helper with hover, print CSS for A4). Sections: conclusions with one chart, system diagrams, model, plots, proposed configuration (today, proposed, effect, certainty High/Medium/Low), sources and accuracy, checks and simulations with their parameters, data requested, appendix Lean, references. Plain words for a reader without context; define every system name once.

```sh
PW=/path/to/node_modules/@playwright/test node scripts/report.cjs report/index.html report/report.pdf "System capacity · 13 Dec 2026"
python3 -I scripts/inline.py report/index.html report/report-standalone.html
```

`report.cjs` exits non-zero on a page error, sideways scroll at 390 px, or an equation cut in print. Look at the screenshots and at a few PDF pages anyway. Publish the page as an artifact; share the PDF or the standalone HTML only where the user asks.

## 8. Hand-off

- A short, friendly team message: why you looked (the alerts), 3 to 5 hypotheses each with its number, and the data that would confirm or kill each one (what, which days, from where).
- For a second provider or path, repeat 3 to 7 with the same checklist and add it as its own section; the shared resources are where the paths interact.
