# OKCA proofs in Lean 4

**Status: builds.** Every theorem is fully proved: `#print axioms` lists only
Lean's standard three (`propext`, `Classical.choice`, `Quot.sound`), no `sorry`.
Mathlib is pinned by `lake-manifest.json`.

`OkcaProofs/FP0.lean` formalises the algebraic skeleton of
[`docs/FP0_PROOF.md`](../../docs/FP0_PROOF.md): the anchor identity (§2), the
reduction of OKCA ≤ WCAG to the two single-colour lemmas (§1, §4, §8), and the
Step 4, Step 6 and scatter-veil arguments (§5–§7). The two lemmas (L-A) and
(L-B) are hypotheses, discharged by `npm run fp0`.

## Build

```sh
# install elan: https://github.com/leanprover/elan
cd proofs/lean
lake exe cache get   # prebuilt Mathlib
lake build
```

The proofs are about real numbers, not JavaScript floats: they show the model in
`FP0_PROOF.md` is sound, not that `src/index.ts` implements it exactly.

CI (`.github/workflows/lean.yml`) builds the project whenever `proofs/lean/`
changes, and `scripts/CheckAxioms.lean` fails the job if any main theorem uses
`sorry` or a non-standard axiom.
