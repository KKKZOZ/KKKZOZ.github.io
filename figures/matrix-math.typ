// Detailed figures for content/posts/ml-systems/math/matrix-math.typ,
// drawn with cetz. Each `fig-*` function returns one canvas; coordinates are in
// points (1pt per unit, y grows upward) and every figure stays under ~560pt
// wide, so it renders at true scale in the 760px column.

#import "@tola-modules/nasapunk:0.0.0": cetz
#import "@tola-modules/nasapunk:0.0.0": arrow, box-swatch, c, legend, tag, txt

/// Standard (Q K^T) V vs reordered Q (K^T V) built by summing N rank-1 outer products.
#let fig-linear-attn-outer() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  let (N, d, dv) = (62, 26, 30)

  let mbox(x, yc, w, h, fill, stroke, label) = {
    rect((x, yc - h / 2), (x + w, yc + h / 2), fill: fill, stroke: stroke)
    content((x + w / 2, yc), label)
  }

  // Top panel: (Q K^T) V materializes an N x N matrix.
  let y1 = 172
  content((0, 224), tag("(Q Kᵀ) V · materializes N × N attention matrix", fill: c.orange), anchor: "west")

  mbox(16, y1, d, N, c.blue1, .75pt + c.blue, text(8.5pt, fill: c.blue, $Q$))
  content((16 + d / 2, y1 - N / 2 - 10), text(7.5pt, fill: c.muted, $N times d$))
  content((52, y1), text(9pt, fill: c.muted, $times$))

  mbox(62, y1, N, d, c.blue1, .75pt + c.blue, text(8.5pt, fill: c.blue, $K^T$))
  content((62 + N / 2, y1 - d / 2 - 10), text(7.5pt, fill: c.muted, $d times N$))
  arrow((132, y1), (152, y1))

  rect((160, y1 - N / 2), (160 + N, y1 + N / 2), fill: c.orange1, stroke: 1pt + c.orange)
  content((160 + N / 2, y1 + 6), text(8.5pt, fill: c.orange, $Q K^T$))
  content((160 + N / 2, y1 - 8), txt("O(N²)", size: 7.5pt, fill: c.orange))
  content((160 + N / 2, y1 - N / 2 - 10), text(7.5pt, fill: c.orange, $N times N$))
  content((232, y1), text(9pt, fill: c.muted, $times$))

  mbox(242, y1, dv, N, c.teal1, .75pt + c.teal, text(8.5pt, fill: c.teal, $V$))
  content((242 + dv / 2, y1 - N / 2 - 10), text(7.5pt, fill: c.muted, $N times d_v$))
  content((284, y1), text(9pt, fill: c.muted, $=$))

  mbox(296, y1, dv, N, c.grey1, .75pt + c.line, txt("Out", size: 8pt, fill: c.ink))
  content((296 + dv / 2, y1 - N / 2 - 10), text(7.5pt, fill: c.muted, $N times d_v$))

  content((344, y1 + 7), txt("attention matrix grows as O(N²)", size: 7.5pt, fill: c.orange), anchor: "west")
  content((344, y1 - 7), txt("decode KV cache grows as O(N(d + dᵥ))", size: 7.5pt, fill: c.muted), anchor: "west")

  // Bottom panel: Q (K^T V) compresses N rank-1 outer products into fixed d x d_v state S.
  let y2 = 54
  content((0, 108), tag("Q (Kᵀ V) · sums N rank-1 outer products into fixed d × dᵥ state S", fill: c.blue), anchor: "west")

  // K^T with first column highlighted as k_1
  let cw = N / 4
  rect((16, y2 - d / 2), (16 + N, y2 + d / 2), fill: c.blue1, stroke: .75pt + c.blue)
  rect((16, y2 - d / 2), (16 + cw, y2 + d / 2), fill: c.blue2, stroke: .85pt + c.blue)
  for i in range(2, 4) {
    line((16 + i * cw, y2 - d / 2), (16 + i * cw, y2 + d / 2), stroke: .4pt + c.blue2)
  }
  content((16 + cw / 2, y2 + d / 2 + 8), text(8pt, fill: c.blue, $k_1$))
  content((16 + cw + (N - cw) / 2, y2), box(fill: c.blue1, inset: 1.5pt, text(8.5pt, fill: c.blue, $K^T$)))
  content((16 + N / 2, y2 - d / 2 - 10), text(7.5pt, fill: c.muted, $d times N$))
  content((88, y2), text(9pt, fill: c.muted, $times$))

  // V with first row highlighted as v_1^T
  let rh = N / 4
  rect((98, y2 - N / 2), (98 + dv, y2 + N / 2), fill: c.teal1, stroke: .75pt + c.teal)
  rect((98, y2 + N / 2 - rh), (98 + dv, y2 + N / 2), fill: c.teal2, stroke: .85pt + c.teal)
  for i in range(1, 3) {
    line((98, y2 - N / 2 + i * rh), (98 + dv, y2 - N / 2 + i * rh), stroke: .4pt + c.teal2)
  }
  content((98 + dv / 2, y2 + N / 2 + 8), text(8pt, fill: c.teal, $v_1^T$))
  content((98 + dv / 2, y2 - rh / 2), box(fill: c.teal1, inset: 1.5pt, text(8.5pt, fill: c.teal, $V$)))
  content((98 + dv / 2, y2 - N / 2 - 10), text(7.5pt, fill: c.muted, $N times d_v$))
  content((140, y2), text(9pt, fill: c.muted, $=$))

  // Rank-1 outer product sum: k_1 v_1^T + ... + k_N v_N^T
  mbox(152, y2, dv, d, c.blue1, .75pt + c.blue, text(7.5pt, fill: c.blue, $k_1 v_1^T$))
  content((190, y2), text(8.5pt, fill: c.muted, $+$))
  content((200, y2), text(8.5pt, fill: c.muted, $dots.h$))
  content((210, y2), text(8.5pt, fill: c.muted, $+$))
  mbox(218, y2, dv, d, c.blue1, .75pt + c.blue, text(7.5pt, fill: c.blue, $k_N v_N^T$))
  content((200, y2 - d / 2 - 10), txt("N rank-1 outer products", size: 7pt, fill: c.muted))
  content((260, y2), text(9pt, fill: c.muted, $=$))

  // Fixed state matrix S
  mbox(272, y2, dv, d, c.blue2, 1pt + c.blue, text(8.5pt, fill: c.ink, weight: "bold", $S$))
  content((272 + dv / 2, y2 - d / 2 - 10), text(7.5pt, fill: c.blue, $d times d_v$))
  content((272 + dv / 2, y2 - d / 2 - 21), txt("fixed size", size: 7pt, fill: c.muted))

  // Deferred query: Q * S = Out
  arrow((312, y2), (344, y2))
  content((328, y2 + 9), txt("query", size: 7pt, fill: c.muted))

  mbox(356, y2, d, N, c.blue1, .75pt + c.blue, text(8.5pt, fill: c.blue, $Q$))
  content((356 + d / 2, y2 - N / 2 - 10), text(7.5pt, fill: c.muted, $N times d$))
  content((392, y2), text(9pt, fill: c.muted, $times$))

  mbox(402, y2, dv, d, c.blue2, 1pt + c.blue, text(8.5pt, fill: c.ink, weight: "bold", $S$))
  content((402 + dv / 2, y2 - d / 2 - 10), text(7.5pt, fill: c.blue, $d times d_v$))
  content((444, y2), text(9pt, fill: c.muted, $=$))

  mbox(456, y2, dv, N, c.grey1, .75pt + c.line, txt("Out", size: 8pt, fill: c.ink))
  content((456 + dv / 2, y2 - N / 2 - 10), text(7.5pt, fill: c.muted, $N times d_v$))
})

