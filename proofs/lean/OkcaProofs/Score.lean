import OkcaProofs.LemmaABox

/-!
# The published score: its range and its anchors

`score` is `contrast()` in `src/index.ts` (default observer), from two sRGB
colours with channels in [0, 1], before rounding to one decimal. It follows
production step by step: the clamped Oklab L, the lighter colour's penalty
along `OPP_THETA_L`, background induction, the darker colour's lift along
`OPP_THETA_D`, the polarity power, the flare ceiling, and the final clamp to
[1, 21]. As in the rest of `proofs/lean`, constants are exact fractions and the
two angles' cosines and sines are the doubles production computes.

Proved here:

* `score_range`: every score lies in [1, 21].
* `white_black`, `black_white`: white and black score in [20.86, 20.9], both
  ways round, so both publish as 20.9.
* `white_grey`, `grey_white`: white and `#767676` score in [3.855, 3.9], both
  ways round, so both publish as 3.9.
* `score_swap`: swapping foreground and background leaves the score unchanged
  when both colours' L is at least `IND_REF_L`.
* `score_polarity`: light on dark never scores above the same pair swapped.

The anchors rest on three facts about the colours: black's Oklab values are
exactly 0; white's L lies within 10⁻⁸ of 1 and its a and b within 10⁻⁷ of 0;
and a grey's Oklab values are white's scaled by ∛lin(x).
-/

namespace Okca.Score

open Okca.LemmaB Okca.LemmaA

/-! ## The model -/

/-- `Math.cos` and `Math.sin` of `OPP_THETA_D` = 267° in production, exactly. -/
def cosD : ℚ := -3771203088540841 / 72057594037927936
def sinD : ℚ := -8994855201203741 / 9007199254740992

/-- `opponentWeight`: (C + a·cos θ + b·sin θ) / 2. -/
noncomputable def wt (a b c s : ℝ) : ℝ := (Real.sqrt (a ^ 2 + b ^ 2) + a * c + b * s) / 2

/-- Step 3: the lighter colour's proxy (L^exp)^3, exp = 1 + CHROMA_K · w / C_THRESH. -/
noncomputable def lighterY (L a b : ℝ) : ℝ :=
  (L ^ (1 + 11 / 50 * wt a b cosθ sinθ / (3 / 20))) ^ 3

/-- Step 4's background induction s = min(1, (IND_Z + L_bg^1.5) / (IND_Z + IND_REF_L^1.5)). -/
noncomputable def induction (bL : ℝ) : ℝ :=
  min 1 ((37 / 25 + bL ^ ((3 : ℝ) / 2)) /
    (37 / 25 + (5658363271 / 10000000000 : ℝ) ^ ((3 : ℝ) / 2)))

/-- Step 4: the darker colour's proxy L^(3s / eD), eD = 1 + OPP_K_D · w / C_THRESH. -/
noncomputable def darkerY (L a b s : ℝ) : ℝ :=
  L ^ (3 * s / (1 + 13 / 200 * wt a b cosD sinD / (3 / 20)))

/-- Step 5: CAP · (r_raw / 21)^POL_K. -/
noncomputable def ratio (lY dY : ℝ) : ℝ :=
  209 / 10 * ((lY + 1 / 20) / (dY + 1 / 20) / 21) ^ ((11 : ℝ) / 10)

/-- Step 6: the flare ceiling, CAP · (flare ratio / ((1 + FLARE) / FLARE))^FLARE_K. -/
noncomputable def ceiling (lL dL : ℝ) : ℝ :=
  209 / 10 * ((lL ^ 3 + 1 / 10) / (dL ^ 3 + 1 / 10) / ((1 + 1 / 10) / (1 / 10))) ^ ((3 : ℝ) / 2)

/-- `contrast()` after parsing, from the foreground's and background's clamped
Oklab L and their a, b. The background is the lighter colour when tL ≤ bL. -/
noncomputable def core (tL ta tb bL ba bb : ℝ) : ℝ :=
  if |tL - bL| < 1 / 1000000 then 1
  else if tL ≤ bL then
    max 1 (min 21 (min (ratio (lighterY bL ba bb) (darkerY tL ta tb (induction bL)))
      (ceiling bL tL)))
  else
    max 1 (min 21 (min (ratio (lighterY tL ta tb) (darkerY bL ba bb (induction bL)))
      (ceiling tL bL)))

/-- OKCA of foreground (fr, fg, fb) on background (br, bg, bb), before rounding. -/
noncomputable def score (fr fg fb br bg bb : ℝ) : ℝ :=
  core (okL fr fg fb) (oa fr fg fb) (ob fr fg fb) (okL br bg bb) (oa br bg bb) (ob br bg bb)

/-! ## Range -/

theorem score_range (fr fg fb br bg bb : ℝ) :
    1 ≤ score fr fg fb br bg bb ∧ score fr fg fb br bg bb ≤ 21 := by
  unfold score core
  split_ifs
  · norm_num
  all_goals exact ⟨le_max_left _ _, max_le (by norm_num) (min_le_left _ _)⟩

/-! ## Exact checks on rationals, moved to ℝ -/

theorem cast_le {x y : ℚ} (h : x ≤ y) : (x : ℝ) ≤ (y : ℝ) := (Rat.cast_le (K := ℝ)).mpr h

