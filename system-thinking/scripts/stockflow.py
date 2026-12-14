"""A stock-and-flow model of a service: one queue (stock), workers that scale with a delay, a shared
resource whose throughput falls past its best concurrency (USL), and retries when waits exceed a
timeout. Copy it and change P and flows() to your system; the analysis functions stay.

  python3 -I stockflow.py demo              regime, equilibrium, bottleneck, limit, safety factor
  python3 -I stockflow.py sweep             capacity vs workers: where adding more stops helping or hurts
  python3 -I stockflow.py run base=300      one run with overrides; prints the queue every 5 min
  python3 -I stockflow.py check             self-check
Units: requests/s, seconds, counts.
"""
import math, sys

P = dict(base=80, spike=220, spike_at=600, spike_len=300,  # demand: base + a spike window
         per_worker=10, conns=2,                             # one worker's own rate; shared-resource slots it holds
         lam=8.0, kappa=2e-4,                                # shared resource: X(c) = lam c / (1 + kappa c (c-1))
         timeout=30, retry=0.5,                              # clients resend `retry` of demand once waits pass timeout
         util=0.7, target=20, lag=120, n_min=2, n_max=40,    # autoscaler: arrivals at `util` per worker + 1 per `target` queued, seen `lag` s late
         T=3600, dt=1.0)


def shared(c, p): return p["lam"] * c / (1 + p["kappa"] * c * (c - 1))
def capacity(n, p):
    """Output rate with n workers, and which resource limits it (the bottleneck)."""
    own, sh = p["per_worker"] * n, shared(p["conns"] * n, p)
    return (own, "workers") if own <= sh else (sh, "shared resource")


def flows(t, Q, N, past, p):
    """Inflow, outflow and worker change at time t. Edit this to model another system."""
    demand = p["base"] + (p["spike"] if p["spike_at"] <= t < p["spike_at"] + p["spike_len"] else 0)
    cap, _ = capacity(N, p)
    out = min(cap, Q / p["dt"] + demand)
    wait = Q / cap if cap else math.inf                       # Little's law
    inflow = demand * (1 + p["retry"] * (wait > p["timeout"]))  # reinforcing loop: waits -> retries -> load
    past_Q, past_in = past
    want = min(p["n_max"], max(p["n_min"], math.ceil(past_in / (p["per_worker"] * p["util"]) + past_Q / p["target"])))
    dN = (want - N) / p["lag"]                                # balancing loop, with inertia
    return inflow, out, dN


def run(p):
    Q, N, inflow, hist, rows = 0.0, float(p["n_min"]), 0.0, [], []
    steps, lagn = int(p["T"] / p["dt"]), int(p["lag"] / p["dt"])
    for i in range(steps):
        t = i * p["dt"]; hist.append((Q, inflow))
        inflow, out, dN = flows(t, Q, N, hist[max(0, i - lagn)], p)
        Q = max(0.0, Q + (inflow - out) * p["dt"]); N += dN * p["dt"]
        rows.append((t, Q, N, inflow, out))
    return rows


def regime(rows, tail=0.25):
    """converging / diverging / oscillating, from the last `tail` of the run."""
    part = rows[int(len(rows) * (1 - tail)):]
    xs, ns = [r[1] for r in part], [r[2] for r in part]
    if xs[-1] > xs[0] + 1 and xs[-1] >= max(xs) - 1e-6: return "diverging", xs[-1]
    if max(ns) - min(ns) > 0.2 * (sum(ns) / len(ns)): return "oscillating", sum(xs) / len(xs)  # delayed balancing loop: overshoot or hunting
    return "converging", xs[-1]


def sweep(p):
    """Capacity per worker count: the limit (bottleneck moves) and the point past which more hurts.
    limit and best are None when the search ends first: output still rises at `top` workers."""
    top = int(p.get("top", 80))
    caps = [(n, *capacity(n, p)) for n in range(1, top + 1)]  # (workers, rate, bottleneck)
    limit = next((n for n, _, who in caps if who != "workers"), None)
    best = max(caps, key=lambda c: c[1])[0]
    return caps, limit, (None if best == top else best)


def demo(p):
    rows = run(p); reg, eq = regime(rows)
    peak = p["base"] + p["spike"]; cap, who = capacity(p["n_max"], p)
    caps, limit, best = sweep(p)
    print(f"regime {reg}, queue at the end {eq:.0f} (equilibrium if converging)")
    print(f"bottleneck at n_max={p['n_max']}: {who}, capacity {cap:.0f}/s")
    if limit is None: print(f"limit: none up to {len(caps)} workers, workers still limit output (raise top=)")
    else: print(f"limit: past {limit} workers the {caps[limit - 1][2]} limits output")
    if best is None: print(f"best: not found, output still rises at {len(caps)} workers (raise top=)")
    else: print(f"best: {best} workers ({caps[best - 1][1]:.0f}/s); more than that lowers it")
    print(f"safety factor at the spike: capacity / peak demand = {cap / peak:.2f} (margin {cap / peak - 1:+.0%})")
    print(f"inertia: autoscaler lag {p['lag']} s; queue max {max(r[1] for r in rows):.0f}, workers max {max(r[2] for r in rows):.1f}")


def check():
    p = dict(P)
    assert regime(run({**p, "spike": 0, "lag": 10}))[0] == "converging"
    assert regime(run({**p, "spike": 0, "lag": 600}))[0] == "oscillating"        # 10 min lag: workers overshoot
    assert regime(run({**p, "base": 400, "spike": 0}))[0] == "diverging"         # demand above the best capacity
    caps, limit, best = sweep(p)
    assert caps[limit - 1][2] == "shared resource" and best > limit and float(caps[-1][1]) < float(caps[best - 1][1])  # more workers can hurt
    assert abs(best * p["conns"] - math.sqrt(1 / p["kappa"])) < p["conns"]          # best concurrency = USL N*
    assert sweep({**p, "kappa": 1e-6})[1:] == (None, None)                          # no limit inside the search: say so
    print("ok")


if __name__ == "__main__":
    cmd = (sys.argv[1:2] or ["demo"])[0]
    p = {**P, **{k: float(v) for k, v in (x.split("=") for x in sys.argv[2:])}}
    if cmd == "check": check()
    elif cmd == "sweep":
        caps, limit, best = sweep(p)
        for n, c, who in caps[::5]: print(f"{n:3d} workers  {c:6.0f}/s  limited by {who}")
        print(f"limit {limit}, best {best}")
    elif cmd == "run":
        for t, Q, N, i, o in run(p)[::300]: print(f"t {t:5.0f}s  queue {Q:8.0f}  workers {N:5.1f}  in {i:5.0f}/s  out {o:5.0f}/s")
    else: demo(p)
