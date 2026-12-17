# OKCA proofs in Lean 4

**Status: builds.** Every theorem is fully proved: `#print axioms` lists only
Lean's standard three (`propext`, `Classical.choice`, `Quot.sound`), no `sorry`.
Mathlib is pinned by `lake-manifest.json`.

`OkcaProofs/FP0.lean` formalises the algebraic skeleton of
[`docs/FP0_PROOF.md`](../../docs/FP0_PROOF.md): the anchor identity (§2), the
reduction of OKCA ≤ WCAG to the two single-colour lemmas (§1, §4, §8), and the
Step 4, Step 6 and scatter-veil arguments (§5–§7). The two lemmas (L-A) and
(L-B) are hypotheses there, proved below.

## FP=0 end to end

`OkcaFP0.lean` proves `fp0_srgb`: for any lighter and darker sRGB colour, the
published score (Step 4's lifted darker proxy, Step 6's minimum) is at most the
WCAG ratio, at `POL_K` = 1.1 and `CAP` = 20.9. It feeds two lemmas into
`fp0_published`:

- `lemmaA` (`OkcaLemmaA.lean`): A(l) ≤ A(white) · σ for every sRGB colour, with
  Step 3's penalised lighter proxy. Model and certificate checks in
  `OkcaProofs/LemmaABox.lean`.
- `lemmaB` (`OkcaLemmaB.lean`): B(d) ≤ B(black) · σ for every sRGB colour, on the
  plain L³ darker proxy. Model and certificate checks in
  `OkcaProofs/LemmaBBox.lean`.

Each lemma is proved box by box. `npm run fp0:lean-export -- --all` splits the
cube with the TS verifier's interval ops and writes one certificate per box:
the floats computed for the non-rational steps (sRGB curve, cube roots, chroma,
the 1.1 power) and, for lemma A, the exponent's bounds as fractions n/Q. Lean
checks each step exactly by comparing whole-number powers (c ≤ x^(p/q) from
c^q ≤ x^p) with `decide +kernel`, so nothing rests on floats or compiled code.
Split lemmas join the boxes into the whole cube.

| | boxes | parts | check time |
|---|---:|---:|---|
| lemma A | 83,003 | 87 | about 3.6 CPU-hours |
| lemma B | 135,831 | 144 | about 3.3 CPU-hours |

The generated `OkcaLemmaA/` and `OkcaLemmaB/` (about 190 MB) are not committed.
`OkcaProofs/LemmaASamples.lean` and `LemmaBSamples.lean` hold five sample boxes
each, checked by the default build.

The model follows `src/index.ts`: L clamped at 0, cos θ_L and sin θ_L as the
doubles production computes, no clamp on the opponent weight. It holds its own
copy of OKCA's constants, so a retune must update it.

## The published score

`OkcaProofs/Score.lean` models all of `contrast()` (default observer): Steps 1–6
and the final clamp, before rounding to one decimal. It proves:

- `score_range`: every score lies in [1, 21].
- `white_black`, `black_white`: white and black score in [20.86, 20.9], both
  ways round, so both publish as 20.9.
- `white_grey`, `grey_white`: white and `#767676` score in [3.855, 3.9], both
  ways round, so both publish as 3.9.
- `score_swap`: swapping foreground and background leaves the score unchanged
  when both colours' Oklab L is at least `IND_REF_L` (`#767676`'s), for any
  colours, chromatic included.
- `score_polarity`: light on dark never scores above dark on light for the same
  pair. Swapping changes only the lightness background induction reads, and a
  darker background can only lower the score.

Black's Oklab values are exactly 0, white's are within 10⁻⁷ of (1, 0, 0), and a
grey's are white's scaled by ∛lin(x), so the anchors need no box search: a few
rational bounds per step suffice, and the file builds in seconds.

`src/__tests__/lean-constants.spec.ts` fails if any constant in the Lean model
(here or in the lemma files) differs from `src/index.ts` or `src/transforms.ts`.

## Build

```sh
# install elan: https://github.com/leanprover/elan
cd proofs/lean
lake exe cache get   # prebuilt Mathlib
lake build              # FP0 skeleton, box models, samples, score (minutes)
npm run fp0:lean-export -- --all   # from the repo root
lake build OkcaFP0      # both lemmas and fp0_srgb (about 7 CPU-hours)
```

The proofs are about real numbers, not JavaScript floats: they show the model in
`FP0_PROOF.md` is sound, not that `src/index.ts` implements it exactly.

CI (`.github/workflows/lean.yml`) runs the quick build on pull requests that
change the proofs, the exporter or `scripts/interval.ts`, and the full
`OkcaFP0` build (about 2 hours) when such changes reach `main`, or on demand
from the Actions tab (Lean proofs → Run workflow). Run it on demand before
merging a change to the proofs. `scripts/CheckAxioms.lean` and
`scripts/CheckFP0.lean` fail a run if a main theorem uses `sorry` or a
non-standard axiom.