/-! ## The anchor colours -/

theorem cbrt_one : cbrt 1 = 1 := by simp [cbrt]

theorem cbrt_nonneg {x : ℝ} (hx : 0 ≤ x) : 0 ≤ cbrt x := Real.rpow_nonneg hx _

theorem cbrt_mul {x y : ℝ} (hx : 0 ≤ x) (hy : 0 ≤ y) : cbrt (x * y) = cbrt x * cbrt y :=
  Real.mul_rpow hx hy

theorem lin_one : lin 1 = 1 := by
  unfold lin; rw [ite_eq_right (by norm_num)]; norm_num

theorem lin_zero : lin 0 = 0 := by
  unfold lin; rw [ite_eq_left (by norm_num)]; norm_num

/-- M1's second row sums to 0.9999999999; the other two sum to 1. -/
theorem cbrt_m_bounds :
    (99999999996 / 100000000000 : ℝ) ≤ cbrt (9999999999 / 10000000000) ∧
      cbrt (9999999999 / 10000000000 : ℝ) ≤ 1 :=
  ⟨le_rpow_of_pow (p := 1) (q := 3) (by norm_num) (by norm_num) (by norm_num)
      (Or.inr (by norm_num)),
    rpow_le_of_pow (p := 1) (q := 3) (by norm_num) (by norm_num) (by norm_num) (by norm_num)
      (by norm_num)⟩

/-- On a grey (x, x, x) the three LMS cube roots are ∛lin(x) times white's. -/
theorem grey_lms (x : ℝ) (hx : 0 ≤ x) :
    cbrt (lv x x x) = cbrt (lin x) ∧
      cbrt (mv x x x) = cbrt (lin x) * cbrt (9999999999 / 10000000000) ∧
      cbrt (sv x x x) = cbrt (lin x) := by
  have hy := lin_nonneg hx
  have hl : lv x x x = lin x := by simp only [lv]; ring
  have hm : mv x x x = lin x * (9999999999 / 10000000000) := by simp only [mv]; ring
  have hs : sv x x x = lin x := by simp only [sv]; ring
  exact ⟨by rw [hl], by rw [hm, cbrt_mul hy (by norm_num)], by rw [hs]⟩

theorem okL_grey (x : ℝ) (hx : 0 ≤ x) : okL x x x =
    cbrt (lin x) * max 0 (2104542553 / 10000000000 +
      158723557 / 200000000 * cbrt (9999999999 / 10000000000) - 10180117 / 2500000000) := by
  obtain ⟨hl, hm, hs⟩ := grey_lms x hx
  rw [okL_eq, hl, hm, hs, mul_max_of_nonneg _ _ (cbrt_nonneg (lin_nonneg hx)), mul_zero]
  congr 1; ring

theorem oa_grey (x : ℝ) (hx : 0 ≤ x) : oa x x x =
    cbrt (lin x) * (19779984951 / 10000000000 -
      2428592205 / 1000000000 * cbrt (9999999999 / 10000000000) + 4505937099 / 10000000000) := by
  obtain ⟨hl, hm, hs⟩ := grey_lms x hx
  simp only [oa]; rw [hl, hm, hs]; ring

theorem ob_grey (x : ℝ) (hx : 0 ≤ x) : ob x x x =
    cbrt (lin x) * (259040371 / 10000000000 +
      7827717662 / 10000000000 * cbrt (9999999999 / 10000000000) - 808675766 / 1000000000) := by
  obtain ⟨hl, hm, hs⟩ := grey_lms x hx
  simp only [ob]; rw [hl, hm, hs]; ring

/-- White's Oklab: L within 10⁻⁸ of 1, a and b within 10⁻⁷ of 0. -/
theorem white_lab :
    99999999 / 100000000 ≤ okL 1 1 1 ∧ okL 1 1 1 ≤ 1 ∧
      |oa 1 1 1| ≤ 1 / 10000000 ∧ |ob 1 1 1| ≤ 1 / 10000000 := by
  obtain ⟨h0, h1⟩ := cbrt_m_bounds
  rw [okL_grey 1 (by norm_num), oa_grey 1 (by norm_num), ob_grey 1 (by norm_num), lin_one,
    cbrt_one]
  simp only [one_mul]
  refine ⟨le_max_of_le_right (by linarith), max_le (by norm_num) (by linarith),
    abs_le.mpr ⟨by linarith, by linarith⟩, abs_le.mpr ⟨by linarith, by linarith⟩⟩

theorem black_lab : okL 0 0 0 = 0 ∧ oa 0 0 0 = 0 ∧ ob 0 0 0 = 0 := by
  have hc : cbrt (lin 0) = 0 := by rw [lin_zero]; exact Real.zero_rpow (by norm_num)
  rw [okL_grey 0 le_rfl, oa_grey 0 le_rfl, ob_grey 0 le_rfl, hc]
  simp

