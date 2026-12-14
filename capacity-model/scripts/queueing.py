"""Closed-form capacity formulas, one subcommand each. Stdlib only.

  python3 queueing.py usl 100:240 160:200 [N:X ...]   fit the Universal Scalability Law (2 points: sigma = 0)
  python3 queueing.py erlang c=3 a=2.1 [h=0.2]        P(wait) and mean wait in an M/M/c pool (a = lambda*h, erlangs)
  python3 queueing.py staff a=100 [beta=1.5]          square-root staffing: c = a + beta*sqrt(a)
  python3 queueing.py fill q=50000 in=400 out=250     seconds until a queue of q places fills
  python3 queueing.py retry f=0.3 [k=2]               attempts per request with k resends at failure share f
  python3 queueing.py shed rho=1.6                    share an admission limit must refuse at load rho
  python3 queueing.py sample s=0.2 [keep=0.1]         slow share of kept spans when traces keep all slow, `keep` of the rest
  python3 queueing.py check                           self-check
"""
import math, sys


def usl(points):
    """X(N) = lam*N / (1 + sigma(N-1) + kappa N(N-1)). Linear in N/X = a + b(N-1) + c N(N-1)."""
    if len(points) == 2:  # closed form, sigma = 0
        (n1, x1), (n2, x2) = points
        r = (x1 / x2) * (n2 / n1)
        kap = (r - 1) / (n2 * (n2 - 1) - r * n1 * (n1 - 1))
        lam, sig = x1 * (1 + kap * n1 * (n1 - 1)) / n1, 0.0
    else:  # least squares on the normal equations (3x3, Gaussian elimination)
        rows = [(1.0, n - 1.0, n * (n - 1.0), n / x) for n, x in points]
        A = [[sum(r[i] * r[j] for r in rows) for j in range(3)] + [sum(r[i] * r[3] for r in rows)] for i in range(3)]
        for i in range(3):
            p = max(range(i, 3), key=lambda k: abs(A[k][i])); A[i], A[p] = A[p], A[i]
            for k in range(3):
                if k != i:
                    f = A[k][i] / A[i][i]; A[k] = [a - f * b for a, b in zip(A[k], A[i])]
        a, b, c = (A[i][3] / A[i][i] for i in range(3))
        lam, sig, kap = 1 / a, b / a, c / a
    nstar = math.sqrt(max(0.0, 1 - sig) / kap) if kap > 0 else math.inf
    X = lambda n: lam * n / (1 + sig * (n - 1) + kap * n * (n - 1))
    return dict(lam=lam, sigma=sig, kappa=kap, nstar=nstar, xstar=X(nstar) if kap > 0 else math.inf)


def erlang_c(c, a):
    if a >= c: return 1.0
    b = 1.0  # Erlang B by its recurrence: stays in [0, 1], so large pools don't overflow
    for k in range(1, c + 1): b = a * b / (k + a * b)
    return c * b / (c - a * (1 - b))


def staff(a, beta=1.5): return a + beta * math.sqrt(a)
def fill(q, inflow, out): return q / (inflow - out) if inflow > out else math.inf
def retry(f, k=2): return sum(f ** i for i in range(k + 1))
def shed(rho): return max(0.0, 1 - 1 / rho)
def sample(s, keep=0.1): return s / (s + keep * (1 - s))


def check():
    lam, sig, kap = 2.0, 0.01, 2e-4
    pts = [(n, lam * n / (1 + sig * (n - 1) + kap * n * (n - 1))) for n in (10, 50, 100, 200)]
    f = usl(pts)
    assert abs(f["kappa"] - kap) < 1e-9 and abs(f["sigma"] - sig) < 1e-9, f
    two = usl([(n, lam * n / (1 + kap * n * (n - 1))) for n in (50, 150)])
    assert abs(two["nstar"] - math.sqrt(1 / kap)) < 1e-6, two
    assert abs(erlang_c(1, 0.5) - 0.5) < 1e-12  # M/M/1: P(wait) = rho
    assert erlang_c(3, 3) == 1.0 and erlang_c(10, 5) < erlang_c(10, 8)
    assert abs(erlang_c(2, 1) - 1 / 3) < 1e-12 and 0 < erlang_c(1000, 900) < 1  # M/M/2 at a=1; a large pool stays finite
    assert retry(1, 2) == 3 and retry(0) == 1 and shed(2) == 0.5 and shed(0.8) == 0
    assert abs(sample(1 / 11) - 0.5) < 1e-12  # 9.1% slow is half the kept spans at keep=0.1
    print("ok")


if __name__ == "__main__":
    cmd, args = (sys.argv[1:2] or ["check"])[0], sys.argv[2:]
    kv = {k: float(v) for k, v in (x.split("=") for x in args if "=" in x)}
    if cmd == "check": check()
    elif cmd == "usl":
        r = usl([tuple(map(float, x.split(":"))) for x in args])
        print(f"lam {r['lam']:.4g}/unit  sigma {r['sigma']:.3g}  kappa {r['kappa']:.3g}  N* {r['nstar']:.1f}  X* {r['xstar']:.1f}")
    elif cmd == "erlang":
        c, a = int(kv["c"]), kv["a"]; pw = erlang_c(c, a)
        out = f"rho {a / c:.3f}  P(wait) {pw:.3f}"
        if "h" in kv and a < c: out += f"  mean wait {pw * kv['h'] / (c - a):.3g} s"
        print(out)
    elif cmd == "staff": print(f"c = {staff(kv['a'], kv.get('beta', 1.5)):.1f}")
    elif cmd == "fill": t = fill(kv["q"], kv["in"], kv["out"]); print("never" if t == math.inf else f"{t:.0f} s ({t / 60:.1f} min)")
    elif cmd == "retry": print(f"{retry(kv['f'], int(kv.get('k', 2))):.3f} attempts per request")
    elif cmd == "shed": print(f"refuse {shed(kv['rho']):.1%}")
    elif cmd == "sample": print(f"slow share of kept spans {sample(kv['s'], kv.get('keep', 0.1)):.1%}")
    else: print(__doc__)
