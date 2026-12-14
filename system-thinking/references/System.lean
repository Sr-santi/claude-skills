/-!
# System rules that hold for every input

Natural numbers, so `omega` and `decide` close the proofs and measured numbers check exactly.
Units: rates in items per second, capacities in items per second, stocks in items.
Run: `lean System.lean`. Add your instances as `example … := by decide`.
-/

/-! ## Stock dynamics -/

/-- One step of a stock: what comes in minus what goes out (never below zero). -/
def step (stock inflow outflow : Nat) : Nat := stock + inflow - outflow

/-- 1. Inflow above outflow: the stock grows every step (diverging regime). -/
theorem stock_grows {s i o : Nat} (h : o < i) : s < step s i o := by
  unfold step; omega

/-- 2. Outflow at least inflow: the stock never grows (converging, or at equilibrium when equal). -/
theorem stock_bounded {s i o : Nat} (h : i ≤ o) : step s i o ≤ s := by
  unfold step; omega

/-! ## Bottleneck: a chain of stages runs at the rate of its slowest stage -/

def throughput : List Nat → Nat
  | [] => 0
  | [c] => c
  | c :: rest => min c (throughput rest)

/-- 3. Adding capacity to a stage that is not the bottleneck does not change the output. -/
theorem non_bottleneck {a b a' : Nat} (hb : b ≤ a) (ha : a ≤ a') :
    throughput [a', b] = throughput [a, b] := by
  simp only [throughput]; omega

/-- 4. Raising the bottleneck raises the output, up to the next stage's capacity. -/
theorem raise_bottleneck {a b b' : Nat} (hb : b < a) (h : b < b') :
    throughput [a, b] < throughput [a, b'] := by
  simp only [throughput]; omega

/-! ## Reinforcing loop: retries -/

/-- Load with `k` rounds of resends at a failure share of `f` per thousand, in thousandths. -/
def withRetries (load f : Nat) : Nat → Nat
  | 0 => load * 1000
  | k + 1 => load * 1000 + f * withRetries load f k / 1000

/-- 5. Any failure share above zero adds load: the loop feeds itself exactly when the system fails. -/
theorem retries_add {load f k : Nat} (hl : 0 < load) (hf : 0 < f) :
    load * 1000 < withRetries load f (k + 1) := by
  have h0 : ∀ j, load * 1000 ≤ withRetries load f j := by
    intro j; cases j <;> simp only [withRetries] <;> omega
  have hk := h0 k
  have hm : withRetries load f k ≤ f * withRetries load f k := Nat.le_mul_of_pos_left _ hf
  simp only [withRetries]
  omega

/-! ## Safety factor -/

/-- Capacity sized at `peak` times `(100 + margin)` percent. -/
def sized (peak margin : Nat) : Nat := peak * (100 + margin) / 100

/-- 6. A spike up to the margin does not saturate: demand ≤ sized capacity. -/
theorem margin_covers {peak margin spike : Nat} (h : spike * 100 ≤ peak * (100 + margin)) :
    spike ≤ sized peak margin := by
  unfold sized; omega

/-! ## Instances (state source, sample and date in the docstring) -/

/-- Example: 40 pods × 10/s behind a database that does 283/s: more pods leave output at 283. -/
example : throughput [400, 283] = throughput [600, 283] := by decide

/-- Example: 30% margin over a 220/s peak covers a 285/s spike. -/
example : 285 ≤ sized 220 30 := by decide

#print axioms non_bottleneck
#print axioms retries_add
