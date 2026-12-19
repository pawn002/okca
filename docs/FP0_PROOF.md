# FP=0 — guaranteed by construction

**Status: proven.** $\text{OKCA} \le \text{WCAG}$ for every sRGB pair is an
**exact algebraic identity** plus **two single-colour lemmas verified by interval
arithmetic**, with no residual cases. Reproduce:
`npm run fp0` (certifies with **0 uncertified boxes**). The whole proof is also
machine-checked in Lean 4 (`proofs/lean`): both lemmas box by box (§4), and the
argument from them to the published score (§1–§8). Its final theorem,
`fp0_srgb`, states $\text{OKCA} \le \text{WCAG}$ for every pair of sRGB
colours.

Constants: `POL_K` = 1.100, `CHROMA_K` = 0.22, `CAP` = 20.9 (both polarities),
`IND_Z` = 1.48, `IND_REF_L` = 0.5658, `OPP_THETA_L` = 9.4°, `OPP_THETA_D` = 267°,
`OPP_K_D` = 0.065, `FLARE` = 0.10, `FLARE_K` = 1.5, and for the scatter observer
`SCATTER_K` = 0.155.

The lighter proxy $Y_{\text{lighter}}$ below is Step 3's, whose exponent is driven
by the opponent-axis weight $w_L = (C + a \cos\theta_L + b \sin\theta_L)/2$, not by
chroma $C$ alone (§4 verifies lemma A under it).

The proof below is stated for the step-5 score with the darker proxy
$L_{\text{darker}}^{3}$. Two other steps can only lower the score, so the
bound carries over to the published score. Step 4's background induction and
opponent-axis lift raise the darker proxy to $L_{\text{darker}}^{3s/e_D}$ with
$3s/e_D \le 3$ (§5). Step 6, the
flare-robustness ceiling, takes a minimum with the step-5 score (§6).

## 1. Algebraic reduction

The step-5 score is

$$\text{OKCA} = \text{CAP} \cdot \left(\frac{r_{\text{raw}}}{21}\right)^{k}, \qquad r_{\text{raw}} = \frac{Y_{\text{lighter}} + 0.05}{Y_{\text{darker}} + 0.05},$$

where $Y_{\text{lighter}} = \left(L_{\text{lighter}}^{\text{exp}}\right)^{3}$ is
the chroma-penalised lighter proxy, $Y_{\text{darker}} = L_{\text{darker}}^{3}$,
$k =$ `POL_K`, and $\text{CAP} =$ `CAP`, the same in both polarities. Writing $Y_l$ and $Y_d$ for the **WCAG** luminances of the
lighter and darker elements,

$$r_{\text{WCAG}} = \frac{Y_l + 0.05}{Y_d + 0.05}.$$

Rearranging separates the two elements:

$$\text{OKCA} \le \text{WCAG} \iff \frac{\text{CAP}}{21^{k}} \cdot A(l) \cdot B(d) \le 1,$$

$$A(l) = \frac{\left(Y_{\text{lighter}} + 0.05\right)^{k}}{Y_l + 0.05}, \qquad B(d) = \frac{Y_d + 0.05}{\left(Y_{\text{darker}} + 0.05\right)^{k}},$$

where $A$ depends on the **lighter element only** and $B$ on the **darker element
only**.

## 2. The exact identity

At the achromatic anchors, for **any** $k$:

$$\begin{aligned}
21^{1-k} \cdot A(\text{white}) \cdot B(\text{black})
  &= 21^{1-k} \cdot 1.05^{k-1} \cdot 0.05^{1-k} \\
  &= (21 \cdot 0.05)^{1-k} \cdot 1.05^{k-1} \\
  &= 1.05^{1-k} \cdot 1.05^{k-1} = 1,
\end{aligned}$$

since $21 \cdot 0.05 = 1.05$.

(Verified to $10^{-12}$ by `npm run fp0`.) $A$ is maximised over sRGB at white,
$B$ at black — confirmed by a full-gamut search: $\max A = A(\text{white})$,
$\max B = B(\text{black})$.

## 3. The lowered cap gives the lemmas slack

