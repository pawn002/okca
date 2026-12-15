/-
Lemma (L-B) box by box: the real-valued model, box certificates, and coverage.

`scripts/fp0-proof.ts` certifies (L-B), B(d) ≤ B(black) · σ, by covering the
sRGB cube with boxes and bounding B on each with floating-point interval
arithmetic. Here a box is re-checked from a certificate the TS verifier
exports: exact rationals (the floats it computed) for the steps that are not
rational functions — the sRGB transfer curve, the cube roots, and the 1.1
power. Lean checks each with exact ℚ arithmetic, by comparing whole-number
powers: c ≤ x^(p/q) follows from c^q ≤ x^p. Everything else (the matrices,
luminance, the final division) is recomputed exactly from the box.

`certB_sound` turns a passing certificate into B(r,g,b) ≤ T for every colour
in the box, with T = 20^(1/10) · √(21/20.9), which is B(black) · σ at
POL_K = 1.1 and CAP = 20.9. `good_split_r/g/b` and `good_of_cert` assemble
boxes into a cover: the generated `OkcaLemmaB` library proves `Good unitBox`
from the verifier's full split tree.
-/
import Mathlib
import OkcaProofs.FP0

namespace Okca.LemmaB

/-! ## The real-valued model of B(d) -/

/-- sRGB transfer curve (`src/transforms.ts`): knee 0.04045, slope 1/12.92,
offset 0.055, scale 1.055, exponent 2.4. Literals are written as the exact
fractions the ℚ checks use. -/
noncomputable def lin (x : ℝ) : ℝ :=
  if x ≤ 809 / 20000 then x / (323 / 25) else ((x + 11 / 200) / (211 / 200)) ^ ((12 : ℝ) / 5)

noncomputable def cbrt (x : ℝ) : ℝ := x ^ ((1 : ℝ) / 3)

/-- OKLab lightness, clamped at 0 as in `src/index.ts`. -/
noncomputable def okL (r g b : ℝ) : ℝ :=
  -- Ottosson's M1 (0.4122214708, 0.5363325363, …) and first row of M2
  let l := 2061107354 / 5000000000 * lin r + 5363325363 / 10000000000 * lin g +
    514459929 / 10000000000 * lin b
  let m := 1059517491 / 5000000000 * lin r + 6806995451 / 10000000000 * lin g +
    536984783 / 5000000000 * lin b
  let s := 883024619 / 10000000000 * lin r + 704297094 / 2500000000 * lin g +
    1259957401 / 2000000000 * lin b
  max 0 (2104542553 / 10000000000 * cbrt l + 158723557 / 200000000 * cbrt m -
    10180117 / 2500000000 * cbrt s)

/-- WCAG relative luminance. -/
noncomputable def wcagY (r g b : ℝ) : ℝ := 1063 / 5000 * lin r + 894 / 1250 * lin g + 361 / 5000 * lin b

/-- B(d) on the plain L³ darker proxy, POL_K = 1.1. -/
noncomputable def Bd (r g b : ℝ) : ℝ :=
  (wcagY r g b + 1 / 20) / (okL r g b ^ 3 + 1 / 20) ^ ((11 : ℝ) / 10)

/-- The lemma-B target B(black) · σ. -/
noncomputable def T : ℝ := (20 : ℝ) ^ ((1 : ℝ) / 10) * Real.sqrt (21 / (209 / 10))

/-! ## Rational bounds for x^(p/q) via whole-number powers -/

theorem rpow_pow_eq {x e : ℝ} {p q : ℕ} (hx : 0 ≤ x) (he : e * q = p) :
    (x ^ e) ^ q = x ^ p := by
  rw [← Real.rpow_natCast (x ^ e) q, ← Real.rpow_mul hx, he, Real.rpow_natCast]

theorem le_rpow_of_pow {x c e : ℝ} {p q : ℕ} (hq : 0 < q) (hx : 0 ≤ x)
    (he : e * q = p) (h : c ≤ 0 ∨ c ^ q ≤ x ^ p) : c ≤ x ^ e := by
  have hy : 0 ≤ x ^ e := Real.rpow_nonneg hx e
  rcases h with h | h
  · exact le_trans h hy
  · rcases le_or_gt c 0 with hc | hc
    · exact le_trans hc hy
    · rw [← rpow_pow_eq hx he] at h
      exact le_of_pow_le_pow_left₀ hq.ne' hy h

