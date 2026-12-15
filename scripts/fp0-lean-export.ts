/**
 * Export lemma A's and lemma B's interval proofs to Lean
 * (proofs/lean/OkcaProofs/LemmaABox.lean, LemmaBBox.lean).
 *
 * Re-runs each lemma's branch-and-bound with the verifier's interval ops
 * (scripts/interval.ts) and splitting rule (widest side, as fp0-proof.ts) and
 * writes certificates holding the bounds Lean needs, as exact rationals (each
 * float's exact value). A box is a leaf once its certificate can be built:
 * for lemma B, when the verifier's bound clears the target; for lemma A, when
 * a floating-point pre-check of Lean's exact checks passes with wide margins.
 *
 *   npm run fp0:lean-export             sample boxes -> OkcaProofs/Lemma{A,B}Samples.lean
 *   npm run fp0:lean-export -- --all    whole trees -> OkcaLemmaA/, OkcaLemmaB/ (generated,
 *                                       not committed), checked by `lake build OkcaLemmaA OkcaLemmaB`
 *   add --lemma=A or --lemma=B to export one lemma only
 */
import { mkdirSync, rmSync, writeFileSync } from 'fs';
import { join } from 'path';
import { Iv, addK, powK, div, colorIv, linearize, add, mulK, cbrt } from './interval';

// Production constants (src/index.ts). lean-constants.spec.ts keeps them equal.
const POL_K = 1.1;
const CAP = 20.9;
const CHROMA_K = 0.22;
const C_THRESH = 0.15;
const OPP_THETA_L = 9.4;

const B_TARGET = Math.pow(0.05, 1 - POL_K) * Math.sqrt(21 / CAP);

interface Cube { r: Iv; g: Iv; b: Iv }
const seg = (lo: number, hi: number): Iv => ({ lo, hi });

function B(cube: Cube): Iv {
  const col = colorIv(cube.r, cube.g, cube.b);
  return div(addK(col.Y, 0.05), powK(addK(powK(col.L, 3), 0.05), POL_K));
}

/** Exact value of a double as a Lean ℚ literal. */
function q(x: number): string {
  if (x === 0) return '0';
  const dv = new DataView(new ArrayBuffer(8));
  dv.setFloat64(0, x);
  const bits = dv.getBigUint64(0);
  const neg = bits >> 63n === 1n;
  const ex = Number((bits >> 52n) & 0x7ffn);
  let m = bits & ((1n << 52n) - 1n);
  let e: number;
  if (ex === 0) e = -1074; else { m |= 1n << 52n; e = ex - 1075; }
  while (e < 0 && (m & 1n) === 0n) { m >>= 1n; e++; }
  const num = e >= 0 ? m << BigInt(e) : m;
  const s = e >= 0 ? `${num}` : `${num} / ${1n << BigInt(-e)}`;
  return neg ? `-(${s})` : `(${s})`;
}

/** Channels and LMS cube roots, with the verifier's interval ops. */
function lmsIv(c: Cube) {
  const rl = linearize(c.r), gl = linearize(c.g), bl = linearize(c.b);
  const l = add(add(mulK(rl, 0.4122214708), mulK(gl, 0.5363325363)), mulK(bl, 0.0514459929));
  const m = add(add(mulK(rl, 0.2119034982), mulK(gl, 0.6806995451)), mulK(bl, 0.1073969566));
  const s = add(add(mulK(rl, 0.0883024619), mulK(gl, 0.2817188376)), mulK(bl, 0.6299787005));
  return { rl, gl, bl, lc: cbrt(l), mc: cbrt(m), sc: cbrt(s) };
}

/** Lemma B certificate (`CertB`). */
function certB(c: Cube): number[] | null {
  if (B(c).hi > B_TARGET) return null;
  const { rl, gl, bl, lc, mc, sc } = lmsIv(c);
  const col = colorIv(c.r, c.g, c.b);
  const den = powK(addK(powK(col.L, 3), 0.05), POL_K);
  return [c.r.lo, c.r.hi, c.g.lo, c.g.hi, c.b.lo, c.b.hi,
    rl.lo, rl.hi, gl.lo, gl.hi, bl.lo, bl.hi, lc.lo, mc.lo, sc.hi, den.lo];
}

// Lemma A. cos/sin of θ_L as production computes them (LemmaABox.lean: cosθ, sinθ).
const THETA_L = (OPP_THETA_L * Math.PI) / 180;
const COS = Math.cos(THETA_L);
const SIN = Math.sin(THETA_L);
const TQ_A = 1.0072921147119728; // LemmaABox.lean's rational stand-in for A(white)·σ
const up40 = (x: number) => Math.ceil(x * 2 ** 40) / 2 ** 40;

/** Lemma A certificate (`CertA`): the verifier's bounds plus coarse values
 *  chosen so Lean's exact checks pass; null if no exponent grid works. */
