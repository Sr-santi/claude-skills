---
name: system-thinking
description: Analyse a system as stocks, flows and feedback loops to find its bottleneck, its limits and the one change with the most leverage - elements, interactions, rules, outcome, inflows and outflows, the scarcest resource, reinforcing and balancing loops, converging or diverging regime, delays (inertia), where more effort or resources stop helping, side effects of a fix (does adding pods make it worse?), and the safety margin for spikes. Checks the reasoning with Lean (rules for every input), Rust/Stateright (rules about event order), and a stock-and-flow simulation, and draws it with D2. Use when asked for "system thinking", "systems analysis", "find the bottleneck", "leverage point", "feedback loops", "why does adding X not help", "is this converging", "where is the limit", or before proposing a fix to a system that misbehaves under load.
---

# System thinking

Goal: **one change, on the scarcest resource, that doesn't make anything else worse**, with the reasoning shown in a picture and checked. Keep it short: a table, two diagrams, one recommendation.

Every number states source, sample and date; every guess says it is one. Read-only on shared systems: simulate, don't load-test.

## 1. Map it (one table)

| Lens | Question | Write down |
|---|---|---|
| Elements | What are the parts? | Services, queues, pools, people, vendors |
| Interactions | Who sends what to whom? | Edges with what flows on them |
| Rules | What decides behaviour? | Limits, timeouts, retries, autoscaler triggers, admission |
| Outcome | What is the system for? | The one output to maximise or protect |
| Flows | What comes in, what goes out? | Inflow and outflow rates, per unit of time |
| Stocks | What accumulates? | Queues, backlogs, open connections, memory; dS/dt = in − out |
| Scarcest resource | What runs out first? | The resource with the highest utilisation at peak |

## 2. Dynamics

- **Loops.** Follow each cycle through the map. An even number of "−" links makes it **reinforcing** (R: grows on itself, e.g. waits → retries → load); odd makes it **balancing** (B: pulls toward a target, e.g. queue → autoscaler → workers).
- **Equilibrium.** Where do the balancing loops push the stocks? Is it the equilibrium you want?
- **Regime.** Inflow < outflow at the scarcest resource → **converging**; inflow > outflow → **diverging** (the stock grows until something breaks); a balancing loop with a long delay → **oscillating** (overshoot, flapping).
- **Inertia.** List the delays: latency, autoscaler reaction, cache warm-up, deploys, human response. A delay longer than the change it reacts to makes a balancing loop overshoot.

## 3. Limits and bottleneck

- **Bottleneck:** the stage with the lowest capacity sets the output. Name it and focus only on it.
- **Limit:** under current conditions, the point where adding effort or resources stops raising output (the bottleneck moved) or lowers it (contention past the best concurrency). Find it with a sweep, not by intuition.

## 4. Leverage and side effects

- **Leverage point:** the single change with the most benefit, usually on the bottleneck or on a loop's rule (cut work per unit, bound a wait, cap retries, shorten a delay). Rank: rules and limits > delays > buffers > adding resources.
- **Surroundings:** cost, people, vendors, business rules, migrations, what the change needs to ship.
- **Does it make it worse?** Trace the change through every loop. Classic: adding pods adds clients to a shared database, so more pods means more contention and less output (a balancing fix feeding a reinforcing loop). Say which loop a change strengthens.

## 5. Safety factor

Size the bottleneck for the peak, not the mean: capacity ≥ peak × (1 + margin). State the margin, the peak it covers (with its date), and what happens above it (refuse fast, queue with a cap, degrade).

## 6. Check the reasoning

| Tool | Answers | File |
|---|---|---|
| Lean | Is this rule true for every input? (stock grows when in > out; adding to a non-bottleneck changes nothing; retries add load; margin covers a spike) | `references/System.lean`: copy, add measured `example`s, `lean System.lean` |
| Rust + Stateright | Can any order of events break a rule? (switches, thresholds, "processed once", "nothing refused") | `references/stateright/`: `cargo run --release` |
| Simulation | What do the loops do over time with these numbers? (regime, overshoot, the limit) | `scripts/stockflow.py` |

```sh
python3 -I scripts/stockflow.py demo                # regime, equilibrium, bottleneck, limit, safety factor
python3 -I scripts/stockflow.py sweep               # output vs workers: where more stops helping, where it hurts
python3 -I scripts/stockflow.py run lag=600 spike=0 # change one rule, watch the stock
python3 -I scripts/stockflow.py check
```

Copy `stockflow.py` and edit `P` and `flows()` for your system; state each parameter's source. For queueing detail (Erlang C, USL fit, report template), use the `capacity-model` skill.

## 7. Show it

With the `d2-diagrams` skill: a causal-loop diagram (start from `references/loops.d2`: "+"/"−" on edges, R/B loop names, "delay" dashed) and the stock-and-flow before vs after the change. Plot the stock over time and output vs resources (the limit curve) when the numbers matter.

## Output

One page (or reply): the map table, the loops with their regime, the bottleneck, the limit, **one recommended change** with its side effects and the margin it leaves, what was checked (Lean / Stateright / simulation) and what is still a guess.