/// L1 walks the axes, L2 takes the straight line; squaring shrinks small
/// weights and amplifies large ones.
#let fig-l1-l2() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  let u = 26
  content((0, 150), tag("one vector, two lengths", fill: c.blue), anchor: "west")
  for i in range(1, 6) { line((i * u, 0), (i * u, 4.5 * u), stroke: .4pt + c.hair) }
  for j in range(1, 5) { line((0, j * u), (5.5 * u, j * u), stroke: .4pt + c.hair) }
  arrow((0, 0), (5.8 * u, 0))
  arrow((0, 0), (0, 4.8 * u))
  content((5.8 * u + 4, 0), text(9pt, $w_1$), anchor: "west")
  content((0, 4.8 * u + 8), text(9pt, $w_2$))
  line((0, 0), (3 * u, 0), (3 * u, 4 * u), stroke: 2pt + c.orange)
  line((0, 0), (3 * u, 4 * u), stroke: 2pt + c.blue)
  circle((3 * u, 4 * u), radius: 2.5, fill: c.ink, stroke: none)
  content((3 * u + 5, 4 * u + 4), text(9pt, $w = (3, 4)$), anchor: "south-west")
  content((1.5 * u, -10), text(9pt, fill: c.orange, $|w_1| = 3$))
  content((3 * u + 5, 2 * u), text(9pt, fill: c.orange, $|w_2| = 4$), anchor: "west")
  content((1.5 * u - 4, 2 * u + 4), text(9pt, fill: c.blue, $5$), anchor: "south-east")
  content((75, -30), text(9pt, fill: c.orange, $norm(w)_1 = |3| + |4| = 7$))
  content((75, -46), text(9pt, fill: c.blue, $norm(w)_2 = sqrt(3^2 + 4^2) = 5$))
  // per-element cost: |w| against w^2
  let (ox, sx, sy) = (320, 34, 26)
  content((ox - 78, 150), tag("cost of one element", fill: c.blue), anchor: "west")
  arrow((ox - 2.3 * sx, 0), (ox + 2.3 * sx, 0))
  arrow((ox, 0), (ox, 4.6 * sy))
  for x in (-2, -1, 1, 2) {
    line((ox + x * sx, 0), (ox + x * sx, -3), stroke: .6pt + c.line)
    content((ox + x * sx, -11), txt(if x < 0 { "−" + str(-x) } else { str(x) }, size: 7pt))
  }
  for x in (-1, 1) {
    line((ox + x * sx, 0), (ox + x * sx, sy), stroke: (paint: c.grey2, dash: "dashed", thickness: .6pt))
  }
  line((ox - 2 * sx, 2 * sy), (ox, 0), (ox + 2 * sx, 2 * sy), stroke: 1.6pt + c.orange)
  line(..range(-20, 21).map(i => (ox + i / 10 * sx, calc.pow(i / 10, 2) * sy)), stroke: 1.6pt + c.blue)
  content((ox + 2 * sx + 5, 4 * sy), text(9pt, fill: c.blue, $w_i^2$), anchor: "west")
  content((ox + 2 * sx + 5, 2 * sy), text(9pt, fill: c.orange, $|w_i|$), anchor: "west")
  content((ox, -30), txt("|w| < 1: squaring shrinks it"))
  content((ox, -46), txt("|w| > 1: squaring amplifies it"))
})

