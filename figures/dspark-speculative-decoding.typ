// Figures for content/posts/ml-systems/dspark-speculative-decoding.typ, drawn
// with cetz.
// Conventions: 1pt per unit, y grows upward, <= 540pt wide.
// Colours: orange is the draft model and its tokens, blue the target model,
// teal what the target accepts, red what it rejects, grey mask tokens and
// anything left out.

#import "@tola-modules/nasapunk:0.0.0": cetz
#import "@tola-modules/nasapunk:0.0.0": arrow, brace, c, coord, frame, series, tag, txt, x-ticks, y-grid

// ============================================================================
// Shared helpers
// ============================================================================

#let head = tag.with(fill: c.muted, size: 6.8pt, weight: 700, tracking: .6pt)

#let tones = (
  draft: (c.orange1, .8pt + c.orange, c.ink),
  target: (c.blue1, .8pt + c.blue, c.ink),
  ok: (c.teal1, .8pt + c.teal, c.ink),
  bad: (white, 1.1pt + c.danger, c.danger),
  mask: (c.grey1, .6pt + c.grey2, c.muted),
  anchor: (white, .9pt + c.ink, c.ink),
  ghost: (white, (paint: c.grey2, thickness: .7pt, dash: "dashed"), c.muted),
)

/// A token box of width w centred on p.
#let tok(p, body, tone: "draft", w: 46, h: 18, size: 7.4pt, weight: 600) = {
  let (bg, bd, ink) = tones.at(tone)
  let (x, y) = p
  cetz.draw.rect((x - w / 2, y - h / 2), (x + w / 2, y + h / 2), fill: bg, stroke: bd, radius: 2)
  cetz.draw.content(p, txt(body, size: size, fill: ink, weight: weight))
}

/// A box from a to b with a bold title and an optional second line.
#let block(a, b, title, sub: none, tone: "draft", size: 7.4pt) = {
  let (bg, bd, ink) = tones.at(tone)
  cetz.draw.rect(a, b, fill: bg, stroke: bd, radius: 2)
  let (cx, cy) = ((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2)
  if sub == none {
    cetz.draw.content((cx, cy), txt(title, size: size, fill: c.ink, weight: 700))
  } else {
    cetz.draw.content((cx, cy + 4.6), txt(title, size: size, fill: c.ink, weight: 700))
    cetz.draw.content((cx, cy - 5), txt(sub, size: size - 1.2pt, fill: ink))
  }
}

#let ok-mark = text(fill: c.teal, weight: 700)[✓]
#let no-mark = text(fill: c.danger, weight: 700)[✗]

// ============================================================================
// Figure 1: one round of speculative decoding
// ============================================================================