theorem rpow_le_of_pow {x d e : ℝ} {p q : ℕ} (hq : 0 < q) (hx : 0 ≤ x) (hd : 0 ≤ d)
    (he : e * q = p) (h : x ^ p ≤ d ^ q) : x ^ e ≤ d := by
  rw [← rpow_pow_eq hx he] at h
  exact le_of_pow_le_pow_left₀ hq.ne' hd h

/-! ## The sRGB curve is increasing (it jumps up by ≈2.3e-9 at the knee) -/

theorem lin_nonneg {x : ℝ} (hx : 0 ≤ x) : 0 ≤ lin x := by
  unfold lin; split_ifs
  · positivity
  · exact Real.rpow_nonneg (div_nonneg (by linarith) (by norm_num)) _

theorem knee_jump :
    (809 / 20000 : ℝ) / (323 / 25) ≤ ((809 / 20000 + 11 / 200) / (211 / 200)) ^ ((12 : ℝ) / 5) :=
  le_rpow_of_pow (p := 12) (q := 5) (by norm_num) (by norm_num) (by norm_num)
    (Or.inr (by norm_num))

theorem lin_mono {x y : ℝ} (hxy : x ≤ y) : lin x ≤ lin y := by
  unfold lin
  split_ifs with h1 h2 h2
  · exact div_le_div_of_nonneg_right hxy (by norm_num)
  · have : (809 / 20000 : ℝ) + 11 / 200 ≤ y + 11 / 200 := by linarith
    calc x / (323 / 25) ≤ 809 / 20000 / (323 / 25) := div_le_div_of_nonneg_right h1 (by norm_num)
      _ ≤ ((809 / 20000 + 11 / 200) / (211 / 200)) ^ ((12 : ℝ) / 5) := knee_jump
      _ ≤ ((y + 11 / 200) / (211 / 200)) ^ ((12 : ℝ) / 5) :=
          Real.rpow_le_rpow (by norm_num) (div_le_div_of_nonneg_right this (by norm_num))
            (by norm_num)
  · linarith
  · exact Real.rpow_le_rpow (div_nonneg (by linarith) (by norm_num))
      (div_le_div_of_nonneg_right (by linarith) (by norm_num)) (by norm_num)

/-! ## Certificates -/

/-- A box [rlo, rhi] × [glo, ghi] × [blo, bhi] with the TS verifier's bounds on
its non-rational steps. -/
structure CertB where
  rlo : ℚ
  rhi : ℚ
  glo : ℚ
  ghi : ℚ
  blo : ℚ
  bhi : ℚ
  /-- lower / upper bounds of lin at the box's low / high corner, per channel -/
  rLo : ℚ
  rHi : ℚ
  gLo : ℚ
  gHi : ℚ
  bLo : ℚ
  bHi : ℚ
  /-- lower bounds of ∛l, ∛m and an upper bound of ∛s -/
  lCbrt : ℚ
  mCbrt : ℚ
  sCbrt : ℚ
  /-- lower bound of (L³ + 0.05)^1.1 -/
  den : ℚ

/-- c bounds lin(x) from below, for the corner x. -/
def LinLo (x c : ℚ) : Prop :=
  (x ≤ 809 / 20000 → c ≤ x / (323 / 25)) ∧
  (809 / 20000 < x → c ≤ 0 ∨ c ^ 5 ≤ ((x + 11 / 200) / (211 / 200)) ^ 12)

/-- d bounds lin(x) from above, for the corner x. -/
def LinHi (x d : ℚ) : Prop :=
  0 ≤ d ∧ (x ≤ 809 / 20000 → x / (323 / 25) ≤ d) ∧
  (809 / 20000 < x → ((x + 11 / 200) / (211 / 200)) ^ 12 ≤ d ^ 5)

instance (x c : ℚ) : Decidable (LinLo x c) := by unfold LinLo; infer_instance
instance (x d : ℚ) : Decidable (LinHi x d) := by unfold LinHi; infer_instance