/// The same two groups rank differently under L1 and L2.
#let fig-pruning-groups() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  let s = 50
  let groups = (
    ("group A · eight × 0.5", (0.5,) * 8, "4.00", "1.41", 2),
    ("group B · 1.8 + seven × 0.05", (1.8,) + (0.05,) * 7, "2.15", "1.80", 1),
  )
  for (g, (title, ws, l1, l2, low)) in groups.enumerate() {
    let x0 = g * 230
    content((x0, 112), tag(title, fill: c.blue), anchor: "west")
    for (i, v) in ws.enumerate() {
      rect((x0 + i * 18, 0), (x0 + i * 18 + 14, v * s), fill: c.blue2, stroke: .5pt + c.blue)
    }
    content((x0 + if g == 0 { 70 } else { 7 }, ws.at(0) * s + 8), txt(str(ws.at(0)), size: 7pt))
    line((x0 - 4, 0), (x0 + 144, 0), stroke: .7pt + c.line)
    for (y, name, val) in ((-14, 1, l1), (-30, 2, l2)) {
      let pruned = low == name
      content((x0, y), anchor: "west", text(8pt, fill: if pruned { c.danger } else { c.ink })[
        $norm(w)_#name = #val$#if pruned [ · lower, pruned by $L_#name$]
      ])
    }
  }
})

