/**
 * Constant drift guard for the FP=0 proofs.
 *
 * The Lean proof (`proofs/lean`) and the TS interval verifier
 * (`scripts/fp0-proof.ts`, `scripts/interval.ts`, `scripts/fp0-lean-export.ts`)
 * copy OKCA's constants by hand. If production is retuned and a copy is not,
 * that proof still passes: it is then about a different algorithm, and nothing
 * else fails. This test reads every copy and compares it, exactly as a
 * fraction, with `src/index.ts` and `src/transforms.ts`.
 *
 * A failure here means: update the copy (see CLAUDE.md's checklist), then
 * re-run `npm run fp0` and the Lean build. If a Lean definition was reworded
 * and a pattern no longer matches, update the pattern below.
 */
import * as fs from 'fs';
import * as path from 'path';

const ROOT = path.join(__dirname, '..', '..');
const read = (p: string) => fs.readFileSync(path.join(ROOT, p), 'utf8');

// ── Exact rationals ─────────────────────────────────────────────────────────

interface Q { n: bigint; d: bigint }
const gcd = (a: bigint, b: bigint): bigint => (b === 0n ? (a < 0n ? -a : a) : gcd(b, a % b));
function q(n: bigint, d: bigint): Q {
  if (d < 0n) { n = -n; d = -d; }
  const g = gcd(n, d) || 1n;
  return { n: n / g, d: d / g };
}
/** A decimal literal such as `0.4122214708`, `-2.4`, `20`. */
function dec(s: string): Q {
  const m = /^(-?)(\d+)(?:\.(\d+))?$/.exec(s.trim());
  if (!m) throw new Error(`not a decimal: ${s}`);
  const frac = m[3] ?? '';
  const n = BigInt(m[2] + frac) * (m[1] ? -1n : 1n);
  return q(n, 10n ** BigInt(frac.length));
}
/** A Lean literal: `a / b`, a whole number, or a decimal. */
function lean(s: string): Q {
  const m = /^(\d+)\s*\/\s*(\d+)$/.exec(s.trim());
  return m ? q(BigInt(m[1]), BigInt(m[2])) : dec(s);
}
const add = (x: Q, y: Q) => q(x.n * y.d + y.n * x.d, x.d * y.d);
const neg = (x: Q) => q(-x.n, x.d);
const inv = (x: Q) => q(x.d, x.n);
const show = (x: Q) => (x.d === 1n ? `${x.n}` : `${x.n}/${x.d}`);
const ONE = q(1n, 1n);

function expectQ(actual: Q, expected: Q) {
  expect(show(actual)).toBe(show(expected));
}

const FRAC = String.raw`\d+(?:\.\d+)?(?:\s*\/\s*\d+)?`;

/** The coefficients of `coef * term` products in a linear form, signed by
 *  the `+` or `-` before them. */
function coeffs(text: string): Q[] {
  const out: Q[] = [];
  const re = new RegExp(String.raw`([+\-]?)\s*(${FRAC})\s*\*`, 'g');
  for (const m of text.matchAll(re)) {
    const v = lean(m[2]);
    out.push(m[1] === '-' ? neg(v) : v);
  }
  return out;
}

/** Match `re` in `text`, failing with a message that names the pattern. */
function grab(text: string, re: RegExp, what: string): RegExpExecArray {
  const m = re.exec(text);
  if (!m) throw new Error(`${what}: pattern ${re} not found; update lean-constants.spec.ts`);
  return m;
}

/** The text of a Lean `def`, without comments, up to the next declaration. */
function leanDef(src: string, name: string): string {
  const re = new RegExp(String.raw`(?:noncomputable )?def ${name}\b[\s\S]*?(?=\n\s*\n|\n(?:noncomputable |def |theorem |/--|/-!))`);
  return grab(src, re, `def ${name}`)[0].replace(/--.*$/gm, '');
}

// ── Production values ───────────────────────────────────────────────────────

const INDEX = read('src/index.ts');
const TRANSFORMS = read('src/transforms.ts');

