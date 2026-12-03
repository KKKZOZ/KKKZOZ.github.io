// Figures for content/posts/weekly/weekly-2026-11-30.typ, drawn with cetz.
// True scale (1pt per unit, y grows upward, under ~560pt wide), colours from
// the theme kit so every figure follows the day / night switch. Toy examples
// are computed by hand; measured numbers come from the expbook entry
// benchmark-prox-stage1-approximation#exp-bitplane-allocation.

#import "@tola-modules/nasapunk:0.0.0": arrow, axis-stroke, c, cetz, grid-stroke, num, palette, series, tag, txt, x-ticks, y-grid

#let paper = palette.paper
#let canvas(body) = cetz.canvas(length: 1pt, body)
#let lbl = txt.with(fill: c.ink)
#let arrow = arrow.with(w: .8pt)
#let log2(v) = calc.log(v, base: 2)

// ============================================================================
// 1. Recap: input sparsity as 0-bit quantization
// ============================================================================

// Ten input rows, the same budget of 10 row-bits spent two ways: Prox reads
// the 5 largest rows at 2 bits (tau_x = 1.2); bit planes read plane p of row i
// when |x_i| >= tau_p (tau = 0.8, 1.6, 3.2).
#let fig-two-rules() = canvas({
  import cetz.draw: *
  let xs = (0.3, 2.6, 0.9, 5.2, 0.4, 1.4, 3.1, 0.7, 1.3, 0.2)
  let taus = (0.8, 1.6, 3.2)
  let tau-x = 1.2
  let (x0, pitch, cw, sy, base) = (118, 30, 22, 18, 92)
  let w = xs.len() * pitch
  // |x_i| bars with both sets of thresholds.
  content((x0 - 8, base + 50), lbl[input |x#sub[i]|], anchor: "east")
  for (i, v) in xs.enumerate() {
    let x = x0 + i * pitch
    rect((x, base), (x + cw, base + v * sy), fill: c.grey2, stroke: none)
  }
  line((x0 - 4, base), (x0 + w, base), stroke: axis-stroke)
  for (p, t) in taus.enumerate() {
    line((x0 - 4, base + t * sy), (x0 + w, base + t * sy), stroke: (paint: c.orange, thickness: .8pt, dash: "dashed"))
    content((x0 + w + 4, base + t * sy), txt(size: 7pt, fill: c.orange)[τ#sub[#(p + 1)] = #t], anchor: "west")
  }
  line((x0 - 4, base + tau-x * sy), (x0 + w, base + tau-x * sy), stroke: (paint: c.teal, thickness: 1pt, dash: "dotted"))
  content((x0 + w + 46, base + tau-x * sy), txt(size: 7pt, fill: c.teal)[τ#sub[x] = 1.2 (Prox)], anchor: "west")
  // Prox: one strip, 0 or 2 bits per row.
  let yp = 64
  content((x0 - 8, yp + 6), lbl[Prox: 0 or 2 bits], anchor: "east")
  for (i, v) in xs.enumerate() {
    let x = x0 + i * pitch
    let on = v >= tau-x
    rect((x, yp), (x + cw, yp + 12), fill: if on { c.teal1 } else { c.grey1 }, stroke: .5pt + if on { c.teal } else { c.line })
    content((x + cw / 2, yp + 6), lbl(if on { "2" } else { "0" }, size: 7pt, fill: if on { c.ink } else { c.muted }))
  }
  content((x0 + w + 4, yp + 6), lbl[5 rows × 2 bits = 10], anchor: "west")
  // Bit planes: one strip per plane.
  for (p, t) in taus.enumerate() {
    let y = 38 - p * 16
    content((x0 - 8, y + 6), lbl[plane #(p + 1)], anchor: "east")
    let n = 0
    for (i, v) in xs.enumerate() {
      let x = x0 + i * pitch
      let on = v >= t
      if on { n += 1 }
      rect((x, y), (x + cw, y + 12), fill: if on { c.orange1 } else { c.grey1 }, stroke: .5pt + if on { c.orange } else { c.line })
    }
    content((x0 + w + 4, y + 6), lbl([#n #if n == 1 [row] else [rows]], size: 7.5pt), anchor: "west")
  }
  content((x0 + w + 4, -14), lbl[6 + 3 + 1 = 10], anchor: "west")
  // Brace label for the plane strips.
  line((x0 - 70, 6), (x0 - 70, 50), stroke: axis-stroke)
  content((x0 - 76, 28), lbl([bit planes \ 0 to 3 \ per row], size: 7.5pt), anchor: "east")
  content((x0 - 8, -14), txt(size: 7pt)[input row _i_], anchor: "east")
  for i in range(xs.len()) {
    content((x0 + i * pitch + cw / 2, -14), lbl(str(i + 1), size: 6.5pt, fill: c.muted))
  }
})

// Uniform quantization of weights in [-1, 1]. (a) Cells, stored midpoints and
// the error of one weight w = 0.9 at b = 0..3. (b) The error w - w_hat over the
// whole interval: w itself at b = 0, then a sawtooth of height ±Δ/2.
#let fig-quant-error() = canvas({
  import cetz.draw: *
  let (sx, pitch, sy) = (80, 24, 42)
  let w = 0.9
  let cells(b) = calc.pow(2, b)
  let mid(v, b) = if b == 0 { 0 } else {
    let d = 2 / cells(b)
    -1 + (calc.min(calc.floor((v + 1) / d), cells(b) - 1) + 0.5) * d
  }
  // (a) One weight at b = 0..3.
  let Xa(v) = (v + 1) * sx
  let Ya(b) = (3 - b) * pitch + 20
  let top = Ya(0) + 22
  content((Xa(-1) - 30, top), lbl([(a) one weight, _w_ = 0.9], weight: 600), anchor: "west")
  for b in range(4) {
    let (y, n) = (Ya(b), cells(b))
    content((Xa(-1) - 8, y), lbl([_b_ = #b], size: 7.5pt), anchor: "east")
    line((Xa(-1), y), (Xa(1), y), stroke: axis-stroke)
    for k in range(n + 1) {
      let v = -1 + k * 2 / n
      line((Xa(v), y - 4), (Xa(v), y + 4), stroke: axis-stroke)
    }
    let m = mid(w, b)
    line((Xa(m), y), (Xa(w), y), stroke: 2.2pt + c.orange)
    let vals = if b == 0 { (0,) } else { range(n).map(k => -1 + (k + 0.5) * 2 / n) }
    for v in vals { circle((Xa(v), y), radius: 2.2, fill: c.blue, stroke: .6pt + paper) }
    content((Xa(1) + 6, y), lbl([error #num(w - m, digits: 3)], size: 7pt, fill: c.orange), anchor: "west")
  }
  line((Xa(w), Ya(3) - 7), (Xa(w), Ya(0) + 7), stroke: 1pt + c.ink)
  for v in (-1, 0, 1) { content((Xa(v), Ya(3) - 14), lbl(str(v), size: 7pt, fill: c.muted)) }
  // (b) The error over the whole interval.
  let bx = Xa(1) + 100
  let yc = Ya(1.5)
  let Xb(v) = bx + (v + 1) * sx
  let Yb(e) = yc + e * sy
  content((Xb(-1) - 30, top), lbl([(b) error _w_ − _ŵ_ for every _w_], weight: 600), anchor: "west")
  y-grid((-1, -0.5, 0, 0.5, 1), Yb, Xb(-1), Xb(1), axis: 0, gap: 5, size: 7pt, fill: c.muted)
  line((Xb(-1), Yb(-1)), (Xb(1), Yb(1)), stroke: 1.2pt + c.muted)
  for (b, color) in ((1, c.blue), (2, c.orange)) {
    let d = 2 / cells(b)
    for k in range(cells(b)) {
      let lo = -1 + k * d
      line((Xb(lo), Yb(-d / 2)), (Xb(lo + d), Yb(d / 2)), stroke: 1.4pt + color)
    }
  }
  for (b, e, ms, color) in ((0, 1, "1/3", c.muted), (1, 0.5, "1/12", c.blue), (2, 0.25, "1/48", c.orange)) {
    content((Xb(1) + 5, Yb(e)), lbl([_b_ = #b: mean square #ms], size: 7pt, fill: color, weight: 600), anchor: "west")
  }
  for v in (-1, 0, 1) { content((Xb(v), Yb(-1) - 10), lbl(str(v), size: 7pt, fill: c.muted)) }
  content((Xb(0), Yb(-1) - 22), txt(size: 7.5pt)[weight _w_])
  content((Xa(0), Ya(3) - 26), txt(size: 7.5pt)[weight _w_])
})

// The 4-row example on a log scale: one bit lowers a bar by log2(4) = 2.
#let fig-waterfill() = canvas({
  import cetz.draw: *
  let ls = (6, 4, 2, -2) // log2(a_i), a = 64, 16, 4, 0.25
  let scores = ("8", "4", "2", "0.5")
  let sy = 11
  let Y(l) = (l + 3) * sy
  let (bw, pitch) = (26, 40)
  let panel(x0, title, bits, water: none) = {
    content((x0, Y(7) + 12), lbl(title, weight: 600), anchor: "west")
    let w = 4 * pitch
    for l in (-2, 0, 2, 4, 6) {
      line((x0 - 4, Y(l)), (x0 + w, Y(l)), stroke: grid-stroke)
    }
    for (i, l) in ls.enumerate() {
      let x = x0 + 8 + i * pitch
      let b = bits.at(i)
      let r = l - 2 * b
      rect((x, 0), (x + bw, Y(r)), fill: c.grey2, stroke: none)
      for p in range(b) {
        let (lo, hi) = (l - 2 * (p + 1), l - 2 * p)
        rect((x, Y(lo)), (x + bw, Y(hi)), fill: c.blue, stroke: .6pt + paper)
        content((x + bw / 2, (Y(lo) + Y(hi)) / 2), lbl("bit " + str(p + 1), size: 6.5pt, fill: paper))
      }
      content((x + bw / 2, -9), lbl(scores.at(i), size: 7.5pt))
      content((x + bw / 2, -21), lbl(str(b), size: 7.5pt, fill: c.blue, weight: 600))
      let e = calc.pow(2.0, r)
      content((x + bw / 2, -33), lbl(if e < 1 { str(e) } else { str(int(e)) }, size: 7.5pt))
    }
    line((x0 - 4, 0), (x0 + w, 0), stroke: axis-stroke)
    if water != none {
      line((x0 - 4, Y(water)), (x0 + w + 4, Y(water)), stroke: (paint: c.teal, thickness: 1pt, dash: "dashed"))
      content((x0 + w + 6, Y(water)), txt(size: 7pt, fill: c.teal)[water level θ = 1], anchor: "west")
    }
  }
  panel(0, [(a) greedy], (3, 2, 1, 0), water: 0)
  panel(270, [(b) Prox: 0 or 2 bits], (2, 2, 2, 0))
  for (l, s) in ((-2, "1/4"), (0, "1"), (2, "4"), (4, "16"), (6, "64")) {
    content((-8, Y(l)), lbl(s, size: 7pt, fill: c.muted), anchor: "east")
  }
  content((-8, Y(7)), txt(size: 7pt, fill: c.muted)[error], anchor: "east")
  for (y, s) in ((-9, [score]), (-21, [bits]), (-33, [error left])) {
    content((-8, y), txt(size: 7pt)[#s], anchor: "east")
  }
  content((88, -50), lbl([6 bits → error *3.25*], size: 8pt))
  content((358, -50), lbl([6 bits → error *5.5*], size: 8pt))
  rect((120, -72), (130, -64), fill: c.blue, stroke: none)
  content((134, -68), txt[removed by one bit (÷4)], anchor: "west")
  rect((260, -72), (270, -64), fill: c.grey2, stroke: none)
  content((274, -68), txt[error left], anchor: "west")
})

// Bits per row against the row's score (log2 of score / sqrt(theta)).
#let fig-bit-staircase() = canvas({
  import cetz.draw: *
  let (sx, sy) = (62, 22)
  let (lo, hi, bmax) = (-1.5, 4.4, 4.4)
  let X(l) = (l - lo) * sx
  let Y(b) = b * sy
  rect((X(lo), 0), (X(0), Y(bmax)), fill: c.grey1, stroke: none)
  content((X((lo + 0) / 2), Y(bmax) - 8), txt(size: 7pt)[0 bits = skipped input], anchor: "north")
  y-grid(range(5), Y, X(lo), X(hi), gap: 5)
  content((X(lo) - 22, Y(bmax / 2)), txt(size: 7.5pt)[bits #linebreak() _b#sub[i]_], anchor: "east")
  x-ticks(((-1, [√θ / 2]), (0, [√θ]), (1, [2√θ]), (2, [4√θ]), (3, [8√θ]), (4, [16√θ])), X)
  content((X((lo + hi) / 2), -27), txt[row score #box[$|x_i| dot norm(W_(i,:))$] (log scale, ×2 per tick)])
  // Closed form, clipped at 0.
  line((X(lo), 0), (X(0), 0), (X(hi), Y(hi)), stroke: (paint: c.muted, thickness: 1pt, dash: "dashed"))
  content((X(hi) + 4, Y(hi)), txt(size: 7pt, fill: c.muted)[closed form #box[$1/2 log_2 (a_i \/ theta)$]], anchor: "west")
  // Whole bits: one more each time the score doubles.
  let pts = ((X(lo), 0), (X(0), 0))
  for k in range(4) {
    pts += ((X(k), Y(k + 1)), (X(calc.min(k + 1, hi)), Y(k + 1)))
  }
  pts += ((X(hi), Y(4)),)
  line(..pts, stroke: (paint: c.orange, thickness: 1.6pt, join: "round"))
  content((X(hi) + 4, Y(4) - 4), lbl("whole bits", size: 7.5pt, fill: c.orange, weight: 600), anchor: "west")
  // Prox: one threshold, 0 or 2 bits.
  let tx = 1.4
  line((X(lo), 1.5), (X(tx), 1.5), (X(tx), Y(2)), (X(hi), Y(2)), stroke: (paint: c.teal, thickness: 1.6pt, join: "round"))
  content((X(hi) + 4, Y(2)), lbl("Prox: 0 or 2", size: 7.5pt, fill: c.teal, weight: 600), anchor: "west")
  content((X(tx), Y(2) + 4), txt(size: 7pt, fill: c.teal)[τ#sub[x]], anchor: "south")
  // The four rows of the greedy example (θ = 1): scores 8, 4, 2, 0.5.
  for (l, b, name) in ((3, 3, "row 1"), (2, 2, "row 2"), (1, 1, "row 3"), (-1, 0, "row 4")) {
    circle((X(l), Y(b)), radius: 2.6, fill: c.ink, stroke: .8pt + paper)
    if b == 0 {
      content((X(l), Y(b) + 5), lbl(name, size: 7pt), anchor: "south")
    } else if b == 1 {
      content((X(l) - 5, Y(b) + 2), lbl(name, size: 7pt), anchor: "south-east")
    } else {
      content((X(l) + 5, Y(b) - 2), lbl(name, size: 7pt), anchor: "north-west")
    }
  }
})

// ============================================================================
// 2. Bit-plane formats
// ============================================================================

// A uniform code as a ruler over the group w = (-0.3, -0.1, 0.2, 1.4) of the
// greedy BCQ example. 16 ticks from min to max, Δ = 1.7/15; each weight drops
// to its nearest tick, q = (0, 2, 4, 15). Below, Q2_K's ruler: 4 ticks over
// the same span, q = (0, 0, 1, 3).
#let fig-ruler() = canvas({
  import cetz.draw: *
  let ws = (-0.3, -0.1, 0.2, 1.4)
  let (lo, hi) = (-0.3, 1.4)
  let (x0, len) = (104, 390)
  let X(v) = x0 + (v - lo) / (hi - lo) * len
  // One ruler: weights above it, ticks on it, each weight dropped to its tick.
  let ruler(y, n, label, show-w) = {
    let d = (hi - lo) / (n - 1)
    let qs = ws.map(v => calc.round((v - lo) / d))
    content((x0 - 14, y), lbl(label, size: 7.5pt), anchor: "east")
    line((X(lo) - 6, y), (X(hi) + 6, y), stroke: axis-stroke)
    for k in range(n) {
      let on = k in qs
      line((X(lo + k * d), y - 3), (X(lo + k * d), y + 3), stroke: axis-stroke)
      content((X(lo + k * d), y - 11), lbl(str(k), size: 7pt, fill: if on { c.orange } else { c.muted }, weight: if on { 600 } else { 400 }))
    }
    for (v, q) in ws.zip(qs) {
      let t = lo + q * d
      line((X(v), y + 19), (X(t), y + 5), stroke: (paint: c.muted, thickness: .6pt, dash: "dashed"))
      circle((X(v), y + 22), radius: 2.4, fill: c.ink, stroke: .6pt + paper)
      circle((X(t), y), radius: 2.8, fill: c.orange, stroke: .6pt + paper)
      if show-w {
        let name = if v == lo { [#str(v) = _m_] } else if v == hi { [#str(v) = max] } else { str(v) }
        content((X(v), y + 28), lbl(name, size: 7pt), anchor: "south")
      }
    }
  }
  let (y1, y2) = (70, 0)
  ruler(y1, 16, [16 ticks (4 bits)], true)
  ruler(y2, 4, [Q2_K: 4 ticks], false)
  content((x0 - 14, y1 + 22), lbl([weights _w_], size: 7.5pt), anchor: "east")
  content((x0 - 14, y1 - 11), txt(size: 7pt)[code _q_], anchor: "east")
  // The step.
  let d = (hi - lo) / 15
  let (a, b) = (X(lo + 9 * d), X(lo + 10 * d))
  line((a, y1 + 8), (b, y1 + 8), stroke: .6pt + c.blue, mark: (start: "|", end: "|", scale: .4))
  content(((a + b) / 2, y1 + 11), txt(size: 7pt, fill: c.blue)[Δ = 1.7/15 = 0.113], anchor: "south")
  // The weight −0.1: 0.2 above the start, 1.77 steps, rounded to tick 2.
  let yb = y1 - 26
  line((X(lo), yb), (X(-0.1), yb), stroke: .6pt + c.blue, mark: (start: "|", end: "|", scale: .4))
  content((X(-0.1) + 6, yb), txt(size: 7pt, fill: c.blue)[−0.1 is 0.2 above _m_: 0.2/0.113 = 1.77 steps, so _q_ = 2], anchor: "west")
})

// The four codes of fig-ruler, q = (0, 2, 4, 15), as a grid of bits: one
// column per weight, MSB on top. A plane is one row of the grid. Right: the
// same 16 bits in memory, stored by weight (packed, as Q2_K stores its codes)
// and stored by plane. Orange: the bits a row needs when it stops after 2
// planes, scattered in the first layout and contiguous in the second.
#let fig-planes() = canvas({
  import cetz.draw: *
  let ws = (-0.3, -0.1, 0.2, 1.4)
  let qs = (0, 2, 4, 15)
  let bit(q, p) = calc.rem(calc.quo(q, calc.pow(2, 4 - p)), 2)
  let need = 2
  // The grid: columns are weights, rows are planes.
  let (x0, cw, ch, pitch) = (126, 24, 14, 34)
  let Y(p) = 74 - (p - 1) * 22
  let gx(j) = x0 + j * pitch
  content((x0 - 12, Y(1) + 34), lbl([weight _w_], size: 7.5pt), anchor: "east")
  content((x0 - 12, Y(1) + 21), lbl([code _q_], size: 7.5pt), anchor: "east")
  for (j, (v, q)) in ws.zip(qs).enumerate() {
    content((gx(j) + cw / 2, Y(1) + 34), lbl(str(v), size: 7pt, fill: c.muted))
    content((gx(j) + cw / 2, Y(1) + 21), lbl(str(q), size: 7.5pt, weight: 600))
  }
  for p in range(1, 5) {
    let y = Y(p)
    let worth = calc.pow(2, 4 - p)
    content((x0 - 12, y), lbl([plane #p: bit worth #worth], size: 7.5pt), anchor: "east")
    rect((x0 - 5, y - ch / 2 - 3), (gx(3) + cw + 5, y + ch / 2 + 3), stroke: .7pt + if p <= need { c.orange } else { c.line }, radius: 2)
    for (j, q) in qs.enumerate() {
      let b = bit(q, p)
      rect((gx(j), y - ch / 2), (gx(j) + cw, y + ch / 2), fill: if b == 1 { c.grey2 } else { c.grey1 }, stroke: none)
      content((gx(j) + cw / 2, y), lbl(str(b), size: 7.5pt, fill: if b == 1 { c.ink } else { c.muted }))
    }
  }
  content((x0 - 12, Y(1) + 8), txt(size: 6.5pt)[MSB], anchor: "east")
  content((x0 - 12, Y(4) - 8), txt(size: 6.5pt)[LSB], anchor: "east")
  // Memory: 16 bits in a line, two orders.
  let (sx, bw, gap) = (306, 11, 9)
  let chunk = 4 * bw + gap
  let strip(y, title, names, bits, needed) = {
    content((sx, y + 17), lbl(title, size: 7.5pt), anchor: "west")
    for k in range(4) {
      let cx = sx + k * chunk
      for i in range(4) {
        let b = bits.at(k).at(i)
        let x = cx + i * bw
        rect((x, y - 7), (x + bw, y + 7), fill: if b == 1 { c.grey2 } else { c.grey1 }, stroke: .4pt + paper)
        content((x + bw / 2, y), lbl(str(b), size: 6.5pt, fill: if b == 1 { c.ink } else { c.muted }))
      }
      // One frame around the needed bits of this chunk, which are contiguous.
      let idx = range(4).filter(i => needed(k, i))
      if idx.len() > 0 {
        rect((cx + idx.first() * bw - 1.5, y - 8.5), (cx + (idx.last() + 1) * bw + 1.5, y + 8.5), stroke: 1pt + c.orange, radius: 1.5)
      }
      content((cx + 2 * bw, y - 14), lbl(names.at(k), size: 6.5pt, fill: c.muted))
    }
  }
  strip(Y(1) + 8, [stored by weight (packed, like Q2_K)],
    range(4).map(j => [_w_#sub[#(j + 1)]]),
    qs.map(q => range(1, 5).map(p => bit(q, p))),
    (k, i) => i < need)
  strip(Y(4) + 6, [stored by plane],
    range(1, 5).map(p => [plane #p]),
    range(1, 5).map(p => qs.map(q => bit(q, p))),
    (k, i) => k < need)
})

// Reading a 4-bit code q = 13 (binary 1101) one plane at a time, most
// significant bit first. After k planes q is known to lie in a cell of 2^(4-k)
// levels; the midpoint (filled) is unbiased, filling the unread bits with 0
// (hollow) always lands at the bottom of the cell. Arrows: the step from one
// midpoint to the next, ±4Δ, ±2Δ, ±Δ, ±Δ/2 around the centre 7.5.
#let fig-msb() = canvas({
  import cetz.draw: *
  let q = 13
  let (x0, sx, pitch) = (112, 21, 36)
  let X(v) = x0 + v * sx
  let Y(k) = (4 - k) * pitch + 24
  let bits = ("1", "11", "110", "1101")
  let steps = ("+4Δ", "+2Δ", "−Δ", "+Δ/2")
  // Centre of the range: what zero planes would give, the offset z.
  line((X(7.5), Y(1) + 16), (X(7.5), Y(4) - 10), stroke: (paint: c.muted, thickness: .8pt, dash: "dashed"))
  content((X(7.5), Y(1) + 19), txt(size: 7pt, fill: c.muted)[centre 7.5], anchor: "south")
  let prev = 7.5
  for k in range(1, 5) {
    let y = Y(k)
    let size = calc.pow(2, 4 - k)
    let lo = calc.floor(q / size) * size
    let mid = lo + (size - 1) / 2
    content((x0 - 10, y), lbl([#k #if k == 1 [plane] else [planes]: #raw(bits.at(k - 1))], size: 7.5pt), anchor: "east")
    // The cell q is known to lie in.
    rect((X(lo - 0.4), y - 6), (X(lo + size - 1 + 0.4), y + 6), fill: c.orange1, stroke: .5pt + c.orange)
    line((X(0), y), (X(15), y), stroke: axis-stroke)
    for v in range(16) { line((X(v), y - 2.5), (X(v), y + 2.5), stroke: axis-stroke) }
    // Step from the previous midpoint, as a BCQ plane would add it.
    arrow((X(prev), y + 10), (X(mid), y + 10), color: c.blue, w: 1.2pt)
    content(((X(prev) + X(mid)) / 2, y + 13), txt(size: 6.5pt, fill: c.blue)[#steps.at(k - 1)], anchor: "south")
    circle((X(lo), y), radius: 2.6, fill: paper, stroke: 1pt + c.muted)
    circle((X(mid), y), radius: 2.6, fill: c.blue, stroke: .6pt + paper)
    content((X(15) + 12, y), lbl([#num(mid)], size: 7.5pt, fill: c.blue, weight: 600), anchor: "west")
    content((X(15) + 60, y), lbl([#lo], size: 7.5pt, fill: c.muted), anchor: "west")
    prev = mid
  }
  content((X(15) + 12, Y(1) + 19), txt(size: 7pt, fill: c.blue)[midpoint], anchor: "south-west")
  content((X(15) + 60, Y(1) + 19), txt(size: 7pt, fill: c.muted)[zero-fill], anchor: "south-west")
  // The true code.
  line((X(q), Y(4) - 10), (X(q), Y(1) + 8), stroke: 1pt + c.ink)
  for v in (0, 4, 8, 12, 15) { content((X(v), Y(4) - 16), lbl(str(v), size: 7pt, fill: c.muted)) }
  content((X(7.5), Y(4) - 30), txt(size: 7.5pt)[code _q_ (the weight is #box[$m + Delta q$])])
})

// The encoder and decoder on the group of fig-ruler. Top: the ruler of codes
// with each weight, its code q and q in binary. Rows: after k = 1..4 planes,
// the range each code is known to lie in (shaded), its middle q_hat (dot) and
// the weight m + Δ q_hat it decodes to; dashed lines mark the true weights.
// Right: the squared error over the four weights, computed by hand.
#let fig-msb-group() = canvas({
  import cetz.draw: *
  let ws = (-0.3, -0.1, 0.2, 1.4)
  let qs = (0, 2, 4, 15)
  let (m, d) = (-0.3, 1.7 / 15)
  let errs = ("0.36", "0.074", "0.013", "0.003")
  let (x0, sx) = (110, 23)
  let X(v) = x0 + v * sx
  let Y(k) = (4 - k) * 32 + 16
  let (yq, yw) = (172, 196)
  let ex = X(15) + 22
  // True weights, carried down through every row.
  for v in ws {
    let t = (v - m) / d
    line((X(t), yw - 4), (X(t), Y(4) - 8), stroke: (paint: c.hair, thickness: .6pt, dash: "dashed"))
  }
  // Encoder: weights, codes, bits.
  content((x0 - 14, yw), lbl([weight _w_], size: 7.5pt), anchor: "east")
  content((x0 - 14, yq), lbl([code _q_], size: 7.5pt), anchor: "east")
  content((x0 - 14, yq - 22), txt(size: 7pt)[_q_ in binary], anchor: "east")
  line((X(0) - 6, yq), (X(15) + 6, yq), stroke: axis-stroke)
  for v in range(16) {
    let on = v in qs
    line((X(v), yq - 3), (X(v), yq + 3), stroke: axis-stroke)
    content((X(v), yq - 11), lbl(str(v), size: 7pt, fill: if on { c.orange } else { c.muted }, weight: if on { 600 } else { 400 }))
  }
  for (v, q) in ws.zip(qs) {
    let t = (v - m) / d
    line((X(t), yw - 3), (X(q), yq + 5), stroke: (paint: c.muted, thickness: .6pt, dash: "dashed"))
    circle((X(t), yw), radius: 2.4, fill: c.ink, stroke: .6pt + paper)
    content((X(t), yw + 6), lbl(str(v), size: 7pt), anchor: "south")
    circle((X(q), yq), radius: 2.8, fill: c.orange, stroke: .6pt + paper)
    let bits = range(1, 5).map(p => str(calc.rem(calc.quo(q, calc.pow(2, 4 - p)), 2))).join()
    content((X(q), yq - 22), box(fill: paper, inset: (x: 1.5pt, y: 1pt), lbl(raw(bits), size: 6.5pt, fill: c.orange)))
  }
  // Decoder: one row per number of planes read.
  content((ex, Y(1) + 18), txt(size: 7pt)[#box[$sum (w - hat(w))^2$]], anchor: "west")
  for k in range(1, 5) {
    let y = Y(k)
    let size = calc.pow(2, 4 - k)
    content((x0 - 14, y), lbl([after #k #if k == 1 [plane] else [planes]], size: 7.5pt), anchor: "east")
    line((X(0) - 6, y), (X(15) + 6, y), stroke: axis-stroke)
    for v in range(16) { line((X(v), y - 2), (X(v), y + 2), stroke: axis-stroke) }
    // Weights that share a range share one shaded cell and one dot.
    let starts = qs.map(q => calc.quo(q, size) * size).dedup()
    for lo in starts {
      let mid = lo + (size - 1) / 2
      rect((X(lo - 0.4), y - 5), (X(lo + size - 1 + 0.4), y + 5), fill: c.orange1, stroke: .5pt + c.orange)
      circle((X(mid), y), radius: 2.6, fill: c.blue, stroke: .6pt + paper)
      // Two decimals, padded: 0.10, not 0.1.
      let h = calc.round(calc.abs(m + d * mid) * 100)
      let r = calc.rem(h, 100)
      let s = (if m + d * mid < 0 and h > 0 { "−" } else { "" }) + str(calc.quo(h, 100)) + "." + (if r < 10 { "0" } else { "" }) + str(r)
      content((X(mid), y + 7), box(fill: paper, inset: (x: 1.5pt, y: 1pt), lbl(s, size: 6.5pt, fill: c.blue, weight: 600)), anchor: "south")
    }
    content((ex, y), lbl(errs.at(k - 1), size: 7.5pt), anchor: "west")
  }
})

// One super-block of a BCQ plane: 256 sign bits as 16 groups (rows) of 16
// weights (columns), one 4-bit code s_g per group, one FP16 super-scale d.
// alpha_g = d * s_g. Right: what these bits cost per weight. The codes are
// made-up examples.
#let fig-superblock() = canvas({
  import cetz.draw: *
  let (x0, cw, rh, top) = (56, 10, 9, 150)
  let codes = (9, 12, 7, 15, 10, 6, 11, 13, 8, 14, 9, 5, 12, 10, 7, 11)
  // A fixed pseudo-random sign pattern.
  let sign(g, k) = calc.rem(g * 7 + k * 5 + calc.quo(k, 3), 3) != 0
  let Y(g) = top - (g + 0.5) * rh
  let gw = 16 * cw
  // Signs: one row per group, one cell per weight.
  content((x0 + gw / 2, top + 16), lbl([16 weights per group], size: 7pt), anchor: "south")
  line((x0, top + 6), (x0 + gw, top + 6), stroke: .6pt + c.line, mark: (start: "|", end: "|", scale: .4))
  for g in range(16) {
    for k in range(16) {
      rect((x0 + k * cw, Y(g) - rh / 2), (x0 + (k + 1) * cw, Y(g) + rh / 2),
        fill: if sign(g, k) { c.blue } else { c.blue1 }, stroke: .3pt + paper)
    }
  }
  for (g, name) in ((0, [group 1]), (1, [group 2]), (15, [group 16])) {
    content((x0 - 6, Y(g)), lbl(name, size: 6.5pt, fill: c.muted), anchor: "east")
  }
  content((x0 - 22, (Y(2) + Y(15)) / 2), lbl([⋮], size: 8pt, fill: c.muted))
  // Codes: one per group, at the end of its row.
  let xc = x0 + gw + 8
  content((xc + 11, top + 16), lbl([_s#sub[g]_ (4 bits)], size: 7pt), anchor: "south")
  for g in range(16) {
    rect((xc, Y(g) - rh / 2 + .6), (xc + 22, Y(g) + rh / 2 - .6), fill: c.orange1, stroke: .5pt + c.orange)
    content((xc + 11, Y(g)), lbl(str(codes.at(g)), size: 6pt))
  }
  // One FP16 super-scale for the whole block, and the 16 values a 4-bit
  // code lets alpha_g take: 0, d, 2d, ..., 15d.
  let (xm, rw) = (xc + 40, 90)
  let xd = xm + rw / 2 - 14
  content((xd + 14, top - 22), lbl([_d_ (FP16)], size: 7pt), anchor: "south")
  rect((xd, top - 44), (xd + 28, top - 28), fill: c.teal1, stroke: .5pt + c.teal)
  content((xd + 14, top - 36), lbl([_d_], size: 7.5pt))
  content((xd + 14, top - 50), lbl([#box[$alpha_g = d dot s_g$]], size: 7pt), anchor: "north")
  let yl = top - 112
  let A(v) = xm + v * rw / 15
  content((xm + rw / 2, yl + 30), lbl([_α#sub[g]_ is one of 16 levels], size: 7pt), anchor: "south")
  line((A(0) - 3, yl), (A(15) + 3, yl), stroke: axis-stroke)
  for v in range(16) { line((A(v), yl - 2.5), (A(v), yl + 2.5), stroke: axis-stroke) }
  content((A(0), yl - 6), lbl([0], size: 6.5pt, fill: c.muted), anchor: "north")
  content((A(15), yl - 6), lbl([15#emph[d]], size: 6.5pt, fill: c.muted), anchor: "north")
  // Group 1, s = 9: alpha = 9d.
  circle((A(9), yl), radius: 2.6, fill: c.orange, stroke: .6pt + paper)
  content((A(9), yl + 6), lbl([group 1: 9#emph[d]], size: 6.5pt, fill: c.orange, weight: 600), anchor: "south")
  // Legend and cost per weight.
  let xr = xm + rw + 24
  let key(y, fill, stroke, body) = {
    rect((xr, y - 4), (xr + 8, y + 4), fill: fill, stroke: stroke)
    content((xr + 14, y), lbl(body, size: 7.5pt), anchor: "west")
  }
  key(top - 2, c.blue, .3pt + paper, [sign +1])
  key(top - 16, c.blue1, .3pt + paper, [sign −1])
  key(top - 46, c.blue, none, [signs: 256 × 1 bit = 256])
  key(top - 62, c.orange1, .5pt + c.orange, [codes: 16 × 4 bits = 64])
  key(top - 78, c.teal1, .5pt + c.teal, [_d_: 1 × 16 bits = 16])
  line((xr, top - 90), (xr + 150, top - 90), stroke: axis-stroke)
  content((xr, top - 102), lbl([336 bits / 256 weights], size: 7.5pt), anchor: "west")
  content((xr, top - 116), lbl([\= 1.3125 bits per weight], size: 7.5pt, weight: 600), anchor: "west")
})

// Bits per weight of three 2.625-bpw layouts, split into what each bit pays
// for. Planes are separated by a gap.
#let fig-bytes() = canvas({
  import cetz.draw: *
  let (x0, sx, h, pitch) = (120, 128, 16, 34)
  let X(v) = x0 + v * sx
  // Segments: (bpw, kind, label); kind 0 = weight bits, 1 = 4-bit group
  // codes, 2 = FP16 super-scales. none marks a plane boundary.
  let rows = (
    ([Q2_K], ((2, 0, [2-bit code]), (0.5, 1, [0.5]), (0.125, 2, none))),
    ([BCQ, 2 planes], ((1, 0, [plane 1 signs]), (0.25, 1, [.25]), (0.0625, 2, none), none, (1, 0, [plane 2 signs]), (0.25, 1, [.25]), (0.0625, 2, none))),
    ([MSB-first, 2 planes], ((1, 0, [bit 1 of _q_]), (0.5, 1, [0.5]), (0.125, 2, none), none, (1, 0, [bit 2 of _q_]))),
  )
  let fills = (c.blue1, c.orange1, c.teal1)
  let strokes = (c.blue, c.orange, c.teal)
  for (i, (name, segs)) in rows.enumerate() {
    let y = (rows.len() - 1 - i) * pitch
    content((x0 - 8, y + h / 2), lbl(name), anchor: "east")
    let at = 0
    for s in segs {
      if s == none {
        line((X(at), y - 4), (X(at), y + h + 4), stroke: 1.6pt + c.ink)
        continue
      }
      let (v, kind, label) = s
      rect((X(at), y), (X(at + v), y + h), fill: fills.at(kind), stroke: .5pt + strokes.at(kind))
      if label != none { content(((X(at) + X(at + v)) / 2, y + h / 2), lbl(label, size: 7pt)) }
      at += v
    }
    content((X(at) + 6, y + h / 2), lbl([#at bpw], size: 7.5pt, weight: 600), anchor: "west")
  }
  // Axis.
  line((X(0), -10), (X(2.625), -10), stroke: axis-stroke)
  x-ticks((0, 1, 2, 2.625), X, y: -10, size: 7pt, fill: c.muted)
  content((X(1.3), -34), txt(size: 7.5pt)[bits per weight])
  // Legend.
  let ly = -52
  for (k, (x, s)) in ((84, [bits of each weight]), (196, [4-bit group codes (1 per 16 weights)]), (382, [FP16 (1 per 256 weights)])).enumerate() {
    rect((x, ly - 4), (x + 10, ly + 4), fill: fills.at(k), stroke: .5pt + strokes.at(k))
    content((x + 14, ly), txt(size: 7pt)[#s], anchor: "west")
  }
  line((6, ly - 5), (6, ly + 5), stroke: 1.6pt + c.ink)
  content((10, ly), txt(size: 7pt)[plane boundary], anchor: "west")
})

// ============================================================================
// 3. Thresholds for real formats
// ============================================================================

// Planes read against |x_i| / tau_1 on a log scale, for the high-rate model
// and the two measured formats (Qwen3-8B Up + Gate, 36-layer mean D(b)).
// Gain per bit x^2 * dD_p / c_p of each MSB-first plane against |x|, on
// log-log axes, for the toy rows |x| = 8, 4, 2, 0.5 with ||W||^2 = 1. On these
// axes every plane is a line of slope 2, so the lines are parallel. A budget
// is a horizontal line at its lambda: the pairs above it are read, and it
// cuts plane p at tau_p. Budget 9 gives lambda = 4 * 0.283 = 1.132 (row 3,
// plane 2 is the last pick); budget 6 gives lambda = 16 * 0.283 = 4.528.
#let fig-gain-per-bit() = canvas({
  import cetz.draw: *
  let g = (0.630 / 1.625, 0.283, 0.067, 0.015) // dD_p / c_p, MSB-first
  let (xlo, xhi, ylo, yhi) = (-1.5, 4.6, -4, 5.5) // log2 ranges
  let (x0, sx, sy) = (40, 66, 17)
  let X(l) = x0 + (l - xlo) * sx
  let Y(l) = (l - ylo) * sy
  let L(p) = log2(g.at(p))
  let colors = (c.blue2, c.blue, c.teal, c.ink)
  // Frame and axes.
  y-grid(range(-4, 6, step: 2).map(l => (l, if l < 0 { "1/" + str(calc.pow(2, -l)) } else { str(calc.pow(2, l)) })), Y, X(xlo), X(xhi), gap: 5, size: 7pt, fill: c.muted)
  content((X(xlo) - 30, Y(yhi) + 24), txt(size: 7.5pt)[gain per bit #box[$x_i^2 dot Delta D_p \/ c_p$] (log scale)], anchor: "west")
  x-ticks(((-1, "0.5"), (0, "1"), (1, "2"), (2, "4"), (3, "8"), (4, "16")), X, y: Y(ylo), size: 7pt, fill: c.muted)
  content(((X(xlo) + X(xhi)) / 2, Y(ylo) - 25), txt(size: 7.5pt)[input #box[$|x_i|$] (log scale)])
  // Rows of the example.
  for (l, name) in ((3, "row 1"), (2, "row 2"), (1, "row 3"), (-1, "row 4")) {
    line((X(l), Y(ylo)), (X(l), Y(yhi)), stroke: (paint: c.hair, thickness: .5pt))
    content((X(l), Y(yhi) + 2), txt(size: 7pt, fill: c.ink)[#name], anchor: "south")
  }
  // One line of slope 2 per plane, clipped to the plot.
  for p in range(4) {
    let a = calc.max(xlo, (ylo - L(p)) / 2)
    let b = calc.min(xhi, (yhi - L(p)) / 2)
    line((X(a), Y(2 * a + L(p))), (X(b), Y(2 * b + L(p))), stroke: (paint: colors.at(p), thickness: 1.2pt))
  }
  // Legend under the x-axis title.
  let ly = Y(ylo) - 44
  for p in range(4) {
    let lx = X(xlo) + p * 62
    line((lx, ly), (lx + 14, ly), stroke: (paint: colors.at(p), thickness: 1.2pt))
    content((lx + 18, ly), txt(size: 7pt, fill: c.ink)[plane #(p + 1)], anchor: "west")
  }
  let lx = X(xlo) + 4 * 62 + 10
  circle((lx + 4, ly), radius: 2.4, fill: c.ink, stroke: .6pt + paper)
  content((lx + 10, ly), txt(size: 7pt, fill: c.ink)[read with budget 9], anchor: "west")
  circle((lx + 104, ly), radius: 2.2, fill: paper, stroke: 1pt + c.ink)
  content((lx + 110, ly), txt(size: 7pt, fill: c.ink)[not read], anchor: "west")
  // Budgets: a horizontal line at lambda cuts plane p at tau_p.
  let budgets = (
    (log2(4 * 0.283), [budget 9: λ = 1.13], "solid"),
    (log2(16 * 0.283), [budget 6: λ = 4.53], "dashed"),
  )
  for (lam, name, dash) in budgets {
    line((X(xlo), Y(lam)), (X(xhi), Y(lam)), stroke: (paint: c.orange, thickness: .9pt, dash: dash))
    content((X(xhi) + 3, Y(lam)), txt(size: 7pt, fill: c.orange)[#name], anchor: "west")
    let taus = range(4).map(p => (lam - L(p)) / 2)
    for (p, t) in taus.enumerate() {
      if t <= xhi {
        circle((X(t), Y(lam)), radius: 1.8, fill: c.orange, stroke: .6pt + paper)
        content((X(t) + 2, Y(lam) - 3), txt(size: 7pt, fill: c.orange, weight: 600)[τ#sub[#(p + 1)]], anchor: "north-west")
      }
    }
  }
  // Every (row, plane) pair; filled when budget 9 reads it.
  let lam9 = log2(4 * 0.283)
  for l in (3, 2, 1, -1) {
    for p in range(4) {
      let y = 2 * l + L(p)
      if y >= ylo and y <= yhi {
        if y >= lam9 - 1e-9 {
          circle((X(l), Y(y)), radius: 2.4, fill: colors.at(p), stroke: .6pt + paper)
        } else {
          circle((X(l), Y(y)), radius: 2.2, fill: paper, stroke: 1pt + colors.at(p))
        }
      }
    }
  }
})

#let fig-thresholds() = canvas({
  import cetz.draw: *
  let (x0, sx, h, pitch) = (150, 96, 18, 44)
  let (lo, hi) = (-0.8, 3.35)
  let X(v) = x0 + (log2(v) - lo) * sx
  let rows = (
    ([high-rate model \ _D_ = 4#super[−_b_]], (1, 2, 4, 8), ("×2", "×2", "×2")),
    ([greedy BCQ \ measured _D_], (1, 1.591, 2.948, 4.590), ("×1.59", "×1.85", "×1.56")),
    ([MSB-first \ measured _D_, per byte], (1, 1.170, 2.406, 5.084), ("×1.17", "×2.06", "×2.11")),
  )
  let fills = (c.grey1, c.blue1, c.blue2, c.blue, c.ink)
  let inks = (c.muted, c.ink, paper, paper, paper)
  let xmax = calc.pow(2, hi)
  for (i, (name, taus, ratios)) in rows.enumerate() {
    let y = (rows.len() - 1 - i) * pitch
    content((x0 - 10, y + h / 2), lbl(name, size: 7.5pt), anchor: "east")
    let edges = (calc.pow(2, lo),) + taus + (xmax,)
    for p in range(5) {
      let (a, b) = (edges.at(p), edges.at(p + 1))
      rect((X(a), y), (X(b), y + h), fill: fills.at(p), stroke: .4pt + paper)
      content(((X(a) + X(b)) / 2, y + h / 2), lbl(str(p), size: 7pt, fill: inks.at(p), weight: 600))
    }
    for k in range(3) {
      let (a, b) = (taus.at(k), taus.at(k + 1))
      content(((X(a) + X(b)) / 2, y + h + 3), txt(size: 6.5pt, fill: c.orange)[#ratios.at(k)], anchor: "south")
    }
    for (k, t) in taus.enumerate() {
      line((X(t), y + h), (X(t), y + h + 2), stroke: .6pt + c.orange)
    }
  }
  line((X(calc.pow(2, lo)), -8), (X(xmax), -8), stroke: axis-stroke)
  x-ticks((0.6, 1, 2, 4, 8), X, y: -8, size: 7pt, fill: c.muted)
  content((X(2), -33), txt(size: 7.5pt)[input #box[$|x_i| \/ tau_1$] (log scale)])
  content((x0 - 10, -19), txt(size: 7pt)[cell: planes read], anchor: "east")
})

// ============================================================================
// 4. Allocating sparsity across layers
// ============================================================================
// Measured numbers come from the expbook entry
// benchmark-prox-stage1-approximation#exp-msb-cross-layer-allocation; the
// closed-form Stage 1 reads b*(e) from #exp-msb-lagrange-allocation.

// Cost of reading 1 bpw in Stage 1, in FP16 projections (Q2_K at 2.625 bpw
// costs 0.2 of an FP16 projection).
#let alpha-b = 0.2 / 2.625

// Layer-mean sweep of #exp-msb-lagrange-allocation (Qwen3-8B, 36 layers):
// FFN output error (%) along the cost line at 17 reads, 0.2625 to 4.4625 bpw,
// for e = 40-80% (80% stops at 3.675 bpw, where s2 leaves the measured range),
// and per e the legacy, closed-form and sweep-argmin reads with their errors.
#let lg-bpw = range(17).map(i => (i + 1) * 0.2625)
#let lg-sweep = (
  (e: 40, err: (8.109, 5.013, 3.552, 2.705, 2.172, 1.829, 1.617, 1.493, 1.445, 1.449, 1.492, 1.572, 1.682, 1.817, 1.976, 2.154, 2.36),
    closed: 2.367, closed-err: 1.445, argmin: 2.3625, legacy: 2.625, legacy-err: 1.449),
  (e: 50, err: (10.809, 6.901, 5.05, 3.996, 3.351, 2.961, 2.741, 2.648, 2.648, 2.721, 2.857, 3.041, 3.267, 3.543, 3.846, 4.182, 4.563),
    closed: 2.139, closed-err: 2.648, argmin: 2.1, legacy: 2.625, legacy-err: 2.721),
  (e: 60, err: (14.035, 9.333, 7.119, 5.903, 5.205, 4.834, 4.687, 4.685, 4.834, 5.071, 5.39, 5.797, 6.269, 6.824, 7.436, 8.121, 8.903),
    closed: 1.892, closed-err: 4.687, argmin: 2.1, legacy: 1.96875, legacy-err: 4.686),
  (e: 70, err: (18.058, 12.661, 10.206, 8.947, 8.337, 8.114, 8.199, 8.495, 8.98, 9.654, 10.455, 11.411, 12.534, 13.873, 15.417, 17.191, 19.311),
    closed: 1.589, closed-err: 8.119, argmin: 1.575, legacy: 0.7875, legacy-err: 10.206),
  (e: 80, err: (23.584, 17.748, 15.34, 14.397, 14.293, 14.733, 15.621, 16.936, 18.614, 20.758, 23.478, 26.885, 31.382, 38.288),
    closed: 1.184, closed-err: 14.344, argmin: 1.3125, legacy: none, legacy-err: none),
)

// Keep the part of a polyline below cap, cutting at the crossings.
#let clip-below(pts, cap) = {
  let out = ()
  for (i, (x, y)) in pts.enumerate() {
    if i > 0 {
      let (px, py) = pts.at(i - 1)
      if (py > cap) != (y > cap) { out.push((px + (cap - py) / (y - py) * (x - px), cap)) }
    }
    if y <= cap { out.push((x, y)) }
  }
  out
}

// How the fixed budget 3(1 - e) at e = 70% splits between Stage 1
// (2 alpha_b b) and Stage 2 (3 (1 - s2)) for three Stage 1 reads. Adapted
// from the figure lagrange-cost-line of #exp-msb-lagrange-allocation.
#let fig-cost-split() = canvas({
  import cetz.draw: *
  let budget = 3 * (1 - 0.7)
  let choices = ((0.787, [legacy rule]), (1.589, [closed form _b_\*]), (2.625, [Q2_K read in full]))
  let (w, bar, gap) = (360, 18, 40)
  let X(v) = v * w
  let n = choices.len()
  let top = (n - 1) * gap + bar
  for v in (0, 0.2, 0.4, 0.6, 0.8, 1.0) {
    line((X(v), -8), (X(v), top + 6), stroke: grid-stroke)
    content((X(v), -16), txt(size: 7pt, fill: c.ink)[#v])
  }
  content((X(0.5), -30), txt(size: 7.5pt)[cost (one FP16 projection = 1; dense FFN = 3)])
  line((X(budget), -8), (X(budget), top + 12), stroke: (paint: c.ink, thickness: .7pt, dash: "dashed"))
  content((X(budget), top + 14), txt(size: 7pt, fill: c.ink)[budget 3(1 − _e_) = 0.9], anchor: "south")
  for (i, (b, name)) in choices.enumerate() {
    let y = top - bar - i * gap
    let stage1 = 2 * alpha-b * b
    let keep = (budget - stage1) / 3
    content((-8, y + bar / 2 + 5), txt(size: 7.5pt, fill: c.ink)[_b_ = #b bpw], anchor: "east")
    content((-8, y + bar / 2 - 6), txt(size: 6.5pt)[#name], anchor: "east")
    rect((0, y), (X(stage1), y + bar), fill: c.orange, stroke: .5pt + paper)
    rect((X(stage1), y), (X(budget), y + bar), fill: c.blue2, stroke: .5pt + paper)
    content((X(stage1) / 2, y + bar / 2), txt(size: 6.5pt, fill: paper, weight: 600)[#num(stage1, digits: 2)])
    content((X(stage1) + 6, y + bar / 2), txt(size: 7pt, fill: c.ink)[Stage 2: #num(budget - stage1, digits: 3) → keeps #num(100 * keep, digits: 1)% of channels], anchor: "west")
    content((X(budget) + 6, y + bar / 2), txt(size: 7.5pt, fill: c.ink, weight: 600)[_s_#sub[2] = #num(100 * (1 - keep), digits: 1)%], anchor: "west")
  }
  let ly = -48
  rect((60, ly - 4), (68, ly + 4), fill: c.orange, stroke: none)
  content((72, ly), txt(size: 7pt, fill: c.ink)[Stage 1: 2α#sub[#emph[b]]#emph[b] (reads Gate and Up)], anchor: "west")
  rect((230, ly - 4), (238, ly + 4), fill: c.blue2, stroke: none)
  content((242, ly), txt(size: 7pt, fill: c.ink)[Stage 2: 3(1 − _s_#sub[2])], anchor: "west")
})

// The trade-off behind b*(e) at e = 70%, mean of the 36 layers along the
// cost line (expbook #exp-msb-lagrange-allocation, decomposition table).
// Top: oracle error R, selection error S and their sum E. Bottom: what one
// more bpw saves in S and costs in R, from neighbouring grid points.
#let fig-bstar() = canvas({
  import cetz.draw: *
  let bs = range(12).map(i => (i + 1) * 0.2625)
  let R = (4.022, 4.406, 4.814, 5.266, 5.759, 6.301, 6.908, 7.569, 8.305, 9.127, 10.044, 11.094)
  let S = (14.036, 8.254, 5.391, 3.68, 2.577, 1.813, 1.29, 0.926, 0.674, 0.527, 0.41, 0.317)
  let D = range(12).map(i => R.at(i) + S.at(i))
  let (x0, sx) = (60, 120)
  let X(b) = x0 + b * sx
  let xmax = 3.25
  // Top panel: errors in % of the FFN output energy.
  let (base, sy) = (150, 7)
  let Y(v) = base + v * sy
  content((x0 - 40, Y(19) + 6), tag[error of one layer at 70% sparsity], anchor: "west")
  y-grid((0, 5, 10, 15).map(v => (v, str(v) + "%")), Y, X(0), X(xmax), size: 7pt)
  for (vals, col, name, w, dy) in ((R, c.orange, [_R_: dropping channels], 1.1pt, -6), (S, c.blue, [_S_: dropping the wrong ones], 1.1pt, 0), (D, c.ink, [_E_ = _R_ + _S_], 1.6pt, 6)) {
    series(range(12).map(i => (X(bs.at(i)), Y(vals.at(i)))), col, w: w, r: 1.6)
    content((X(bs.last()) + 6, Y(vals.last()) + dy), txt(size: 7pt, fill: col, weight: 600)[#name], anchor: "west")
  }
  // Legacy rule and the minimum.
  let bl = 0.787
  line((X(bl), Y(10.206)), (X(bl) + 14, Y(14)), stroke: .6pt + c.line)
  circle((X(bl), Y(10.206)), radius: 3, fill: paper, stroke: 1.1pt + c.ink)
  content((X(bl) + 16, Y(14)), txt(size: 6.5pt, fill: c.ink)[legacy: 0.787 bpw], anchor: "west")
  // Bottom panel: marginal values per bpw, log scale.
  let (b2, h2) = (0, 112)
  let (lo, hi) = (calc.ln(0.3), calc.ln(30))
  let Y2(v) = b2 + (calc.ln(v) - lo) / (hi - lo) * h2
  content((x0 - 40, Y2(30) + 10), tag[what one more bpw changes], anchor: "west")
  y-grid((0.5, 1, 2, 5, 10, 20).map(v => (v, str(v))), Y2, X(0), X(xmax), axis: none, size: 7pt)
  line((X(0), b2), (X(xmax), b2), stroke: axis-stroke)
  content((x0 - 34, Y2(3)), txt(size: 7pt)[pp per bpw], angle: 90deg)
  let mids = range(11).map(i => (bs.at(i) + bs.at(i + 1)) / 2)
  let gain = range(11).map(i => (S.at(i) - S.at(i + 1)) / 0.2625)
  let cost = range(11).map(i => (R.at(i + 1) - R.at(i)) / 0.2625)
  series(range(11).map(i => (X(mids.at(i)), Y2(gain.at(i)))), c.blue, w: 1.1pt, r: 1.6)
  series(range(11).map(i => (X(mids.at(i)), Y2(cost.at(i)))), c.orange, w: 1.1pt, r: 1.6)
  content((X(mids.at(1)) + 8, Y2(gain.at(1))), txt(size: 7pt, fill: c.blue, weight: 600)[gain: _S_ falls by β#emph[S]], anchor: "west")
  content((X(mids.last()) + 6, Y2(cost.last())), txt(size: 7pt, fill: c.orange, weight: 600)[cost: _R_ rises by 0.0508 _R'_], anchor: "west")
  // The optimum: where the two marginal curves cross, at the bottom of D.
  let bo = 1.589
  line((X(bo), b2), (X(bo), Y(19)), stroke: (paint: c.teal, thickness: .9pt, dash: "dashed"))
  content((X(bo) + 4, Y(19)), txt(size: 7pt, fill: c.teal, weight: 600)[_b_\* = 1.589 bpw], anchor: "north-west")
  x-ticks((0, 0.5, 1, 1.5, 2, 2.5, 3), X, y: b2, size: 7pt)
  content((X(1.6), b2 - 26), txt(size: 7.5pt)[Stage 1 read _b_ (bpw); Stage 2 drops #box[$s_2 = 0.7 + 0.0508 b$]])
})

// Toy example of the split E = R + S with six channels (made-up numbers):
// the oracle drops the three smallest true energies; Stage 1's noisy
// estimates swap the two channels next to the threshold. Adapted from the
// figure lagrange-toy-selection of #exp-msb-lagrange-allocation.
#let fig-rs-toy() = canvas({
  import cetz.draw: *
  let names = ("A", "B", "C", "D", "E", "F")
  let energy = (40, 25, 15, 10, 6, 4)
  let estimate = (38, 27, 11, 13, 5, 4)
  let top-k(values) = range(values.len()).sorted(key: i => -values.at(i)).slice(0, 3)
  let (bw, gap, scale, panel-gap) = (26, 12, 2.0, 70)
  let panel(x0, title, kept, show-estimate, summary) = {
    content((x0, 40 * scale + 34), tag(title), anchor: "west")
    line((x0 - 4, 0), (x0 + 6 * (bw + gap) - gap + 4, 0), stroke: axis-stroke)
    for (i, en) in energy.enumerate() {
      let x = x0 + i * (bw + gap)
      let on = kept.contains(i)
      let tw = if show-estimate { bw - 9 } else { bw }
      rect((x, 0), (x + tw, en * scale), fill: if on { c.blue2 } else { c.grey1 }, stroke: if on { none } else { (paint: c.line, thickness: .5pt, dash: "dashed") })
      content((x + tw / 2, en * scale + 7), txt(size: 7pt, fill: c.ink)[#en])
      content((x + bw / 2, -9), txt(size: 7.5pt, fill: c.ink, weight: 600)[#names.at(i)])
      if show-estimate {
        rect((x + bw - 7, 0), (x + bw, estimate.at(i) * scale), fill: c.orange, stroke: none)
        content((x + bw / 2, -20), txt(size: 6.5pt, fill: c.orange)[est. #estimate.at(i)])
      }
    }
    for (j, line-text) in summary.enumerate() {
      content((x0, -36 - j * 12), txt(size: 7pt, fill: c.ink)[#line-text], anchor: "west")
    }
  }
  let w = 6 * (bw + gap) - gap
  panel(0, [true sizes known], top-k(energy), false, ([drops D, E, F: 10 + 6 + 4 = 20], [*_R_ = 20%*]))
  panel(w + panel-gap, [Stage 1's estimates], top-k(estimate), true, ([drops C, E, F: 15 + 6 + 4 = 25], [*_S_ = 25 − 20 = 5%*: C and D swapped]))
  let (lx, ly) = (0, -78)
  rect((lx, ly - 4), (lx + 10, ly + 4), fill: c.blue2, stroke: none)
  content((lx + 14, ly), txt(size: 7pt, fill: c.ink)[kept by Stage 2], anchor: "west")
  rect((lx + 100, ly - 4), (lx + 110, ly + 4), fill: c.grey1, stroke: (paint: c.line, thickness: .5pt, dash: "dashed"))
  content((lx + 114, ly), txt(size: 7pt, fill: c.ink)[dropped (its energy is lost)], anchor: "west")
  rect((lx + 262, ly - 4), (lx + 270, ly + 4), fill: c.orange, stroke: none)
  content((lx + 274, ly), txt(size: 7pt, fill: c.ink)[Stage 1's estimate of the energy], anchor: "west")
})

// Why S falls by 4 per bit read: four links from b to S.
#let fig-s-chain() = canvas({
  import cetz.draw: *
  let (bw, gap, h) = (112, 36, 40)
  let boxes = (
    ([Stage 1 reads], [_b_ bits per weight]),
    ([weight error energy], [_D_(_b_) = 4#super[−_b_]]),
    ([noise of the estimate], [σ#super[2] ∝ _D_(_b_)]),
    ([selection error], [_S_ ∝ σ#super[2]]),
  )
  let why = (
    [each bit halves the cells #linebreak() (Section 1.2)],
    [the estimate's error is #linebreak() Σ#sub[#emph[i]] #emph[x]#sub[#emph[i]] (ŵ#sub[#emph[ij]] − #emph[w]#sub[#emph[ij]]) (Section 1.3)],
    [fewer channels near the #linebreak() threshold, each cheaper (above)],
  )
  for (i, (top, bottom)) in boxes.enumerate() {
    let x = i * (bw + gap)
    let last = i == boxes.len() - 1
    rect((x, 0), (x + bw, h), fill: if last { c.orange1 } else { c.blue1 }, stroke: .6pt + if last { c.orange } else { c.blue }, radius: 3)
    content((x + bw / 2, h - 12), txt(size: 7pt)[#top])
    content((x + bw / 2, 12), lbl(bottom, size: 8pt))
    if i < boxes.len() - 1 {
      arrow((x + bw + 3, h / 2), (x + bw + gap - 3, h / 2), color: c.ink, w: .9pt)
      content((x + bw + gap / 2, -8), txt(size: 6.5pt)[#why.at(i)], anchor: "north")
    }
  }
  content((1.5 * (bw + gap) + bw / 2 - gap / 2, -44), lbl([so _S_(_b_) ∝ 4#super[−_b_] = #emph[e]#super[−β#emph[b]], β = ln 4 ≈ 1.386: each bit read divides _S_ by 4], size: 8pt, weight: 600))
})

// Layer-mean error along each e's cost line, as the excess over that e's
// minimum. Squares: legacy rule; dots: closed-form b*. Adapted from the
// figure lagrange-error-curves of #exp-msb-lagrange-allocation.
#let fig-err-curves() = canvas({
  import cetz.draw: *
  let (w, h, cap) = (420, 200, 60)
  let X(b) = b / 4.6 * w
  let Y(v) = v / cap * h
  let colors = (c.teal, c.blue, c.ink, c.orange, c.danger)
  y-grid((0, 10, 20, 30, 40, 50, 60).map(v => (v, "+" + str(v) + "%")), Y, 0, w, size: 7pt)
  x-ticks((0, 0.5, 1, 1.5, 2, 2.5, 3, 3.5, 4, 4.5), X, size: 7pt)
  content((w / 2, -26), txt(size: 7.5pt)[Stage 1 read _b_ (bpw); _s_#sub[2] follows from the cost line])
  content((-38, h / 2), txt(size: 7.5pt)[error above the curve's minimum], angle: 90deg)
  line((X(2.625), 0), (X(2.625), h), stroke: (paint: c.line, thickness: .5pt, dash: "dashed"))
  content((X(2.625), Y(cap) + 3), txt(size: 6.5pt)[Q2_K read in full], anchor: "south")
  for (k, row) in lg-sweep.enumerate() {
    let col = colors.at(k)
    let low = calc.min(..row.err)
    let excess(v) = 100 * (v / low - 1)
    let pts = clip-below(row.err.enumerate().map(((i, v)) => (X(lg-bpw.at(i)), Y(excess(v)))), Y(cap))
    line(..pts, stroke: (paint: col, thickness: 1.1pt, join: "round"))
    content((pts.at(0).at(0) - 3, pts.at(0).at(1)), txt(size: 7pt, fill: col, weight: 600)[#row.e%], anchor: "east")
    circle((X(row.closed), Y(excess(row.closed-err))), radius: 2.4, fill: col, stroke: .6pt + paper)
    if row.legacy != none {
      let (x, y) = (X(row.legacy), Y(excess(row.legacy-err)))
      rect((x - 3, y - 3), (x + 3, y + 3), fill: paper, stroke: 1pt + col)
    }
  }
  let (lx, ly) = (X(1.42), Y(56))
  rect((lx + 4, ly - 3), (lx + 10, ly + 3), fill: paper, stroke: 1pt + c.line)
  content((lx + 18, ly), txt(size: 7pt, fill: c.ink)[legacy rule], anchor: "west")
  circle((lx + 7, ly - 12), radius: 2.4, fill: c.line, stroke: none)
  content((lx + 18, ly - 12), txt(size: 7pt, fill: c.ink)[closed form _b_\*], anchor: "west")
})

// Stage 1 read against effective sparsity: the legacy rule (s2 = 0.7
// anchor clamped to [0.787, 2.625]), the closed-form b*, and the sweep
// argmin. Grey bars: reads whose error is within 5% of that e's minimum.
// Adapted from the figure lagrange-allocation-rule of
// #exp-msb-lagrange-allocation.
#let fig-legacy-rule() = canvas({
  import cetz.draw: *
  let k = 2 * alpha-b / 3
  let (ceiling, floor, anchor-s2) = (2.625, 2.625 * 0.3, 0.7)
  let legacy(e) = calc.min(ceiling, calc.max(floor, (anchor-s2 - e) / k))
  // Read range whose error stays within (1 + tol) of the minimum.
  let flat-range(err, tol) = {
    let pts = lg-bpw.zip(err)
    let low = calc.min(..err)
    let limit = low * (1 + tol)
    let i0 = err.position(v => v == low)
    let cross(i, j) = {
      let ((b0, v0), (b1, v1)) = (pts.at(i), pts.at(j))
      b0 + (limit - v0) / (v1 - v0) * (b1 - b0)
    }
    let lo = pts.at(0).at(0)
    for i in range(i0, 0, step: -1) {
      if pts.at(i - 1).at(1) > limit { lo = cross(i, i - 1); break }
    }
    let hi = pts.at(-1).at(0)
    for i in range(i0, pts.len() - 1) {
      if pts.at(i + 1).at(1) > limit { hi = cross(i, i + 1); break }
    }
    (lo, hi)
  }
  let (w, h) = (420, 200)
  let (e0, e1, b1) = (0.35, 0.85, 3.2)
  let X(e) = (e - e0) / (e1 - e0) * w
  let Y(b) = b / b1 * h
  y-grid((0, 0.5, 1, 1.5, 2, 2.5, 3), Y, 0, w, size: 7pt)
  x-ticks(lg-sweep.map(r => (r.e / 100, str(r.e) + "%")), X, size: 7pt)
  content((w / 2, -26), txt(size: 7.5pt)[effective sparsity _e_])
  content((-30, h / 2), txt(size: 7.5pt)[Stage 1 read _b_ (bpw)], angle: 90deg)
  for (b, label, dy, side) in ((ceiling, [Q2_K read in full: legacy ceiling 2.625], 5, "south-east"), (floor, [legacy floor 0.787 (skips 70% of rows)], -5, "north-east")) {
    line((0, Y(b)), (w, Y(b)), stroke: (paint: c.line, thickness: .5pt, dash: "dashed"))
    content((w - 2, Y(b) + dy), txt(size: 6.5pt)[#label], anchor: side)
  }
  for row in lg-sweep {
    let (lo, hi) = flat-range(row.err, 0.05)
    rect((X(row.e / 100) - 5, Y(lo)), (X(row.e / 100) + 5, Y(hi)), fill: c.grey1, stroke: none)
  }
  // The anchor alone: every budget cut taken from Stage 1.
  let e-top = anchor-s2 - b1 * k
  line((X(e-top), Y(b1)), (X(anchor-s2), Y(0)), stroke: (paint: c.orange, thickness: .6pt, dash: "dotted"))
  content((X(0.57), Y(2.95)), txt(size: 6.5pt, fill: c.orange)[_s_#sub[2] = 70% anchor: #num(0.1 / k, digits: 2) bpw per 10 pp of _e_], anchor: "west")
  let kinks = (0.4, anchor-s2 - ceiling * k, anchor-s2 - floor * k, 0.7)
  line(..kinks.map(e => (X(e), Y(legacy(e)))), stroke: (paint: c.orange, thickness: 1.3pt, join: "round"))
  for row in lg-sweep {
    if row.legacy != none {
      let (x, y) = (X(row.e / 100), Y(row.legacy))
      rect((x - 2.2, y - 2.2), (x + 2.2, y + 2.2), fill: c.orange, stroke: .5pt + paper)
    }
  }
  let pts = lg-sweep.map(r => (X(r.e / 100), Y(r.closed)))
  line(..pts, stroke: (paint: c.blue, thickness: 1.3pt, join: "round"))
  for p in pts { circle(p, radius: 2, fill: c.blue, stroke: .5pt + paper) }
  for r in lg-sweep { circle((X(r.e / 100), Y(r.argmin)), radius: 3.4, fill: none, stroke: .7pt + c.ink) }
  content((X(0.6) - 8, Y(1.892) - 10), txt(size: 6.5pt, fill: c.ink)[_e_ = 60%: closed form drops #num(100 * (0.6 + k * 1.892), digits: 1)%, near the anchor], anchor: "north-east")
  let (lx, ly) = (12, Y(1.05))
  line((lx, ly), (lx + 14, ly), stroke: 1.4pt + c.orange)
  content((lx + 18, ly), txt(size: 7pt, fill: c.ink)[legacy rule (anchor, clamped)], anchor: "west")
  line((lx, ly - 12), (lx + 14, ly - 12), stroke: 1.4pt + c.blue)
  content((lx + 18, ly - 12), txt(size: 7pt, fill: c.ink)[closed form _b_\*], anchor: "west")
  circle((lx + 7, ly - 24), radius: 3.4, fill: none, stroke: .7pt + c.ink)
  content((lx + 18, ly - 24), txt(size: 7pt, fill: c.ink)[sweep minimum (grid step 0.2625)], anchor: "west")
  rect((lx + 2, ly - 40), (lx + 12, ly - 32), fill: c.grey1, stroke: none)
  content((lx + 18, ly - 36), txt(size: 7pt, fill: c.ink)[error within 5% of the minimum], anchor: "west")
})

// Toy water-filling over three layers whose loss doubles every 8 pp of extra
// sparsity: L_l(d) = A_l 2^(d/8) with A = 2, 1, 0.5. The marginal loss is
// proportional to L_l, so on a log scale the three lines are parallel and the
// water level mu = the marginal loss of layer 2 at d = 0 cuts them at -8, 0, +8.
// Two made-up layers sharing a mean sparsity of 70%: e_2 = 140% - e_1, so
// the total KL is a function of e_1 alone. KL_l = A_l exp(k_l delta) with
// delta in pp; the flat layer has A = 2, k = 0.05 and the steep one A = 5,
// k = 0.10, so their slopes at 70% are 0.1 and 0.5 per pp.
#let fig-xlayer-two() = canvas({
  import cetz.draw: *
  let (x0, sx, sy) = (40, 16, 15)
  let (dlo, dhi, top) = (-5, 15, 10)
  let X(d) = x0 + (d - dlo) * sx
  let Y(v) = v * sy
  let kl1(d) = 2 * calc.exp(0.05 * d)
  let kl2(d) = 5 * calc.exp(-0.10 * d)
  let tot(d) = kl1(d) + kl2(d)
  let ds = calc.ln(5) / 0.15
  let samples = range(0, 81).map(i => dlo + i * (dhi - dlo) / 80)
  y-grid((0, 2, 4, 6, 8, 10).map(v => (v, str(v))), Y, X(dlo), X(dhi), size: 7pt)
  content((X(dlo) - 26, Y(5)), txt(size: 7.5pt)[KL (made-up units)], angle: 90deg)
  x-ticks(range(-5, 16, step: 5), X, y: 0, size: 7pt, format: v => str(70 + v) + "%")
  for v in range(-5, 16, step: 5) {
    content((X(v), -22), txt(size: 6.5pt, fill: c.blue)[#(str(70 - v) + "%")])
  }
  content((X(dlo) - 18, -11), txt(size: 7pt)[_e_#sub[1]], anchor: "east")
  content((X(dlo) - 18, -22), txt(size: 7pt, fill: c.blue)[_e_#sub[2]], anchor: "east")
  content((X(5), -38), txt(size: 7.5pt)[moving sparsity from layer 2 to layer 1; the mean stays at 70%])
  // Both at 70%, and the best split.
  line((X(0), 0), (X(0), Y(top)), stroke: (paint: c.ink, thickness: .6pt, dash: "dashed"))
  content((X(0), Y(top) + 7), txt(size: 6.5pt, fill: c.ink)[both at 70%])
  line((X(ds), 0), (X(ds), Y(top)), stroke: (paint: c.teal, thickness: .8pt, dash: "dashed"))
  content((X(ds), Y(top) + 7), txt(size: 6.5pt, fill: c.teal, weight: 600)[best: 80.7% and 59.3%])
  for (f, col, w, name) in ((kl1, c.orange, 1.1pt, [_KL_#sub[1]: flat layer]), (kl2, c.blue, 1.1pt, [_KL_#sub[2]: steep layer]), (tot, c.ink, 1.6pt, [total])) {
    line(..samples.map(d => (X(d), Y(f(d)))), stroke: (paint: col, thickness: w, join: "round"))
    content((X(dhi) + 5, Y(f(dhi))), txt(size: 7pt, fill: col, weight: 600)[#name], anchor: "west")
    circle((X(0), Y(f(0))), radius: 2.6, fill: paper, stroke: 1pt + col)
    circle((X(ds), Y(f(ds))), radius: 2.8, fill: col, stroke: .6pt + paper)
  }
  // Slopes at 70%: unequal, so moving sparsity pays.
  content((X(0) - 5, Y(2) + 5), txt(size: 6.5pt, fill: c.orange)[+0.1 per pp], anchor: "south-east")
  content((X(0) - 5, Y(5) - 3), txt(size: 6.5pt, fill: c.blue)[−0.5 per pp], anchor: "north-east")
  content((X(0) + 5, Y(7) + 3), txt(size: 6.5pt, fill: c.ink)[total 7.0], anchor: "south-west")
  // Slopes at the best split: equal and opposite, so the total is flat.
  content((X(ds) - 5, Y(tot(ds)) + 4), txt(size: 6.5pt, fill: c.ink)[total 5.1], anchor: "south-east")
  content((X(ds) + 5, Y(kl1(ds)) - 4), txt(size: 6.5pt, fill: c.orange)[+0.17], anchor: "north-west")
  content((X(ds) - 5, Y(kl2(ds)) - 4), txt(size: 6.5pt, fill: c.blue)[−0.17 per pp], anchor: "north-east")
  // Legend.
  let ly = -54
  circle((X(dlo) + 4, ly), radius: 2.6, fill: paper, stroke: 1pt + c.ink)
  content((X(dlo) + 12, ly), txt(size: 7pt)[both layers at 70%: slopes differ], anchor: "west")
  circle((X(6), ly), radius: 2.8, fill: c.ink, stroke: none)
  content((X(6) + 8, ly), txt(size: 7pt)[best split: slopes equal], anchor: "west")
})

#let fig-xlayer-toy() = canvas({
  import cetz.draw: *
  let (x0, sx, sy) = (78, 11, 26)
  let (dlo, dhi, vlo, vhi) = (-15, 15, -3, 3)
  let X(d) = x0 + (d - dlo) * sx
  let Y(v) = (v - vlo) * sy
  // Outside the measured range of the real curves.
  for (a, b) in ((dlo, -10), (10, dhi)) {
    rect((X(a), Y(vlo)), (X(b), Y(vhi)), fill: c.grey1, stroke: none)
  }
  content(((X(dlo) + X(-10)) / 2, Y(vhi) - 4), txt(size: 6.5pt)[not measured], anchor: "north")
  content(((X(10) + X(dhi)) / 2, Y(vlo) + 4), txt(size: 6.5pt)[not measured], anchor: "south")
  y-grid(((-2, "μ/4"), (-1, "μ/2"), (0, none), (1, "2μ"), (2, "4μ")), Y, X(dlo), X(dhi), axis: none, size: 7pt)
  line((X(dlo), Y(vlo)), (X(dhi), Y(vlo)), stroke: axis-stroke)
  x-ticks(range(-15, 16, step: 5), X, y: Y(vlo), size: 7pt, format: v => if v > 0 { "+" + str(v) } else if v < 0 { "−" + str(-v) } else { "0" })
  content((X(0), Y(vlo) - 26), txt(size: 7.5pt)[δ#sub[_l_]: change in the layer's sparsity, percentage points])
  content((X(dlo) - 30, Y(0)), txt(size: 7.5pt)[marginal KL d#emph[KL]#sub[#emph[l]]/dδ#sub[#emph[l]] (log scale)], angle: 90deg)
  // Water level.
  line((X(dlo), Y(0)), (X(dhi), Y(0)), stroke: (paint: c.teal, thickness: 1.1pt, dash: "dashed"))
  content((X(dlo) - 6, Y(0)), txt(size: 7pt, fill: c.teal, weight: 600)[μ], anchor: "east")
  let layers = (
    (1, c.orange, [layer 1: KL = 2 at δ = 0]),
    (0, c.blue, [layer 2: KL = 1]),
    (-1, c.ink, [layer 3: KL = 0.5]),
  )
  for (off, col, name) in layers {
    line((X(dlo), Y(off + dlo / 8)), (X(dhi), Y(off + dhi / 8)), stroke: (paint: col, thickness: 1.2pt))
    content((X(dhi) + 5, Y(off + dhi / 8)), txt(size: 7pt, fill: col, weight: 600)[#name], anchor: "west")
    let d = -8 * off
    circle((X(0), Y(off)), radius: 2.6, fill: paper, stroke: 1pt + col)
    circle((X(d), Y(0)), radius: 2.8, fill: col, stroke: .6pt + paper)
    content((X(d), Y(0) - 7), txt(size: 6.5pt, fill: col)[δ = #(if d > 0 { "+" } else if d < 0 { "−" } else { "" })#calc.abs(d)], anchor: "north")
  }
  // Legend.
  let ly = Y(vlo) - 46
  circle((X(dlo) + 4, ly), radius: 2.6, fill: paper, stroke: 1pt + c.ink)
  content((X(dlo) + 12, ly), txt(size: 7pt)[every layer at 70% (δ = 0)], anchor: "west")
  circle((X(-1), ly), radius: 2.8, fill: c.ink, stroke: none)
  content((X(-1) + 8, ly), txt(size: 7pt)[allocation: every marginal KL = μ, mean δ = 0], anchor: "west")
})

// Toy: one position, a vocabulary of four tokens. p is the dense model's
// next-token distribution, q the sparse model's. KL averages log p - log q
// under p; Delta NLL takes it at the data token y alone.
#let fig-nll-kl() = canvas({
  import cetz.draw: *
  let p = (0.5, 0.3, 0.15, 0.05)
  let q = (0.42, 0.36, 0.16, 0.06)
  let r = range(4).map(i => calc.ln(p.at(i) / q.at(i)))
  let (x0, pitch, bw) = (92, 50, 14)
  let Xc(i) = x0 + i * pitch + pitch / 2
  let w = 4 * pitch
  // Top: the two distributions.
  let (b1, s1) = (92, 150)
  content((x0 - 8, b1 + 40), lbl[probability], anchor: "east")
  line((x0, b1), (x0 + w, b1), stroke: axis-stroke)
  for i in range(4) {
    rect((Xc(i) - bw - 1, b1), (Xc(i) - 1, b1 + p.at(i) * s1), fill: c.grey2, stroke: none)
    rect((Xc(i) + 1, b1), (Xc(i) + bw + 1, b1 + q.at(i) * s1), fill: c.blue, stroke: none)
    content((Xc(i) - bw / 2 - 1, b1 + p.at(i) * s1 + 2), txt(size: 6.5pt, fill: c.ink)[#p.at(i)], anchor: "south")
    content((Xc(i) + bw / 2 + 1, b1 + q.at(i) * s1 + 2), txt(size: 6.5pt, fill: c.blue)[#q.at(i)], anchor: "south")
    content((Xc(i), b1 - 9), lbl([token #(i + 1)], size: 7pt))
  }
  // Bottom: log p - log q per token.
  let (b2, s2) = (36, 120)
  content((x0 - 8, b2), lbl[log _p_ − log _q_], anchor: "east")
  line((x0, b2), (x0 + w, b2), stroke: axis-stroke)
  for i in range(4) {
    let v = r.at(i)
    rect((Xc(i) - bw / 2, b2), (Xc(i) + bw / 2, b2 + v * s2), fill: if v > 0 { c.orange } else { c.teal }, stroke: none)
    let s = (if v > 0 { "+" } else { "−" }) + num(calc.abs(v), digits: 3, fixed: true)
    content((Xc(i), b2 + v * s2 + (if v > 0 { 2 } else { -2 })), txt(size: 6.5pt, fill: c.ink)[#s], anchor: if v > 0 { "south" } else { "north" })
  }
  // Right: the two metrics.
  let xr = x0 + w + 22
  content((xr, b1 + 64), lbl([KL(_p_ ‖ _q_): weight each bar by _p_], weight: 600, size: 7.5pt), anchor: "west")
  content((xr, b1 + 50), txt(size: 7pt)[#sym.eq 0.5(+0.174) + 0.3(−0.182)], anchor: "west")
  content((xr, b1 + 38), txt(size: 7pt)[#h(.6em) + 0.15(−0.065) + 0.05(−0.182)], anchor: "west")
  content((xr, b1 + 24), txt(size: 7pt, fill: c.ink)[#sym.eq *+0.014*, never below 0], anchor: "west")
  content((xr, b2 + 36), lbl([ΔNLL: take the bar of the data token _y_], weight: 600, size: 7.5pt), anchor: "west")
  content((xr, b2 + 22), txt(size: 7pt, fill: c.ink)[_y_ = token 1: *+0.174* (worse)], anchor: "west")
  content((xr, b2 + 10), txt(size: 7pt, fill: c.ink)[_y_ = token 2: *−0.182* (better)], anchor: "west")
  content((xr, b2 - 4), txt(size: 7pt)[each about 13 times the KL], anchor: "west")
  // Legend.
  let ly = -14
  rect((x0, ly - 4), (x0 + 10, ly + 4), fill: c.grey2, stroke: none)
  content((x0 + 14, ly), txt(size: 7pt)[_p_: dense model], anchor: "west")
  rect((x0 + 100, ly - 4), (x0 + 110, ly + 4), fill: c.blue, stroke: none)
  content((x0 + 114, ly), txt(size: 7pt)[_q_: sparse model], anchor: "west")
})

// Sum of the 36 single-layer values against the value with all 36 layers
// replaced at once, for Delta NLL (left) and KL (right). Alpaca tokens,
// 1e-3 nats.
#let fig-additivity() = canvas({
  import cetz.draw: *
  // (name, sum of positive single dNLL, sum of all single dNLL, joint dNLL,
  //  sum of single KL, joint KL)
  let rows = (
    ([legacy], 49.116, 26.699, 75.365, 196.593, 146.387),
    ([global], 39.993, 9.599, 55.332, 139.12, 116.35),
    ([per-layer], 50.648, 26.224, 55.462, 146.281, 122.269),
  )
  let (bw, slot) = (16, 60)
  // Left panel: Delta NLL.
  let (x0, base, s) = (40, 52, 1.35)
  let Y(v) = base + v * s
  content((x0 - 34, Y(90) + 4), tag[ΔNLL: negative layers cancel], anchor: "west")
  y-grid((-30, 0, 30, 60), Y, x0, x0 + 3 * slot, axis: 0, size: 7pt)
  for (i, (name, pos, net, joint, _, _)) in rows.enumerate() {
    let x = x0 + 8 + i * slot
    rect((x, Y(0)), (x + bw, Y(pos)), fill: c.blue1, stroke: .5pt + c.blue)
    rect((x, Y(0)), (x + bw, Y(net - pos)), fill: c.orange1, stroke: .5pt + c.orange)
    line((x - 3, Y(net)), (x + bw + 3, Y(net)), stroke: 1.4pt + c.ink)
    content((x + bw + 4, Y(net)), txt(size: 6.5pt, fill: c.ink)[#num(net, digits: 0)], anchor: "west")
    rect((x + bw + 18, Y(0)), (x + 2 * bw + 18, Y(joint)), fill: c.blue, stroke: none)
    content((x + 1.5 * bw + 18, Y(joint) + 2), txt(size: 6.5pt, fill: c.ink)[#num(joint, digits: 0)], anchor: "south")
    content((x + bw + 9, Y(-30) - 10), lbl(name, size: 7pt))
    content((x + bw + 9, Y(-30) - 21), txt(size: 6.5pt)[×#num(joint / net, digits: 1)])
  }
  // Right panel: KL.
  let (x1, s2) = (x0 + 3 * slot + 70, 0.5)
  let Y2(v) = base - 30 * s + v * s2
  content((x1 - 30, Y(90) + 4), tag[KL: roughly additive], anchor: "west")
  y-grid((0, 50, 100, 150, 200), Y2, x1, x1 + 3 * slot, size: 7pt)
  for (i, (name, _, _, _, ksum, kjoint)) in rows.enumerate() {
    let x = x1 + 8 + i * slot
    rect((x, Y2(0)), (x + bw, Y2(ksum)), fill: c.teal1, stroke: .5pt + c.teal)
    content((x + bw / 2, Y2(ksum) + 2), txt(size: 6.5pt, fill: c.ink)[#num(ksum, digits: 0)], anchor: "south")
    rect((x + bw + 18, Y2(0)), (x + 2 * bw + 18, Y2(kjoint)), fill: c.teal, stroke: none)
    content((x + 1.5 * bw + 18, Y2(kjoint) + 2), txt(size: 6.5pt, fill: c.ink)[#num(kjoint, digits: 0)], anchor: "south")
    content((x + bw + 9, Y2(0) - 10), lbl(name, size: 7pt))
    content((x + bw + 9, Y2(0) - 21), txt(size: 6.5pt)[_R_ = #num(kjoint / ksum, digits: 2, fixed: true)])
  }
  // Legend, one row per panel.
  let ly = Y(-30) - 42
  let swatch(x, y, f, st, label) = {
    rect((x, y - 4), (x + 10, y + 4), fill: f, stroke: if st == none { none } else { .5pt + st })
    content((x + 14, y), txt(size: 7pt)[#label], anchor: "west")
  }
  content((x0 - 34, ly), txt(size: 7pt, fill: c.ink)[ΔNLL], anchor: "west")
  swatch(x0, ly, c.blue1, c.blue, [single layers, positive])
  swatch(x0 + 118, ly, c.orange1, c.orange, [single layers, negative])
  line((x0 + 238, ly), (x0 + 250, ly), stroke: 1.4pt + c.ink)
  content((x0 + 254, ly), txt(size: 7pt)[their sum], anchor: "west")
  swatch(x0 + 306, ly, c.blue, none, [all 36 at once])
  content((x0 - 34, ly - 16), txt(size: 7pt, fill: c.ink)[KL], anchor: "west")
  swatch(x0, ly - 16, c.teal1, c.teal, [sum of single layers])
  swatch(x0 + 118, ly - 16, c.teal, none, [all 36 at once])
  content((x0 - 34, ly - 32), txt(size: 7pt)[Under each group: all 36 at once ÷ sum of single layers.], anchor: "west")
})
    content((x + 14, ly), txt(size: 7pt)[#label], anchor: "west")
  }
  line((x0 - 30, ly - 16), (x0 - 18, ly - 16), stroke: 1.4pt + c.ink)
  content((x0 - 14, ly - 16), txt(size: 7pt)[sum of all 36 single layers; under each group, all at once ÷ that sum], anchor: "west")
})

// Single-layer KL against the shift delta of the layer's Stage 2 sparsity,
// for four layers (Alpaca tokens, other layers dense). The curve is
// exp(a + k d + c d^2) through the three listed points; the allocation's own
// fit also uses d = +-5 pp. The tangent sits at the allocated point.
#let fig-kl-curves() = canvas({
  import cetz.draw: *
  // (layer, KL at -10, 0, +10 pp, allocated delta in pp)
  let layers = (
    (12, (3.972, 7.564, 13.3), -10),
    (35, (1.966, 4.551, 14.171), -8.41),
    (28, (1.713, 2.542, 4.085), 6.4),
    (2, (1.331, 0.831, 1.307), 10),
  )
  let (pw, gap, h, kmax) = (104, 26, 120, 15)
  let Y(v) = v / kmax * h
  for (j, (l, (km, k0, kp), d)) in layers.enumerate() {
    let px = 40 + j * (pw + gap)
    let X(t) = px + (t + 10) / 20 * pw
    let (la, lb, lc) = (calc.ln(km), calc.ln(k0), calc.ln(kp))
    let k = (lc - la) / 0.2
    let cc = (lc + la - 2 * lb) / 0.02
    let kl(t) = calc.exp(lb + k * t / 100 + cc * calc.pow(t / 100, 2))
    let slope(t) = kl(t) * (k + 2 * cc * t / 100) / 100
    y-grid((0, 5, 10, 15).map(v => (v, if j == 0 { str(v) } else { none })), Y, px, px + pw, size: 7pt)
    line((X(0), 0), (X(0), Y(kmax)), stroke: grid-stroke)
    x-ticks(((-10, "−10"), (0, "0"), (10, "+10")), X, size: 7pt)
    let pts = range(41).map(i => { let t = -10 + i / 2; (X(t), Y(kl(t))) })
    line(..pts, stroke: (paint: c.blue, thickness: 1.2pt, join: "round"))
    for (t, v) in ((-10, km), (0, k0), (10, kp)) {
      circle((X(t), Y(v)), radius: 2, fill: paper, stroke: 1pt + c.blue)
    }
    // Tangent at the allocated point.
    let bound = calc.abs(d) == 10
    let col = if bound { c.muted } else { c.orange }
    let m = slope(d)
    let (ta, tb) = (calc.max(d - 7, -10), calc.min(d + 7, 10))
    line((X(ta), Y(kl(d) + m * (ta - d))), (X(tb), Y(kl(d) + m * (tb - d))), stroke: (paint: col, thickness: 1.3pt, dash: "dashed"))
    circle((X(d), Y(kl(d))), radius: 2.8, fill: col, stroke: .6pt + paper)
    content((px + 2, Y(kmax) - 2), lbl([layer #l], size: 7.5pt, weight: 600), anchor: "north-west")
    let ds = (if d > 0 { "+" } else { "−" }) + str(calc.abs(d))
    content((px + 2, Y(kmax) - 13), txt(size: 6.5pt, fill: c.ink)[δ = #ds pp#(if bound { [ (bound)] })], anchor: "north-west")
    content((px + 2, Y(kmax) - 23), txt(size: 6.5pt, fill: col)[slope #num(m, digits: 2, fixed: true)], anchor: "north-west")
  }
  content((40 + 2 * (pw + gap) - gap / 2, -26), txt(size: 7.5pt)[δ: shift of the layer's Stage 2 sparsity (pp)])
  content((8, Y(kmax / 2)), txt(size: 7.5pt)[KL (10#super[−3] nats)], angle: 90deg)
  // Legend.
  let ly = -44
  circle((44, ly), radius: 2, fill: paper, stroke: 1pt + c.blue)
  content((50, ly), txt(size: 7pt)[measured], anchor: "west")
  line((110, ly), (124, ly), stroke: (paint: c.orange, thickness: 1pt, dash: "dashed"))
  circle((117, ly), radius: 2.8, fill: c.orange, stroke: .6pt + paper)
  content((128, ly), txt(size: 7pt)[allocated point and its slope (10#super[−3] nats per pp)], anchor: "west")
  line((340, ly), (354, ly), stroke: (paint: c.muted, thickness: 1pt, dash: "dashed"))
  content((358, ly), txt(size: 7pt)[same, held at the ±10 pp bound], anchor: "west")
})

// Per-layer data of the two water-filling allocations (Alpaca curves and
// WikiText-train curves), layer 0 first.
#let xl-de-a = (7.06, 10, 10, 10, 8.59, 6.66, -0.44, 10, -0.25, -4.99, -8.7, -6.83, -10, -9.51, -10, -8.66, -10, -9.94, -8.85, -6.86, -6.14, -6.37, -4.92, -3.91, -2.52, -0.02, 2.75, 5.35, 6.4, 7.58, 10, 10, 10, 10, 2.93, -8.41)
#let xl-de-w = (5.39, 10, 10, 10, 10, 2.72, 1.47, 1.4, -6.89, -8.23, -10, -10, -10, -10, -10, -8.88, -10, -9.33, -6.97, -4.85, -3.38, -2.61, -3.06, -0.55, 1.35, 3.57, 4.88, 4.91, 6.45, 8.54, 10, 10, 10, 10, 3.38, -9.32)
#let xl-kl-a = (1.281, 1.523, 0.831, 0.654, 1.126, 2.798, 2.204, 3.419, 3.559, 5.623, 7.059, 7.309, 7.564, 7.316, 8.655, 5.87, 6.419, 6.145, 5.853, 5.18, 4.878, 5.05, 5.129, 4.321, 3.822, 3.332, 2.865, 2.675, 2.542, 2.143, 1.705, 1.453, 1.201, 1.209, 1.839, 4.551)
#let xl-kl-w = (2.854, 2.737, 1.541, 1.437, 2.374, 3.698, 4.196, 4.429, 7.652, 9.457, 10.874, 12.553, 11.939, 10.951, 11.361, 9.44, 9.67, 9.166, 7.865, 6.977, 6.442, 6.08, 6.215, 5.375, 4.702, 4.159, 3.839, 3.534, 3.452, 2.906, 2.565, 2.176, 1.98, 1.943, 2.813, 7.505)
// TEAL at 70%: X sparsity at runtime minus at dense calibration, pp.
#let xl-teal = (1.28, 2.28, 1.67, 1.26, 1.35, 1.43, 1.44, -0.1, -0.64, -1.1, -3.63, -4.63, -4.69, -4.74, -5.12, -5.59, -5.4, -6.17, -5.15, -4.13, -4.25, -3.45, -3.1, -2.24, -1.44, 0.01, 0.86, 1.78, 2.63, 3.63, 4.07, 5.13, 4.76, 4.49, 3.55, 4.05)

#let layer-axis(X, n, y) = {
  import cetz.draw: *
  line((X(0) - 7, y), (X(n - 1) + 7, y), stroke: axis-stroke)
  for i in range(n) {
    line((X(i), y), (X(i), y - 2.5), stroke: axis-stroke)
    if calc.rem(i, 5) == 0 or i == n - 1 {
      content((X(i), y - 10), txt(size: 7pt, fill: c.ink)[#i])
    }
  }
  content(((X(0) + X(n - 1)) / 2, y - 23), txt(size: 7.5pt)[layer])
}

// Top: per-layer effective sparsity e_l = 70% + delta_l of the two
// allocations. Bottom: the single-layer KL at delta = 0 that drives them.
#let fig-xlayer-alloc() = canvas({
  import cetz.draw: *
  let n = 36
  let (x0, slot, bw) = (40, 13, 4.5)
  let X(i) = x0 + (i + .5) * slot
  let w = n * slot
  let series-ab = ((xl-de-a, xl-kl-a, c.blue, [Alpaca curves]), (xl-de-w, xl-kl-w, c.orange, [WikiText-train curves]))
  // Top panel.
  let (base, h, lo, hi) = (150, 132, 58, 82)
  let Y(v) = base + (v - lo) / (hi - lo) * h
  content((x0 - 34, Y(hi) + 14), tag[effective sparsity _e#sub[l]_ of each layer], anchor: "west")
  for v in (60, 65, 70, 75, 80) {
    let st = if v == 70 { (paint: c.ink, thickness: .8pt, dash: "dashed") } else { grid-stroke }
    line((x0, Y(v)), (x0 + w, Y(v)), stroke: st)
    content((x0 - 5, Y(v)), txt(size: 7pt, fill: c.ink)[#v%], anchor: "east")
  }
  content((x0 + w + 4, Y(70)), txt(size: 6.5pt, fill: c.ink)[global: 70%], anchor: "west")
  content((x0 + w + 4, Y(80)), txt(size: 6.5pt)[bound +10], anchor: "west")
  content((x0 + w + 4, Y(60)), txt(size: 6.5pt)[bound −10], anchor: "west")
  for (j, (de, _, col, _)) in series-ab.enumerate() {
    for (i, d) in de.enumerate() {
      let x = X(i) + (j - .5) * (bw + 1)
      rect((x - bw / 2, Y(70)), (x + bw / 2, Y(70 + d)), fill: col, stroke: none)
    }
  }
  rect((X(8) - slot / 2, Y(hi) - 1), (X(23) + slot / 2, Y(hi) - 12), fill: c.panel, stroke: none)
  content(((X(8) + X(23)) / 2, Y(hi) - 6.5), txt(size: 6.5pt, fill: c.ink)[layers 8–23: less sparse])
  // Bottom panel.
  let (b2, h2, top) = (20, 92, 13)
  let Y2(v) = b2 + v / top * h2
  content((x0 - 34, Y2(top) + 12), tag[KL with only this layer sparse, at 70%], anchor: "west")
  y-grid((0, 4, 8, 12), Y2, x0, x0 + w, size: 7pt)
  content((x0 + w + 4, Y2(12)), txt(size: 6.5pt)[10#super[−3] nats], anchor: "west")
  for (_, kl, col, _) in series-ab {
    series(kl.enumerate().map(((i, v)) => (X(i), Y2(v))), col, w: 1pt, r: 1.7)
  }
  layer-axis(X, n, b2)
  // Legend.
  let ly = b2 - 42
  for (j, (_, _, col, label)) in series-ab.enumerate() {
    let lx = x0 + j * 140
    rect((lx, ly - 4), (lx + 10, ly + 4), fill: col, stroke: none)
    content((lx + 14, ly), txt(size: 7pt)[#label], anchor: "west")
  }
})

// TEAL's per-layer drift of X sparsity under sparse runtime (bars), against
// the offsets delta_l of the allocation from Alpaca curves (line). Both are
// pp away from 70%.
#let fig-teal-drift() = canvas({
  import cetz.draw: *
  let n = 36
  let (x0, slot) = (40, 13)
  let X(i) = x0 + (i + .5) * slot
  let w = n * slot
  let (base, h, lim) = (20, 150, 11)
  let Y(v) = base + (v + lim) / (2 * lim) * h
  for v in (-10, -5, 0, 5, 10) {
    let st = if v == 0 { (paint: c.ink, thickness: .7pt, dash: "dashed") } else { grid-stroke }
    line((x0, Y(v)), (x0 + w, Y(v)), stroke: st)
    content((x0 - 5, Y(v)), txt(size: 7pt, fill: c.ink)[#(if v > 0 { "+" } else if v < 0 { "−" } else { "" })#calc.abs(v)], anchor: "east")
  }
  content((x0 - 28, Y(0)), txt(size: 7.5pt)[pp away from 70%], angle: 90deg)
  for (i, d) in xl-teal.enumerate() {
    rect((X(i) - 4, Y(0)), (X(i) + 4, Y(d)), fill: c.teal2, stroke: none)
  }
  series(xl-de-a.enumerate().map(((i, v)) => (X(i), Y(v))), c.blue, w: 1pt, r: 1.7)
  let band(a, b, label) = {
    rect((X(a) - slot / 2 + 1, Y(lim) + 3), (X(b) + slot / 2 - 1, Y(lim) + 15), fill: c.panel, stroke: none)
    content(((X(a) + X(b)) / 2, Y(lim) + 9), txt(size: 6.5pt, fill: c.ink)[#label])
  }
  band(0, 7, [0–7: sizes differ])
  band(8, 34, [8–34: same shape])
  band(35, 35, [35])
  // The base is shifted so the axis sits below the plot.
  layer-axis(X, n, base - 4)
  let ly = base - 46
  rect((x0, ly - 4), (x0 + 10, ly + 4), fill: c.teal2, stroke: none)
  content((x0 + 14, ly), txt(size: 7pt)[TEAL: runtime minus calibration sparsity], anchor: "west")
  line((x0 + 210, ly), (x0 + 224, ly), stroke: 1pt + c.blue)
  content((x0 + 228, ly), txt(size: 7pt)[water-filling δ#sub[_l_] (Alpaca curves)], anchor: "west")
})

// Paired comparison on the same 9,700 questions: of the questions where two
// configurations disagree, how many only A gets right (right) and how many
// only B gets right (left). 70% sparsity, limit 1000.
#let fig-ng-flips() = canvas({
  import cetz.draw: *
  let rows = (
    ([cross-layer vs global], 553, 398, [+0.87 pp], [+0.17, +1.60]),
    ([cross-layer vs legacy], 662, 506, [+1.22 pp], [+0.40, +2.02]),
    ([global vs legacy], 598, 597, [+0.35 pp], [−0.48, +1.13]),
  )
  let (xc, s, h, pitch) = (292, 0.2, 14, 28)
  for (i, (name, a, b, mean, ci)) in rows.enumerate() {
    let y = (rows.len() - 1 - i) * pitch
    content((xc - 130, y + h / 2), lbl(name), anchor: "east")
    rect((xc - b * s, y), (xc, y + h), fill: c.grey2, stroke: none)
    rect((xc, y), (xc + a * s, y + h), fill: c.blue, stroke: none)
    content((xc - b * s + 4, y + h / 2), txt(size: 7pt, fill: c.ink)[#b], anchor: "west")
    content((xc + a * s - 4, y + h / 2), txt(size: 7pt, fill: paper)[#a], anchor: "east")
    content((xc + 140, y + h / 2), txt(size: 7pt, fill: c.ink)[#mean~~#text(fill: c.muted)[[#ci]]], anchor: "west")
  }
  let top = rows.len() * pitch
  line((xc, -4), (xc, top), stroke: .8pt + c.ink)
  content((xc - 6, top + 2), txt(size: 7pt)[only B correct], anchor: "south-east")
  content((xc + 6, top + 2), txt(size: 7pt)[only A correct], anchor: "south-west")
  content((xc + 140, top + 2), txt(size: 7pt)[A − B, 95% CI], anchor: "south-west")
})