/// Why prediction loss and optimal coding length both equal -log2(q).
#let fig-nll-curve() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  // Left panel: curve of -log2(q) over q in [0.0625, 1].
  let (ox, w, sy) = (32, 180, 28)
  let X(q) = ox + q * w
  let Y(v) = v * sy
  content((ox - 16, 134), tag("loss −log₂ q blows up as q → 0", fill: c.blue), anchor: "west")
  for v in (1, 2, 3, 4) {
    line((ox, Y(v)), (ox + w, Y(v)), stroke: .4pt + c.hair)
    content((ox - 6, Y(v)), txt(str(v), size: 7pt), anchor: "east")
  }
  for q in (0.25, 0.5, 0.75, 1.0) {
    line((X(q), 0), (X(q), -3), stroke: .6pt + c.line)
    content((X(q), -11), txt(str(q), size: 7pt))
  }
  arrow((ox, 0), (ox + w + 14, 0))
  arrow((ox, 0), (ox, 4.35 * sy))
  content((ox + w + 16, 0), text(8.5pt, $q$), anchor: "west")
  content((ox - 20, Y(2)), txt("−log₂ q", size: 7.5pt), angle: 90deg)
  let qs = range(6, 101).map(k => k / 100)
  line(..qs.map(q => (X(q), Y(-calc.log(q, base: 2)))), stroke: 1.6pt + c.blue)
  for (q, v, dx, dy, anc) in (
    (0.125, 3, 6, 2, "west"),
    (0.25, 2, 6, 3, "west"),
    (0.5, 1, 6, 4, "west"),
    (1.0, 0, -4, 9, "south"),
  ) {
    circle((X(q), Y(v)), radius: 2.4, fill: c.orange, stroke: .6pt + white)
    content((X(q) + dx, Y(v) + dy), txt(str(q) + " → " + str(v), size: 7pt, fill: c.ink), anchor: anc)
  }

  // Right panel: prefix code lengths for 4 tokens with q = (1/2, 1/4, 1/8, 1/8).
  let rx = 268
  let bx = rx + 82
  let bw = 26
  content((rx, 134), tag("same number as optimal code bits", fill: c.blue), anchor: "west")
  let rows = (
    ("v₁ · q = 1/2", "0", 1, "1 bit"),
    ("v₂ · q = 1/4", "10", 2, "2 bits"),
    ("v₃ · q = 1/8", "110", 3, "3 bits"),
    ("v₄ · q = 1/8", "111", 3, "3 bits"),
  )
  for (i, (label, code, bits, blab)) in rows.enumerate() {
    let y = 96 - i * 28
    content((bx - 8, y), txt(label, size: 7.5pt, fill: c.ink), anchor: "east")
    rect((bx, y - 9), (bx + bits * bw, y + 9), fill: c.blue1, stroke: .7pt + c.blue, radius: 2)
    content((bx + bits * bw / 2, y), text(8.5pt, fill: c.blue, weight: "bold", raw(code)))
    content((bx + bits * bw + 8, y), txt(blab, size: 7.5pt, fill: c.orange), anchor: "west")
  }
  content((rx, -11), txt("rarer token (smaller q) → longer code (−log₂ q bits)", size: 7pt), anchor: "west")
})

