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

/** Prove fn(col) <= target over the sRGB cube; `corner` is the single point of
 *  equality (handled deductively). Returns certification stats. */
function prove(
  label: string,
  fn: (c: ColorIv) => Iv,
  target: number,
  cornerHits: (c: Cube) => boolean,
  maxDepth: number,
) {
  let certified = 0, corner = 0, boxes = 0, deepest = 0;
  const uncertified: Cube[] = [];
  const stack: [Cube, number][] = [[{ r: seg(0, 1), g: seg(0, 1), b: seg(0, 1) }, 0]];
  while (stack.length) {
    const [cube, depth] = stack.pop()!;
    boxes++;
    const v = fn(colorIv(cube.r, cube.g, cube.b));
    if (v.hi <= target) { certified++; continue; }
    // Cube fully inside the anchor neighbourhood -> deductive equality region.
    if (cornerHits(cube)) { corner++; continue; }
    if (depth >= maxDepth) { uncertified.push(cube); continue; }
    deepest = Math.max(deepest, depth + 1);
    const [x, y] = split(cube);
    stack.push([x, depth + 1], [y, depth + 1]);
  }
  const ok = uncertified.length === 0;
  console.log(`\n[${label}]  target ${target.toFixed(6)}`);
  console.log(`  boxes ${boxes.toLocaleString()}   certified ${certified.toLocaleString()}   equality-corner boxes ${corner}   deepest ${deepest}`);
  console.log(`  UNCERTIFIED (interior, hit depth ${maxDepth}): ${uncertified.length}`);
  if (!ok) {
    for (const c of uncertified.slice(0, 6)) {
      const mid = (iv: Iv) => ((iv.lo + iv.hi) / 2).toFixed(3);
      const col = colorIv(c.r, c.g, c.b);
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
  const aT = A_TARGET * s, bT = B_TARGET * s;
  // cube fully inside the white / black neighbourhood
  const nearWhite = (c: Cube) => c.r.lo >= 1 - RHO && c.g.lo >= 1 - RHO && c.b.lo >= 1 - RHO;
  const nearBlack = (c: Cube) => c.r.hi <= RHO && c.g.hi <= RHO && c.b.hi <= RHO;

  console.log(`weight=${WEIGHT}${WEIGHT === 'opponent' ? ' (θ_L = 9.4°)' : ''}`);
  console.log(`cap=${LOD_CAP}  slack factor s=${s.toFixed(5)}  anchor-ball RHO=${RHO}`);
  console.log(`combined bound at anchor: (cap/21^k)*A(white)*B(black) = cap/21 = ${(LOD_CAP / 21).toFixed(5)}  (<1 => slack for the anchors)`);
  const okA = prove('A(l) <= A(white)*s', A, aT, nearWhite, maxDepth);
  const okB = prove('B(d) <= B(black)*s', B, bT, nearBlack, maxDepth);

  console.log('\n────────────────────────────────────────────────────────');
  if (okA && okB) {
    console.log('BOTH lemmas verified. With the exact identity, for every sRGB pair:');
    console.log('  (cap/21^k)*A(l)*B(d) <= (cap/21^k)*A(white)*B(black)*s^2 = (cap/21)*(21/cap) = 1  =>  OKCA <= WCAG.');
    console.log('=> FP=0 proven over the full sRGB gamut (interval-verified lemmas + exact identity).');
    console.log('   Step 4 (induction, opponent-axis lift) raises the darker proxy (L^(3s/eD) >= L^3), so B(d) only falls: the bound holds a fortiori.');
    console.log('   Step 6 (flare ceiling) is a min() with this score, so the published score inherits it.');
  } else {
    console.log('At least one lemma left interior boxes uncertified — increase depth or inspect above.');
  }
}

main();
