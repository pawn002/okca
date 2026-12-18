/**
 * FP=0 proof (issue #14, Option 2) — analytic reduction + verified interval bounds.
 *
 * For light-on-dark (cap = 21, the binding polarity), algebra gives
 *
 *     OKCA(t,b) <= WCAG(t,b)   <=>   21^(1-k) * A(lighter) * B(darker) <= 1
 *
 *   A(l) = (lY_l + 0.05)^k / (Y_l + 0.05)     (lighter element only)
 *   B(d) = (Y_d + 0.05)     / (dY_d + 0.05)^k (darker element only)
 *
 * where lY = ((L^exp)^3) is the chroma-penalised proxy, dY = L^3, Y = WCAG
 * relative luminance, k = POL_K. One cap, CAP = 20.9, applies in both polarities.
 *
 * DEDUCTIVE CORE (exact, any k):
 *     21^(1-k) * A(white) * B(black)
 *       = 21^(1-k) * 1.05^(k-1) * 0.05^(1-k)
 *       = (21*0.05)^(1-k) * 1.05^(k-1) = 1.05^(1-k) * 1.05^(k-1) = 1.
 *
 * So FP=0 reduces to two single-colour bounds, verified here by 3-D interval
 * branch-and-bound over the sRGB cube:
 *     (L-A)  A(l) <= A(white) = 1.05^(k-1)   for all sRGB l
 *     (L-B)  B(d) <= B(black) = 0.05^(1-k)   for all sRGB d
 * Equality holds only at white / black respectively (the calibration anchors).
 * With cap < 21 each target gets slack s = sqrt(21/cap), so those corners
 * certify too; the two slackened bounds multiply back to exactly 1, giving
 * OKCA <= WCAG (not a strict margin).
 *
 * Run: npm run fp0
 */
import {
  Iv, K, add, addK, mulK, div, square, powK, powIv, imin, imax, colorIv, ColorIv,
  linearize, cbrt, sqrt, clamp,
} from './interval';

// OKCA_POL_K re-runs the lemmas at another scaling exponent (#34 found that
// 1.037 does not certify lemma A, so the scatter observer keeps 1.1).
const POL_K = process.env.OKCA_POL_K ? Number(process.env.OKCA_POL_K) : 1.1;
// Step 3's penalty is linear in the weight (#33). OKCA_RAMP=capped OKCA_CHROMA_K=0.65
// re-runs lemma A for the pre-#33 capped ramp; OKCA_CHROMA_K alone varies the strength.
const RAMP = process.env.OKCA_RAMP === 'capped' ? 'capped' : 'linear';
const CHROMA_K = process.env.OKCA_CHROMA_K ? Number(process.env.OKCA_CHROMA_K) : (RAMP === 'capped' ? 0.65 : 0.22);
const C_THRESH = 0.15;

// Step 3's ramp is driven by the opponent-axis weight w = (C + a cos θ_L + b sin θ_L) / 2
// (#28). OKCA_WEIGHT=chroma OKCA_RAMP=capped re-runs the 2.x ramp for comparison. Step 4's darker
// terms (induction, opponent-axis lift) only raise the darker proxy, so lemma B holds a
// fortiori and is verified on plain L^3.
const WEIGHT = process.env.OKCA_WEIGHT === 'chroma' ? 'chroma' : 'opponent';
const THETA_L = 9.4 * Math.PI / 180;

// OKCA_GAMUT=p3 runs both lemmas over the Display P3 cube instead (#21): channels
// use the sRGB transfer curve, linear P3 goes to linear sRGB and on to Oklab as in
// production, and the WCAG side is true luminance, WCAG's coefficients applied to
// the same linear sRGB values. White and black are the same in both gamuts, so the
// targets are unchanged. Lemma B's maximum on P3 sits just above its even-split target
// (a dark saturated green), so P3 certifies only with OKCA_SLACK_A=0.15.
const GAMUT = process.env.OKCA_GAMUT === 'p3' ? 'p3' : 'srgb';
const GAMUT_NAME = GAMUT === 'p3' ? 'Display P3' : 'sRGB';
type M3 = number[][];
const mm = (a: M3, b: M3): M3 => a.map((r) => b[0].map((_, j) => r.reduce((s, v, k) => s + v * b[k][j], 0)));
const P3_XYZ: M3 = [
  [0.4865709486482162, 0.26566769316909306, 0.1982172852343625],
  [0.2289745640697488, 0.6917385218365064, 0.079286914093745],
  [0.0, 0.04511338185890264, 1.043944368900976],
];
const XYZ_SRGB: M3 = [
  [3.2409699419045226, -1.537383177570094, -0.4986107602930034],
  [-0.9692436362808796, 1.8759675015077202, 0.04155505740717559],
  [0.05563007969699366, -0.20397695888897652, 1.0569715142428786],
];
const P3_SRGB = mm(XYZ_SRGB, P3_XYZ);
const M1: M3 = [
  [0.4122214708, 0.5363325363, 0.0514459929],
  [0.2119034982, 0.6806995451, 0.1073969566],
  [0.0883024619, 0.2817188376, 0.6299787005],
];
const M1_P3 = mm(M1, P3_SRGB); // all entries positive, so LMS >= 0 on the P3 cube
const Y_P3 = mm([[0.2126, 0.7152, 0.0722]], P3_SRGB)[0];