With $\text{CAP} = 21$ the bound at the anchor is $21/21 = 1$ — **tight**. Each
lemma would then hold with equality at its anchor, $A$ at white and $B$ at black,
and interval arithmetic cannot certify a box whose bound touches its target.
Setting **`CAP` $= 20.9 < 21$** — write $c$ for this cap — makes the anchor
value

$$\frac{c}{21^{k}} \cdot A(\text{white}) \cdot B(\text{black}) = \frac{c}{21} = 0.99524 < 1.$$

§4 spends this margin as a slack factor $\sigma = \sqrt{21/c}$ on each lemma, so
the boxes at white and black certify along with every other, in both polarities,
since both use the same cap. The guarantee is $\text{OKCA} \le \text{WCAG}$. The
slackened lemmas multiply back to a bound of exactly 1 (§4), so they do not
certify a strict margin for every pair.

## 4. Reduction to two verified lemmas

$A \ge 0$, $B \ge 0$, and the identity give: the pair inequality follows from

$$\begin{aligned}
\text{(L-A)} \quad & A(l) \le A(\text{white}) \cdot \sigma && \text{for all sRGB } l, \\
\text{(L-B)} \quad & B(d) \le B(\text{black}) \cdot \sigma && \text{for all sRGB } d,
\end{aligned}$$

with $\sigma = \sqrt{21 / c} = 1.00239$, since then

$$\frac{c}{21^{k}} \cdot A \cdot B \le \frac{c}{21^{k}} \cdot A(\text{white}) \cdot B(\text{black}) \cdot \sigma^{2} = \frac{c}{21} \cdot \frac{21}{c} = 1.$$

`scripts/fp0-proof.ts` branch-and-bounds each
lemma over the sRGB cube with sound outward-rounded interval arithmetic
(`scripts/interval.ts`, exact Ottosson OKLab matrices + the WCAG luminance
formula; enclosures validated to contain production values). A box is certified
when `A.hi ≤ target` (resp. `B.hi ≤ target`) — the bound then holds for **every
point** in that continuum.

Result (`npm run fp0`):

| lemma | boxes visited | certified leaves | equality corners | **uncertified** |
|-------|------:|----------:|-----------------:|----------------:|
| $A(l) \le A(\text{white}) \cdot \sigma$ | 115,693 | 57,847 | 0 | **0** |
| $B(d) \le B(\text{black}) \cdot \sigma$ | 271,661 | 135,831 | 0 | **0** |

Every visited box is either certified or split in two, so the certified leaves
cover the cube.

Lemma A is run under Step 3's linear opponent-axis penalty. The verifier encloses
$w_L$ from the enclosures of $a$ and $b$, clamped at $0$; the clamp is exact, since
$|a \cos\theta + b \sin\theta| \le C$. Every leaf certifies. The penalty matters
here as well as for colour vision: with no penalty at all, lemma A does not
certify.

Every sRGB point is certified; the slack $\sigma > 1$ from the lowered cap lets even
the anchors certify, so no neighbourhood is excluded.

**Both lemmas in Lean.** `npm run fp0:lean-export -- --all` splits the sRGB cube
with the verifier's interval operations and splitting rule, and writes a
certificate for each box: the floats computed for the steps that are not
rational functions (the sRGB curve, the cube roots, chroma, the power $k$), and
for lemma A the exponent's bounds as fractions. Lemma B takes the verifier's
135,831 leaves unchanged; lemma A takes 83,003, more than the verifier's 57,847,
because the exporter splits a box further wherever its rational certificate is
too loose to pass. Lean re-checks every
box in exact rational arithmetic, bounding each non-rational step by comparing
whole-number powers, and joins the boxes through the splits into each lemma over
the whole cube (`lake build OkcaFP0`). Both lemmas therefore rest on Lean's
kernel alone, not on `scripts/interval.ts` or floating point.

The Lean model of $A$ follows `src/index.ts`: $L$ clamped at 0, no clamp on
$w_L$, and $\cos\theta_L$, $\sin\theta_L$ as the double values production
computes. Where a box's bound on $L$ exceeds 1, raising the exponent raises
$L^{\text{exp}}$, so the check there uses the exponent's upper bound; the TS
verifier instead clamps $L$ at 1, which is right for sRGB but not proved there.