const prod: Record<string, Q> = {};
for (const m of INDEX.matchAll(/^const ([A-Z_]+)\s*=\s*(-?[\d.]+);/gm)) prod[m[1]] = dec(m[2]);
const POL_K = prod.POL_K, CAP = prod.CAP, CHROMA_K = prod.CHROMA_K;
const C_THRESH = prod.C_THRESH, OPP_THETA_L = prod.OPP_THETA_L;
const OPP_THETA_D = prod.OPP_THETA_D, OPP_K_D = prod.OPP_K_D;
const IND_Z = prod.IND_Z, IND_REF_L = prod.IND_REF_L, FLARE = prod.FLARE, FLARE_K = prod.FLARE_K;

// WCAG 2's relative luminance: 0.2126 R + 0.7152 G + 0.0722 B, offset 0.05.
const WCAG_Y = ['0.2126', '0.7152', '0.0722'].map(dec);
const WCAG_OFFSET = dec('0.05');

const srgb = grab(TRANSFORMS,
  /c <= ([\d.]+) \? c \/ ([\d.]+) : Math\.pow\(\(c \+ ([\d.]+)\) \/ ([\d.]+), ([\d.]+)\)/,
  'sRGB curve in transforms.ts');
const KNEE = dec(srgb[1]), SLOPE = dec(srgb[2]), OFFSET = dec(srgb[3]);
const SCALE = dec(srgb[4]), GAMMA = dec(srgb[5]);

const slice = (src: string, from: string, to: string) => {
  const i = src.indexOf(from);
  const j = src.indexOf(to, i);
  if (i < 0 || j < 0) throw new Error(`slice ${from}…${to} not found`);
  return src.slice(i + from.length, j);
};
const M1 = coeffs(slice(TRANSFORMS, 'M1 matrix)', 'Cube root'));
const M2 = coeffs(slice(TRANSFORMS, 'M2 matrix)', '];'));
const row = (M: Q[], i: number) => M.slice(3 * i, 3 * i + 3);

const thetaRad = (Number(OPP_THETA_L.n) / Number(OPP_THETA_L.d) * Math.PI) / 180;

describe('production constants parse', () => {
  it('finds the constants the proofs depend on', () => {
    for (const k of ['POL_K', 'CAP', 'CHROMA_K', 'C_THRESH', 'OPP_THETA_L', 'OPP_THETA_D', 'OPP_K_D',
      'IND_Z', 'IND_REF_L', 'FLARE', 'FLARE_K']) expect(prod[k]).toBeDefined();
    expect(M1).toHaveLength(9);
    expect(M2).toHaveLength(9);
  });
});

// ── Lean ────────────────────────────────────────────────────────────────────

const LEAN_B = read('proofs/lean/OkcaProofs/LemmaBBox.lean');
const LEAN_A = read('proofs/lean/OkcaProofs/LemmaABox.lean');
const LEAN_S = read('proofs/lean/OkcaProofs/Score.lean');

