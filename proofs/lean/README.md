# OKCA proofs in Lean 4

**Status: draft, not yet compiled.** The toolchain could not be installed in the
session that wrote it, so expect small fixes (Mathlib lemma names) on first build.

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
