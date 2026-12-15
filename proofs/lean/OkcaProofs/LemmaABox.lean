/-
Lemma (L-A) box by box: the real-valued model, box certificates, and coverage.

A(l) = (Y_lighter + 0.05)^1.1 / (Y + 0.05), where Y_lighter = (L^exp)^3 is
Step 3's penalised lighter proxy, exp = 1 + 0.22 · w / 0.15, and w is the
opponent-axis weight (C + a cos θ_L + b sin θ_L) / 2 with C = √(a² + b²). The
model follows `src/index.ts`: L clamped at 0, no clamp on w, and cos θ_L,
sin θ_L as the doubles production computes for θ_L = 9.4°.

A certificate carries the TS verifier's bounds for the sRGB curve, the cube
roots and chroma, plus a few coarse rationals chosen by the exporter: an upper
bound on L, the exponent's bounds as n/Q, and bounds for L^exp and the 1.1
power. Lean checks each step exactly by comparing whole-number powers.
Where L's bound exceeds 1, raising the exponent raises L^exp, so the check then
uses the exponent's upper bound instead.

`certA_sound` bounds A by T_A = 1.05^(1/10) · √(21/20.9), which is A(white) · σ
at POL_K = 1.1 and CAP = 20.9.
-/
import OkcaProofs.LemmaBBox

namespace Okca.LemmaA

open Okca.LemmaB

/-! ## The real-valued model of A(l) -/

/-- Ottosson's M1, as in `okL`. -/
noncomputable def lv (r g b : ℝ) : ℝ := 2061107354 / 5000000000 * lin r +
  5363325363 / 10000000000 * lin g + 514459929 / 10000000000 * lin b
noncomputable def mv (r g b : ℝ) : ℝ := 1059517491 / 5000000000 * lin r +
  6806995451 / 10000000000 * lin g + 536984783 / 5000000000 * lin b
noncomputable def sv (r g b : ℝ) : ℝ := 883024619 / 10000000000 * lin r +
  704297094 / 2500000000 * lin g + 1259957401 / 2000000000 * lin b

theorem okL_eq (r g b : ℝ) : okL r g b = max 0 (2104542553 / 10000000000 * cbrt (lv r g b) +
    158723557 / 200000000 * cbrt (mv r g b) - 10180117 / 2500000000 * cbrt (sv r g b)) := rfl

/-- Oklab a and b: rows 2 and 3 of Ottosson's M2. -/
noncomputable def oa (r g b : ℝ) : ℝ := 19779984951 / 10000000000 * cbrt (lv r g b) -
  2428592205 / 1000000000 * cbrt (mv r g b) + 4505937099 / 10000000000 * cbrt (sv r g b)
noncomputable def ob (r g b : ℝ) : ℝ := 259040371 / 10000000000 * cbrt (lv r g b) +
  7827717662 / 10000000000 * cbrt (mv r g b) - 808675766 / 1000000000 * cbrt (sv r g b)

/-- `Math.cos` and `Math.sin` of 9.4° in production, exactly. -/
def cosθ : ℚ := 1110781504846813 / 1125899906842624
def sinθ : ℚ := 2942218970765191 / 18014398509481984

/-- Opponent-axis weight toward θ_L. -/
noncomputable def weight (r g b : ℝ) : ℝ :=
  (Real.sqrt (oa r g b ^ 2 + ob r g b ^ 2) + oa r g b * (cosθ : ℝ) + ob r g b * (sinθ : ℝ)) / 2

/-- Step 3's exponent, 1 + CHROMA_K · w / C_THRESH. -/
noncomputable def expo (r g b : ℝ) : ℝ := 1 + 11 / 50 * weight r g b / (3 / 20)

/-- The penalised lighter proxy (L^exp)^3. -/
noncomputable def Ylt (r g b : ℝ) : ℝ := (okL r g b ^ expo r g b) ^ 3

noncomputable def Al (r g b : ℝ) : ℝ :=
  (Ylt r g b + 1 / 20) ^ ((11 : ℝ) / 10) / (wcagY r g b + 1 / 20)

/-- The lemma-A target A(white) · σ. -/
noncomputable def TA : ℝ := (21 / 20 : ℝ) ^ ((1 : ℝ) / 10) * Real.sqrt (21 / (209 / 10))

