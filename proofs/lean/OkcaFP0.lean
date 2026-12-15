/-
FP=0 for every pair of sRGB colours, machine-checked end to end.

`fp0_published` (OkcaProofs/FP0.lean) reduces the published score's bound to
lemmas (L-A) and (L-B); `lemmaA` and `lemmaB` prove them over the whole sRGB
cube from the generated box certificates. Build with
`npm run fp0:lean-export -- --all` and `lake build OkcaFP0`.
-/
import OkcaLemmaA
import OkcaLemmaB

namespace Okca

open Okca.LemmaB Okca.LemmaA

/-- OKCA ≤ WCAG for any sRGB lighter colour (rl, gl, bl) and darker colour
(rd, gd, bd), at POL_K = 1.1 and CAP = 20.9. The score uses Step 3's penalised
lighter proxy and any darker proxy Pd' at least L³ (Step 4's induction and lift
only raise it), and takes a minimum with any ceiling (Step 6). -/
theorem fp0_srgb (rl gl bl rd gd bd Pd' ceiling : ℝ)
    (hrl : 0 ≤ rl ∧ rl ≤ 1) (hgl : 0 ≤ gl ∧ gl ≤ 1) (hbl : 0 ≤ bl ∧ bl ≤ 1)
    (hrd : 0 ≤ rd ∧ rd ≤ 1) (hgd : 0 ≤ gd ∧ gd ≤ 1) (hbd : 0 ≤ bd ∧ bd ≤ 1)
    (hlift : okL rd gd bd ^ 3 ≤ Pd') :
    min (okca (11 / 10) 20.9 (Ylt rl gl bl) Pd') ceiling ≤
      wcag (wcagY rl gl bl) (wcagY rd gd bd) := by
  have hY {r g b : ℝ} (hr : 0 ≤ r ∧ r ≤ 1) (hg : 0 ≤ g ∧ g ≤ 1) (hb : 0 ≤ b ∧ b ≤ 1) :
      0 ≤ wcagY r g b := by
    have := lin_nonneg hr.1; have := lin_nonneg hg.1; have := lin_nonneg hb.1
    unfold wcagY; positivity
  have hLd : 0 ≤ okL rd gd bd := by rw [okL_eq]; exact le_max_left _ _
  have hLl : 0 ≤ okL rl gl bl := by rw [okL_eq]; exact le_max_left _ _
  exact fp0_published (11 / 10) 20.9 (Real.sqrt (21 / 20.9)) ceiling (Ylt rl gl bl)
    (okL rd gd bd ^ 3) Pd' (wcagY rl gl bl) (wcagY rd gd bd) (by norm_num) (by norm_num)
    (Real.sq_sqrt (by norm_num)) (pow_nonneg (Real.rpow_nonneg hLl _) 3) (pow_nonneg hLd 3)
    hlift (hY hrl hgl hbl) (hY hrd hgd hbd)
    (lemmaA rl gl bl hrl hgl hbl) (lemmaB rd gd bd hrd hgd hbd)

end Okca