const dot = (row: number[], x: Iv, y: Iv, z: Iv): Iv => add(add(mulK(x, row[0]), mulK(y, row[1])), mulK(z, row[2]));
/** colorIv for a Display P3 box (same Oklab M2 and clamp as interval.ts). */
function colorIvP3(r: Iv, g: Iv, b: Iv): ColorIv {
  const rl = linearize(r), gl = linearize(g), bl = linearize(b);
  const l_ = cbrt(dot(M1_P3[0], rl, gl, bl));
  const m_ = cbrt(dot(M1_P3[1], rl, gl, bl));
  const s_ = cbrt(dot(M1_P3[2], rl, gl, bl));
  const L = clamp(dot([0.2104542553, 0.793617785, -0.0040720468], l_, m_, s_), 0, 1);
  const aa = dot([1.9779984951, -2.428592205, 0.4505937099], l_, m_, s_);
  const bb = dot([0.0259040371, 0.7827717662, -0.808675766], l_, m_, s_);
  const C = sqrt(add(square(aa), square(bb)));
  return { L, C, Y: dot(Y_P3, rl, gl, bl), a: aa, b: bb };
}
const colorOf = GAMUT === 'p3' ? colorIvP3 : colorIv;

const A_TARGET = Math.pow(1.05, POL_K - 1); // A(white)
const B_TARGET = Math.pow(0.05, 1 - POL_K); // B(black)

/** Enclosure of the weight driving the chroma ramp. w >= 0 holds exactly,
 *  since |a cos θ + b sin θ| <= C, so the lower end is clamped at 0. */
function weight(col: ColorIv): Iv {
  if (WEIGHT === 'chroma') return col.C;
  const w = mulK(add(col.C, add(mulK(col.a, Math.cos(THETA_L)), mulK(col.b, Math.sin(THETA_L)))), 0.5);
  return imax(w, 0);
}

function penalisedProxy(col: ColorIv): Iv {
  const satW = RAMP === 'linear'
    ? mulK(weight(col), 1 / C_THRESH)
    : imin(mulK(square(weight(col)), 1 / (C_THRESH * C_THRESH)), 1);
  const exp = addK(mulK(satW, CHROMA_K), 1);
  return powK(powIv(col.L, exp), 3);
}
function A(col: ColorIv): Iv {
  const lY = penalisedProxy(col);
  return div(powK(addK(lY, 0.05), POL_K), addK(col.Y, 0.05));
}
function B(col: ColorIv): Iv {
  const dY = powK(col.L, 3);
  return div(addK(col.Y, 0.05), powK(addK(dY, 0.05), POL_K));
}

interface Cube { r: Iv; g: Iv; b: Iv }
const seg = (lo: number, hi: number): Iv => ({ lo, hi });
function widest(c: Cube): keyof Cube {
  const w = { r: c.r.hi - c.r.lo, g: c.g.hi - c.g.lo, b: c.b.hi - c.b.lo };
  return w.r >= w.g && w.r >= w.b ? 'r' : w.g >= w.b ? 'g' : 'b';
}
function split(c: Cube): [Cube, Cube] {
  const d = widest(c);
  const iv = c[d];
  const mid = (iv.lo + iv.hi) / 2;
  return [{ ...c, [d]: seg(iv.lo, mid) }, { ...c, [d]: seg(mid, iv.hi) }];
}

/** Prove fn(col) <= target over the colour cube; `corner` is the single point of
 *  equality (handled deductively). Returns certification stats. */
