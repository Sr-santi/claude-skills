// Low-scale capacity simulation of one HTTP route on N pods, each with its own postgres.js pool.
// Usage: node pool_sim.mjs pods=4 conns=2 holdMs=100 rate=56 txPerReq=1 acquireMs=1000 seconds=20   (SIM_PG=postgres://... to override)
// Each transaction races an acquire timer (like an app-level pool acquire timeout);
// a transaction admitted after its deadline does no work and returns its connection.
import postgres from "postgres";
const a = Object.fromEntries(process.argv.slice(2).map((x) => x.split("=")).map(([k, v]) => [k, Number(v)]));
const { pods = 2, conns = 2, rate = 20, holdMs = 50, txPerReq = 1, acquireMs = 1000, seconds = 20 } = a;
const url = process.env.SIM_PG ?? "postgres://postgres:sim@127.0.0.1:55432/postgres";
const pools = Array.from({ length: pods }, () => postgres(url, { max: conns, idle_timeout: 0, onnotice: () => {} }));
await Promise.all(pools.map((sql) => Promise.all(Array.from({ length: conns }, () => sql`select 1`))));
class AcquireTimeout extends Error {}
async function tx(sql) {
  let admitted = false, expired = false, timer;
  const t = sql.begin(async (q) => { if (expired) return; admitted = true; clearTimeout(timer); await q`select pg_sleep(${holdMs / 1000})`; });
  const deadline = new Promise((_, rej) => { timer = setTimeout(() => { if (admitted) return; expired = true; rej(new AcquireTimeout()); }, acquireMs); });
  try { await Promise.race([t, deadline]); } finally { clearTimeout(timer); }
}
const lat = [], res = { ok: 0, timeout: 0, other: 0 };
let rr = 0, inflight = 0, peak = 0;
async function request() {
  const sql = pools[rr++ % pods], t0 = performance.now(); inflight++; peak = Math.max(peak, inflight);
  try { for (let i = 0; i < txPerReq; i++) await tx(sql); res.ok++; }
  catch (e) { e instanceof AcquireTimeout ? res.timeout++ : res.other++; }
  finally { inflight--; lat.push(performance.now() - t0); }
}
const jobs = [], end = performance.now() + seconds * 1000;
while (performance.now() < end) { jobs.push(request()); await new Promise((r) => setTimeout(r, -Math.log(1 - Math.random()) * 1000 / rate)); }
await Promise.all(jobs); await Promise.all(pools.map((s) => s.end({ timeout: 5 })));
lat.sort((x, y) => x - y); const q = (p) => Math.round(lat[Math.min(lat.length - 1, Math.floor(p * lat.length))]);
const n = lat.length, rho = (rate / pods) * txPerReq * holdMs / 1000 / conns;
console.log(JSON.stringify({ pods, conns, rate, holdMs, txPerReq, acquireMs, n, rho: +rho.toFixed(3), timeoutsPer1k: +(1000 * res.timeout / n).toFixed(1), other: res.other, p50: q(0.5), p95: q(0.95), p99: q(0.99), peakInflight: peak }));
