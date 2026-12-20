# OKCA — History

How OKCA got to where it is, and where it is going next. The other documents
describe the algorithm as it stands. This one keeps the path: what was tried,
kept and dropped, and why.

Every chapter links the issue that tracked the work. From 3.0 on, each line of
research also has its own git branch, merged into the release explicitly, so
the repository's history holds the same record.

---

## 0.x: an OKLCH-native contrast ratio (March 2026)

OKCA started from one question: can a contrast ratio be computed in OKLCH, a
modern perceptual colour space, and never approve a pair that WCAG 2.x rejects?

The first release replaced WCAG's luminance with lightness from Oklab and
penalised saturated light colours. WCAG scores hot pink on near-black 6.6, a
comfortable AA pass, though designers routinely judge it inadequate. The release
also carried a green-hue correction, patching one region of the hue circle where
the two models disagreed.

## 1.0: polarity, and the end of hue patches (April 2026)

1.0 gave the two polarities different caps
([#8](https://github.com/pawn002/okca/issues/8)): light-on-dark 21,
dark-on-light 20, on the premise that light text on a dark background carries
more contrast than the reverse. From then on `contrast(fg, bg)` and
`contrast(bg, fg)` could differ. 3.0 reversed that premise (below).

It also removed the green correction. With no hue-specific code left, OKCA was a
pure Oklab model, and every later change has kept it that way. And it accepted
Oklab and OKLCH colours directly
([#10](https://github.com/pawn002/okca/issues/10)), so they no longer had to
round-trip through hex.

[#11](https://github.com/pawn002/okca/issues/11) proposed a font-size table,
mapping contrast to minimum text size the way WCAG's normal and large text do.
1.0 left it out.

## 2.0: proving the guarantee for colours (July 2026)

Through 1.x, OKCA could prove "zero false passes" only for greys. For colours it
relied on sampling ([#14](https://github.com/pawn002/okca/issues/14)).

2.0 recalibrated the algorithm so the guarantee could be proven for every sRGB
colour pair. The proof combines an exact algebraic identity with two
single-colour bounds checked by interval arithmetic, which covers the space
between sample points as well as the points. The light-on-dark cap dropped from
21 to 20.9, meant to keep OKCA strictly below WCAG; the Lean chapter below
corrects that claim. A CI test checks the bound on every push
([#15](https://github.com/pawn002/okca/issues/15)).

## 2.0.3: retracting a claim (August 2026)

The docs had said white on `#767676`, WCAG's own boundary pair, "is not
production-ready in most real designs." A threshold experiment
([#22](https://github.com/pawn002/okca/issues/22)) tested that. The same
observer judged body text shippable at 5.2 at one screen brightness and at 2.8
at another, in the same room and session. OKCA scores the pair 3.9, between the
two, so ordinary viewing conditions flip the verdict.

2.0.3 withdrew the claim and replaced it with the one the measurement supports:
a pair sitting on the AA line has no margin against the conditions it will be
read in, which argues for a floor above the line. The docs also began to say
that OKCA does not model viewing conditions.

---

## 3.0: the dark-background research (October–November 2026)

3.0 began with a complaint: mid-tone text on near-black backgrounds scored too
generously compared with other modern contrast methods. Working through it took
six issues and reversed three earlier decisions. OKCA was never calibrated
against those other methods.

### Looking for the problem ([#25](https://github.com/pawn002/okca/issues/25))

A survey scored pairs on dark backgrounds four ways: colour difference
(CIEDE2000), lightness difference, colour-vision-deficiency simulation, and
WCAG's ratio with a brighter room. Colour difference and the colour-vision
simulation found nothing wrong at near-black.

Light did. WCAG's ratio already includes a small allowance for stray light on
the screen. Doubling it, as a brighter room would, left a grey that just passed
AA on black with 3.1, against 4.5 on white. On a near-black background almost
all of a pair's ratio rests on the background being nearly zero, and stray
light raises that first.

So OKCA added the flare ceiling: each score is capped at what the pair keeps
under doubled stray light.

The objection to the ceiling was that it was bolted on, a physical correction
beside an OKLCH algorithm. It stayed because its basis is WCAG's own. The 0.05
in WCAG's ratio is a flare term, traceable to the sRGB standard's viewing
conditions (Stokes et al., 1996), and the ceiling asks how much of a pair's
contrast survives if that allowance doubles. Because it can only lower a score,
the proof needed nothing new for it.

### Background as an input ([#26](https://github.com/pawn002/okca/issues/26))

Oklab assumes one fixed viewing situation. CAM16, the colour appearance model
behind the CIE's current standard, takes the background as an input. #26 asked
which of CAM16's inputs matter for contrast, and whether Oklab's own terms can
express them.

One did: a darker background flattens the lightness scale, so the same two
colours look less different. At the AA line, a just-passing grey on `#1a1a1a`
kept 25% less lightness difference than one on white.

OKCA took that in as background induction. On backgrounds darker than
`#767676`, it adjusts the darker colour's lightness with CAM16's own constant,
which leaves nothing to tune. It reaches mid-dark backgrounds such as
`#333333`, which the flare ceiling leaves alone.

CAM16's full form adjusts both colours, and applied that way it produced false
passes, so OKCA adjusts only the darker one. Induction also moved hot pink on
`#1a1a1a` from its published 3.6 to 3.0. Restoring 3.6 would have meant
weakening the saturation penalty, which loosened over 1,300 pairs with no
evidence behind it. OKCA kept the algorithm and updated the published figures
to match.

### Hue, through colour-vision deficiency ([#28](https://github.com/pawn002/okca/issues/28))

The colour-vision survey from #25 found nothing at near-black, but it found
something else: OKCA's saturation penalty was the same at every hue, and people
with red–green colour-vision deficiency are not. They lose much of the contrast
of reds, oranges and magentas, and little of blues and purples. OKCA scored
saturated blue on black at about 0.43 of WCAG, though a dichromat keeps 95–98%
of that contrast.

Building a colour-vision simulation into OKCA would have added another
bolted-on model, so the simulation (Machado et al., 2009) stays in the tests as
a measuring stick. A hue switch, with different rules for different hue ranges,
would have broken 1.0's rule of no hue-specific code.

The fix weights the penalty along a direction in Oklab's $a$–$b$ plane, which
encodes hue and saturation together. Reds keep the full penalty and blues carry
less, with no hue switch. Colour-vision data sets the direction, and it comes
out as essentially Oklab's red–green axis. Easing the penalty on blues exposed a
matching gap in dark text, so OKCA added a small lift for the darker colour
too. That changed one of OKCA's design principles: its saturation terms are no
longer the same in every direction of the colour plane.

The result raised a question about the promise: should "never above what a
dichromat sees" join "never above WCAG"? It stayed a calibration rule, tested
against one model of colour-vision deficiency. The WCAG bound is still the only
guarantee.

### The reference background ([#29](https://github.com/pawn002/okca/issues/29))

Background induction switches on below `#767676` because that is the background
of OKCA's boundary anchor. CAM16 says the effect continues up to white, so #29
tried lighter references. Every one that held the anchor either broke the
guarantee or reversed which polarity scored higher, and `#767676` stayed. The
second outcome raised a question: which polarity *should* score higher?

### Polarity, reversed ([#30](https://github.com/pawn002/okca/issues/30))

Since 1.0, light-on-dark had been capped above dark-on-light by editorial
choice. By 3.0 the evidence-based steps pushed the other way: for most pairs on
dark backgrounds, dark-on-light scored higher. The reading research agrees,
finding proofreading consistently better with dark text on a light background
(Buchner & Baumgartner, 2007; Piepenbrock et al., 2013, 2014).

3.0 replaced the two caps with one. Light-on-dark never outscores dark-on-light,
and every difference between the two directions comes from a measured effect.
Black on white rose from 20.0 to 20.9, and `#767676` on white from 3.7 to 3.9,
matching their reverses. Inverting the caps would have kept an editorial size
for the polarity effect, pointed the other way, and no source gives one.

### Applying the rationale consistently ([#31](https://github.com/pawn002/okca/issues/31))

One cap raised dark-on-light scores slightly, which left 43 pairs of saturated
blue text on light backgrounds scoring above what a dichromat sees. OKCA had
never promised that bound, but the rest of its calibration kept to it.

Strengthening the darker lift couldn't clear them, for two reasons. Its
direction came from the raw colour-vision data, which pointed between blue and
magenta, and its shape was borrowed from the lighter colour's penalty, which
levels off at high saturation.

The fix applied one rule to every piece of the lift: for each dark colour, find
the smallest lift that keeps its scores at or below what a dichromat sees. Only
35 of 512 test colours need one, nearly all blue to violet, and the need grows
in step with saturation. That gave the direction (blue), the shape (linear) and
the strength. No pair on the test grid now scores above the dichromat's ratio,
and other hues moved by 0.03 or less.

### The last editorial strength ([#33](https://github.com/pawn002/okca/issues/33))

Drafting this history turned up an overclaim. The docs had said hot pink on
near-black fails "in user studies" at reduced contrast sensitivity, but no such
study was ever cited. The call came from early design work and rests on
designers' judgement, which experience supports. Colour-vision deficiency
explains part of it, since a dichromat keeps about 5.3 of the pair's 6.6, and
nothing measured explained the rest. `CHROMA_K`, the strength of the saturation
penalty, had been set so that hot pink would fail, which made it the last
strength in OKCA chosen by eye.

Removing the penalty wasn't an option. Over a hundred light colours need one to
stay at or below what a dichromat sees, and without it the proof of the WCAG
bound does not go through. The #31 rule showed the penalty was about twice as
strong as needed, and that its capped shape couldn't follow a need that grows
steadily with saturation, as #31 had found for the darker lift.

So the same rule now sets the penalty's shape (linear) and strength (0.22, down
from 0.65), fitted together with the darker lift. Hot pink on near-black scores
4.1 and still fails AA, with less margin than before; it stays in the tests as a
check on the result, and no longer sets the strength. Dark orange on near-black
scores 4.8 and now passes. The earlier docs named it as a pair OKCA should fail,
but a dichromat sees 6.1, and OKCA follows the measurement.

### Which eye? ([#34](https://github.com/pawn002/okca/issues/34))

A review of these docs raised an objection: OKCA is aimed at readers with
impaired vision, yet it was scoring polarity from CAM16, a model of a typical
observer. Many people, the maintainer among them, find light text on a dark
background easier at the AA line.

Rubin & Legge (1989) bear part of that out. Some low-vision readers do read
white-on-black faster, and four of the five who did had cloudy ocular media.
Light scattered inside such an eye veils the image, and a bright background is
its main source.

Scoring both directions and keeping the lower would have been the cautious fix,
but it erases real differences instead of explaining them. The optics and the
behaviour also disagree. Sized from the age-adjusted Stiles–Holladay glare
equation, the veil makes dark-on-light the weaker arrangement for every eye,
even at age 25. Yet reading studies find dark-on-light better for younger and
older adults alike, and Piepenbrock et al. (2013) tested exactly this hypothesis
for older eyes. Something, probably pupil size, outweighs scatter for most
readers. Keeping the 3.9 anchor under the veil would have needed `POL_K`
lowered to 1.037, and lemma A of the proof does not certify there.

So 3.0 has two observers. The default stays, grounded in the reading studies.
An experimental scatter observer scores for eyes that scatter light: black on
white falls to 5.2 for that eye, while white on black keeps 20.9. It can only
lower scores, so the guarantee holds. The plan was to publish the two as
competing release candidates and let feedback choose. Feedback arrived before
any candidate was cut and favoured the reading-based default, with the scatter
observer as an experiment. 3.0.0 ships both, the scatter observer as an opt-in
outside semver, free to change as the evidence on scattering eyes improves.

### The remaining policy input, and a counting error

After 3.0, every strength in OKCA comes from CAM16, colour-vision data, WCAG's
own flare term, or a constraint stated in advance, with one exception. White on
`#767676`, WCAG's boundary pair, scores 3.9, and that sets the exponent that
scales every score. It was chosen at 2.0 and no measurement sets it, so the docs
state it as OKCA's position: a pair on the AA line has no margin and should not
pass. A later check agrees with it: under doubled flare, the premise of Step 6,
the pair keeps 3.91. That supports the value without deriving it.

3.0 also fixed a counting error. The design-system audit had rounded WCAG's
ratio before comparing it with 4.5, so one Tailwind colour at 4.47 counted as a
WCAG pass, and 2.0.3's published 97 disagreements should have been 95. False
passes were unaffected.

---

## The proof in Lean (December 2026)

Lean 4 (`proofs/lean`) now checks the FP=0 argument from the two interval lemmas
to the published score. At first the lemmas were hypotheses, discharged by
`npm run fp0`, and Lean machine-checked everything after them.

Formalising it caught an overclaim. Since 2.0 the docs had said the lowered
cap puts OKCA *strictly* below WCAG for every pair. The certified lemmas bound
$A$ and $B$ by their anchor values times the slack $\sigma$, and those bounds
multiply back to exactly 1, so they prove $\text{OKCA} \le \text{WCAG}$ and no
more. A strict box test in the verifier could have recovered the strict claim,
but FP=0 only needs $\le$, and the cap's job is the slack that lets the white
and black corners certify. The docs now state $\le$.

A pilot then asked whether the interval lemmas themselves could move into Lean.
The verifier exports each certified box with the floats it computed for the
non-rational steps, and Lean re-checks them in exact rational arithmetic by
comparing whole-number powers. One box worked, then 1,000 in about 35 seconds,
then all of lemma B: 135,831 boxes joined through the verifier's split tree,
about 3.3 CPU-hours. The certificates are generated, not committed. Along the
way Lean proved the sRGB curve increasing: it jumps up by about $2.3 \times 10^{-9}$
at its knee, which the verifier had assumed without checking.

Lemma A followed. Its exponent depends on hue through Oklab $a$ and $b$, so its
certificates carry chroma and the exponent's bounds as fractions, and the
exporter splits a box further until its certificate passes: 83,003 boxes, about
3.6 CPU-hours. Near white a box's bound on $L$ can exceed 1, where a larger
exponent raises $L^{\text{exp}}$; the TS verifier clamps $L$ at 1 there, and Lean
uses the exponent's upper bound instead. With both lemmas proved, one Lean
theorem, `fp0_srgb`, states $\text{OKCA} \le \text{WCAG}$ for every pair of sRGB
colours, from the box certificates to the published score.

That left one way for the proofs to pass on the wrong algorithm. The Lean model
and the TS verifier copy OKCA's constants by hand, so a retune that missed a
copy would leave both proofs passing for an algorithm OKCA no longer runs.
Generating the copies is harder than it looks: the Lean literals are exact
fractions, and its two angle constants are the doubles production computes,
which a generator would have to reproduce. For now a test
(`lean-constants.spec.ts`) reads every copy and compares it as an exact fraction
with `src/`. Changing any one constant in any one copy fails it.

The last step put the whole score in Lean. `Score.lean` writes out every step of
`contrast()`. It proves the four achromatic anchors publish as 20.9 and 3.9, and
every score lies in $[1, 21]$. No box search was needed: black's Oklab values
are exactly 0, white's lie within $10^{-7}$ of $(1, 0, 0)$, and every grey is
white scaled by one cube root. A few rational bounds per step then place each
score well inside its rounding interval. One input needed care: `#767676`'s $L$
sits only $7 \times 10^{-12}$ above `IND_REF_L`. The proof doesn't decide which
side it falls on: background induction stays within $2 \times 10^{-4}$ of 1
either way, and the score keeps its margin.

Polarity followed in the same file. The aim was symmetry for greys, but the
proof covers more. Swapping foreground and background changes only the
lightness that background induction reads; every other step follows which
colour is lighter. So for any pair, chromatic included, the score is the same
both ways round when both colours are at least as light as `#767676`, and light
on dark never scores higher otherwise. The second part needs the darker colour's
exponent to stay positive, which holds because production's cosine and sine of
each hue angle satisfy $\cos^2 + \sin^2 \le 1$ exactly, so the opponent weight is
never negative.

## What's ahead

Open questions, roughly in order of how much they would change:

- **Beyond sRGB** ([#21](https://github.com/pawn002/okca/issues/21)). OKCA
  accepts Oklab and OKLCH colours outside sRGB, but the proof covers sRGB only.
  Wide-gamut displays make this a practical question: extend the proof, or
  refuse such colours explicitly.
- **Milder colour-vision deficiency.** The colour-vision checks model full
  dichromacy. Anomalous trichromacy, the more common form, loses less. Whether
  it changes any calibration is untested.
- **The boundary anchor.** Kept as a stated policy (above). If a threshold
  study with more than one observer appears, it could test the value.
- **Legibility of saturated text.** Designers judge hot pink on near-black
  inadequate, and OKCA agrees with less margin than before. No legibility study
  yet found measures how saturated text reads at equal luminance; the reading
  research so far (Legge et al., 1990) shows low-vision readers rely on
  luminance contrast, not that saturated colours are harder to read.
- **The scatter observer.** It ships as an experiment. Open: how to apply a
  veil without WCAG's ratio scale exaggerating it for dark text. The ages in
  Piepenbrock et al. (2013) and the cataract veil are still to be checked.
- **Viewing conditions.** OKCA is a relative measure and cannot see screen
  brightness or room light. #22 showed those conditions can flip a verdict at
  the AA line. A relative metric cannot fix that; whether anything should
  accompany it is open.
- **Text size and weight.** WCAG's normal and large text thresholds remain the
  only link between contrast and type. A fuller mapping was set aside at 1.0
  ([#11](https://github.com/pawn002/okca/issues/11)) and has not been revisited.
- **One copy of the constants.** A retune still edits `src/`, `scripts/` and
  `proofs/lean` by hand. `lean-constants.spec.ts` catches a missed copy;
  generating the copies would remove the hand edits.

New work adds a chapter here when it settles, whether it is adopted or not.