/-! ## Certificates -/

/-- Lower and upper bounds of x² for x in [lo, hi]. -/
def sqLo (lo hi : ℚ) : ℚ := if 0 < lo then lo ^ 2 else if hi < 0 then hi ^ 2 else 0
def sqHi (lo hi : ℚ) : ℚ := max (lo ^ 2) (hi ^ 2)

structure CertA where
  rlo : ℚ
  rhi : ℚ
  glo : ℚ
  ghi : ℚ
  blo : ℚ
  bhi : ℚ
  rLo : ℚ
  rHi : ℚ
  gLo : ℚ
  gHi : ℚ
  bLo : ℚ
  bHi : ℚ
  /-- lower / upper bounds of ∛l, ∛m, ∛s -/
  lc0 : ℚ
  lc1 : ℚ
  mc0 : ℚ
  mc1 : ℚ
  sc0 : ℚ
  sc1 : ℚ
  /-- lower / upper bounds of chroma -/
  c0 : ℚ
  c1 : ℚ
  /-- coarse upper bound of L -/
  LH : ℚ
  /-- exponent grid: nLo / Q ≤ exp, and exp ≤ nHi / Q when LH > 1 -/
  Q : ℕ
  nLo : ℕ
  nHi : ℕ
  /-- upper bounds of L^exp and of (Y_lighter + 0.05)^1.1 -/
  V : ℚ
  D : ℚ

namespace CertA
variable (c : CertA)

def l0 : ℚ := 2061107354 / 5000000000 * c.rLo + 5363325363 / 10000000000 * c.gLo +
  514459929 / 10000000000 * c.bLo
def l1 : ℚ := 2061107354 / 5000000000 * c.rHi + 5363325363 / 10000000000 * c.gHi +
  514459929 / 10000000000 * c.bHi
def m0 : ℚ := 1059517491 / 5000000000 * c.rLo + 6806995451 / 10000000000 * c.gLo +
  536984783 / 5000000000 * c.bLo
def m1 : ℚ := 1059517491 / 5000000000 * c.rHi + 6806995451 / 10000000000 * c.gHi +
  536984783 / 5000000000 * c.bHi
def s0 : ℚ := 883024619 / 10000000000 * c.rLo + 704297094 / 2500000000 * c.gLo +
  1259957401 / 2000000000 * c.bLo
def s1 : ℚ := 883024619 / 10000000000 * c.rHi + 704297094 / 2500000000 * c.gHi +
  1259957401 / 2000000000 * c.bHi
def a0 : ℚ := 19779984951 / 10000000000 * c.lc0 - 2428592205 / 1000000000 * c.mc1 +
  4505937099 / 10000000000 * c.sc0
def a1 : ℚ := 19779984951 / 10000000000 * c.lc1 - 2428592205 / 1000000000 * c.mc0 +
  4505937099 / 10000000000 * c.sc1
def b0 : ℚ := 259040371 / 10000000000 * c.lc0 + 7827717662 / 10000000000 * c.mc0 -
  808675766 / 1000000000 * c.sc1
def b1 : ℚ := 259040371 / 10000000000 * c.lc1 + 7827717662 / 10000000000 * c.mc1 -
  808675766 / 1000000000 * c.sc0
def Lhi : ℚ := 2104542553 / 10000000000 * c.lc1 + 158723557 / 200000000 * c.mc1 -
  10180117 / 2500000000 * c.sc0
def eLo : ℚ := 1 + 11 / 50 * ((c.c0 + c.a0 * cosθ + c.b0 * sinθ) / 2) / (3 / 20)
def eHi : ℚ := 1 + 11 / 50 * ((c.c1 + c.a1 * cosθ + c.b1 * sinθ) / 2) / (3 / 20)
def yLo : ℚ := 1063 / 5000 * c.rLo + 894 / 1250 * c.gLo + 361 / 5000 * c.bLo

