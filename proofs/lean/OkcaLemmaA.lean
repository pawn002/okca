/-
Lemma (L-A) over the whole sRGB cube, machine-checked.

`OkcaLemmaA.Root` is generated (`npm run fp0:lean-export -- --all`): one
certificate per box, checked by the kernel, and one split per internal node.
Its root theorem is `GoodA` on the unit cube; `lemmaA_of_good` restates it in
`FP0.lean`'s terms.
-/
import OkcaLemmaA.Root

namespace Okca.LemmaA

open Okca.LemmaB

/-- (L-A): A(l) ≤ A(white) · σ for every sRGB colour l, at POL_K = 1.1 and
CAP = 20.9, with A on Step 3's penalised lighter proxy (L^exp)^3. -/
theorem lemmaA (r g b : ℝ) (hr : 0 ≤ r ∧ r ≤ 1) (hg : 0 ≤ g ∧ g ≤ 1) (hb : 0 ≤ b ∧ b ≤ 1) :
    Okca.A (11 / 10) (Ylt r g b) (wcagY r g b) ≤
      Okca.A (11 / 10) 1 1 * Real.sqrt (21 / 20.9) :=
  lemmaA_of_good Gen.n_ r g b hr hg hb

end Okca.LemmaA
