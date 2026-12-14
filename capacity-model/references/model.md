# The model: eight equations and the path checklist

Each equation goes in the report as a `data-tex` card with a symbol table (symbol, meaning, unit) and one "Read:" line in the reader's terms. `scripts/queueing.py` computes 4 to 8.

| # | What it says | LaTeX (paste into `data-tex`) |
|---|---|---|
| 1 | How full a pool is. Holds at every level separately: per-pod pool, server-side pooler, database. | `\rho \;=\; \frac{\sum_i \lambda_i\, h_i}{c}` |
| 2 | Traffic into statements. Per-event counts `n_k` often grow with call length or turns. | `\lambda_{q} \;=\; \lambda_{\text{call}}\Big(q_J + \sum_k n_k\, q_k\Big),\qquad L = \lambda_{\text{call}}\,\bar T` |
| 3 | Past ρ = 1 a queue integrates the excess: every deadline is crossed eventually. | `\frac{dQ}{dt} = \lambda - \mu \quad\Rightarrow\quad W(t) = \frac{Q(t)}{\mu} = (\rho - 1)\,t \;\;\;(\rho > 1)` |
| 4 | Retries multiply load exactly when it fails (k = 2 resends: at most 3×). | `\lambda_{\text{eff}} = \lambda\,(1 + f + f^2) \;\le\; 3\lambda` |
| 5 | Erlang C: waits jump near full, earlier for small pools. | `W_q = \frac{C(c,a)}{c\mu - \lambda},\qquad C(c,a)=\frac{\frac{a^c}{c!}\frac{c}{c-a}}{\sum_{k=0}^{c-1}\frac{a^k}{k!}+\frac{a^c}{c!}\frac{c}{c-a}}` |
| 6 | USL: past N* more concurrency finishes less. Two points fix κ only with σ = 0; say so. | `\begin{gathered}X(N) = \frac{\lambda N}{1 + \sigma(N-1) + \kappa N(N-1)}\\[6pt] N^{*} = \sqrt{\frac{1-\sigma}{\kappa}}\end{gathered}` |
| 7 | Admission control: bound the wait, refuse the share above capacity. | `W \le W_{\max},\qquad r = \max\!\Big(0,\; 1 - \frac{1}{\rho}\Big)` |
| 8 | Square-root staffing: spare capacity grows as √load, so resources vs traffic is linear at worst; cutting work per unit `w` is the only lever on the slope. | `\begin{gathered}c = a + \beta\sqrt{a},\qquad \frac{c-a}{a} = \frac{\beta}{\sqrt a}\\[6pt] R(m) = w a_0 m + \beta\sqrt{w a_0 m}\end{gathered}` |

Long equations use `\begin{gathered} … \\[6pt] … \end{gathered}` so they never overflow the card or the PDF.

## Things that break the model's inputs

- **Sampled traces.** With "keep all errors and slow, p of the rest", once the slow share passes p/(1+p) most kept spans are slow, so percentiles and counts from spans are biased (`queueing.py sample`). Use log counts (every line kept) for rates; use spans only for shapes and day-to-day comparison. A day replay calibrated on sampled rates had to be withdrawn.
- **Throughput limited by something else.** A worker's jobs/s on a day the database was out of CPU measures the database, not the worker. Record what saturated.
- **Inert config.** A value in a manifest the service never reads (an env var for a different runtime, a ConfigMap for a cloud-hosted agent) is not a limit. Confirm the code reads it.

## Path checklist

Fill one row per event type, per provider or entry path. A webhook-provider path and a hosted-agent path in the same system can differ on almost every column.

| Column | Question |
|---|---|
| Event | Name, and when it fires (start, per turn, per tool call, end, delayed re-check) |
| Per unit | How many per call: fixed, or growing with turns / minutes |
| Entry | Which service and route receives it; who sends it |
| Inline or queued | Is the work done inside the request, or queued? On queue failure, is there an inline fallback? |
| Pool | Which connection pool / DB login / queue / worker concurrency it uses, and what else shares it |
| Statements | Queries per event: measured (bench, test that counts them) or estimated from code (say which) |
| Slow parts | Anything awaited inside the slot that is not the database (LLM calls, uploads) |
| Deadline | Sender timeout; our acquire timeout; does work continue after the sender gave up? |
| Retries | Attempts, backoff, which status codes; our 503/429 behaviour that triggers them |
| Scaling | Fixed replicas, HPA, KEDA trigger; the cap; whether more replicas add capacity or only clients |
| Admission | Any limit on how many are accepted; what happens above it |
| Owner of capacity | Our cluster, or a vendor (plan limits, agent workers per node): where the real value lives |

Then sum per shared resource with equation 1, worst case first (every pod at its cap, every pool full): the budget table.