function prove(
  label: string,
  fn: (c: ColorIv) => Iv,
  target: number,
  cornerHits: (c: Cube) => boolean,
  maxDepth: number,
) {
  let certified = 0, corner = 0, boxes = 0, deepest = 0, failed = 0;
  const uncertified: Cube[] = []; // the first few, for the report
  const stack: [Cube, number][] = [[{ r: seg(0, 1), g: seg(0, 1), b: seg(0, 1) }, 0]];
  while (stack.length) {
    const [cube, depth] = stack.pop()!;
    boxes++;
    const v = fn(colorOf(cube.r, cube.g, cube.b));
    if (v.hi <= target) { certified++; continue; }
    // Cube fully inside the anchor neighbourhood -> deductive equality region.
    if (cornerHits(cube)) { corner++; continue; }
    if (depth >= maxDepth) { failed++; if (uncertified.length < 6) uncertified.push(cube); continue; }
    deepest = Math.max(deepest, depth + 1);
    const [x, y] = split(cube);
    stack.push([x, depth + 1], [y, depth + 1]);
  }
  const ok = failed === 0;
  console.log(`\n[${label}]  target ${target.toFixed(6)}`);
  console.log(`  boxes ${boxes.toLocaleString()}   certified ${certified.toLocaleString()}   equality-corner boxes ${corner}   deepest ${deepest}`);
  console.log(`  UNCERTIFIED (interior, hit depth ${maxDepth}): ${failed}`);
  if (!ok) {
    for (const c of uncertified.slice(0, 6)) {
      const mid = (iv: Iv) => ((iv.lo + iv.hi) / 2).toFixed(3);
      const col = colorOf(c.r, c.g, c.b);
      console.log(`    rgb≈(${mid(c.r)},${mid(c.g)},${mid(c.b)}) C≤${col.C.hi.toFixed(3)} ${label}=[${fn(col).lo.toFixed(5)},${fn(col).hi.toFixed(5)}] over ${target.toFixed(5)}`);
    }
  }
  return ok;
}

function main() {
  const maxDepth = Number(process.argv[2] || 44);
  console.log('FP=0 proof — verified 3-D lemmas (issue #14, Option 2)');
  console.log(`POL_K=${POL_K}  A(white)=1.05^(k-1)=${A_TARGET.toFixed(6)}  B(black)=0.05^(1-k)=${B_TARGET.toFixed(6)}`);
  console.log(`identity  21^(1-k)*A(white)*B(black) = ${(Math.pow(21, 1 - POL_K) * A_TARGET * B_TARGET).toFixed(12)}`);

  const RHO = Number(process.argv[3] || 0); // anchor-neighbourhood radius (0 => full cube, complete proof)
  const LOD_CAP = Number(process.argv[4] || 20.9); // production cap (both polarities)
  // With cap < 21 the bound gets slack s^2 = 21/cap; split evenly across the two
  // lemmas so even the anchor certifies -> complete proof of OKCA <= WCAG.
  const s = Math.sqrt(21 / LOD_CAP);
  // OKCA_SLACK_A sets lemma A's share of the slack s^2 (default half each). Any
  // split proves the same bound: the two targets still multiply to A(white)*B(black)*s^2.
  const alpha = process.env.OKCA_SLACK_A ? Number(process.env.OKCA_SLACK_A) : 0.5;
  const aT = A_TARGET * Math.pow(s, 2 * alpha), bT = B_TARGET * Math.pow(s, 2 * (1 - alpha));
  // cube fully inside the white / black neighbourhood
  const nearWhite = (c: Cube) => c.r.lo >= 1 - RHO && c.g.lo >= 1 - RHO && c.b.lo >= 1 - RHO;
  const nearBlack = (c: Cube) => c.r.hi <= RHO && c.g.hi <= RHO && c.b.hi <= RHO;

  console.log(`gamut=${GAMUT}`);
  console.log(`weight=${WEIGHT}${WEIGHT === 'opponent' ? ' (θ_L = 9.4°)' : ''}`);
  console.log(`cap=${LOD_CAP}  slack factor s=${s.toFixed(5)}  lemma A's share of s^2: ${alpha}  anchor-ball RHO=${RHO}`);
  console.log(`combined bound at anchor: (cap/21^k)*A(white)*B(black) = cap/21 = ${(LOD_CAP / 21).toFixed(5)}  (<1 => slack for the anchors)`);
  const okA = prove('A(l) <= A(white)*s', A, aT, nearWhite, maxDepth);
  const okB = prove('B(d) <= B(black)*s', B, bT, nearBlack, maxDepth);

  console.log('\n────────────────────────────────────────────────────────');
  if (okA && okB) {
    console.log(`BOTH lemmas verified. With the exact identity, for every ${GAMUT_NAME} pair:`);
    console.log('  (cap/21^k)*A(l)*B(d) <= (cap/21^k)*A(white)*B(black)*s^2 = (cap/21)*(21/cap) = 1  =>  OKCA <= WCAG.');
    console.log(`=> FP=0 proven over the full ${GAMUT_NAME} gamut (interval-verified lemmas + exact identity).`);
    console.log('   Step 4 (induction, opponent-axis lift) raises the darker proxy (L^(3s/eD) >= L^3), so B(d) only falls: the bound holds a fortiori.');
    console.log('   Step 6 (flare ceiling) is a min() with this score, so the published score inherits it.');
  } else {
    console.log('At least one lemma left interior boxes uncertified — increase depth or inspect above.');
  }
}

main();