function certA(c: Cube): number[] | null {
  const { rl, gl, bl, lc, mc, sc } = lmsIv(c);
  const C = colorIv(c.r, c.g, c.b).C;
  // Float estimates of the quantities Lean computes exactly from the certificate.
  const a0 = 1.9779984951 * lc.lo - 2.428592205 * mc.hi + 0.4505937099 * sc.lo;
  const a1 = 1.9779984951 * lc.hi - 2.428592205 * mc.lo + 0.4505937099 * sc.hi;
  const b0 = 0.0259040371 * lc.lo + 0.7827717662 * mc.lo - 0.808675766 * sc.hi;
  const b1 = 0.0259040371 * lc.hi + 0.7827717662 * mc.hi - 0.808675766 * sc.lo;
  const Lhi = 0.2104542553 * lc.hi + 0.793617785 * mc.hi - 0.0040720468 * sc.lo;
  const LH = Math.max(0, Math.ceil((Lhi + 1e-12) * 2 ** 32) / 2 ** 32);
  const eLo = 1 + (CHROMA_K * ((C.lo + a0 * COS + b0 * SIN) / 2)) / C_THRESH;
  const eHi = 1 + (CHROMA_K * ((C.hi + a1 * COS + b1 * SIN) / 2)) / C_THRESH;
  const yLo = 0.2126 * rl.lo + 0.7152 * gl.lo + 0.0722 * bl.lo;
  if (!(yLo + 0.05 > 1e-9)) return null;
  for (const Q of [64, 1024, 16384, 262144]) {
    const nLo = Math.floor(eLo * Q) - 1;
    const nHi = Math.ceil(eHi * Q) + 1;
    if (nLo < 1) continue;
    const v = LH <= 1 ? Math.pow(LH, nLo / Q) : Math.pow(LH, nHi / Q);
    const V = up40(v * (1 + 1e-10));
    const D = up40(Math.pow(V * V * V + 0.05, POL_K) * (1 + 1e-10));
    if (D <= TQ_A * (yLo + 0.05) * (1 - 1e-12)) {
      return [c.r.lo, c.r.hi, c.g.lo, c.g.hi, c.b.lo, c.b.hi,
        rl.lo, rl.hi, gl.lo, gl.hi, bl.lo, bl.hi,
        lc.lo, lc.hi, mc.lo, mc.hi, sc.lo, sc.hi, C.lo, C.hi, LH, Q, nLo, nHi, V, D];
    }
  }
  return null;
}

interface Spec {
  lemma: 'A' | 'B';
  cert: (c: Cube) => number[] | null;
  good: string; ofCert: string; split: string;
  box: string; ns: string; lib: string;
}
const SPECS: Spec[] = [
  { lemma: 'A', cert: certA, good: 'GoodA', ofCert: 'goodA_of_cert', split: 'goodA_split_',
    box: 'OkcaProofs.LemmaABox', ns: 'Okca.LemmaA', lib: 'OkcaLemmaA' },
  { lemma: 'B', cert: certB, good: 'Good', ofCert: 'good_of_cert', split: 'good_split_',
    box: 'OkcaProofs.LemmaBBox', ns: 'Okca.LemmaB', lib: 'OkcaLemmaB' },
];

type Tree =
  | { kind: 'leaf'; cube: Cube; depth: number }
  | { kind: 'node'; cube: Cube; dim: keyof Cube; mid: number; lo: Tree; hi: Tree; leaves: number };

/** A lemma's split tree, splitting the widest side as fp0-proof.ts does. */
function search(sp: Spec, cube: Cube, depth: number): Tree {
  if (sp.cert(cube)) return { kind: 'leaf', cube, depth };
  if (depth >= 44) throw new Error(`lemma ${sp.lemma}: uncertified box`);
  const w = { r: cube.r.hi - cube.r.lo, g: cube.g.hi - cube.g.lo, b: cube.b.hi - cube.b.lo };
  const dim: keyof Cube = w.r >= w.g && w.r >= w.b ? 'r' : w.g >= w.b ? 'g' : 'b';
  const mid = (cube[dim].lo + cube[dim].hi) / 2;
  const lo = search(sp, { ...cube, [dim]: seg(cube[dim].lo, mid) }, depth + 1);
  const hi = search(sp, { ...cube, [dim]: seg(mid, cube[dim].hi) }, depth + 1);
  return { kind: 'node', cube, dim, mid, lo, hi, leaves: count(lo) + count(hi) };
}
const count = (t: Tree): number => (t.kind === 'leaf' ? 1 : t.leaves);

const box = (c: Cube) =>
  `⟨${[c.r.lo, c.r.hi, c.g.lo, c.g.hi, c.b.lo, c.b.hi].map(q).join(', ')}⟩`;
const certLit = (sp: Spec, c: Cube) => `⟨${sp.cert(c)!.map(q).join(', ')}⟩`;
const LEAN = join(__dirname, '../../proofs/lean');