/-- Everything Lean checks for one box. -/
def OK : Prop :=
  0 ≤ c.rlo ∧ 0 ≤ c.glo ∧ 0 ≤ c.blo ∧
  LinLo c.rlo c.rLo ∧ LinLo c.glo c.gLo ∧ LinLo c.blo c.bLo ∧
  LinHi c.rhi c.rHi ∧ LinHi c.ghi c.gHi ∧ LinHi c.bhi c.bHi ∧
  (c.lc0 ≤ 0 ∨ c.lc0 ^ 3 ≤ c.l0) ∧ 0 ≤ c.lc1 ∧ c.l1 ≤ c.lc1 ^ 3 ∧
  (c.mc0 ≤ 0 ∨ c.mc0 ^ 3 ≤ c.m0) ∧ 0 ≤ c.mc1 ∧ c.m1 ≤ c.mc1 ^ 3 ∧
  (c.sc0 ≤ 0 ∨ c.sc0 ^ 3 ≤ c.s0) ∧ 0 ≤ c.sc1 ∧ c.s1 ≤ c.sc1 ^ 3 ∧
  (c.c0 ≤ 0 ∨ c.c0 ^ 2 ≤ sqLo c.a0 c.a1 + sqLo c.b0 c.b1) ∧
  0 ≤ c.c1 ∧ sqHi c.a0 c.a1 + sqHi c.b0 c.b1 ≤ c.c1 ^ 2 ∧
  0 ≤ c.LH ∧ c.Lhi ≤ c.LH ∧
  0 < c.Q ∧ 0 < c.nLo ∧ (c.nLo : ℚ) / c.Q ≤ c.eLo ∧ 0 ≤ c.V ∧
  (c.LH ≤ 1 → c.LH ^ c.nLo ≤ c.V ^ c.Q) ∧
  (1 < c.LH → c.eHi ≤ (c.nHi : ℚ) / c.Q ∧ c.LH ^ c.nHi ≤ c.V ^ c.Q) ∧
  0 ≤ c.D ∧ (c.V ^ 3 + 1 / 20) ^ 11 ≤ c.D ^ 10 ∧
  0 < c.yLo + 1 / 20 ∧ c.D ≤ 10072921147119728 / 10000000000000000 * (c.yLo + 1 / 20)

instance : Decidable c.OK := by unfold OK; infer_instance

end CertA

/-! ## Soundness -/

theorem TqA_le_TA : ((10072921147119728 / 10000000000000000 : ℚ) : ℝ) ≤ TA := by
  unfold TA
  have h20 : ((21 / 20 : ℝ) ^ ((1 : ℝ) / 10)) ^ 20 = (21 / 20) ^ 2 := by
    rw [← Real.rpow_natCast, ← Real.rpow_mul (by norm_num)]; norm_num
  have hs : (Real.sqrt (21 / (209 / 10))) ^ 20 = (21 / (209 / 10)) ^ 10 := by
    rw [show (21 / (209 / 10) : ℝ) ^ 10 = ((Real.sqrt (21 / (209 / 10))) ^ 2) ^ 10 by
      rw [Real.sq_sqrt (by norm_num)], ← pow_mul]
  have hT0 : 0 ≤ (21 / 20 : ℝ) ^ ((1 : ℝ) / 10) * Real.sqrt (21 / (209 / 10)) :=
    mul_nonneg (Real.rpow_nonneg (by norm_num) _) (Real.sqrt_nonneg _)
  apply le_of_pow_le_pow_left₀ (n := 20) (by norm_num) hT0
  rw [mul_pow, h20, hs]
  norm_num

theorem sqLo_le {lo hi : ℚ} {x : ℝ} (h1 : (lo : ℝ) ≤ x) (h2 : x ≤ hi) :
    ((sqLo lo hi : ℚ) : ℝ) ≤ x ^ 2 := by
  unfold sqLo
  split_ifs with ha hb
  · have : (0 : ℝ) < lo := by exact_mod_cast ha
    push_cast; nlinarith
  · have : (hi : ℝ) < 0 := by exact_mod_cast hb
    push_cast; nlinarith
  · push_cast; positivity

theorem le_sqHi {lo hi : ℚ} {x : ℝ} (h1 : (lo : ℝ) ≤ x) (h2 : x ≤ hi) :
    x ^ 2 ≤ ((sqHi lo hi : ℚ) : ℝ) := by
  unfold sqHi
  push_cast
  rcases le_total 0 x with hx | hx
  · exact le_trans (by nlinarith) (le_max_right _ _)
  · exact le_trans (by nlinarith) (le_max_left _ _)