describe('Lean model (proofs/lean) matches production', () => {
  it('sRGB transfer curve (lin)', () => {
    const m = grab(leanDef(LEAN_B, 'lin'), new RegExp(
      String.raw`if x ≤ (${FRAC}) then x \/ \((${FRAC})\) else \(\(x \+ (${FRAC})\) \/ \((${FRAC})\)\) \^ \(\((\d+) : ℝ\) \/ (\d+)\)`),
    'lin');
    expectQ(lean(m[1]), KNEE);
    expectQ(lean(m[2]), SLOPE);
    expectQ(lean(m[3]), OFFSET);
    expectQ(lean(m[4]), SCALE);
    expectQ(lean(`${m[5]} / ${m[6]}`), GAMMA);
  });

  it('Oklab lightness (okL): M1 and the first row of M2', () => {
    expect(coeffs(leanDef(LEAN_B, 'okL')).map(show)).toEqual([...M1, ...row(M2, 0)].map(show));
  });

  it('Oklab M1 (lv, mv, sv) and a, b rows of M2 (oa, ob)', () => {
    ['lv', 'mv', 'sv'].forEach((name, i) =>
      expect(coeffs(leanDef(LEAN_A, name)).map(show)).toEqual(row(M1, i).map(show)));
    expect(coeffs(leanDef(LEAN_A, 'oa')).map(show)).toEqual(row(M2, 1).map(show));
    expect(coeffs(leanDef(LEAN_A, 'ob')).map(show)).toEqual(row(M2, 2).map(show));
  });

  it('WCAG luminance (wcagY)', () => {
    expect(coeffs(leanDef(LEAN_B, 'wcagY')).map(show)).toEqual(WCAG_Y.map(show));
  });

  it('B(d) and A(l) use POL_K and the 0.05 offset', () => {
    const b = grab(leanDef(LEAN_B, 'Bd'), new RegExp(
      String.raw`\(wcagY r g b \+ (${FRAC})\) \/ \(okL r g b \^ 3 \+ (${FRAC})\) \^ \(\((\d+) : ℝ\) \/ (\d+)\)`), 'Bd');
    expectQ(lean(b[1]), WCAG_OFFSET);
    expectQ(lean(b[2]), WCAG_OFFSET);
    expectQ(lean(`${b[3]} / ${b[4]}`), POL_K);
    const a = grab(leanDef(LEAN_A, 'Al'), new RegExp(
      String.raw`\(Ylt r g b \+ (${FRAC})\) \^ \(\((\d+) : ℝ\) \/ (\d+)\) \/ \(wcagY r g b \+ (${FRAC})\)`), 'Al');
    expectQ(lean(a[1]), WCAG_OFFSET);
    expectQ(lean(`${a[2]} / ${a[3]}`), POL_K);
    expectQ(lean(a[4]), WCAG_OFFSET);
  });

  it("Step 3's exponent (expo) uses CHROMA_K and C_THRESH", () => {
    const m = grab(leanDef(LEAN_A, 'expo'),
      new RegExp(String.raw`:= 1 \+ (${FRAC}) \* weight r g b \/ \((${FRAC})\)`), 'expo');
    expectQ(lean(m[1]), CHROMA_K);
    expectQ(lean(m[2]), C_THRESH);
  });

  it('cos and sin of OPP_THETA_L and OPP_THETA_D are the doubles production computes', () => {
    const rad = (deg: Q) => (Number(deg.n) / Number(deg.d) * Math.PI) / 180;
    for (const [src, name, want] of [
      [LEAN_A, 'cosθ', Math.cos(thetaRad)], [LEAN_A, 'sinθ', Math.sin(thetaRad)],
      [LEAN_S, 'cosD', Math.cos(rad(OPP_THETA_D))], [LEAN_S, 'sinD', Math.sin(rad(OPP_THETA_D))],
    ] as const) {
      const m = grab(src, new RegExp(String.raw`def ${name} : ℚ := (-?\d+) \/ (\d+)`), name);
      const d = BigInt(m[2]);
      const n = BigInt(m[1]) < 0n ? -BigInt(m[1]) : BigInt(m[1]);
      const sign = m[1].startsWith('-') ? -1 : 1;
      // A power-of-two denominator and a numerator under 2^53 make n/d exact in a double.
      expect(d & (d - 1n)).toBe(0n);
      expect(n < 2n ** 53n).toBe(true);
      expect(sign * Number(n) / Number(d)).toBe(want);
    }
  });

  it('the lemma targets are B(black)·σ and A(white)·σ at POL_K and CAP', () => {
    const target = (src: string, name: string) => grab(leanDef(src, name), new RegExp(
      String.raw`\((${FRAC}) : ℝ\) \^ \(\((\d+) : ℝ\) \/ (\d+)\) \* Real\.sqrt \(21 \/ \((${FRAC})\)\)`), name);
    const kMinus1 = add(POL_K, neg(ONE));
    const t = target(LEAN_B, 'T');      // B(black) = 0.05^(1−k) = (1/0.05)^(k−1)
    expectQ(lean(t[1]), inv(WCAG_OFFSET));
    expectQ(lean(`${t[2]} / ${t[3]}`), kMinus1);
    expectQ(lean(t[4]), CAP);
    const ta = target(LEAN_A, 'TA');    // A(white) = 1.05^(k−1)
    expectQ(lean(ta[1]), add(ONE, WCAG_OFFSET));
    expectQ(lean(`${ta[2]} / ${ta[3]}`), kMinus1);
    expectQ(lean(ta[4]), CAP);
  });

  it('every stated theorem uses POL_K and CAP', () => {
    const files = ['OkcaProofs/LemmaBBox.lean', 'OkcaProofs/LemmaABox.lean',
      'OkcaLemmaA.lean', 'OkcaLemmaB.lean', 'OkcaFP0.lean'];
    let ks = 0, caps = 0;
    for (const f of files) {
      const src = read(`proofs/lean/${f}`).replace(/--.*$/gm, '');
      const kRe = new RegExp(String.raw`(?:Okca\.[AB]|okca|fp0_published) \((${FRAC})\)`, 'g');
      for (const m of src.matchAll(kRe)) { expectQ(lean(m[1]), POL_K); ks++; }
      const capRe = new RegExp(String.raw`(?:okca|fp0_published) \(${FRAC}\) (${FRAC})|Real\.sqrt \(21 \/ (${FRAC})\)`, 'g');
      for (const m of src.matchAll(capRe)) { expectQ(lean(m[1] ?? m[2]), CAP); caps++; }
    }
    // lemmaA, lemmaB, fp0_srgb, TA_eq and T_eq all state POL_K and CAP.
    expect(ks).toBeGreaterThanOrEqual(5);
    expect(caps).toBeGreaterThanOrEqual(5);
  });
});

