/-
Lemma (L-B) over the whole sRGB cube, machine-checked.

`OkcaLemmaB.Root` is generated from the TS verifier's split tree
(`npm run fp0:lean-export -- --all`): one certificate per certified box, checked
by the kernel, and one split per internal node. Its root theorem is `Good` on
the unit cube; `lemmaB_of_good` restates it in `FP0.lean`'s terms.
-/
import OkcaLemmaB.Root

namespace Okca.LemmaB

/-- (L-B): B(d) ≤ B(black) · σ for every sRGB colour d, at POL_K = 1.1 and
CAP = 20.9, with B on the plain L³ darker proxy. -/
theorem lemmaB (r g b : ℝ) (hr : 0 ≤ r ∧ r ≤ 1) (hg : 0 ≤ g ∧ g ≤ 1) (hb : 0 ≤ b ∧ b ≤ 1) :
    Okca.B (11 / 10) (okL r g b ^ 3) (wcagY r g b) ≤
      Okca.B (11 / 10) 0 0 * Real.sqrt (21 / 20.9) :=
  lemmaB_of_good Gen.n_ r g b hr hg hb

end Okca.LemmaB