/-- ∛lin(118/255), the scale from white to `#767676`. -/
theorem grey_scale :
    (56582 / 100000 : ℝ) ≤ cbrt (lin (118 / 255)) ∧ cbrt (lin (118 / 255)) ≤ 56586 / 100000 := by
  have hlin : lin (118 / 255) = ((118 / 255 + 11 / 200) / (211 / 200)) ^ ((12 : ℝ) / 5) := by
    unfold lin; rw [ite_eq_right (by norm_num)]
  have hy0 : (18116 / 100000 : ℝ) ≤ lin (118 / 255) := by
    rw [hlin]
    exact le_rpow_of_pow (p := 12) (q := 5) (by norm_num) (by norm_num) (by norm_num)
      (Or.inr (by norm_num))
  have hy1 : lin (118 / 255) ≤ 18118 / 100000 := by
    rw [hlin]
    exact rpow_le_of_pow (p := 12) (q := 5) (by norm_num) (by norm_num) (by norm_num)
      (by norm_num) (by norm_num)
  have hy : (0 : ℝ) ≤ lin (118 / 255) := lin_nonneg (by norm_num)
  have hc0 : (56582 / 100000 : ℝ) ^ 3 ≤ 18116 / 100000 := by norm_num
  have hc1 : (18118 / 100000 : ℝ) ≤ (56586 / 100000) ^ 3 := by norm_num
  refine ⟨le_rpow_of_pow (p := 1) (q := 3) (by norm_num) hy (by norm_num)
      (Or.inr (by rw [pow_one]; linarith)),
    rpow_le_of_pow (p := 1) (q := 3) (by norm_num) hy (by norm_num) (by norm_num)
      (by rw [pow_one]; linarith)⟩

/-- `#767676`'s Oklab: L in [0.5658, 0.5659], a and b within 10⁻⁷ of 0. -/
theorem grey_lab :
    5658 / 10000 ≤ okL (118 / 255) (118 / 255) (118 / 255) ∧
      okL (118 / 255) (118 / 255) (118 / 255) ≤ 5659 / 10000 ∧
      |oa (118 / 255) (118 / 255) (118 / 255)| ≤ 1 / 10000000 ∧
      |ob (118 / 255) (118 / 255) (118 / 255)| ≤ 1 / 10000000 := by
  obtain ⟨g0, g1⟩ := grey_scale
  obtain ⟨w0, w1, wa, wb⟩ := white_lab
  have hx : (0 : ℝ) ≤ 118 / 255 := by norm_num
  have hw : okL 1 1 1 = max 0 (2104542553 / 10000000000 +
      158723557 / 200000000 * cbrt (9999999999 / 10000000000) - 10180117 / 2500000000) := by
    rw [okL_grey 1 (by norm_num), lin_one, cbrt_one, one_mul]
  have ha : oa 1 1 1 = 19779984951 / 10000000000 -
      2428592205 / 1000000000 * cbrt (9999999999 / 10000000000) + 4505937099 / 10000000000 := by
    rw [oa_grey 1 (by norm_num), lin_one, cbrt_one, one_mul]
  have hb : ob 1 1 1 = 259040371 / 10000000000 +
      7827717662 / 10000000000 * cbrt (9999999999 / 10000000000) - 808675766 / 1000000000 := by
    rw [ob_grey 1 (by norm_num), lin_one, cbrt_one, one_mul]
  rw [okL_grey _ hx, oa_grey _ hx, ob_grey _ hx, ← hw, ← ha, ← hb]
  set g := cbrt (lin (118 / 255))
  have hg : 0 ≤ g := by linarith
  refine ⟨by nlinarith, by nlinarith, ?_, ?_⟩
  · rw [abs_mul, abs_of_nonneg hg]; nlinarith [abs_nonneg (oa 1 1 1)]
  · rw [abs_mul, abs_of_nonneg hg]; nlinarith [abs_nonneg (ob 1 1 1)]

/-! ## Bounds on each step -/

theorem wt_small {a b c s ε : ℝ} (ha : |a| ≤ ε) (hb : |b| ≤ ε) (hc : |c| ≤ 1) (hs : |s| ≤ 1) :
    |wt a b c s| ≤ 2 * ε := by
  have hsq : Real.sqrt (a ^ 2 + b ^ 2) ≤ |a| + |b| := by
    calc Real.sqrt (a ^ 2 + b ^ 2) ≤ Real.sqrt ((|a| + |b|) ^ 2) :=
          Real.sqrt_le_sqrt (by nlinarith [sq_abs a, sq_abs b, abs_nonneg a, abs_nonneg b])
      _ = |a| + |b| := Real.sqrt_sq (by positivity)
  have h0 := Real.sqrt_nonneg (a ^ 2 + b ^ 2)
  have hac : |a * c| ≤ ε := by rw [abs_mul]; nlinarith [abs_nonneg a, abs_nonneg c]
  have hbs : |b * s| ≤ ε := by rw [abs_mul]; nlinarith [abs_nonneg b, abs_nonneg s]
  obtain ⟨hac1, hac2⟩ := abs_le.mp hac
  obtain ⟨hbs1, hbs2⟩ := abs_le.mp hbs
  rw [abs_le]
  unfold wt
  constructor <;> linarith [abs_nonneg a]

theorem cos_sin_le_one :
    |((cosθ : ℚ) : ℝ)| ≤ 1 ∧ |((sinθ : ℚ) : ℝ)| ≤ 1 ∧
      |((cosD : ℚ) : ℝ)| ≤ 1 ∧ |((sinD : ℚ) : ℝ)| ≤ 1 := by
  simp only [cosθ, sinθ, cosD, sinD]; push_cast
  refine ⟨?_, ?_, ?_, ?_⟩ <;> rw [abs_le] <;> constructor <;> norm_num