/// The draft model proposes four tokens one by one; the target model scores
/// all positions in one forward pass. The first two drafts match, the third
/// does not, so the round emits two drafts plus the target's own token.
#let fig-spec() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  let X(i) = 176 + i * 68
  let rows = (draft: 0, band: -44, pick: -82, check: -108, out: -140)
  let drafts = ("sat", "on", "the", "mat")
  let picks = ("sat", "on", "a", "mat", ".")

  content((4, rows.draft), head("draft model"), anchor: "west")
  content((4, rows.band), head("target model"), anchor: "west")
  content((4, rows.pick), head("target's token"), anchor: "west")
  content((4, rows.check), head("check"), anchor: "west")
  content((4, rows.out), head("emitted"), anchor: "west")

  // Prefix and drafts, each draft step feeding the next.
  tok((X(-1) + 4, rows.draft), "the cat", tone: "anchor", w: 52)
  for (i, d) in drafts.enumerate() {
    tok((X(i), rows.draft), d)
    content((X(i), rows.draft + 15), txt("step " + str(i + 1), size: 6pt))
    let from = if i == 0 { X(-1) + 30 } else { X(i - 1) + 23 }
    arrow((from, rows.draft), (X(i) - 24, rows.draft), color: c.orange, w: .8pt)
  }

  // One target pass over all positions.
  rect((X(0) - 23, rows.band + 10), (X(4) + 23, rows.band - 10), fill: c.blue1, stroke: .8pt + c.blue, radius: 2)
  content(((X(0) + X(4)) / 2, rows.band), txt([one forward pass over the prefix and the 4 drafts], size: 7.2pt, fill: c.ink, weight: 700))
  for i in range(4) { arrow((X(i), rows.draft - 9), (X(i), rows.band + 11), color: c.line) }

  for (i, p) in picks.enumerate() {
    let tone = if i < 3 { "target" } else { "ghost" }
    arrow((X(i), rows.band - 10), (X(i), rows.pick + 10), color: c.line)
    tok((X(i), rows.pick), p, tone: tone)
  }
  content((X(0), rows.check), txt([#ok-mark sat = sat], size: 7pt, fill: c.teal, weight: 600))
  content((X(1), rows.check), txt([#ok-mark on = on], size: 7pt, fill: c.teal, weight: 600))
  content((X(2), rows.check), txt([#no-mark the ≠ a], size: 7pt, fill: c.danger, weight: 600))
  content(((X(3) + X(4)) / 2, rows.check), txt([discarded after the first mismatch], size: 6.6pt))

  tok((X(0), rows.out), "sat", tone: "ok")
  tok((X(1), rows.out), "on", tone: "ok")
  tok((X(2), rows.out), "a", tone: "target")
  brace(X(0) - 23, X(1) + 23, rows.out - 12, body: txt([2 accepted drafts], size: 6.6pt))
  content((X(2), rows.out - 19), txt([target's token], size: 6.6pt), anchor: "north")
  content((X(3) - 14, rows.out), txt([$tau = 3$ tokens this round], size: 7.4pt, fill: c.ink, weight: 600), anchor: "west")
})

// ============================================================================
// Figure 2: drafting cost, autoregressive vs one pass
// ============================================================================

/// Not to scale. The autoregressive drafter runs once per draft token; the
/// block drafter runs once per block. The verify bar is the same in both.
#let fig-draft-cost() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  let X(t) = 88 + t * 24
  let lane(y, label, spans, note) = {
    content((X(0) - 8, y), txt(label, size: 7.6pt, fill: c.ink, weight: 600), anchor: "east")
    for (t0, t1, tone, body) in spans {
      let (bg, bd, _) = tones.at(tone)
      rect((X(t0), y + 9), (X(t1), y - 9), fill: bg, stroke: bd)
      if body != none { content(((X(t0) + X(t1)) / 2, y), txt(body, size: 6.8pt, fill: c.ink)) }
    }
    content((X(13) + 10, y), txt(note, size: 7.4pt, fill: c.ink), anchor: "west")
  }
  lane(0, [autoregressive], range(8).map(i => (i, i + 1, "draft", str(i + 1))) + ((8, 13, "target", [verify]),),
    [$T_"draft" = gamma dot t_"step"$])
  lane(-36, [one-pass block], ((0, 2.6, "draft", [16 positions]), (2.6, 7.6, "target", [verify])),
    [$T_"draft" = t_"parallel"$])
  brace(X(0), X(8), -12, body: txt([$gamma = 8$ drafter passes], size: 6.6pt))
  brace(X(0), X(2.6), -48, body: txt([1 pass], size: 6.6pt))
  arrow((X(0), -66), (X(5), -66), color: c.muted, w: .6pt)
  content((X(5) + 4, -66), txt([time], size: 6.6pt), anchor: "west")
})

// ============================================================================
// Figure 3: the DFlash drafter
// ============================================================================

/// Hidden states from five target layers are fused into one context feature,
/// which every draft layer reads as extra keys and values. The block is the
/// anchor plus mask tokens, decoded in one pass.
#let fig-dflash() = cetz.canvas(length: 1pt, {
  import cetz.draw: *

  // Target model, with five tapped layers.
  let (tx0, tx1, ty0, ty1) = (20, 120, 34, 210)
  rect((tx0, ty0), (tx1, ty1), fill: c.blue1, stroke: .8pt + c.blue, radius: 2)
  for i in range(1, 16) {
    let y = ty0 + i * (ty1 - ty0) / 16
    line((tx0 + 6, y), (tx1 - 6, y), stroke: .4pt + c.blue2)
  }
  content(((tx0 + tx1) / 2, ty1 + 12), head("target (frozen)", fill: c.blue))
  content(((tx0 + tx1) / 2, ty0 - 12), txt([prompt + accepted tokens], size: 6.6pt))
  arrow(((tx0 + tx1) / 2, ty0 - 6), ((tx0 + tx1) / 2, ty0), color: c.line)

  let (fx0, fx1, fy) = (156, 240, 122)
  let taps = (52, 86, 120, 154, 188)
  for (i, y) in taps.enumerate() {
    circle((tx1, y), radius: 3, fill: c.orange, stroke: .6pt + white)
    line((tx1 + 3, y), (fx0, fy + (i - 2) * 5), stroke: .7pt + c.orange)
  }
  content((tx1 + 6, 207), txt([5 layers, shallow to deep], size: 6.4pt, fill: c.orange), anchor: "west")
  block((fx0, fy - 18), (fx1, fy + 18), [concat → proj], sub: [context feature], tone: "draft")

  // Draft model: five layers between the input block and the output block.
  let (dx0, dx1) = (300, 500)
  let ly = (62, 90, 118, 146, 174)
  for (i, y) in ly.enumerate() {
    block((dx0, y - 10), (dx1, y + 10), [draft layer #(i + 1)], sub: [K, V ← context feature ; block tokens], tone: "draft", size: 6.8pt)
    line((fx1, fy), (dx0 - 1, y), stroke: .6pt + c.orange, mark: (end: "stealth", fill: c.orange, scale: .45))
  }
  content(((dx0 + dx1) / 2, 222), head("draft (5 layers)", fill: c.orange))

  let n = 8
  let w = (dx1 - dx0) / n
  let cx(i) = dx0 + (i + .5) * w
  for i in range(n) {
    if i == 0 { tok((cx(i), 30), $x_0$, tone: "anchor", w: w - 3, h: 16, size: 7pt) } else { tok((cx(i), 30), "M", tone: "mask", w: w - 3, h: 16, size: 7pt) }
    if i == 0 { tok((cx(i), 206), "—", tone: "ghost", w: w - 3, h: 16, size: 7pt) } else { tok((cx(i), 206), $hat(x)_#i$, tone: "draft", w: w - 3, h: 16, size: 7pt) }
  }
  arrow(((dx0 + dx1) / 2, 38), ((dx0 + dx1) / 2, 52), color: c.line)
  arrow(((dx0 + dx1) / 2, 184), ((dx0 + dx1) / 2, 198), color: c.line)
  content((dx0 - 6, 30), txt([shared embedding], size: 6.4pt), anchor: "east")
  content((dx0 - 6, 206), txt([shared LM head], size: 6.4pt), anchor: "east")
  content((dx1 + 4, 30), txt([… 16], size: 6.4pt), anchor: "west")
  content((dx1 + 4, 206), txt([… 16], size: 6.4pt), anchor: "west")
  content(((dx0 + dx1) / 2, 10), txt([anchor + masks; attention inside the block is bidirectional], size: 6.6pt))
})

// ============================================================================
// Figure 4: "of course" and "no problem"
// ============================================================================

/// Left: each position's distribution is right on its own, but sampling the
/// positions independently pairs them at random. Right: when position 2
/// sees what position 1 sampled, only the two real phrases come out.
#let fig-collision() = cetz.canvas(length: 1pt, {
  import cetz.draw: *

  content((0, 34), head("parallel: each position alone"), anchor: "west")
  content((40, 18), txt([position 1], size: 6.6pt))
  content((116, 18), txt([position 2], size: 6.6pt))
  tok((40, 0), "of  0.5", w: 58)
  tok((40, -26), "no  0.5", w: 58)
  tok((116, 0), "course  0.5", w: 70)
  tok((116, -26), "problem  0.5", w: 70)
  content((78, -13), txt([×], size: 9pt, fill: c.ink, weight: 700))
  arrow((156, -13), (176, -13), color: c.line, w: .8pt)

  let cell(p, a, b, good) = {
    let (x, y) = p
    let tone = if good { "ok" } else { "bad" }
    let (bg, bd, ink) = tones.at(tone)
    rect((x - 24, y - 15), (x + 24, y + 15), fill: bg, stroke: bd, radius: 2)
    content((x, y + 4.5), txt(a, size: 6.8pt, fill: if good { c.ink } else { c.danger }, weight: 600))
    content((x, y - 5.5), txt(b, size: 6.4pt, fill: ink))
  }
  cell((206, 3), [of course], [0.25], true)
  cell((258, 3), [of problem], [0.25], false)
  cell((206, -30), [no course], [0.25], false)
  cell((258, -30), [no problem], [0.25], true)
  content((232, -54), txt([half the blocks are not a phrase], size: 6.6pt, fill: c.danger))

  // Right: a tree, position 2 conditioned on position 1.
  let ox = 318
  content((ox - 10, 34), head("sequential: position 2 sees position 1"), anchor: "west")
  tok((ox + 10, -13), $x_0$, tone: "anchor", w: 28)
  tok((ox + 84, 3), "of", w: 46)
  tok((ox + 84, -30), "no", w: 46)
  tok((ox + 178, 3), "course", tone: "ok", w: 58)
  tok((ox + 178, -30), "problem", tone: "ok", w: 58)
  for (y, l) in ((3, "0.5"), (-30, "0.5")) {
    arrow((ox + 24, -13), (ox + 60, y), color: c.orange, w: .8pt)
    content((ox + 42, (y - 13) / 2 + (if y > 0 { 6 } else { -6 })), txt(l, size: 6.4pt))
  }
  for y in (3, -30) {
    arrow((ox + 107, y), (ox + 148, y), color: c.orange, w: .8pt)
    content((ox + 128, y + 6), txt("1.0", size: 6.4pt))
  }
  content((ox + 100, -54), txt([only the two phrases, 0.5 each], size: 6.6pt, fill: c.teal))
})

// ============================================================================
// Figure 5: one DSpark round
// ============================================================================

/// The backbone runs once and gives every position its logits U_k and hidden
/// state h_k. The sequential head then samples left to right, adding a bias
/// from the token just sampled. The confidence head scores each token; the
/// running product a_k is what the scheduler uses to cut the block.
#let fig-dspark() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  let X(k) = 128 + k * 74
  let rows = (bb: 0, seq: -60, conf: -96, surv: -150)
  let toks = ("of", "course", ",", "I", "will")
  let cs = (0.95, 0.90, 0.80, 0.50, 0.40)
  let cut = 3

  content((4, rows.bb), head("backbone"), anchor: "west")
  content((4, rows.seq), head("sequential head"), anchor: "west")
  content((4, rows.conf), head("confidence"), anchor: "west")
  content((4, rows.surv + 12), head("survival"), anchor: "west")

  rect((X(0) - 20, rows.bb + 11), (X(5) + 24, rows.bb - 11), fill: c.orange1, stroke: .8pt + c.orange, radius: 2)
  content(((X(0) + X(5)) / 2, rows.bb), txt([parallel backbone (DFlash): one forward pass over $x_0$ + 4 masks], size: 7.2pt, fill: c.ink, weight: 700))

  tok((X(0), rows.seq), $x_0$, tone: "anchor", w: 30)
  let a = 1.0
  for k in range(1, 6) {
    let i = k - 1
    let kept = k <= cut
    a = a * cs.at(i)
    // U_k and h_k come down from the backbone.
    arrow((X(k), rows.bb - 11), (X(k), rows.seq + 10), color: c.line)
    content((X(k) + 3, rows.bb - 24), txt([$U_#k, h_#k$], size: 6.6pt), anchor: "west")
    // The previous token's bias comes in from the left.
    arrow((X(k - 1) + (if k == 1 { 16 } else { 24 }), rows.seq), (X(k) - 25, rows.seq), color: c.orange, w: .9pt)
    content(((X(k - 1) + X(k)) / 2 + (if k == cut + 1 { 7 } else { 0 }), rows.seq + 8), txt([$+B$], size: 6.4pt, fill: c.orange, weight: 600))
    tok((X(k), rows.seq), $x_#k$ + [ #toks.at(i)], tone: if kept { "draft" } else { "ghost" }, w: 50)
    // Confidence and survival.
    content((X(k), rows.conf), txt([$c_#k = #cs.at(i)$], size: 7pt, fill: c.ink))
    let h = a * 34
    let (bg, bd) = if kept { (c.teal1, .7pt + c.teal) } else { (c.grey1, .6pt + c.grey2) }
    rect((X(k) - 14, rows.surv - 14), (X(k) + 14, rows.surv - 14 + h), fill: bg, stroke: bd)
    content((X(k), rows.surv - 14 + h + 7), txt(str(calc.round(a, digits: 2)), size: 6.8pt, fill: c.ink, weight: 600))
  }
  line((X(1) - 26, rows.surv - 14), (X(5) + 26, rows.surv - 14), stroke: .6pt + c.line)
  content((X(1) - 32, rows.surv - 14), txt([$a_k = product_(i <= k) c_i$], size: 6.8pt), anchor: "east")

  let xc = (X(cut) + X(cut + 1)) / 2
  line((xc, rows.seq + 16), (xc, rows.surv - 20), stroke: (paint: c.danger, thickness: .9pt, dash: "dashed"))
  content((xc - 4, rows.surv - 28), txt([verify $x_1 dots x_3$ ($ell = 3$)], size: 6.8pt, fill: c.teal, weight: 600), anchor: "east")
  content((xc + 4, rows.surv - 28), txt([not sent to the target], size: 6.8pt), anchor: "west")
})

// ============================================================================
// Figure 6: the scheduler on a two-request example
// ============================================================================

/// Left: the survival probability of every draft token, numbered in the order
/// the scheduler takes them. Right: the batch throughput after each token is
/// added; the scheduler stops at the first token that lowers it.
#let fig-schedule() = cetz.canvas(length: 1pt, {
  import cetz.draw: *

  // Left panel: bars.
  let bars = (
    (14, "A", 1, 0.95, 1, true), (44, "A", 2, 0.86, 2, true), (74, "A", 3, 0.77, 3, true),
    (122, "B", 1, 0.60, 4, true), (152, "B", 2, 0.30, 5, false), (182, "B", 3, 0.12, 6, false),
  )
  let H = 96
  content((-4, H + 30), [#head("survival") #txt($a_(r,j)$, size: 7pt)], anchor: "west")
  for (x, r, j, v, order, kept) in bars {
    let (bg, bd) = if kept { (c.teal1, .7pt + c.teal) } else { (c.grey1, .6pt + c.grey2) }
    rect((x - 11, 0), (x + 11, v * H), fill: bg, stroke: bd)
    content((x, v * H + 7), txt(str(v), size: 6.8pt, fill: c.ink, weight: 600))
    circle((x, v * H + 19), radius: 5, fill: if kept { c.ink } else { c.grey2 }, stroke: none)
    content((x, v * H + 19), text(size: 5.6pt, weight: 700, fill: white, str(order)))
    content((x, -9), txt([$j = #j$], size: 6.6pt))
  }
  line((-2, 0), (196, 0), stroke: .6pt + c.line)
  content((44, -23), txt([request A], size: 7pt, fill: c.ink, weight: 600))
  content((152, -23), txt([request B], size: 7pt, fill: c.ink, weight: 600))

  // Right panel: throughput after each added token.
  let (x0, w, h) = (300, 220, 100)
  let X = coord(2, 7, w, at: x0)
  let Y = coord(100, 500, h)
  y-grid((100, 200, 300, 400, 500), Y, x0 - 6, x0 + w + 6, size: 6.8pt)
  x-ticks((2, 3, 4, 5, 6, 7), X, size: 6.8pt)
  frame(w, h, at: (x0, 0), x-title: [$B$: tokens in the verify batch], y-title: [$Theta = tau dot "SPS"(B)$], x-gap: 24, y-gap: 44, size: 7pt)
  let pts = ((2, 200), (3, 292.1), (4, 373.4), (5, 439.7), (6, 466.2), (7, 438.4))
  let labels = ("none", "+A1", "+A2", "+A3", "+B1", "+B2")
  series(pts.slice(0, 5).map(((b, v)) => (X(b), Y(v))), c.teal)
  series(pts.slice(4).map(((b, v)) => (X(b), Y(v))), c.danger, dash: "dashed", marker: "hollow")
  for (i, (b, v)) in pts.enumerate() {
    let dy = if i == 5 { -12 } else if i == 4 { 12 } else { 9 }
    content((X(b), Y(v) + dy), txt(labels.at(i), size: 6.4pt, fill: if i == 5 { c.danger } else { c.ink }))
  }
  circle((X(6), Y(466.2)), radius: 5, fill: none, stroke: 1pt + c.orange)
  content((X(6) + 2, Y(466.2) - 17), txt([best: stop here], size: 6.6pt, fill: c.orange, weight: 700), anchor: "north-east")
})

// ============================================================================
// Figure 7: a draft tree from an autoregressive drafter vs from marginals
// ============================================================================

/// Two-level trees with top-2 at each level. Left: an autoregressive drafter
/// runs once per branch, so each parent gets its own children. Right: a
/// parallel drafter has one distribution per position, so every parent gets
/// the same two children, and half the paths are not phrases.
#let fig-tree() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  let panel(ox, title, kids, tone-of) = {
    content((ox - 4, 40), head(title), anchor: "west")
    let (r, d1, d2) = (ox + 16, ox + 92, ox + 190)
    tok((r, -30), $x_0$, tone: "anchor", w: 28)
    for (i, (p, cs)) in kids.enumerate() {
      let y = if i == 0 { 0 } else { -60 }
      arrow((r + 14, -30), (d1 - 24, y), color: c.orange, w: .8pt)
      tok((d1, y), p, w: 46)
      for (j, ch) in cs.enumerate() {
        let yy = y + (if j == 0 { 14 } else { -14 })
        arrow((d1 + 23, y), (d2 - 31, yy), color: c.orange, w: .8pt)
        tok((d2, yy), ch, tone: tone-of(p, ch), w: 60, h: 16)
      }
    }
  }
  panel(0, "autoregressive: one pass per branch",
    (("of", ("course", "the")), ("no", ("problem", "way"))), (p, ch) => "draft")
  let good = ("of course", "no problem")
  panel(282, "parallel: one distribution per position",
    (("of", ("course", "problem")), ("no", ("course", "problem"))),
    (p, ch) => if (p + " " + ch) in good { "ok" } else { "bad" })
  content((282 + 150, -92), txt([the same two children under every parent], size: 6.6pt, fill: c.danger))
})