/** Theorems proving `Good` for every node of a subtree, children first. */
function emitSubtree(sp: Spec, t: Tree, path: string, out: string[]) {
  const name = `n_${path}`;
  if (t.kind === 'leaf') {
    out.push(`theorem ${name} : ${sp.good} ${box(t.cube)} :=`,
      `  ${sp.ofCert} ${certLit(sp, t.cube)} (by decide +kernel)`);
    return;
  }
  emitSubtree(sp, t.lo, path + '0', out);
  emitSubtree(sp, t.hi, path + '1', out);
  out.push(`theorem ${name} : ${sp.good} ${box(t.cube)} :=`,
    `  ${sp.split}${t.dim} ${q(t.mid)} n_${path}0 n_${path}1`);
}

function exportAll(sp: Spec, tree: Tree) {
  const CHUNK = 1500;
  const dir = join(LEAN, sp.lib);
  rmSync(dir, { recursive: true, force: true });
  mkdirSync(dir, { recursive: true });
  const header = (imports: string[]) => [
    '-- Generated by scripts/fp0-lean-export.ts --all. Do not edit.',
    ...imports.map((m) => `import ${m}`), '',
    `namespace ${sp.ns}.Gen`, `open ${sp.ns}`, '',
  ];
  const parts: string[] = [];
  const top: string[] = [];
  const walk = (t: Tree, path: string) => {
    if (count(t) <= CHUNK) {
      const mod = `Part${parts.length}`;
      const out = header([sp.box]);
      emitSubtree(sp, t, path, out);
      out.push('', `end ${sp.ns}.Gen`, '');
      writeFileSync(join(dir, `${mod}.lean`), out.join('\n'));
      parts.push(`${sp.lib}.${mod}`);
      return;
    }
    if (t.kind === 'leaf') throw new Error('unreachable');
    walk(t.lo, path + '0');
    walk(t.hi, path + '1');
    top.push(`theorem n_${path} : ${sp.good} ${box(t.cube)} :=`,
      `  ${sp.split}${t.dim} ${q(t.mid)} n_${path}0 n_${path}1`);
  };
  walk(tree, '');
  const root = header(parts);
  root.push(...top, '', `end ${sp.ns}.Gen`, '');
  writeFileSync(join(dir, 'Root.lean'), root.join('\n'));
  console.log(`  wrote ${parts.length} parts to proofs/lean/${sp.lib}/`);
}

function leavesOf(t: Tree): [Cube, number][] {
  return t.kind === 'leaf' ? [[t.cube, t.depth]] : [...leavesOf(t.lo), ...leavesOf(t.hi)];
}

function exportSamples(sp: Spec, tree: Tree) {
  const certified = leavesOf(tree);
  const byDepth = [...certified].sort((x, y) => x[1] - y[1]);
  const knee = 0.04045;
  const spansKnee = certified.find(([c]) => c.r.lo < knee && c.r.hi > knee)!;
  const black = certified.find(([c]) => c.r.lo === 0 && c.g.lo === 0 && c.b.lo === 0)!;
  let chosen: [string, Cube][] = [
    ['shallowest', byDepth[0][0]],
    ['median', byDepth[Math.floor(byDepth.length / 2)][0]],
    ['deepest', byDepth[byDepth.length - 1][0]],
    ['spansKnee', spansKnee[0]],
    ['atBlack', black[0]],
  ];
  chosen = chosen.filter(([, c], i) => chosen.findIndex(([, x]) => x === c) === i);
  const lines = [
    '-- Generated by scripts/fp0-lean-export.ts. Do not edit.',
    `-- Sample lemma-${sp.lemma} boxes, checked on every build; the full tree is \`lake build ${sp.lib}\`.`,
    `import ${sp.box}`, '',
    `namespace ${sp.ns}.Samples`, `open ${sp.ns}`, '',
  ];
  for (const [name, c] of chosen) {
    const d = certified.find(([x]) => x === c)![1];
    console.log(`    ${name}: depth ${d}  r=[${c.r.lo},${c.r.hi}] g=[${c.g.lo},${c.g.hi}] b=[${c.b.lo},${c.b.hi}]`);
    lines.push(`/-- depth ${d} -/`, `theorem ${name} : ${sp.good} ${box(c)} :=`,
      `  ${sp.ofCert} ${certLit(sp, c)} (by decide +kernel)`, '');
  }
  lines.push(`end ${sp.ns}.Samples`, '');
  writeFileSync(join(LEAN, `OkcaProofs/Lemma${sp.lemma}Samples.lean`), lines.join('\n'));
  console.log(`  wrote ${chosen.length} sample boxes to proofs/lean/OkcaProofs/Lemma${sp.lemma}Samples.lean`);
}

function main() {
  const only = process.argv.find((a) => a.startsWith('--lemma='))?.slice('--lemma='.length);
  for (const sp of SPECS.filter((x) => !only || x.lemma === only)) {
    const tree = search(sp, { r: seg(0, 1), g: seg(0, 1), b: seg(0, 1) }, 0);
    const depth = leavesOf(tree).reduce((m, [, d]) => Math.max(m, d), 0);
    console.log(`lemma ${sp.lemma}: ${count(tree).toLocaleString()} boxes, deepest ${depth}`);
    if (process.argv.includes('--all')) exportAll(sp, tree); else exportSamples(sp, tree);
  }
}

main();