/-- The lighter colour near white: its proxy lies in [0.99999994, 1]. -/
theorem lighterY_white {L a b : ℝ} (hL0 : 99999999 / 100000000 ≤ L) (hL1 : L ≤ 1)
    (ha : |a| ≤ 1 / 10000000) (hb : |b| ≤ 1 / 10000000) :
    99999994 / 100000000 ≤ lighterY L a b ∧ lighterY L a b ≤ 1 := by
  obtain ⟨hc, hs, -, -⟩ := cos_sin_le_one
  have hw := abs_le.mp (wt_small ha hb hc hs)
  set e := 1 + 11 / 50 * wt a b cosθ sinθ / (3 / 20) with he
  have he0 : 0 ≤ e := by rw [he]; linarith [hw.1]
  have he2 : e ≤ 2 := by rw [he]; linarith [hw.2]
  have hLp : 0 < L := by linarith
  have hup : L ^ e ≤ 1 := Real.rpow_le_one hLp.le hL1 he0
  have hlo : L ^ 2 ≤ L ^ e := by
    rw [← Real.rpow_natCast]; exact Real.rpow_le_rpow_of_exponent_ge hLp hL1 (by push_cast; linarith)
  have h0 : 0 ≤ L ^ 2 := by positivity
  unfold lighterY
  rw [← he]
  constructor
  · calc (99999994 / 100000000 : ℝ) ≤ (99999999 / 100000000) ^ 6 := by norm_num
      _ ≤ L ^ 6 := pow_le_pow_left₀ (by norm_num) hL0 6
      _ = (L ^ 2) ^ 3 := by ring
      _ ≤ (L ^ e) ^ 3 := pow_le_pow_left₀ h0 hlo 3
  · calc (L ^ e) ^ 3 ≤ 1 ^ 3 := pow_le_pow_left₀ (Real.rpow_nonneg hLp.le e) hup 3
      _ = 1 := by norm_num

theorem induction_pos {bL : ℝ} (hb : 0 ≤ bL) : 0 < induction bL :=
  lt_min one_pos (div_pos (by linarith [Real.rpow_nonneg hb ((3 : ℝ) / 2)]) (by positivity))

/-- Background induction on a background at least as light as `#767676`'s lower bound. -/
theorem induction_bounds {bL : ℝ} (hb : 5658 / 10000 ≤ bL) :
    9998 / 10000 ≤ induction bL ∧ induction bL ≤ 1 := by
  refine ⟨le_min (by norm_num) ?_, min_le_left _ _⟩
  have hr : (5658363271 / 10000000000 : ℝ) ^ ((3 : ℝ) / 2) ≤ 4257 / 10000 :=
    rpow_le_of_pow (p := 3) (q := 2) (by norm_num) (by norm_num) (by norm_num) (by norm_num)
      (by norm_num)
  have hbl : (4255 / 10000 : ℝ) ≤ bL ^ ((3 : ℝ) / 2) :=
    le_rpow_of_pow (p := 3) (q := 2) (by norm_num) (by linarith) (by norm_num)
      (Or.inr (le_trans (by norm_num) (pow_le_pow_left₀ (by norm_num) hb 3)))
  have hr0 : (0 : ℝ) ≤ (5658363271 / 10000000000 : ℝ) ^ ((3 : ℝ) / 2) :=
    Real.rpow_nonneg (by norm_num) _
  rw [le_div_iff₀ (by positivity)]
  nlinarith

theorem darkerY_black {a b s : ℝ} (ha : a = 0) (hb : b = 0) (hs : 0 < s) : darkerY 0 a b s = 0 := by
  unfold darkerY wt
  subst ha hb
  apply Real.zero_rpow
  norm_num
  exact hs.ne'

