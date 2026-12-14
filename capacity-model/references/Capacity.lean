/-!
# Calls in, database connections needed

Units: `rate` requests per second, `hold` connection-milliseconds per request
(sum over the request's transactions), `conns` connections available.
A connection gives 1000 connection-milliseconds per second.
-/

/-- Work offered per second, in connection-milliseconds. -/
def offered (rate hold : Nat) : Nat := rate * hold
/-- Work the connections can do per second. -/
def capacity (conns : Nat) : Nat := conns * 1000
/-- More work arrives than the connections can do. -/
def Saturated (rate hold conns : Nat) : Prop := offered rate hold > capacity conns

/-- Unserved work after `t` seconds, at best (connections never idle). -/
def backlog (t rate hold conns : Nat) : Nat := t * offered rate hold - t * capacity conns

/-- 1. Saturated means the backlog is positive after any positive time and grows with time:
every acquire timeout, however long, is eventually exceeded. -/
theorem backlog_pos {t rate hold conns : Nat} (ht : 0 < t) (h : Saturated rate hold conns) :
    0 < backlog t rate hold conns := by
  unfold backlog
  have := Nat.mul_lt_mul_of_pos_left h ht
  omega

theorem backlog_grows {t rate hold conns : Nat} (h : Saturated rate hold conns) :
    backlog t rate hold conns < backlog (t + 1) rate hold conns := by
  simp only [backlog, Saturated] at *
  rw [Nat.succ_mul, Nat.succ_mul]
  have : t * capacity conns ≤ t * offered rate hold := Nat.mul_le_mul_left t (Nat.le_of_lt h)
  omega

/-- 2. Not saturated: at the same rate, fewer hold-milliseconds or more connections keep it so. -/
theorem stays_unsaturated {rate hold hold' conns conns' : Nat}
    (h : ¬ Saturated rate hold conns) (hh : hold' ≤ hold) (hc : conns ≤ conns') :
    ¬ Saturated rate hold' conns' := by
  simp only [Saturated, offered, capacity, Nat.not_lt] at *
  have h1 : rate * hold' ≤ rate * hold := Nat.mul_le_mul_left rate hh
  have h2 : conns * 1000 ≤ conns' * 1000 := Nat.mul_le_mul_right 1000 hc
  omega

/-- 3. Comparing two periods. With the same connections, a period that saturates
at a rate no higher than a period that did not must hold each connection longer. -/
theorem hold_grew {r1 h1 r2 h2 conns : Nat}
    (ok : ¬ Saturated r1 h1 conns) (bad : Saturated r2 h2 conns) (lower : r2 ≤ r1) :
    h1 < h2 := by
  simp only [Saturated, offered, capacity, Nat.not_lt] at *
  have : r2 * h1 ≤ r1 * h1 := Nat.mul_le_mul_right h1 lower
  exact Nat.lt_of_mul_lt_mul_left (a := r2) (by omega)

/-- ... and with the same hold time, it must have had fewer connections. -/
theorem conns_fell {r1 r2 hold n1 n2 : Nat}
    (ok : ¬ Saturated r1 hold n1) (bad : Saturated r2 hold n2) (lower : r2 ≤ r1) :
    n2 < n1 := by
  simp only [Saturated, offered, capacity, Nat.not_lt] at *
  have : r2 * hold ≤ r1 * hold := Nat.mul_le_mul_right hold lower
  have : n2 * 1000 < n1 * 1000 := by omega
  exact Nat.lt_of_mul_lt_mul_right this

/-- 4. Shared server pool: client connections opened together beyond the server pool wait. -/
def demand : List (Nat × Nat) → Nat
  | [] => 0
  | (pods, perPod) :: rest => pods * perPod + demand rest

theorem must_wait {ds : List (Nat × Nat)} {pool : Nat} (h : pool < demand ds) :
    0 < demand ds - pool := by omega

/-- 5. Retries. A client resends twice more on a 5xx or its read timeout. If a share
`f` per thousand of attempts fails, attempts per call, in millionths, are 10^6 + 1000 f + f². -/
def attemptsPerMillion (f : Nat) : Nat := 1000000 + 1000 * f + f * f

theorem retries_add_load {f : Nat} (hf : 0 < f) : 1000000 < attemptsPerMillion f := by
  unfold attemptsPerMillion; omega

theorem retries_at_most_triple {f : Nat} (hf : f ≤ 1000) : attemptsPerMillion f ≤ 3000000 := by
  unfold attemptsPerMillion
  have : f * f ≤ 1000 * 1000 := Nat.mul_le_mul hf hf
  omega

/-- Retries can saturate a route that first attempts alone would not:
example with 500 per thousand failing (half), 100 req/s, 15 ms hold, 2 connections. -/
example : ¬ Saturated 100 15 2 ∧ offered 100 15 * attemptsPerMillion 500 > capacity 2 * 1000000 := by
  unfold Saturated offered capacity attemptsPerMillion; decide

/-- 6. Any deadline is crossed. While saturated, the work queued ahead of a new request after
`t` seconds is at least `backlog`, and `conns` connections clear it at `conns` connection-ms per ms.
So for every deadline `D` (ms) there is a time after which the queue alone is longer than `D`:
a client read timeout, a pool acquire timeout, any of them. -/
theorem deadline_crossed {rate hold conns : Nat} (h : Saturated rate hold conns) (D : Nat) :
    ∃ t, D * conns < backlog t rate hold conns := by
  refine ⟨D * conns + 1, ?_⟩
  simp only [backlog, Saturated] at *
  have hg : (D * conns + 1) * capacity conns + (D * conns + 1)
      ≤ (D * conns + 1) * offered rate hold := by
    rw [← Nat.mul_succ]; exact Nat.mul_le_mul_left _ h
  omega

/-! ## A shared server pool -/

/-- A server-side pooler (PgBouncer, Supavisor) gives at most `server` real connections, however many client connections the pods
open: the usable connections are the smaller of the two. -/
def usable (clients server : Nat) : Nat := min clients server

/-- 7. Adding pods or per-pod pool size never lifts capacity past the server pool. -/
theorem clients_do_not_add_capacity (clients server : Nat) : usable clients server ≤ server :=
  Nat.min_le_right _ _

/-- Work offered by every consumer of the pool, in connection-ms per second. -/
def load : List (Nat × Nat) → Nat
  | [] => 0
  | (rate, hold) :: rest => rate * hold + load rest

/-- 8. One consumer can tip a shared pool: the others fit, the newcomer's work does not,
and then every consumer waits, including ones whose own traffic did not change. -/
theorem newcomer_tips {others : List (Nat × Nat)} {r h server : Nat}
    (_fit : load others ≤ capacity server) (over : capacity server < r * h + load others) :
    capacity server < load ((r, h) :: others) := by
  simp only [load]; omega

/-- 9. If a pool is saturated and one route's share of its work is small, the rest is large:
the route that alerts is not necessarily the one filling the pool. -/
theorem other_work_dominates {route other conns : Nat} (small : route ≤ capacity conns)
    (sat : capacity conns < route + other) : capacity conns - route < other := by
  omega

/-! ## Your instances

Replace with measured numbers (state source, sample and date in the docstring). `decide` checks them
exactly. Example: 53 requests/s alone saturate a 180-connection server pool only past 3,396 ms each. -/
example : Saturated 53 3397 180 ∧ ¬ Saturated 53 3396 180 := by
  unfold Saturated offered capacity; decide

#print axioms hold_grew
#print axioms deadline_crossed
#print axioms newcomer_tips