describe('Lean score model (Score.lean) matches contrast()', () => {
  const F = FRAC;
  const pow = (p: string, q: string) => lean(`${p} / ${q}`);

  it("Step 3's exponent uses CHROMA_K and C_THRESH", () => {
    const m = grab(leanDef(LEAN_S, 'lighterY'),
      new RegExp(String.raw`1 \+ (${F}) \* wt a b cosθ sinθ \/ \((${F})\)`), 'lighterY');
    expectQ(lean(m[1]), CHROMA_K);
    expectQ(lean(m[2]), C_THRESH);
  });

  it('background induction uses IND_Z and IND_REF_L', () => {
    const m = grab(leanDef(LEAN_S, 'induction'), new RegExp(
      String.raw`min 1 \(\((${F}) \+ bL \^ \(\((\d+) : ℝ\) \/ (\d+)\)\) \/\s*\((${F}) \+ \((${F}) : ℝ\) \^ \(\((\d+) : ℝ\) \/ (\d+)\)\)\)`),
    'induction');
    expectQ(lean(m[1]), IND_Z);
    expectQ(pow(m[2], m[3]), dec('1.5'));
    expectQ(lean(m[4]), IND_Z);
    expectQ(lean(m[5]), IND_REF_L);
    expectQ(pow(m[6], m[7]), dec('1.5'));
    const r = grab(leanDef(LEAN_S, 'refL'), new RegExp(String.raw`:= (${F})`), 'refL');
    expectQ(lean(r[1]), IND_REF_L);
  });

  it("Step 4's darker lift uses OPP_K_D and C_THRESH", () => {
    const m = grab(leanDef(LEAN_S, 'darkerY'),
      new RegExp(String.raw`3 \* s \/ \(1 \+ (${F}) \* wt a b cosD sinD \/ \((${F})\)\)`), 'darkerY');
    expectQ(lean(m[1]), OPP_K_D);
    expectQ(lean(m[2]), C_THRESH);
  });

  it('Step 5 uses CAP, POL_K and the 0.05 offset', () => {
    const m = grab(leanDef(LEAN_S, 'ratio'), new RegExp(
      String.raw`(${F}) \* \(\(lY \+ (${F})\) \/ \(dY \+ (${F})\) \/ 21\) \^ \(\((\d+) : ℝ\) \/ (\d+)\)`), 'ratio');
    expectQ(lean(m[1]), CAP);
    expectQ(lean(m[2]), WCAG_OFFSET);
    expectQ(lean(m[3]), WCAG_OFFSET);
    expectQ(pow(m[4], m[5]), POL_K);
  });

  it('the flare ceiling uses CAP, FLARE and FLARE_K', () => {
    const m = grab(leanDef(LEAN_S, 'ceiling'), new RegExp(
      String.raw`(${F}) \* \(\(lL \^ 3 \+ (${F})\) \/ \(dL \^ 3 \+ (${F})\) \/ \(\(1 \+ (${F})\) \/ \((${F})\)\)\) \^ \(\((\d+) : ℝ\) \/ (\d+)\)`),
    'ceiling');
    expectQ(lean(m[1]), CAP);
    for (const i of [2, 3, 4, 5]) expectQ(lean(m[i]), FLARE);
    expectQ(pow(m[6], m[7]), FLARE_K);
  });

  it('the equal-lightness cut matches production', () => {
    const p = grab(INDEX, /Math\.abs\(tL - bL\) < (\d+)e-(\d+)\)/, 'cut in index.ts');
    const m = grab(leanDef(LEAN_S, 'core'), new RegExp(String.raw`\|tL - bL\| < (${F}) then 1`), 'core');
    expectQ(lean(m[1]), q(BigInt(p[1]), 10n ** BigInt(p[2])));
  });
});