/-- The darker colour near `#767676`: its proxy lies in [0.18010, 0.18227]. -/
theorem darkerY_grey {L a b s : ℝ} (hL0 : 5658 / 10000 ≤ L) (hL1 : L ≤ 5659 / 10000)
    (ha : |a| ≤ 1 / 10000000) (hb : |b| ≤ 1 / 10000000) (hs0 : 9998 / 10000 ≤ s) (hs1 : s ≤ 1) :
    18010 / 100000 ≤ darkerY L a b s ∧ darkerY L a b s ≤ 18227 / 100000 := by
  obtain ⟨-, -, hc, hsn⟩ := cos_sin_le_one
  have hw := abs_le.mp (wt_small ha hb hc hsn)
  set eD := 1 + 13 / 200 * wt a b cosD sinD / (3 / 20) with heD
  have heD0 : 999999 / 1000000 ≤ eD := by rw [heD]; linarith [hw.1]
  have heD1 : eD ≤ 1000001 / 1000000 := by rw [heD]; linarith [hw.2]
  have hpos : 0 < eD := by linarith
  have ht0 : (299 / 100 : ℝ) ≤ 3 * s / eD := by rw [le_div_iff₀ hpos]; nlinarith
  have ht1 : 3 * s / eD ≤ 301 / 100 := by rw [div_le_iff₀ hpos]; nlinarith
  have hLp : 0 < L := by linarith
  have hL1' : L ≤ 1 := by linarith
  unfold darkerY
  rw [← heD]
  constructor
  · have h1 : L ^ ((301 : ℝ) / 100) ≤ L ^ (3 * s / eD) :=
      Real.rpow_le_rpow_of_exponent_ge hLp hL1' ht1
    have h2 : (5658 / 10000 : ℝ) ^ ((301 : ℝ) / 100) ≤ L ^ ((301 : ℝ) / 100) :=
      Real.rpow_le_rpow (by norm_num) hL0 (by norm_num)
    have hq : (18010 / 100000 : ℚ) ^ 100 ≤ (5658 / 10000 : ℚ) ^ 301 := by decide +kernel
    have h3 : (18010 / 100000 : ℝ) ≤ (5658 / 10000 : ℝ) ^ ((301 : ℝ) / 100) := by
      have := cast_le hq; push_cast at this
      exact le_rpow_of_pow (p := 301) (q := 100) (by norm_num) (by norm_num) (by norm_num)
        (Or.inr this)
    linarith
  · have h1 : L ^ (3 * s / eD) ≤ L ^ ((299 : ℝ) / 100) :=
      Real.rpow_le_rpow_of_exponent_ge hLp hL1' ht0
    have h2 : L ^ ((299 : ℝ) / 100) ≤ (5659 / 10000 : ℝ) ^ ((299 : ℝ) / 100) :=
      Real.rpow_le_rpow hLp.le hL1 (by norm_num)
    have hq : (5659 / 10000 : ℚ) ^ 299 ≤ (18227 / 100000 : ℚ) ^ 100 := by decide +kernel
    have h3 : (5659 / 10000 : ℝ) ^ ((299 : ℝ) / 100) ≤ 18227 / 100000 := by
      have := cast_le hq; push_cast at this
      exact rpow_le_of_pow (p := 299) (q := 100) (by norm_num) (by norm_num) (by norm_num)
        (by norm_num) this
    linarith

/-- The published value from the two candidates: max 1 (min 21 (min r c)). -/
theorem clamp_bounds {r c lo hi : ℝ} (h1 : 1 ≤ lo) (h21 : hi ≤ 21) (hr : lo ≤ r) (hc : lo ≤ c)
    (hrh : r ≤ hi) : lo ≤ max 1 (min 21 (min r c)) ∧ max 1 (min 21 (min r c)) ≤ hi :=
  ⟨le_max_of_le_right (le_min (by linarith) (le_min hr hc)),
    max_le (by linarith) ((min_le_right _ _).trans ((min_le_left _ _).trans hrh))⟩

/-- x^e ≥ x² for x in (0, 1] and e ≤ 2. -/
theorem sq_le_rpow {x e : ℝ} (hx0 : 0 < x) (hx1 : x ≤ 1) (he : e ≤ 2) : x ^ 2 ≤ x ^ e := by
  rw [← Real.rpow_natCast]; exact Real.rpow_le_rpow_of_exponent_ge hx0 hx1 (by push_cast; linarith)

/-! ## White and black -/

/-- White with black: Step 5 and the ceiling both land in [20.86, 20.9]. -/
theorem wb_core {lL la lb s : ℝ} (hL0 : 99999999 / 100000000 ≤ lL) (hL1 : lL ≤ 1)
    (ha : |la| ≤ 1 / 10000000) (hb : |lb| ≤ 1 / 10000000) (hs : 0 < s) :
    2086 / 100 ≤ max 1 (min 21 (min (ratio (lighterY lL la lb) (darkerY 0 0 0 s)) (ceiling lL 0)))
      ∧ max 1 (min 21 (min (ratio (lighterY lL la lb) (darkerY 0 0 0 s)) (ceiling lL 0)))
        ≤ 209 / 10 := by
  obtain ⟨hY0, hY1⟩ := lighterY_white hL0 hL1 ha hb
  rw [darkerY_black rfl rfl hs]
  set X := (lighterY lL la lb + 1 / 20) / (0 + 1 / 20) / 21 with hX
  have hX0 : 9999 / 10000 ≤ X := by rw [hX]; norm_num; linarith
  have hX1 : X ≤ 1 := by rw [hX]; norm_num; linarith
  set Y := (lL ^ 3 + 1 / 10) / ((0 : ℝ) ^ 3 + 1 / 10) / ((1 + 1 / 10) / (1 / 10)) with hY
  have hL3 : (99999997 / 100000000 : ℝ) ≤ lL ^ 3 :=
    le_trans (by norm_num) (pow_le_pow_left₀ (by norm_num) hL0 3)
  have hL3' : lL ^ 3 ≤ 1 := pow_le_one₀ (by linarith) hL1
  have hY0 : 9999 / 10000 ≤ Y := by rw [hY]; norm_num; linarith
  have hY1 : Y ≤ 1 := by rw [hY]; norm_num; linarith
  apply clamp_bounds (by norm_num) (by norm_num)
  · unfold ratio; rw [← hX]
    have := sq_le_rpow (by linarith) hX1 (show (11 : ℝ) / 10 ≤ 2 by norm_num)
    have h2 : (9999 / 10000 : ℝ) ^ 2 ≤ X ^ 2 := pow_le_pow_left₀ (by norm_num) hX0 2
    linarith
  · unfold ceiling; rw [← hY]
    have := sq_le_rpow (by linarith) hY1 (show (3 : ℝ) / 2 ≤ 2 by norm_num)
    have h2 : (9999 / 10000 : ℝ) ^ 2 ≤ Y ^ 2 := pow_le_pow_left₀ (by norm_num) hY0 2
    linarith
  · unfold ratio; rw [← hX]
    have := Real.rpow_le_one (by linarith) hX1 (show (0 : ℝ) ≤ 11 / 10 by norm_num)
    linarith