/// P vs Q per outcome, and each outcome's term in the KL sum.
#let fig-kl-example() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  let p = (0.5, 0.2, 0.2, 0.1)
  let q = (0.4, 0.3, 0.2, 0.1)
  legend(0, 126, "P · true", box-swatch(0, 126, c.blue2, stroke: .5pt + c.blue))
  legend(84, 126, "Q · predicted", box-swatch(84, 126, c.orange2, stroke: .5pt + c.orange))
  for k in range(4) {
    let x = k * 54
    rect((x, 0), (x + 18, p.at(k) * 200), fill: c.blue2, stroke: .5pt + c.blue)
    rect((x + 20, 0), (x + 38, q.at(k) * 200), fill: c.orange2, stroke: .5pt + c.orange)
    content((x + 9, p.at(k) * 200 + 7), txt(str(p.at(k)), size: 7pt))
    content((x + 29, q.at(k) * 200 + 7), txt(str(q.at(k)), size: 7pt))
    content((x + 19, -10), text(9pt, $x_#(k + 1)$))
  }
  line((-6, 0), (4 * 54 - 10, 0), stroke: .7pt + c.line)
  // contributions P ln(P / Q)
  let (ox, oy) = (260, 40)
  let terms = (0.1116, -0.0811, 0, 0)
  content((ox, 126), text(9pt, $P(x) ln(P(x) \/ Q(x))$), anchor: "west")
  for (k, t) in terms.enumerate() {
    let x = ox + k * 40
    if t != 0 {
      rect((x, oy), (x + 24, oy + t * 400), fill: if t > 0 { c.orange } else { c.teal }, stroke: none)
    }
    let label = if t < 0 { "−" + str(-t) } else { str(t) }
    content((x + 12, oy + t * 400 + if t < 0 { -8 } else { 8 }), txt(label, size: 7pt))
    content((x + 12, -10), text(9pt, $x_#(k + 1)$))
  }
  line((ox - 6, oy), (ox + 4 * 40 - 10, oy), stroke: .7pt + c.line)
  content((ox + 4 * 40, oy + 22), txt("Σ = 0.0305 nats", size: 9pt, fill: c.ink, weight: 600), anchor: "west")
  content((ox + 4 * 40, oy + 6), txt("single terms can be negative,", size: 7pt), anchor: "west")
  content((ox + 4 * 40, oy - 6), txt("the sum never is (KL ≥ 0)", size: 7pt), anchor: "west")
})

/// Logical (m x n) vs PyTorch physical (n x m) weight layout in row-major memory.
#let fig-linear-layout() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  let u = 13
  let mw = 11

  let draw-grid(x0, y0, rows, cols, hi, hi-fill, hi-stroke) = {
    for r in range(rows) {
      for col in range(cols) {
        let rx = x0 + col * u
        let ry = y0 + (rows - 1 - r) * u
        let active = hi(r, col)
        rect(
          (rx, ry),
          (rx + u, ry + u),
          fill: if active { hi-fill } else { none },
          stroke: if active { .75pt + hi-stroke } else { .45pt + c.hair },
        )
      }
    }
    rect((x0, y0), (x0 + cols * u, y0 + rows * u), fill: none, stroke: .8pt + c.line)
  }

  let draw-mem(x0, y0, total, row-len, hi, hi-fill, hi-stroke) = {
    let h = 14
    for i in range(total) {
      let rx = x0 + i * mw
      let active = hi(i)
      rect(
        (rx, y0),
        (rx + mw, y0 + h),
        fill: if active { hi-fill } else { none },
        stroke: if active { .75pt + hi-stroke } else { .4pt + c.hair },
      )
    }
    // Emphasize row boundaries inside the 1D row-major strip.
    for k in range(1, calc.quo(total, row-len)) {
      let bx = x0 + k * row-len * mw
      line((bx, y0 - 1.5), (bx, y0 + h + 1.5), stroke: .75pt + c.line)
    }
    rect((x0, y0), (x0 + total * mw, y0 + h), fill: none, stroke: .8pt + c.line)
  }

  // Top panel: logical W (m x n = 4 x 5), column 0 is strided in row-major memory.
  let y1 = 172
  content((0, 224), tag("logical W (m × n) · strided column read", fill: c.orange), anchor: "west")
  // x (1 x 4)
  draw-grid(18, y1 - u / 2, 1, 4, (r, col) => true, c.blue1, c.blue)
  content((10, y1), text(8pt, fill: c.muted, $1$), anchor: "east")
  content((44, y1 + 17), text(8.5pt, fill: c.blue, $x$))
  content((44, y1 - 17), text(8pt, fill: c.muted, $m$))
  content((82, y1), text(9pt, fill: c.muted, $times$))
  // W_logical (4 x 5)
  draw-grid(106, y1 - 2 * u, 4, 5, (r, col) => col == 0, c.orange1, c.orange)
  content((99, y1), text(8pt, fill: c.muted, $m$), anchor: "east")
  content((138.5, y1 + 2 * u + 10), text(8pt, fill: c.muted, $n$))
  content((138.5, y1 - 2 * u - 11), text(8pt, fill: c.muted, $W_("logical")$))
  content((186, y1), text(9pt, fill: c.muted, $=$))
  // y (1 x 5)
  draw-grid(202, y1 - u / 2, 1, 5, (r, col) => col == 0, c.orange1, c.orange)
  content((234.5, y1 + 17), text(8.5pt, fill: c.ink, $y$))
  content((234.5, y1 - 17), text(8pt, fill: c.muted, $n$))
  // 1D row-major memory strip (4 rows of 5)
  let mx = 294
  content((mx, y1 + 19), txt("row-major memory (4 rows × 5):", size: 7.5pt, fill: c.muted), anchor: "west")
  draw-mem(mx, y1 - 7, 20, 5, i => calc.rem(i, 5) == 0, c.orange1, c.orange)
  content((mx, y1 - 19), txt("column 0 jumps by stride n (non-contiguous)", size: 7.5pt, fill: c.orange), anchor: "west")

  // Bottom panel: PyTorch physical W (n x m = 5 x 4), row 0 is contiguous.
  let y2 = 52
  content((0, 112), tag("PyTorch W (n × m) · contiguous row read (y = x Wᵀ)", fill: c.blue), anchor: "west")
  // x (1 x 4)
  draw-grid(18, y2 - u / 2, 1, 4, (r, col) => true, c.blue1, c.blue)
  content((10, y2), text(8pt, fill: c.muted, $1$), anchor: "east")
  content((44, y2 + 17), text(8.5pt, fill: c.blue, $x$))
  content((44, y2 - 17), text(8pt, fill: c.muted, $m$))
  content((82, y2), text(9pt, fill: c.muted, $dot.op$))
  // W_physical (5 x 4)
  draw-grid(112.5, y2 - 2.5 * u, 5, 4, (r, col) => r == 0, c.blue1, c.blue)
  content((105.5, y2), text(8pt, fill: c.muted, $n$), anchor: "east")
  content((138.5, y2 + 2.5 * u + 10), text(8pt, fill: c.muted, $m$))
  content((138.5, y2 - 2.5 * u - 11), text(8pt, fill: c.muted, $W_("physical")$))
  content((186, y2), text(9pt, fill: c.muted, $=$))
  // y (1 x 5)
  draw-grid(202, y2 - u / 2, 1, 5, (r, col) => col == 0, c.blue1, c.blue)
  content((234.5, y2 + 17), text(8.5pt, fill: c.ink, $y$))
  content((234.5, y2 - 17), text(8pt, fill: c.muted, $n$))
  // 1D row-major memory strip (5 rows of 4)
  content((mx, y2 + 19), txt("row-major memory (5 rows × 4):", size: 7.5pt, fill: c.muted), anchor: "west")
  draw-mem(mx, y2 - 7, 20, 4, i => i < 4, c.blue1, c.blue)
  content((mx, y2 - 19), txt("row 0 is contiguous in memory", size: 7.5pt, fill: c.blue), anchor: "west")
})