// ── TS verifier and certificate exporter ────────────────────────────────────

describe('TS interval verifier (scripts/) matches production', () => {
  const INTERVAL = read('scripts/interval.ts');
  const PROOF = read('scripts/fp0-proof.ts');
  const EXPORT = read('scripts/fp0-lean-export.ts');

  it('interval.ts: sRGB curve, Oklab matrices, WCAG luminance', () => {
    const lin = slice(INTERVAL, 'export function linearize', 'return wrap');
    expectQ(dec(grab(lin, /const KNEE = ([\d.]+);/, 'KNEE')[1]), KNEE);
    expectQ(dec(grab(lin, /v \/ ([\d.]+)/, 'slope')[1]), SLOPE);
    const pw = grab(lin, /Math\.pow\(\(v \+ ([\d.]+)\) \/ ([\d.]+), ([\d.]+)\)/, 'power branch');
    expectQ(dec(pw[1]), OFFSET);
    expectQ(dec(pw[2]), SCALE);
    expectQ(dec(pw[3]), GAMMA);

    const col = slice(INTERVAL, 'export function colorIv', 'return {');
    const ks = [...col.matchAll(/mulK\(\w+, (-?[\d.]+)\)/g)].map((m) => show(dec(m[1])));
    expect(ks).toEqual([...M1, ...M2, ...WCAG_Y].map(show));
  });

  it('fp0-proof.ts defaults', () => {
    expectQ(dec(grab(PROOF, /const POL_K = [^\n]*: ([\d.]+);/, 'POL_K')[1]), POL_K);
    expectQ(dec(grab(PROOF, /const CHROMA_K = [^\n]*: ([\d.]+)\);/, 'CHROMA_K')[1]), CHROMA_K);
    expectQ(dec(grab(PROOF, /const C_THRESH = ([\d.]+);/, 'C_THRESH')[1]), C_THRESH);
    expectQ(dec(grab(PROOF, /const THETA_L = ([\d.]+) \* Math\.PI/, 'THETA_L')[1]), OPP_THETA_L);
    expectQ(dec(grab(PROOF, /const LOD_CAP = Number\(process\.argv\[4\] \|\| ([\d.]+)\)/, 'LOD_CAP')[1]), CAP);
  });

  it('fp0-lean-export.ts constants, and its A target equals the Lean stand-in', () => {
    for (const [name, want] of [['POL_K', POL_K], ['CAP', CAP], ['CHROMA_K', CHROMA_K],
      ['C_THRESH', C_THRESH], ['OPP_THETA_L', OPP_THETA_L]] as const) {
      expectQ(dec(grab(EXPORT, new RegExp(`^const ${name} = ([\\d.]+);`, 'm'), name)[1]), want);
    }
    const tq = grab(EXPORT, /const TQ_A = ([\d.]+);/, 'TQ_A')[1];
    const leanTq = grab(LEAN_A, /c\.D ≤ (\d+ \/ \d+) \*/, 'Lean TqA')[1];
    expectQ(dec(tq), lean(leanTq));
  });
});