theorem white_black : 2086 / 100 ≤ score 1 1 1 0 0 0 ∧ score 1 1 1 0 0 0 ≤ 209 / 10 := by
  obtain ⟨w0, w1, wa, wb⟩ := white_lab
  obtain ⟨b0, ba, bb⟩ := black_lab
  unfold score core
  rw [b0, ba, bb, ite_eq_right (not_lt.mpr (by rw [sub_zero, abs_of_nonneg (by linarith)]; linarith)),
    ite_eq_right (not_le.mpr (by linarith))]
  exact wb_core w0 w1 wa wb (induction_pos le_rfl)

theorem black_white : 2086 / 100 ≤ score 0 0 0 1 1 1 ∧ score 0 0 0 1 1 1 ≤ 209 / 10 := by
  obtain ⟨w0, w1, wa, wb⟩ := white_lab
  obtain ⟨b0, ba, bb⟩ := black_lab
  unfold score core
  rw [b0, ba, bb,
    ite_eq_right (not_lt.mpr (by rw [zero_sub, abs_neg, abs_of_nonneg (by linarith)]; linarith)),
    ite_eq_left (by linarith)]
  exact wb_core w0 w1 wa wb (induction_pos (by linarith))

/-! ## White and `#767676` -/

/-- White with `#767676`: Step 5 lands in [3.855, 3.9] and the ceiling above it. -/
theorem wg_core {lL la lb dL da db s : ℝ} (hL0 : 99999999 / 100000000 ≤ lL) (hL1 : lL ≤ 1)
    (ha : |la| ≤ 1 / 10000000) (hb : |lb| ≤ 1 / 10000000)
    (hd0 : 5658 / 10000 ≤ dL) (hd1 : dL ≤ 5659 / 10000)
    (hda : |da| ≤ 1 / 10000000) (hdb : |db| ≤ 1 / 10000000)
    (hs0 : 9998 / 10000 ≤ s) (hs1 : s ≤ 1) :
    3855 / 1000 ≤ max 1 (min 21 (min (ratio (lighterY lL la lb) (darkerY dL da db s))
        (ceiling lL dL)))
      ∧ max 1 (min 21 (min (ratio (lighterY lL la lb) (darkerY dL da db s)) (ceiling lL dL)))
        ≤ 39 / 10 := by
  obtain ⟨hY0, hY1⟩ := lighterY_white hL0 hL1 ha hb
  obtain ⟨hD0, hD1⟩ := darkerY_grey hd0 hd1 hda hdb hs0 hs1
  set X := (lighterY lL la lb + 1 / 20) / (darkerY dL da db s + 1 / 20) / 21 with hX
  have hX0 : 21526 / 100000 ≤ X := by
    rw [hX, div_div, le_div_iff₀ (by linarith)]; nlinarith
  have hX1 : X ≤ 21730 / 100000 := by
    rw [hX, div_div, div_le_iff₀ (by linarith)]; nlinarith
  have hXp : 0 ≤ X := by linarith
  set Y := (lL ^ 3 + 1 / 10) / (dL ^ 3 + 1 / 10) / ((1 + 1 / 10) / (1 / 10)) with hY
  have hL3 : (99999997 / 100000000 : ℝ) ≤ lL ^ 3 :=
    le_trans (by norm_num) (pow_le_pow_left₀ (by norm_num) hL0 3)
  have hd3 : dL ^ 3 ≤ (5659 / 10000) ^ 3 := pow_le_pow_left₀ (by linarith) hd1 3
  have hd3' : 0 ≤ dL ^ 3 := by positivity
  have hY0 : 355 / 1000 ≤ Y := by
    rw [hY, div_div, le_div_iff₀ (by positivity)]; nlinarith
  apply clamp_bounds (by norm_num) (by norm_num)
  · unfold ratio; rw [← hX]
    have : (3855 / 20900 : ℝ) ≤ X ^ ((11 : ℝ) / 10) :=
      le_rpow_of_pow (p := 11) (q := 10) (by norm_num) hXp (by norm_num)
        (Or.inr (le_trans (by norm_num) (pow_le_pow_left₀ (by norm_num) hX0 11)))
    linarith
  · unfold ceiling; rw [← hY]
    have : (3855 / 20900 : ℝ) ≤ Y ^ ((3 : ℝ) / 2) :=
      le_rpow_of_pow (p := 3) (q := 2) (by norm_num) (by linarith) (by norm_num)
        (Or.inr (le_trans (by norm_num) (pow_le_pow_left₀ (by norm_num) hY0 3)))
    linarith
  · unfold ratio; rw [← hX]
    have : X ^ ((11 : ℝ) / 10) ≤ 39 / 209 :=
      rpow_le_of_pow (p := 11) (q := 10) (by norm_num) hXp (by norm_num) (by norm_num)
        (le_trans (pow_le_pow_left₀ hXp hX1 11) (by norm_num))
    linarith

