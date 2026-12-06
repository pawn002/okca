/-
OKCA FP=0 — the algebraic skeleton of `docs/FP0_PROOF.md`, machine-checked.

What is proved here (no `sorry`, no `axiom`):

* §2  `anchor_identity` — 21^(1-k) · A(white) · B(black) = 1, for every k.
* §1/§4/§8  `fp0_step5` — if the two single-colour lemmas (L-A) and (L-B) hold
  for a pair, then OKCA ≤ WCAG for that pair.
* §5  `lift_raises_proxy`, `B_antitone` — Step 4's exponent ≤ 3 can only lower B.
* §6  `fp0_published` — the published score min(OKCA, ceiling), with Step 4's
  lifted darker proxy, is still ≤ WCAG.
* §7  `veil_lowers` — the scatter observer's veil only lowers the raw ratio.

What is NOT proved here: the lemmas (L-A) and (L-B) themselves. They are
hypotheses of `fp0_step5`, discharged today by the interval branch-and-bound
in `scripts/fp0-proof.ts`. Colours are abstract: a pair enters only through its
OKCA proxies (Pl, Pd) and WCAG luminances (Yl, Yd), all ≥ 0, with white having
proxy = luminance = 1 and black 0.
-/
import Mathlib

namespace Okca

/-- Lighter-element factor A(l) = (P + 0.05)^k / (Y + 0.05). -/
noncomputable def A (k P Y : ℝ) : ℝ := (P + 0.05) ^ k / (Y + 0.05)

/-- Darker-element factor B(d) = (Y + 0.05) / (P + 0.05)^k. -/
noncomputable def B (k P Y : ℝ) : ℝ := (Y + 0.05) / (P + 0.05) ^ k

/-- Step-5 score: c · (r_raw / 21)^k, r_raw = (Pl + 0.05)/(Pd + 0.05). -/
noncomputable def okca (k c Pl Pd : ℝ) : ℝ := c * ((Pl + 0.05) / (Pd + 0.05) / 21) ^ k

/-- WCAG contrast ratio. -/
noncomputable def wcag (Yl Yd : ℝ) : ℝ := (Yl + 0.05) / (Yd + 0.05)

/-! ## §2 The exact identity -/

theorem anchor_identity (k : ℝ) : (21 : ℝ) ^ (1 - k) * A k 1 1 * B k 0 0 = 1 := by
  unfold A B
  have h105 : (1 + 0.05 : ℝ) = 21 * 0.05 := by norm_num
  have h005 : (0 + 0.05 : ℝ) = 0.05 := by norm_num
  rw [h105, h005, Real.mul_rpow (by norm_num) (by norm_num),
    Real.rpow_sub (by norm_num : (0 : ℝ) < 21), Real.rpow_one]
  have h1 : (21 : ℝ) ^ k ≠ 0 := (Real.rpow_pos_of_pos (by norm_num) k).ne'
  have h2 : (0.05 : ℝ) ^ k ≠ 0 := (Real.rpow_pos_of_pos (by norm_num) k).ne'
  field_simp
  ring

/-! ## §1 Algebraic reduction: OKCA = (c / 21^k) · A · B · WCAG -/

theorem okca_eq (k c Pl Pd Yl Yd : ℝ) (hPl : 0 ≤ Pl) (hPd : 0 ≤ Pd)
    (hYl : 0 ≤ Yl) (hYd : 0 ≤ Yd) :
    okca k c Pl Pd = c / 21 ^ k * A k Pl Yl * B k Pd Yd * wcag Yl Yd := by
  unfold okca A B wcag
  have hl : (0 : ℝ) < Pl + 0.05 := by linarith
  have hd : (0 : ℝ) < Pd + 0.05 := by linarith
  have hr : (0 : ℝ) ≤ (Pl + 0.05) / (Pd + 0.05) := (div_pos hl hd).le
  rw [Real.div_rpow hr (by norm_num : (0 : ℝ) ≤ 21) k,
    Real.div_rpow hl.le hd.le k]
  have h1 : (Pd + 0.05) ^ k ≠ 0 := (Real.rpow_pos_of_pos hd k).ne'
  have h2 : (21 : ℝ) ^ k ≠ 0 := (Real.rpow_pos_of_pos (by norm_num) k).ne'
  have h3 : Yl + 0.05 ≠ 0 := by linarith
  have h4 : Yd + 0.05 ≠ 0 := by linarith
  field_simp
  ring

/-! ## §4 + §8 From the two lemmas to OKCA ≤ WCAG -/