/-- Cube-root bounds from a certificate's checks. -/
theorem cbrt_lo {x : ℝ} {c l : ℚ} (hx : 0 ≤ x) (hl : (l : ℝ) ≤ x) (h : c ≤ 0 ∨ c ^ 3 ≤ l) :
    (c : ℝ) ≤ cbrt x := by
  apply le_rpow_of_pow (p := 1) (q := 3) (by norm_num) hx (by norm_num)
  rcases h with h | h
  · left; exact_mod_cast h
  · right; rw [pow_one]
    have := (Rat.cast_le (K := ℝ)).mpr h
    push_cast at this
    linarith

theorem cbrt_hi {x : ℝ} {c l : ℚ} (hx : 0 ≤ x) (hl : x ≤ (l : ℝ)) (h0 : 0 ≤ c)
    (h : l ≤ c ^ 3) : cbrt x ≤ (c : ℝ) := by
  apply rpow_le_of_pow (p := 1) (q := 3) (by norm_num) hx (by exact_mod_cast h0) (by norm_num)
  rw [pow_one]
  have := (Rat.cast_le (K := ℝ)).mpr h
  push_cast at this
  linarith

/-- A passing certificate bounds A(l) by T_A on its whole box. -/
theorem certA_sound (c : CertA) (h : c.OK) (r g b : ℝ)
    (hr : (c.rlo : ℝ) ≤ r ∧ r ≤ c.rhi) (hg : (c.glo : ℝ) ≤ g ∧ g ≤ c.ghi)
    (hb : (c.blo : ℝ) ≤ b ∧ b ≤ c.bhi) : Al r g b ≤ TA := by
  obtain ⟨hr0, hg0, hb0, hrL, hgL, hbL, hrH, hgH, hbH,
    hl0, hl1p, hl1, hm0, hm1p, hm1, hs0, hs1p, hs1, hC0, hC1p, hC1, hLH0, hLH,
    hQ, hn, hne, hV0, hVlo, hVhi, hD0, hD, hy0, hfin⟩ := h
  have hr0' : (0 : ℝ) ≤ c.rlo := by exact_mod_cast hr0
  have hg0' : (0 : ℝ) ≤ c.glo := by exact_mod_cast hg0
  have hb0' : (0 : ℝ) ≤ c.blo := by exact_mod_cast hb0
  -- channels
  have r1 := linLo_sound hrL hr0' hr.1
  have g1 := linLo_sound hgL hg0' hg.1
  have b1 := linLo_sound hbL hb0' hb.1
  have r2 := linHi_sound hrH (le_trans hr0' hr.1) hr.2
  have g2 := linHi_sound hgH (le_trans hg0' hg.1) hg.2
  have b2 := linHi_sound hbH (le_trans hb0' hb.1) hb.2
  have r0 := lin_nonneg (le_trans hr0' hr.1)
  have g0 := lin_nonneg (le_trans hg0' hg.1)
  have b0 := lin_nonneg (le_trans hb0' hb.1)
  -- LMS
  have hlv0 : 0 ≤ lv r g b := by unfold lv; linarith
  have hmv0 : 0 ≤ mv r g b := by unfold mv; linarith
  have hsv0 : 0 ≤ sv r g b := by unfold sv; linarith
  have hl0r : ((c.l0 : ℚ) : ℝ) ≤ lv r g b := by simp only [CertA.l0, lv]; push_cast; linarith
  have hl1r : lv r g b ≤ ((c.l1 : ℚ) : ℝ) := by simp only [CertA.l1, lv]; push_cast; linarith
  have hm0r : ((c.m0 : ℚ) : ℝ) ≤ mv r g b := by simp only [CertA.m0, mv]; push_cast; linarith
  have hm1r : mv r g b ≤ ((c.m1 : ℚ) : ℝ) := by simp only [CertA.m1, mv]; push_cast; linarith
  have hs0r : ((c.s0 : ℚ) : ℝ) ≤ sv r g b := by simp only [CertA.s0, sv]; push_cast; linarith
  have hs1r : sv r g b ≤ ((c.s1 : ℚ) : ℝ) := by simp only [CertA.s1, sv]; push_cast; linarith
  -- cube roots
  have cl0 := cbrt_lo hlv0 hl0r hl0
  have cl1 := cbrt_hi hlv0 hl1r hl1p hl1
  have cm0 := cbrt_lo hmv0 hm0r hm0
  have cm1 := cbrt_hi hmv0 hm1r hm1p hm1
  have cs0 := cbrt_lo hsv0 hs0r hs0
  have cs1 := cbrt_hi hsv0 hs1r hs1p hs1
  -- Oklab a, b
  have ha0 : ((c.a0 : ℚ) : ℝ) ≤ oa r g b := by simp only [CertA.a0, oa]; push_cast; linarith
  have ha1 : oa r g b ≤ ((c.a1 : ℚ) : ℝ) := by simp only [CertA.a1, oa]; push_cast; linarith
  have hb0r : ((c.b0 : ℚ) : ℝ) ≤ ob r g b := by simp only [CertA.b0, ob]; push_cast; linarith
  have hb1r : ob r g b ≤ ((c.b1 : ℚ) : ℝ) := by simp only [CertA.b1, ob]; push_cast; linarith
  -- chroma
  have hClo : (c.c0 : ℝ) ≤ Real.sqrt (oa r g b ^ 2 + ob r g b ^ 2) := by
    rcases hC0 with h | h
    · exact le_trans (by exact_mod_cast h) (Real.sqrt_nonneg _)
    · have h' := (Rat.cast_le (K := ℝ)).mpr h
      push_cast at h'
      exact le_trans (le_abs_self _) (Real.abs_le_sqrt
        (le_trans h' (add_le_add (sqLo_le ha0 ha1) (sqLo_le hb0r hb1r))))
  have hChi : Real.sqrt (oa r g b ^ 2 + ob r g b ^ 2) ≤ (c.c1 : ℝ) := by
    have h' := (Rat.cast_le (K := ℝ)).mpr hC1
    push_cast at h'
    have hc1 : (0 : ℝ) ≤ c.c1 := by exact_mod_cast hC1p
    calc Real.sqrt (oa r g b ^ 2 + ob r g b ^ 2) ≤ Real.sqrt ((c.c1 : ℝ) ^ 2) :=
          Real.sqrt_le_sqrt (le_trans (add_le_add (le_sqHi ha0 ha1) (le_sqHi hb0r hb1r)) h')
      _ = c.c1 := Real.sqrt_sq hc1
  -- exponent
  have hQpos : (0 : ℝ) < c.Q := by exact_mod_cast hQ
  have heLo : ((c.eLo : ℚ) : ℝ) ≤ expo r g b := by
    simp only [CertA.eLo, expo, weight, cosθ, sinθ]; push_cast; nlinarith
  have heHi : expo r g b ≤ ((c.eHi : ℚ) : ℝ) := by
    simp only [CertA.eHi, expo, weight, cosθ, sinθ]; push_cast; nlinarith
  have he' : (c.nLo : ℝ) / c.Q ≤ expo r g b := by
    have := (Rat.cast_le (K := ℝ)).mpr hne
    push_cast at this
    linarith
  have he'pos : (0 : ℝ) < (c.nLo : ℝ) / c.Q := div_pos (by exact_mod_cast hn) hQpos
  have hexpo0 : 0 ≤ expo r g b := le_trans he'pos.le he'
  -- lightness
  have hLc0 : 0 ≤ okL r g b := by rw [okL_eq]; exact le_max_left _ _
  have hLH0' : (0 : ℝ) ≤ c.LH := by exact_mod_cast hLH0
  have hLhi : okL r g b ≤ (c.LH : ℝ) := by
    have h' := (Rat.cast_le (K := ℝ)).mpr hLH
    simp only [CertA.Lhi] at h'
    push_cast at h'
    rw [okL_eq]
    exact max_le hLH0' (by linarith)
  have hV0' : (0 : ℝ) ≤ c.V := by exact_mod_cast hV0
  -- L^exp ≤ V
  have hP : okL r g b ^ expo r g b ≤ (c.V : ℝ) := by
    by_cases hLH1 : c.LH ≤ 1
    · have hV := (Rat.cast_le (K := ℝ)).mpr (hVlo hLH1)
      push_cast at hV
      have hL1 : okL r g b ≤ 1 := le_trans hLhi (by exact_mod_cast hLH1)
      calc okL r g b ^ expo r g b ≤ okL r g b ^ ((c.nLo : ℝ) / c.Q) := by
            rcases hLc0.eq_or_lt with h0 | h0
            · rw [← h0, Real.zero_rpow (by linarith), Real.zero_rpow he'pos.ne']
            · exact Real.rpow_le_rpow_of_exponent_ge h0 hL1 he'
        _ ≤ (c.LH : ℝ) ^ ((c.nLo : ℝ) / c.Q) := Real.rpow_le_rpow hLc0 hLhi he'pos.le
        _ ≤ c.V := rpow_le_of_pow (p := c.nLo) (q := c.Q) hQ hLH0' hV0'
            (div_mul_cancel₀ _ hQpos.ne') hV
    · push_neg at hLH1
      obtain ⟨heH, hV⟩ := hVhi hLH1
      have hV' := (Rat.cast_le (K := ℝ)).mpr hV
      push_cast at hV'
      have hee : expo r g b ≤ (c.nHi : ℝ) / c.Q := by
        have := (Rat.cast_le (K := ℝ)).mpr heH
        push_cast at this
        linarith
      have hLH1' : (1 : ℝ) ≤ c.LH := by exact_mod_cast hLH1.le
      have he''0 : (0 : ℝ) ≤ (c.nHi : ℝ) / c.Q := le_trans hexpo0 hee
      have hstep : okL r g b ^ expo r g b ≤ (c.LH : ℝ) ^ ((c.nHi : ℝ) / c.Q) := by
        rcases le_total (okL r g b) 1 with hL1 | hL1
        · exact le_trans (Real.rpow_le_one hLc0 hL1 hexpo0) (Real.one_le_rpow hLH1' he''0)
        · exact le_trans (Real.rpow_le_rpow_of_exponent_le hL1 hee)
            (Real.rpow_le_rpow hLc0 hLhi he''0)
      exact le_trans hstep (rpow_le_of_pow (p := c.nHi) (q := c.Q) hQ hLH0' hV0'
        (div_mul_cancel₀ _ hQpos.ne') hV')
  -- numerator
  have hP0 : 0 ≤ okL r g b ^ expo r g b := Real.rpow_nonneg hLc0 _
  have hY3 : Ylt r g b ≤ (c.V : ℝ) ^ 3 := pow_le_pow_left₀ hP0 hP 3
  have hYlt0 : 0 ≤ Ylt r g b := pow_nonneg hP0 3
  have hD0' : (0 : ℝ) ≤ c.D := by exact_mod_cast hD0
  have hnum : (Ylt r g b + 1 / 20) ^ ((11 : ℝ) / 10) ≤ (c.D : ℝ) := by
    apply rpow_le_of_pow (p := 11) (q := 10) (by norm_num) (by linarith) hD0' (by norm_num)
    have h' := (Rat.cast_le (K := ℝ)).mpr hD
    push_cast at h'
    exact le_trans (pow_le_pow_left₀ (by linarith) (by linarith) 11) h'
  -- final division
  have hY : ((c.yLo : ℚ) : ℝ) ≤ wcagY r g b := by
    simp only [CertA.yLo, wcagY]; push_cast; linarith
  have hy0' : (0 : ℝ) < ((c.yLo : ℚ) : ℝ) + 1 / 20 := by
    have := (Rat.cast_lt (K := ℝ)).mpr hy0
    push_cast at this ⊢
    linarith
  have hfin' := (Rat.cast_le (K := ℝ)).mpr hfin
  push_cast at hfin'
  have hTq := TqA_le_TA
  push_cast at hTq
  unfold Al
  rw [div_le_iff₀ (by linarith)]
  calc (Ylt r g b + 1 / 20) ^ ((11 : ℝ) / 10) ≤ c.D := hnum
    _ ≤ (10072921147119728 / 10000000000000000 : ℝ) * (((c.yLo : ℚ) : ℝ) + 1 / 20) := by
        simp only [CertA.yLo] at hfin' ⊢; push_cast at hfin' ⊢; linarith
    _ ≤ TA * (wcagY r g b + 1 / 20) :=
        mul_le_mul hTq (by linarith) hy0'.le (le_trans (by norm_num) hTq)

/-! ## Boxes and coverage -/

/-- A(l) ≤ T_A at every colour of the box. -/
def GoodA (x : Box) : Prop :=
  ∀ r g b : ℝ, ((x.rlo : ℝ) ≤ r ∧ r ≤ x.rhi) → ((x.glo : ℝ) ≤ g ∧ g ≤ x.ghi) →
    ((x.blo : ℝ) ≤ b ∧ b ≤ x.bhi) → Al r g b ≤ TA

theorem goodA_of_cert (c : CertA) (h : c.OK) :
    GoodA ⟨c.rlo, c.rhi, c.glo, c.ghi, c.blo, c.bhi⟩ :=
  fun r g b hr hg hb => certA_sound c h r g b hr hg hb

theorem goodA_split_r {rlo rhi glo ghi blo bhi : ℚ} (mid : ℚ)
    (h1 : GoodA ⟨rlo, mid, glo, ghi, blo, bhi⟩) (h2 : GoodA ⟨mid, rhi, glo, ghi, blo, bhi⟩) :
    GoodA ⟨rlo, rhi, glo, ghi, blo, bhi⟩ := by
  intro r g b hr hg hb
  rcases le_total r mid with h | h
  · exact h1 r g b ⟨hr.1, h⟩ hg hb
  · exact h2 r g b ⟨h, hr.2⟩ hg hb

theorem goodA_split_g {rlo rhi glo ghi blo bhi : ℚ} (mid : ℚ)
    (h1 : GoodA ⟨rlo, rhi, glo, mid, blo, bhi⟩) (h2 : GoodA ⟨rlo, rhi, mid, ghi, blo, bhi⟩) :
    GoodA ⟨rlo, rhi, glo, ghi, blo, bhi⟩ := by
  intro r g b hr hg hb
  rcases le_total g mid with h | h
  · exact h1 r g b hr ⟨hg.1, h⟩ hb
  · exact h2 r g b hr ⟨h, hg.2⟩ hb

theorem goodA_split_b {rlo rhi glo ghi blo bhi : ℚ} (mid : ℚ)
    (h1 : GoodA ⟨rlo, rhi, glo, ghi, blo, mid⟩) (h2 : GoodA ⟨rlo, rhi, glo, ghi, mid, bhi⟩) :
    GoodA ⟨rlo, rhi, glo, ghi, blo, bhi⟩ := by
  intro r g b hr hg hb
  rcases le_total b mid with h | h
  · exact h1 r g b hr hg ⟨hb.1, h⟩
  · exact h2 r g b hr hg ⟨h, hb.2⟩

/-! ## Link to `FP0.lean` -/

/-- `TA` is A(white) · σ in `FP0.lean`'s terms, at POL_K = 1.1 and CAP = 20.9. -/
theorem TA_eq : TA = Okca.A (11 / 10) 1 1 * Real.sqrt (21 / 20.9) := by
  unfold TA Okca.A
  have h105 : (1 : ℝ) + 0.05 = 21 / 20 := by norm_num
  have hpos : (0 : ℝ) < 21 / 20 := by norm_num
  rw [h105, show (11 / 10 : ℝ) = 1 + 1 / 10 by norm_num, Real.rpow_add hpos, Real.rpow_one,
    show (21 / 20.9 : ℝ) = 21 / (209 / 10) by norm_num]
  congr 1
  field_simp

/-- `GoodA` on the whole cube is lemma (L-A) in the form `fp0_step5` takes. -/
theorem lemmaA_of_good (h : GoodA ⟨0, 1, 0, 1, 0, 1⟩) (r g b : ℝ)
    (hr : 0 ≤ r ∧ r ≤ 1) (hg : 0 ≤ g ∧ g ≤ 1) (hb : 0 ≤ b ∧ b ≤ 1) :
    Okca.A (11 / 10) (Ylt r g b) (wcagY r g b) ≤
      Okca.A (11 / 10) 1 1 * Real.sqrt (21 / 20.9) := by
  rw [← TA_eq]
  have := h r g b (by simpa using hr) (by simpa using hg) (by simpa using hb)
  unfold Al at this
  unfold Okca.A
  convert this using 2 <;> norm_num

end Okca.LemmaA