## 5. Step 4 keeps the bound

Step 4 replaces the darker proxy with

$$
Y_{\text{darker}} = L_{\text{darker}}^{3s/e_D}, \qquad s = \min\left(1, \frac{1.48 + L_{\text{bg}}^{1.5}}{1.48 + L_{\text{ref}}^{1.5}}\right) \le 1, \qquad e_D \ge 1,
$$

where $s$ is background induction and $e_D = 1 + K_D \cdot w_D / 0.15$ is the
opponent-axis lift. For $L_{\text{darker}} \in [0, 1]$, $3s/e_D \le 3$ gives
$L_{\text{darker}}^{3s/e_D} \ge L_{\text{darker}}^{3}$.
In $B(d)$ the darker proxy appears only in the denominator, raised to $k > 0$,
so $B(d)$ can only fall. Lemma (L-B) therefore holds a fortiori. Lemma (L-A)
does not involve the darker element. The identity, the
slack and the conclusion below apply unchanged. No new lemma is needed.

## 6. Step 6 inherits the bound

The published score is

$$\text{score} = \min\left(\text{OKCA}, \text{ceiling}\right) \le \text{OKCA},$$

where the ceiling is the flare-robustness term of step 6
([`OKCA_DESIGN.md`](OKCA_DESIGN.md) §7). It is computed on the plain $L^3$ proxies, not on Step 4's induced and lifted one. Whatever value the ceiling takes, a
minimum never exceeds either argument. So every bound proved here for the
step-5 score, including Step 4's, holds for the published score, with no new lemma. Rounding to
one decimal place is monotone and preserves it as well.

## 7. The scatter observer inherits the bound

The experimental scatter observer adds a veil $v = k_s L_{\text{bg}}^{3} \ge 0$, with $k_s$ = `SCATTER_K`,
to both patches of the raw ratio. For $Y_{\text{lighter}} \ge Y_{\text{darker}}$,

$$
\frac{Y_{\text{lighter}} + 0.05 + v}{Y_{\text{darker}} + 0.05 + v} \le \frac{Y_{\text{lighter}} + 0.05}{Y_{\text{darker}} + 0.05},
$$

so with the same $k$ and cap its step-5 score is at most the default one, and
everything above applies. It keeps `POL_K` = 1.100. Holding the 3.9 anchor
under the veil would need $k \approx 1.037$, and at that $k$ lemma A does not
certify (`OKCA_POL_K=1.037 npm run fp0`).

## 8. Conclusion

For every ordered sRGB pair:

$$\frac{c}{21^{k}} \cdot A(l) \cdot B(d) \le \frac{c}{21^{k}} \cdot A(\text{white}) \cdot B(\text{black}) \cdot \sigma^{2} = \frac{c}{21} \cdot \frac{21}{c} = 1,$$

hence $\text{OKCA} \le \text{WCAG}$, and by §5–§7 the published score is no
higher, for either observer.

**FP = 0 is guaranteed by construction across the full sRGB gamut**, for
chromatic and achromatic pairs alike. The argument depends only on the
closed-form structure and re-runs via `npm run fp0` after any constant change,
so it is robust to future retuning. The Lean model holds its own copy of the
constants, so a retune updates it too; `lean-constants.spec.ts` fails until
the Lean model and the TS verifier match production exactly. CI (`.github/workflows/lean.yml`) builds
the Lean sample boxes on pull requests that touch the proofs and runs the full
Lean proof when those changes reach `main` or on demand; a sampled invariant
test (`fp0-invariant.spec.ts`) runs on every change.

### Scope

- **sRGB inputs.** Wide-gamut (`oklch()` outside sRGB, P3/Rec.2020) is not
  covered — the lemma search is over the sRGB cube; re-run over the wider domain
  to extend.
- The lowered `CAP` means white-on-black and black-on-white = **20.9** (not 21). This is the
  deliberate cost of a guarantee certified over the whole cube, anchors included; see the scale note in
  `README.md` / `OKCA_DESIGN.md`.