/-- The step-5 bound for one ordered pair, given (L-A) for its lighter element and
(L-B) for its darker element, with slack σ² = 21/c. -/
theorem fp0_step5 (k c σ Pl Pd Yl Yd : ℝ) (hc : 0 < c) (hσ : σ ^ 2 = 21 / c)
    (hPl : 0 ≤ Pl) (hPd : 0 ≤ Pd) (hYl : 0 ≤ Yl) (hYd : 0 ≤ Yd)
    (hA : A k Pl Yl ≤ A k 1 1 * σ) (hB : B k Pd Yd ≤ B k 0 0 * σ) :
    okca k c Pl Pd ≤ wcag Yl Yd := by
  have hW : 0 < wcag Yl Yd := div_pos (by linarith) (by linarith)
  have hA0 : 0 ≤ A k Pl Yl :=
    div_nonneg (Real.rpow_nonneg (by linarith) _) (by linarith)
  have hB0 : 0 ≤ B k Pd Yd :=
    div_nonneg (by linarith) (Real.rpow_nonneg (by linarith) _)
  have hpre : 0 ≤ c / 21 ^ k := div_nonneg hc.le (Real.rpow_nonneg (by norm_num) _)
  have hAB : A k Pl Yl * B k Pd Yd ≤ (A k 1 1 * σ) * (B k 0 0 * σ) :=
    mul_le_mul hA hB hB0 (le_trans hA0 hA)
  -- The anchor identity, with 21^(1-k) written as 21 / 21^k.
  have hid := anchor_identity k
  rw [Real.rpow_sub (by norm_num : (0 : ℝ) < 21), Real.rpow_one] at hid
  have hc0 : c ≠ 0 := hc.ne'
  have key : c / 21 ^ k * ((A k 1 1 * σ) * (B k 0 0 * σ)) = 1 := by
    calc c / 21 ^ k * ((A k 1 1 * σ) * (B k 0 0 * σ))
        = (21 / 21 ^ k * A k 1 1 * B k 0 0) * (c / 21) * σ ^ 2 := by ring
      _ = 1 := by rw [hid, hσ]; field_simp
  have hle : c / 21 ^ k * (A k Pl Yl * B k Pd Yd) ≤ 1 := by
    have := mul_le_mul_of_nonneg_left hAB hpre
    rwa [key] at this
  rw [okca_eq k c Pl Pd Yl Yd hPl hPd hYl hYd]
  calc c / 21 ^ k * A k Pl Yl * B k Pd Yd * wcag Yl Yd
      = (c / 21 ^ k * (A k Pl Yl * B k Pd Yd)) * wcag Yl Yd := by ring
    _ ≤ 1 * wcag Yl Yd := mul_le_mul_of_nonneg_right hle hW.le
    _ = wcag Yl Yd := one_mul _

/-! ## §5 Step 4 keeps the bound -/

/-- For L ∈ [0,1] and an exponent e ∈ [0,3], L^3 ≤ L^e. -/
theorem lift_raises_proxy (L e : ℝ) (h0 : 0 ≤ L) (h1 : L ≤ 1) (he : e ≤ 3) :
    L ^ (3 : ℝ) ≤ L ^ e := by
  rcases h0.eq_or_lt with h | h
  · subst h
    rw [Real.zero_rpow (by norm_num)]
    exact Real.rpow_nonneg le_rfl _
  · exact Real.rpow_le_rpow_of_exponent_ge h h1 he

/-- Raising the darker proxy can only lower B. -/
theorem B_antitone (k P P' Y : ℝ) (hk : 0 ≤ k) (hP : 0 ≤ P) (hPP' : P ≤ P')
    (hY : 0 ≤ Y) : B k P' Y ≤ B k P Y := by
  unfold B
  apply div_le_div_of_nonneg_left (by linarith) (Real.rpow_pos_of_pos (by linarith) k)
  exact Real.rpow_le_rpow (by linarith) (by linarith) hk

/-! ## §6 The published score -/

/-- The published score min(OKCA, ceiling), with Step 4's lifted darker proxy
Pd' ≥ Pd, is at most WCAG, given (L-B) for the plain proxy Pd. -/
theorem fp0_published (k c σ ceiling Pl Pd Pd' Yl Yd : ℝ) (hk : 0 ≤ k) (hc : 0 < c)
    (hσ : σ ^ 2 = 21 / c) (hPl : 0 ≤ Pl) (hPd : 0 ≤ Pd) (hPd' : Pd ≤ Pd')
    (hYl : 0 ≤ Yl) (hYd : 0 ≤ Yd)
    (hA : A k Pl Yl ≤ A k 1 1 * σ) (hB : B k Pd Yd ≤ B k 0 0 * σ) :
    min (okca k c Pl Pd') ceiling ≤ wcag Yl Yd :=
  le_trans (min_le_left _ _)
    (fp0_step5 k c σ Pl Pd' Yl Yd hc hσ hPl (le_trans hPd hPd') hYl hYd hA
      (le_trans (B_antitone k Pd Pd' Yd hk hPd hPd' hYd) hB))

/-! ## §7 The scatter observer's veil -/

theorem veil_lowers (a b v : ℝ) (hb : 0 < b) (hab : b ≤ a) (hv : 0 ≤ v) :
    (a + v) / (b + v) ≤ a / b := by
  rw [div_le_div_iff₀ (by linarith) hb]
  nlinarith [mul_nonneg hv (sub_nonneg.mpr hab)]

end Okca