theorem white_grey :
    3855 / 1000 ≤ score 1 1 1 (118 / 255) (118 / 255) (118 / 255) ∧
      score 1 1 1 (118 / 255) (118 / 255) (118 / 255) ≤ 39 / 10 := by
  obtain ⟨w0, w1, wa, wb⟩ := white_lab
  obtain ⟨g0, g1, ga, gb⟩ := grey_lab
  obtain ⟨s0, s1⟩ := induction_bounds g0
  unfold score core
  rw [ite_eq_right (not_lt.mpr (by rw [abs_of_nonneg (by linarith)]; linarith)),
    ite_eq_right (not_le.mpr (by linarith))]
  exact wg_core w0 w1 wa wb g0 g1 ga gb s0 s1

theorem grey_white :
    3855 / 1000 ≤ score (118 / 255) (118 / 255) (118 / 255) 1 1 1 ∧
      score (118 / 255) (118 / 255) (118 / 255) 1 1 1 ≤ 39 / 10 := by
  obtain ⟨w0, w1, wa, wb⟩ := white_lab
  obtain ⟨g0, g1, ga, gb⟩ := grey_lab
  obtain ⟨s0, s1⟩ := induction_bounds (show (5658 / 10000 : ℝ) ≤ okL 1 1 1 by linarith)
  unfold score core
  rw [ite_eq_right (not_lt.mpr (by rw [abs_of_nonpos (by linarith)]; linarith)), ite_eq_left (by linarith)]
  exact wg_core w0 w1 wa wb g0 g1 ga gb s0 s1

/-! ## Polarity

Swapping foreground and background changes one input only: the background
lightness that background induction reads. Everything else follows which colour
is lighter. So the score is the same both ways round when induction leaves both
orders at s = 1, and otherwise light-on-dark scores at most dark-on-light. -/

/-- `IND_REF_L`, `#767676`'s Oklab L. -/
noncomputable def refL : ℝ := 5658363271 / 10000000000

theorem induction_one {x : ℝ} (h : refL ≤ x) : induction x = 1 := by
  unfold induction
  apply min_eq_left
  have hr : (0 : ℝ) ≤ (5658363271 / 10000000000 : ℝ) ^ ((3 : ℝ) / 2) :=
    Real.rpow_nonneg (by norm_num) _
  have hx : (5658363271 / 10000000000 : ℝ) ^ ((3 : ℝ) / 2) ≤ x ^ ((3 : ℝ) / 2) :=
    Real.rpow_le_rpow (by norm_num) h (by norm_num)
  rw [le_div_iff₀ (by positivity)]
  linarith

theorem induction_mono {x y : ℝ} (hx : 0 ≤ x) (hxy : x ≤ y) : induction x ≤ induction y := by
  unfold induction
  apply min_le_min le_rfl
  apply div_le_div_of_nonneg_right _ (by positivity)
  linarith [Real.rpow_le_rpow hx hxy (show (0 : ℝ) ≤ 3 / 2 by norm_num)]

/-- The opponent weight is never negative when cos² + sin² ≤ 1. -/
theorem wt_nonneg (a b : ℝ) {c s : ℝ} (hcs : c ^ 2 + s ^ 2 ≤ 1) : 0 ≤ wt a b c s := by
  have h0 : 0 ≤ a ^ 2 + b ^ 2 := by positivity
  have hm := mul_le_mul_of_nonneg_left hcs h0
  have hsq : (a * c + b * s) ^ 2 ≤ a ^ 2 + b ^ 2 := by nlinarith [sq_nonneg (a * s - b * c)]
  have := neg_abs_le (a * c + b * s)
  have := Real.abs_le_sqrt hsq
  unfold wt
  linarith

/-- Production's `Math.cos` and `Math.sin` of `OPP_THETA_D` satisfy cos² + sin² ≤ 1 exactly. -/
theorem cosD_sinD : ((cosD : ℚ) : ℝ) ^ 2 + ((sinD : ℚ) : ℝ) ^ 2 ≤ 1 := by
  simp only [cosD, sinD]; push_cast; norm_num