namespace CertB
variable (c : CertB)

def lLo : ℚ := 2061107354 / 5000000000 * c.rLo + 5363325363 / 10000000000 * c.gLo +
  514459929 / 10000000000 * c.bLo
def mLo : ℚ := 1059517491 / 5000000000 * c.rLo + 6806995451 / 10000000000 * c.gLo +
  536984783 / 5000000000 * c.bLo
def sHi : ℚ := 883024619 / 10000000000 * c.rHi + 704297094 / 2500000000 * c.gHi +
  1259957401 / 2000000000 * c.bHi
def LLo : ℚ := max 0 (2104542553 / 10000000000 * c.lCbrt + 158723557 / 200000000 * c.mCbrt -
  10180117 / 2500000000 * c.sCbrt)
def YHi : ℚ := 1063 / 5000 * c.rHi + 894 / 1250 * c.gHi + 361 / 5000 * c.bHi

/-- Everything Lean checks for one box. -/
def OK : Prop :=
  0 ≤ c.rlo ∧ 0 ≤ c.glo ∧ 0 ≤ c.blo ∧
  LinLo c.rlo c.rLo ∧ LinLo c.glo c.gLo ∧ LinLo c.blo c.bLo ∧
  LinHi c.rhi c.rHi ∧ LinHi c.ghi c.gHi ∧ LinHi c.bhi c.bHi ∧
  (c.lCbrt ≤ 0 ∨ c.lCbrt ^ 3 ≤ c.lLo) ∧
  (c.mCbrt ≤ 0 ∨ c.mCbrt ^ 3 ≤ c.mLo) ∧
  0 ≤ c.sCbrt ∧ c.sHi ≤ c.sCbrt ^ 3 ∧
  0 < c.den ∧ c.den ^ 10 ≤ (c.LLo ^ 3 + 1 / 20) ^ 11 ∧
  c.YHi + 1 / 20 ≤ 13525069450961729 / 10000000000000000 * c.den

instance : Decidable c.OK := by unfold OK; infer_instance

end CertB

/-! ## Soundness -/

/-- The rational stand-in for T is below T. -/
theorem Tq_le_T : ((13525069450961729 / 10000000000000000 : ℚ) : ℝ) ≤ T := by
  unfold T
  have h20 : ((20 : ℝ) ^ ((1 : ℝ) / 10)) ^ 20 = 20 ^ 2 := by
    rw [← Real.rpow_natCast, ← Real.rpow_mul (by norm_num)]; norm_num
  have hs : (Real.sqrt (21 / (209 / 10))) ^ 20 = (21 / (209 / 10)) ^ 10 := by
    rw [show (21 / (209 / 10) : ℝ) ^ 10 = ((Real.sqrt (21 / (209 / 10))) ^ 2) ^ 10 by
      rw [Real.sq_sqrt (by norm_num)], ← pow_mul]
  have hT0 : 0 ≤ (20 : ℝ) ^ ((1 : ℝ) / 10) * Real.sqrt (21 / (209 / 10)) :=
    mul_nonneg (Real.rpow_nonneg (by norm_num) _) (Real.sqrt_nonneg _)
  apply le_of_pow_le_pow_left₀ (n := 20) (by norm_num) hT0
  rw [mul_pow, h20, hs]
  norm_num