/-- A larger s lowers the darker proxy, for L in [0, 1] and s > 0. -/
theorem darkerY_anti {L a b s s' : ℝ} (hL0 : 0 ≤ L) (hL1 : L ≤ 1) (hs : 0 < s) (hss : s ≤ s') :
    darkerY L a b s' ≤ darkerY L a b s := by
  unfold darkerY
  set eD := 1 + 13 / 200 * wt a b cosD sinD / (3 / 20) with heD
  have hw := wt_nonneg a b cosD_sinD
  have hpos : 0 < eD := by
    rw [heD]; linarith [div_nonneg (mul_nonneg (show (0 : ℝ) ≤ 13 / 200 by norm_num) hw)
      (show (0 : ℝ) ≤ 3 / 20 by norm_num)]
  have ht : 3 * s / eD ≤ 3 * s' / eD := div_le_div_of_nonneg_right (by linarith) hpos.le
  rcases hL0.lt_or_eq with hL | hL
  · exact Real.rpow_le_rpow_of_exponent_ge hL hL1 ht
  · subst hL
    rw [Real.zero_rpow (div_pos (by linarith) hpos).ne',
      Real.zero_rpow (div_pos (by linarith) hpos).ne']

/-- Step 5 falls as the darker proxy rises. -/
theorem ratio_anti {lY dY dY' : ℝ} (hl : 0 ≤ lY) (hd : 0 ≤ dY) (hdd : dY ≤ dY') :
    ratio lY dY' ≤ ratio lY dY := by
  unfold ratio
  have h : (lY + 1 / 20) / (dY' + 1 / 20) / 21 ≤ (lY + 1 / 20) / (dY + 1 / 20) / 21 :=
    div_le_div_of_nonneg_right
      (div_le_div_of_nonneg_left (by linarith) (by linarith) (by linarith)) (by norm_num)
  have h0 : 0 ≤ (lY + 1 / 20) / (dY' + 1 / 20) / 21 :=
    div_nonneg (div_nonneg (by linarith) (by linarith)) (by norm_num)
  have := Real.rpow_le_rpow h0 h (show (0 : ℝ) ≤ 11 / 10 by norm_num)
  linarith

theorem lighterY_nonneg {L a b : ℝ} (hL : 0 ≤ L) : 0 ≤ lighterY L a b := by
  unfold lighterY; exact pow_nonneg (Real.rpow_nonneg hL _) 3

theorem core_cut_swap (tL bL : ℝ) : |tL - bL| < 1 / 1000000 ↔ |bL - tL| < 1 / 1000000 := by
  rw [abs_sub_comm]

/-- The score is the same both ways round when the darker colour's L is at least
`IND_REF_L`, for any Oklab inputs. -/
theorem core_swap (tL ta tb bL ba bb : ℝ) (ht : refL ≤ tL) (hb : refL ≤ bL) :
    core tL ta tb bL ba bb = core bL ba bb tL ta tb := by
  unfold core
  rw [induction_one ht, induction_one hb]
  by_cases hc : |tL - bL| < 1 / 1000000
  · rw [ite_eq_left hc, ite_eq_left ((core_cut_swap tL bL).mp hc)]
  rw [ite_eq_right hc, ite_eq_right (fun h => hc ((core_cut_swap tL bL).mpr h))]
  have hne : tL ≠ bL := fun h => hc (by rw [h, sub_self, abs_zero]; norm_num)
  rcases lt_or_gt_of_ne hne with h | h
  · rw [ite_eq_left h.le, ite_eq_right (not_le.mpr h)]
  · rw [ite_eq_right (not_le.mpr h), ite_eq_left h.le]

/-- Light on dark never scores above dark on light: with the foreground at least as
light as the background, swapping them can only raise the score. -/
theorem core_polarity (tL ta tb bL ba bb : ℝ) (hb : 0 ≤ bL) (hbt : bL ≤ tL) :
    core tL ta tb bL ba bb ≤ core bL ba bb tL ta tb := by
  unfold core
  by_cases hc : |tL - bL| < 1 / 1000000
  · rw [ite_eq_left hc, ite_eq_left ((core_cut_swap tL bL).mp hc)]
  rw [ite_eq_right hc, ite_eq_right (fun h => hc ((core_cut_swap tL bL).mpr h))]
  have hlt : bL < tL := lt_of_le_of_ne hbt (fun h => hc (by rw [h, sub_self, abs_zero]; norm_num))
  rw [ite_eq_right (not_le.mpr hlt), ite_eq_left hbt]
  have hd : darkerY bL ba bb (induction tL) ≤ darkerY bL ba bb (induction bL) := by
    rcases le_or_gt refL bL with hr | hr
    · rw [induction_one hr, induction_one (hr.trans hbt)]
    · exact darkerY_anti hb (by unfold refL at hr; linarith) (induction_pos hb)
        (induction_mono hb hbt)
  have hd0 : 0 ≤ darkerY bL ba bb (induction tL) := Real.rpow_nonneg hb _
  have hr := ratio_anti (lighterY_nonneg (hb.trans hbt) (a := ta) (b := tb)) hd0 hd
  exact max_le_max le_rfl (min_le_min le_rfl (min_le_min hr le_rfl))

theorem okL_nonneg (r g b : ℝ) : 0 ≤ okL r g b := by rw [okL_eq]; exact le_max_left _ _

/-- For sRGB colours: swapping foreground and background leaves the score unchanged
when both colours' L is at least `IND_REF_L`. -/
theorem score_swap (fr fg fb br bg bb : ℝ) (hf : refL ≤ okL fr fg fb) (hb : refL ≤ okL br bg bb) :
    score fr fg fb br bg bb = score br bg bb fr fg fb :=
  core_swap _ _ _ _ _ _ hf hb

/-- For sRGB colours: a lighter foreground on a darker background never scores above
the same pair swapped. -/
theorem score_polarity (fr fg fb br bg bb : ℝ) (h : okL br bg bb ≤ okL fr fg fb) :
    score fr fg fb br bg bb ≤ score br bg bb fr fg fb :=
  core_polarity _ _ _ _ _ _ (okL_nonneg _ _ _) h

end Okca.Score