theorem linLo_sound {x c : ℚ} (h : LinLo x c) {y : ℝ} (hx0 : (0 : ℝ) ≤ x) (hxy : (x : ℝ) ≤ y) :
    (c : ℝ) ≤ lin y := by
  refine le_trans ?_ (lin_mono hxy)
  unfold lin
  split_ifs with hk
  · have hk' : x ≤ 809 / 20000 := by rw [← Rat.cast_le (K := ℝ)]; push_cast; exact hk
    have := (Rat.cast_le (K := ℝ)).mpr (h.1 hk')
    push_cast at this
    exact this
  · have hk' : (809 : ℚ) / 20000 < x := by
      rw [← Rat.cast_lt (K := ℝ)]; push_cast; exact lt_of_not_ge hk
    apply le_rpow_of_pow (p := 12) (q := 5) (by norm_num)
      (div_nonneg (by linarith) (by norm_num)) (by norm_num)
    rcases h.2 hk' with h | h
    · left; exact_mod_cast h
    · right
      have := (Rat.cast_le (K := ℝ)).mpr h
      push_cast at this
      exact this

theorem linHi_sound {x d : ℚ} (h : LinHi x d) {y : ℝ} (hy0 : 0 ≤ y) (hxy : y ≤ (x : ℝ)) :
    lin y ≤ (d : ℝ) := by
  refine le_trans (lin_mono hxy) ?_
  have hx0 : (0 : ℝ) ≤ x := le_trans hy0 hxy
  have hd : (0 : ℝ) ≤ d := by exact_mod_cast h.1
  unfold lin
  split_ifs with hk
  · have hk' : x ≤ 809 / 20000 := by rw [← Rat.cast_le (K := ℝ)]; push_cast; exact hk
    have := (Rat.cast_le (K := ℝ)).mpr (h.2.1 hk')
    push_cast at this
    exact this
  · have hk' : (809 : ℚ) / 20000 < x := by
      rw [← Rat.cast_lt (K := ℝ)]; push_cast; exact lt_of_not_ge hk
    apply rpow_le_of_pow (p := 12) (q := 5) (by norm_num)
      (div_nonneg (by linarith) (by norm_num)) hd (by norm_num)
    have := (Rat.cast_le (K := ℝ)).mpr (h.2.2 hk')
    push_cast at this
    exact this

/-- A passing certificate bounds B(d) by T on its whole box. -/
theorem certB_sound (c : CertB) (h : c.OK) (r g b : ℝ)
    (hr : (c.rlo : ℝ) ≤ r ∧ r ≤ c.rhi) (hg : (c.glo : ℝ) ≤ g ∧ g ≤ c.ghi)
    (hb : (c.blo : ℝ) ≤ b ∧ b ≤ c.bhi) : Bd r g b ≤ T := by
  obtain ⟨hr0, hg0, hb0, hrL, hgL, hbL, hrH, hgH, hbH, hl, hm, hs0, hs, hd0, hd, hY⟩ := h
  have hr0' : (0 : ℝ) ≤ c.rlo := by exact_mod_cast hr0
  have hg0' : (0 : ℝ) ≤ c.glo := by exact_mod_cast hg0
  have hb0' : (0 : ℝ) ≤ c.blo := by exact_mod_cast hb0
  -- channel bounds
  have r1 := linLo_sound hrL hr0' hr.1
  have g1 := linLo_sound hgL hg0' hg.1
  have b1 := linLo_sound hbL hb0' hb.1
  have r2 := linHi_sound hrH (le_trans hr0' hr.1) hr.2
  have g2 := linHi_sound hgH (le_trans hg0' hg.1) hg.2
  have b2 := linHi_sound hbH (le_trans hb0' hb.1) hb.2
  have r0 := lin_nonneg (le_trans hr0' hr.1)
  have g0 := lin_nonneg (le_trans hg0' hg.1)
  have b0 := lin_nonneg (le_trans hb0' hb.1)
  -- cube-root bounds
  set l := 2061107354 / 5000000000 * lin r + 5363325363 / 10000000000 * lin g +
    514459929 / 10000000000 * lin b with hl_def
  set m := 1059517491 / 5000000000 * lin r + 6806995451 / 10000000000 * lin g +
    536984783 / 5000000000 * lin b with hm_def
  set s := 883024619 / 10000000000 * lin r + 704297094 / 2500000000 * lin g +
    1259957401 / 2000000000 * lin b with hs_def
  have hlLo : ((c.lLo : ℚ) : ℝ) ≤ l := by
    simp only [CertB.lLo]; push_cast; rw [hl_def]; linarith
  have hmLo : ((c.mLo : ℚ) : ℝ) ≤ m := by
    simp only [CertB.mLo]; push_cast; rw [hm_def]; linarith
  have hsHi : s ≤ ((c.sHi : ℚ) : ℝ) := by
    simp only [CertB.sHi]; push_cast; rw [hs_def]; linarith
  have hl0 : 0 ≤ l := by rw [hl_def]; positivity
  have hm0 : 0 ≤ m := by rw [hm_def]; positivity
  have hs0' : 0 ≤ s := by rw [hs_def]; positivity
  have cl : (c.lCbrt : ℝ) ≤ cbrt l := by
    apply le_rpow_of_pow (p := 1) (q := 3) (by norm_num) hl0 (by norm_num)
    rcases hl with h | h
    · left; exact_mod_cast h
    · right; rw [pow_one]
      exact le_trans (by exact_mod_cast h) hlLo
  have cm : (c.mCbrt : ℝ) ≤ cbrt m := by
    apply le_rpow_of_pow (p := 1) (q := 3) (by norm_num) hm0 (by norm_num)
    rcases hm with h | h
    · left; exact_mod_cast h
    · right; rw [pow_one]
      exact le_trans (by exact_mod_cast h) hmLo
  have cs : cbrt s ≤ (c.sCbrt : ℝ) := by
    apply rpow_le_of_pow (p := 1) (q := 3) (by norm_num) hs0' (by exact_mod_cast hs0)
      (by norm_num)
    rw [pow_one]
    exact le_trans hsHi (by exact_mod_cast hs)
  -- lightness
  have hL : ((c.LLo : ℚ) : ℝ) ≤ okL r g b := by
    have hok : okL r g b = max 0 (2104542553 / 10000000000 * cbrt l +
        158723557 / 200000000 * cbrt m - 10180117 / 2500000000 * cbrt s) := rfl
    rw [hok]
    simp only [CertB.LLo]
    push_cast
    apply max_le_max le_rfl
    linarith
  have hLL0 : (0 : ℝ) ≤ ((c.LLo : ℚ) : ℝ) := by
    simp only [CertB.LLo]; push_cast; exact le_max_left _ _
  -- denominator
  have hden : (c.den : ℝ) ≤ (okL r g b ^ 3 + 1 / 20) ^ ((11 : ℝ) / 10) := by
    have hx : (0 : ℝ) ≤ okL r g b ^ 3 + 1 / 20 := by
      have := le_trans hLL0 hL; positivity
    apply le_rpow_of_pow (p := 11) (q := 10) (by norm_num) hx (by norm_num)
    right
    have h1 := (Rat.cast_le (K := ℝ)).mpr hd
    push_cast at h1
    refine le_trans h1 (pow_le_pow_left₀ (by positivity) ?_ 11)
    have := pow_le_pow_left₀ hLL0 hL 3
    linarith
  -- final division
  have hd0' : (0 : ℝ) < c.den := by exact_mod_cast hd0
  have hY' := (Rat.cast_le (K := ℝ)).mpr hY
  push_cast at hY'
  have hYr : wcagY r g b ≤ ((c.YHi : ℚ) : ℝ) := by
    simp only [wcagY, CertB.YHi]; push_cast; linarith
  have hTq0 : (0 : ℝ) ≤ ((13525069450961729 / 10000000000000000 : ℚ) : ℝ) := by norm_num
  unfold Bd
  rw [div_le_iff₀ (lt_of_lt_of_le hd0' hden)]
  have hTq := Tq_le_T
  push_cast at hTq hTq0
  calc wcagY r g b + 1 / 20 ≤ ((c.YHi : ℚ) : ℝ) + 1 / 20 := by linarith
    _ ≤ (13525069450961729 / 10000000000000000 : ℝ) * c.den := by
        simp only [CertB.YHi] at hY' ⊢; push_cast at hY' ⊢; linarith
    _ ≤ T * (okL r g b ^ 3 + 1 / 20) ^ ((11 : ℝ) / 10) :=
        mul_le_mul hTq hden hd0'.le (le_trans hTq0 hTq)

/-! ## Boxes and coverage -/

/-- An axis-aligned box in the sRGB cube. -/
structure Box where
  rlo : ℚ
  rhi : ℚ
  glo : ℚ
  ghi : ℚ
  blo : ℚ
  bhi : ℚ

/-- B(d) ≤ T at every colour of the box. -/
def Good (x : Box) : Prop :=
  ∀ r g b : ℝ, ((x.rlo : ℝ) ≤ r ∧ r ≤ x.rhi) → ((x.glo : ℝ) ≤ g ∧ g ≤ x.ghi) →
    ((x.blo : ℝ) ≤ b ∧ b ≤ x.bhi) → Bd r g b ≤ T

theorem good_of_cert (c : CertB) (h : c.OK) :
    Good ⟨c.rlo, c.rhi, c.glo, c.ghi, c.blo, c.bhi⟩ :=
  fun r g b hr hg hb => certB_sound c h r g b hr hg hb

theorem good_split_r {rlo rhi glo ghi blo bhi : ℚ} (mid : ℚ)
    (h1 : Good ⟨rlo, mid, glo, ghi, blo, bhi⟩) (h2 : Good ⟨mid, rhi, glo, ghi, blo, bhi⟩) :
    Good ⟨rlo, rhi, glo, ghi, blo, bhi⟩ := by
  intro r g b hr hg hb
  rcases le_total r mid with h | h
  · exact h1 r g b ⟨hr.1, h⟩ hg hb
  · exact h2 r g b ⟨h, hr.2⟩ hg hb

theorem good_split_g {rlo rhi glo ghi blo bhi : ℚ} (mid : ℚ)
    (h1 : Good ⟨rlo, rhi, glo, mid, blo, bhi⟩) (h2 : Good ⟨rlo, rhi, mid, ghi, blo, bhi⟩) :
    Good ⟨rlo, rhi, glo, ghi, blo, bhi⟩ := by
  intro r g b hr hg hb
  rcases le_total g mid with h | h
  · exact h1 r g b hr ⟨hg.1, h⟩ hb
  · exact h2 r g b hr ⟨h, hg.2⟩ hb

theorem good_split_b {rlo rhi glo ghi blo bhi : ℚ} (mid : ℚ)
    (h1 : Good ⟨rlo, rhi, glo, ghi, blo, mid⟩) (h2 : Good ⟨rlo, rhi, glo, ghi, mid, bhi⟩) :
    Good ⟨rlo, rhi, glo, ghi, blo, bhi⟩ := by
  intro r g b hr hg hb
  rcases le_total b mid with h | h
  · exact h1 r g b hr hg ⟨hb.1, h⟩
  · exact h2 r g b hr hg ⟨h, hb.2⟩

/-! ## Link to `FP0.lean` -/

/-- `T` is B(black) · σ in `FP0.lean`'s terms, at POL_K = 1.1 and CAP = 20.9. -/
theorem T_eq : T = Okca.B (11 / 10) 0 0 * Real.sqrt (21 / 20.9) := by
  unfold T Okca.B
  have h05 : (0 : ℝ) + 0.05 = 1 / 20 := by norm_num
  have hpos : (0 : ℝ) < 1 / 20 := by norm_num
  rw [h05, show (11 / 10 : ℝ) = 1 + 1 / 10 by norm_num, Real.rpow_add hpos, Real.rpow_one,
    show (21 / 20.9 : ℝ) = 21 / (209 / 10) by norm_num]
  have h1 : (1 / 20 : ℝ) ^ ((1 : ℝ) / 10) * (20 : ℝ) ^ ((1 : ℝ) / 10) = 1 := by
    rw [← Real.mul_rpow (by norm_num) (by norm_num)]; norm_num
  have h2 : (0 : ℝ) < (1 / 20 : ℝ) ^ ((1 : ℝ) / 10) := Real.rpow_pos_of_pos hpos _
  congr 1
  field_simp
  linarith [h1]

/-- `Good` on the whole cube is lemma (L-B) in the form `fp0_step5` takes. -/
theorem lemmaB_of_good (h : Good ⟨0, 1, 0, 1, 0, 1⟩) (r g b : ℝ)
    (hr : 0 ≤ r ∧ r ≤ 1) (hg : 0 ≤ g ∧ g ≤ 1) (hb : 0 ≤ b ∧ b ≤ 1) :
    Okca.B (11 / 10) (okL r g b ^ 3) (wcagY r g b) ≤
      Okca.B (11 / 10) 0 0 * Real.sqrt (21 / 20.9) := by
  rw [← T_eq]
  have := h r g b (by simpa using hr) (by simpa using hg) (by simpa using hb)
  unfold Bd at this
  unfold Okca.B
  convert this using 2 <;> norm_num

end Okca.LemmaB
