// Figures for content/posts/ml-systems/test-time-scaling.typ, drawn with cetz.
// Conventions: 1pt per unit, y grows upward, <= 540pt wide, all figure text in English.
// Colours: orange = prompt / rollout / budget, blue = reasoning steps / model,
// teal = verified / selected / gain, red = rejected / failure / over-opt,
// grey = pruned / baseline / muted.

#import "@tola-modules/nasapunk:0.0.0": cetz
#import "@tola-modules/nasapunk:0.0.0": arrow, brace, c, tag, txt

// ============================================================================
// Shared helpers
// ============================================================================

#let head = tag.with(fill: c.muted, size: 6.6pt, weight: 700, tracking: .4pt)

#let tones = (
  prompt: (c.orange1, .8pt + c.orange, c.ink),
  step: (c.blue1, .8pt + c.blue, c.ink),
  ok: (c.teal1, .8pt + c.teal, c.ink),
  bad: (white, 1.0pt + c.danger, c.danger),
  muted: (c.grey1, .6pt + c.grey2, c.muted),
  plain: (white, .8pt + c.ink, c.ink),
  ghost: (white, (paint: c.grey2, thickness: .7pt, dash: "dashed"), c.muted),
)

#let box-node(p, body, tone: "step", w: 44, h: 16, size: 6.8pt, weight: 600) = {
  let (bg, bd, ink) = tones.at(tone)
  let (x, y) = p
  cetz.draw.rect((x - w / 2, y - h / 2), (x + w / 2, y + h / 2), fill: bg, stroke: bd, radius: 2)
  cetz.draw.content(p, txt(body, size: size, fill: ink, weight: weight))
}

#let pill(a, b, title, sub: none, tone: "step", size: 7pt) = {
  let (bg, bd, ink) = tones.at(tone)
  cetz.draw.rect(a, b, fill: bg, stroke: bd, radius: 2.5)
  let (cx, cy) = ((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2)
  if sub == none {
    cetz.draw.content((cx, cy), txt(title, size: size, fill: ink, weight: 700))
  } else {
    cetz.draw.content((cx, cy + 4.8), txt(title, size: size, fill: ink, weight: 700))
    cetz.draw.content((cx, cy - 4.8), txt(sub, size: size - 1.3pt, fill: c.muted))
  }
}

// ============================================================================
// Figure 1: Four test-time scaling patterns (Direct, Parallel, Sequential, Tree)
// ============================================================================

#let fig-taxonomy() = cetz.canvas(length: 1pt, {
  import cetz.draw: *

  let panel(x0, y0, w, h, title, sub) = {
    rect((x0, y0), (x0 + w, y0 - h), fill: white, stroke: .6pt + c.grey2, radius: 3)
    content((x0 + 8, y0 - 11), txt(title, size: 7.4pt, fill: c.ink, weight: 700), anchor: "west")
    content((x0 + w - 8, y0 - 11), txt(sub, size: 6.2pt, fill: c.muted), anchor: "east")
  }

  // (a) Direct decode
  panel(0, 0, 250, 96, "(a) Direct Decode", "baseline: 1 trace")
  box-node((38, -54), "prompt q", tone: "prompt", w: 46, h: 18)
  box-node((120, -54), "generate", tone: "step", w: 58, h: 18)
  box-node((204, -54), "answer a", tone: "ok", w: 50, h: 18)
  arrow((61, -54), (90, -54), color: c.line)
  arrow((149, -54), (178, -54), color: c.line)
  content((125, -80), txt("fixed budget; compute = single output length", size: 6.2pt, fill: c.muted))

  // (b) Parallel scaling (width)
  panel(266, 0, 254, 96, "(b) Parallel Scaling (Width)", "N independent samples")
  box-node((300, -54), "prompt q", tone: "prompt", w: 46, h: 18)
  let py = (-32, -54, -76)
  let ptones = ("muted", "ok", "muted")
  let plabels = ("sample 1", "sample 2 ✓", "sample N")
  for i in range(3) {
    let y = py.at(i)
    arrow((323, -54), (347, y), color: c.line)
    box-node((380, y), plabels.at(i), tone: ptones.at(i), w: 62, h: 15, size: 6.4pt)
    arrow((411, y), (441, -54), color: if i == 1 { c.teal } else { c.line })
  }
  box-node((478, -54), "vote / score\nselect best", tone: "ok", w: 68, h: 28, size: 6.2pt)

  // (c) Sequential scaling (depth)
  panel(0, -110, 250, 108, "(c) Sequential Scaling (Depth)", "later steps read earlier")
  box-node((28, -158), "q", tone: "prompt", w: 22, h: 18)
  box-node((74, -158), "draft 1", tone: "step", w: 40, h: 18, size: 6.4pt)
  box-node((130, -158), "contradiction\nbacktrack", tone: "bad", w: 54, h: 24, size: 5.9pt)
  box-node((188, -158), "verify", tone: "step", w: 36, h: 18, size: 6.4pt)
  box-node((230, -158), "a", tone: "ok", w: 22, h: 18)
  arrow((39, -158), (53, -158), color: c.line)
  arrow((94, -158), (102, -158), color: c.line)
  arrow((157, -158), (169, -158), color: c.line)
  arrow((206, -158), (218, -158), color: c.line)
  line((130, -170), (130, -184), (74, -184), (74, -169), stroke: (paint: c.orange, thickness: .7pt, dash: "dashed"), mark: (end: ">", fill: c.orange, scale: .6))
  content((125, -200), txt("long CoT / revision: self-correction along one trace", size: 6.2pt, fill: c.muted))

  // (d) Tree search / Hybrid (width + depth)
  panel(266, -110, 254, 108, "(d) Tree Search / Hybrid", "width + depth")
  box-node((294, -162), "q", tone: "prompt", w: 22, h: 18)
  box-node((344, -144), "s1 (0.8)", tone: "step", w: 44, h: 15, size: 6.4pt)
  box-node((344, -180), "s2 (0.2)", tone: "ghost", w: 44, h: 15, size: 6.4pt)
  arrow((305, -162), (321, -144), color: c.blue)
  arrow((305, -162), (321, -180), color: c.grey2)
  box-node((410, -134), "s1a (0.9)", tone: "ok", w: 48, h: 15, size: 6.4pt)
  box-node((410, -156), "s1b (0.3)", tone: "ghost", w: 48, h: 15, size: 6.4pt)
  arrow((366, -144), (385, -134), color: c.teal)
  arrow((366, -144), (385, -156), color: c.grey2)
  box-node((478, -134), "final ✓", tone: "ok", w: 46, h: 16, size: 6.4pt)
  arrow((434, -134), (454, -134), color: c.teal)
  content((344, -196), txt("pruned", size: 6pt, fill: c.muted))
  content((444, -186), txt("PRM scores each step;\nfocus budget on top prefixes", size: 6pt, fill: c.muted))
})

// ============================================================================
// Figure 2: Coverage pass@k vs Verifier selection ceiling
// ============================================================================

#let fig-coverage-vs-select() = cetz.canvas(length: 1pt, {
  import cetz.draw: *

  // Left panel: Theoretical coverage 1 - (1 - p)^k on log10(k) axis (k = 1..1000)
  let lx0 = 36
  let ly0 = 28
  let lw = 212
  let lh = 136
  let X1(k) = lx0 + calc.log(k, base: 10) / 3.0 * lw
  let Y1(v) = ly0 + v * lh

  content((lx0 + lw / 2, ly0 + lh + 16), txt("(a) Theoretical coverage: pass@k = 1 − (1 − p)^k", size: 7.2pt, fill: c.ink, weight: 700))

  for v in (0.25, 0.5, 0.75, 1.0) {
    line((lx0, Y1(v)), (lx0 + lw, Y1(v)), stroke: (paint: c.grey2, thickness: .45pt, dash: "dotted"))
    content((lx0 - 5, Y1(v)), txt(str(int(v * 100)) + "%", size: 6.4pt, fill: c.muted), anchor: "east")
  }
  content((lx0 - 5, Y1(0)), txt("0%", size: 6.4pt, fill: c.muted), anchor: "east")
  for k in (1, 10, 100, 1000) {
    line((X1(k), ly0), (X1(k), ly0 - 3), stroke: .7pt + c.muted)
    content((X1(k), ly0 - 10), txt(str(k), size: 6.4pt, fill: c.muted))
  }
  line((lx0, ly0), (lx0 + lw + 4, ly0), stroke: .8pt + c.ink)
  line((lx0, ly0), (lx0, ly0 + lh + 4), stroke: .8pt + c.ink)
  content((lx0 + lw / 2, ly0 - 22), txt("independent samples k (log scale)", size: 6.6pt, fill: c.muted))

  let ks = range(0, 61).map(i => calc.pow(10, i / 20.0))
  let curves = (
    (0.5, c.teal, "p = 0.5", 4.5, 0.94),
    (0.1, c.blue, "p = 0.1", 16, 0.76),
    (0.01, c.orange, "p = 0.01", 140, 0.69),
    (0.001, c.danger, "p = 0.001", 300, 0.22),
  )
  for (p, col, lbl, lx, ly) in curves {
    let pts = ks.map(k => (X1(k), Y1(1.0 - calc.pow(1.0 - p, k))))
    line(..pts, stroke: 1.3pt + col)
    content((X1(lx), Y1(ly)), txt(lbl, size: 6.4pt, fill: col, weight: 700), anchor: "west")
  }

  // Right panel: Coverage vs Selection gap
  let rx0 = 298
  let ry0 = 28
  let rw = 212
  let rh = 136
  let X2(t) = rx0 + t * rw
  let Y2(v) = ry0 + v * rh

  content((rx0 + rw / 2, ry0 + rh + 16), txt("(b) Coverage vs. Selection (verifier bottleneck)", size: 7.2pt, fill: c.ink, weight: 700))

  for v in (0.25, 0.5, 0.75, 1.0) {
    line((rx0, Y2(v)), (rx0 + rw, Y2(v)), stroke: (paint: c.grey2, thickness: .45pt, dash: "dotted"))
    content((rx0 - 5, Y2(v)), txt(str(int(v * 100)) + "%", size: 6.4pt, fill: c.muted), anchor: "east")
  }
  content((rx0 - 5, Y2(0)), txt("0%", size: 6.4pt, fill: c.muted), anchor: "east")
  for (t, lbl) in ((0.0, "1"), (0.25, "10"), (0.5, "100"), (0.75, "1k"), (1.0, "10k")) {
    line((X2(t), ry0), (X2(t), ry0 - 3), stroke: .7pt + c.muted)
    content((X2(t), ry0 - 10), txt(lbl, size: 6.4pt, fill: c.muted))
  }
  line((rx0, ry0), (rx0 + rw + 4, ry0), stroke: .8pt + c.ink)
  line((rx0, ry0), (rx0, ry0 + rh + 4), stroke: .8pt + c.ink)
  content((rx0 + rw / 2, ry0 - 22), txt("candidates N (schematic + measured anchors)", size: 6.6pt, fill: c.muted))

  let cov-pts = ((0.0, 0.28), (0.15, 0.50), (0.30, 0.69), (0.50, 0.829), (0.75, 0.935), (1.0, 0.9844))
  line(..cov-pts.map(p => (X2(p.at(0)), Y2(p.at(1)))), stroke: 1.4pt + c.teal)
  circle((X2(0.50), Y2(0.829)), radius: 2.3, fill: c.teal, stroke: none)
  circle((X2(1.0), Y2(0.9844)), radius: 2.3, fill: c.teal, stroke: none)
  content((X2(0.38), Y2(0.96)), txt("coverage: 82.9% → 98.4%", size: 6.1pt, fill: c.teal, weight: 700), anchor: "center")

  let sel-pts = ((0.0, 0.28), (0.15, 0.35), (0.30, 0.388), (0.50, 0.405), (0.75, 0.411), (1.0, 0.4141))
  line(..sel-pts.map(p => (X2(p.at(0)), Y2(p.at(1)))), stroke: 1.4pt + c.blue)
  circle((X2(0.50), Y2(0.405)), radius: 2.3, fill: c.blue, stroke: none)
  circle((X2(1.0), Y2(0.4141)), radius: 2.3, fill: c.blue, stroke: none)
  content((X2(0.66), Y2(0.51)), txt("best selector: 40.5% → 41.4%", size: 6.0pt, fill: c.blue, weight: 700), anchor: "center")

  let hack-pts = ((0.0, 0.28), (0.15, 0.36), (0.35, 0.42), (0.65, 0.45), (0.82, 0.39), (1.0, 0.31))
  line(..hack-pts.map(p => (X2(p.at(0)), Y2(p.at(1)))), stroke: (paint: c.danger, thickness: 1.2pt, dash: "dashed"))
  content((X2(0.80), Y2(0.22)), txt("reward over-opt\n(wrong high-score wins)", size: 5.8pt, fill: c.danger), anchor: "center")

  line((X2(0.96), Y2(0.42)), (X2(0.96), Y2(0.97)), stroke: (paint: c.orange, thickness: .9pt, dash: "dotted"))
  content((X2(0.75), Y2(0.69)), txt("57 pp\nselection gap", size: 6.2pt, fill: c.orange, weight: 700), anchor: "center")
})

// ============================================================================
// Figure 3: LLM training pipeline (Pre-training -> SFT -> RLVR/GRPO -> Distill)
// ============================================================================

#let fig-training-pipeline() = cetz.canvas(length: 1pt, {
  import cetz.draw: *

  let row(y, stage, data-src, loss-txt, out-model, tone) = {
    pill((0, y + 16), (92, y - 16), stage, tone: tone, size: 6.8pt)
    arrow((93, y), (112, y), color: c.line)
    pill((114, y + 16), (254, y - 16), data-src, tone: "plain", size: 6.2pt)
    arrow((255, y), (274, y), color: c.line)
    pill((276, y + 16), (416, y - 16), loss-txt, tone: tone, size: 6.2pt)
    arrow((417, y), (436, y), color: c.line)
    pill((438, y + 16), (522, y - 16), out-model, tone: "ok", size: 6.5pt)
  }

  content((46, 84), head("STAGE"), anchor: "center")
  content((184, 84), head("DATA SOURCE"), anchor: "center")
  content((346, 84), head("UPDATE SIGNAL"), anchor: "center")
  content((480, 84), head("OUTPUT"), anchor: "center")

  row(56, "1. Pre-train", "Raw web / code corpus", "Cross-entropy on all tokens", "Base model", "muted")
  row(12, "2. SFT", "Curated (prompt, answer)", "Cross-entropy on answer only", "Instruct model", "step")
  row(-32, "3. RLVR", "On-policy rollouts", "Rule reward → policy gradient", "Reasoning LLM", "prompt")
  row(-90, "4. Distill", "Teacher rollouts (filtered)", "Standard SFT cross-entropy", "Small model", "ok")

  arrow((480, 40), (480, 29), color: c.line)
  arrow((480, -4), (480, -15), color: c.line)
  line((480, -48), (480, -64), (184, -64), (184, -73), stroke: (paint: c.teal, thickness: .9pt, dash: "dashed"), mark: (end: ">", fill: c.teal, scale: .6))
  content((332, -56), txt("teacher generates verified long-CoT traces", size: 6.0pt, fill: c.teal, weight: 600))
})

// ============================================================================
// Figure 4: PPO (4 models) vs GRPO (2 models + rule verifier)
// ============================================================================

#let fig-ppo-vs-grpo() = cetz.canvas(length: 1pt, {
  import cetz.draw: *

  // Left panel: PPO
  rect((0, 96), (252, -74), fill: white, stroke: .6pt + c.grey2, radius: 3)
  content((10, 84), txt("PPO: 4 models in memory", size: 7.4pt, fill: c.ink, weight: 700), anchor: "west")

  pill((12, 66), (116, 34), "Actor (π_θ)", sub: "trainable (w + grad + opt)", tone: "step", size: 6.5pt)
  pill((136, 66), (240, 34), "Reference (π_ref)", sub: "frozen (KL anchor)", tone: "muted", size: 6.5pt)
  pill((12, 16), (116, -16), "Critic (V_φ)", sub: "trainable value net", tone: "bad", size: 6.5pt)
  pill((136, 16), (240, -16), "Reward Model", sub: "frozen neural scorer", tone: "prompt", size: 6.5pt)

  pill((12, -32), (240, -64), "Advantage A_t = reward − V_φ", sub: "two full trainable LLMs; nearly 2× memory", tone: "muted", size: 6.3pt)
  arrow((64, -16), (64, -31), color: c.danger)
  arrow((188, -16), (188, -31), color: c.orange)

  // Right panel: GRPO (with RLVR)
  rect((268, 96), (522, -74), fill: white, stroke: .6pt + c.teal, radius: 3)
  content((278, 84), txt("GRPO + RLVR: 2 models + rule verifier", size: 7.4pt, fill: c.teal, weight: 700), anchor: "west")

  pill((280, 66), (384, 34), "Actor (π_θ)", sub: "only trainable LLM", tone: "step", size: 6.5pt)
  pill((404, 66), (510, 34), "Reference (π_ref)", sub: "frozen (KL anchor)", tone: "muted", size: 6.5pt)

  pill((280, 16), (384, -16), "No Critic", sub: "cuts ~50% train memory", tone: "ghost", size: 6.5pt)
  pill((404, 16), (510, -16), "Rule Verifier", sub: "math / unit tests (0 params)", tone: "ok", size: 6.5pt)

  pill((280, -32), (510, -64), "Advantage A_i = (r_i − mean) / std", sub: "group of G rollouts per prompt; batched inference", tone: "ok", size: 6.3pt)
  arrow((457, -16), (457, -31), color: c.teal)
})

// ============================================================================
// Figure 4b: Credit assignment intuition — PPO Critic vs GRPO group baseline
// ============================================================================

#let fig-critic-vs-group() = cetz.canvas(length: 1pt, {
  import cetz.draw: *

  // Left panel: PPO Critic per-step credit assignment
  rect((0, 112), (252, -78), fill: white, stroke: .6pt + c.grey2, radius: 3)
  content((10, 100), txt("PPO Critic: per-step credit (V_φ)", size: 7.4pt, fill: c.ink, weight: 700), anchor: "west")

  let px0 = 34
  let pw = 200
  let py0 = -8
  let ph = 84
  let X(i) = px0 + i * (pw / 5.0)
  let Y(v) = py0 + v * ph

  // Grid & axes
  for (v, lbl) in ((0.0, "0.0"), (0.5, "0.5"), (1.0, "1.0")) {
    let y = Y(v)
    line((px0, y), (px0 + pw, y), stroke: .4pt + c.grey2)
    content((px0 - 5, y), txt(lbl, size: 5.8pt, fill: c.muted), anchor: "east")
  }
  line((px0, py0), (px0 + pw + 4, py0), stroke: .8pt + c.ink)
  line((px0, py0), (px0, py0 + ph + 4), stroke: .8pt + c.ink)

  let vals = (0.50, 0.64, 0.78, 0.86, 0.16, 0.00)
  let xlabels = ("init", "s1", "s2", "s3", "s4", "s5")
  for i in range(6) {
    let x = X(i)
    line((x, py0), (x, py0 - 2.5), stroke: .6pt + c.ink)
    content((x, py0 - 9), txt(xlabels.at(i), size: 6.0pt, fill: if i == 4 { c.danger } else { c.ink }, weight: if i == 4 { 700 } else { 500 }))
  }
  content((X(4), py0 - 18), txt("slip", size: 5.6pt, fill: c.danger, weight: 700))
  content((X(5), py0 - 18), txt("r = 0", size: 5.6pt, fill: c.muted))

  // Curve segments
  for i in range(5) {
    let p1 = (X(i), Y(vals.at(i)))
    let p2 = (X(i + 1), Y(vals.at(i + 1)))
    let seg-col = if i < 3 { c.teal } else if i == 3 { c.danger } else { c.muted }
    let seg-w = if i == 3 { 1.6pt } else { 1.2pt }
    line(p1, p2, stroke: seg-w + seg-col)
  }
  for i in range(6) {
    let pt = (X(i), Y(vals.at(i)))
    let dot-col = if i <= 3 { c.teal } else if i == 4 { c.danger } else { c.muted }
    circle(pt, radius: 2.3, fill: dot-col, stroke: none)
  }

  content((X(1.5), Y(0.95)), txt("good prefix (+ΔV)", size: 6.0pt, fill: c.teal, weight: 700))
  content((X(3.75), Y(0.62)), txt("slip!\nΔV = −0.70", size: 6.0pt, fill: c.danger, weight: 700), anchor: "west")

  pill((10, -42), (242, -70), "Pinpoints the exact wrong turn", sub: "low variance, but needs a full trainable Critic LLM", tone: "muted", size: 6.3pt)

  // Right panel: GRPO sequence-level group credit
  rect((268, 112), (522, -78), fill: white, stroke: .6pt + c.teal, radius: 3)
  content((278, 100), txt("GRPO: sequence-level group credit", size: 7.4pt, fill: c.teal, weight: 700), anchor: "west")
  content((278, 84), txt("Same prompt, G = 4 rollouts (mean = 0.5, std = 0.5)", size: 5.9pt, fill: c.muted), anchor: "west")

  // Row 1: o1, o2 right
  content((278, 60), txt("o1, o2", size: 6.2pt, fill: c.teal, weight: 700), anchor: "west")
  for i in range(5) {
    let cx = 325 + i * 29
    box-node((cx, 60), "s" + str(i + 1), tone: "ok", w: 25, h: 16, size: 6.0pt, weight: 600)
  }
  box-node((486, 60), "A = +1", tone: "ok", w: 46, h: 16, size: 6.2pt, weight: 700)

  // Row 2: o3 wrong (same trace as left)
  content((278, 32), txt("o3", size: 6.2pt, fill: c.danger, weight: 700), anchor: "west")
  for i in range(5) {
    let cx = 325 + i * 29
    let lbl = if i == 3 { "s4*" } else { "s" + str(i + 1) }
    if i == 3 {
      rect((cx - 12.5, 32 - 8), (cx + 12.5, 32 + 8), fill: c.danger.transparentize(82%), stroke: 1.0pt + c.danger, radius: 2)
      content((cx, 32), txt(lbl, size: 6.0pt, fill: c.danger, weight: 700))
    } else {
      box-node((cx, 32), lbl, tone: "bad", w: 25, h: 16, size: 6.0pt, weight: 500)
    }
  }
  box-node((486, 32), "A = −1", tone: "bad", w: 46, h: 16, size: 6.2pt, weight: 700)

  // Row 3: o4 wrong
  content((278, 4), txt("o4", size: 6.2pt, fill: c.danger, weight: 700), anchor: "west")
  rect((312.5, 12), (453.5, -4), fill: white, stroke: .8pt + c.danger, radius: 2)
  content((383, 4), txt("wrong path (r = 0)", size: 6.0pt, fill: c.danger))
  box-node((486, 4), "A = −1", tone: "bad", w: 46, h: 16, size: 6.2pt, weight: 700)

  content((395, -22), txt("s1–s3 in o3 also get A = −1 (coarser per trace, averages out over batch)", size: 5.7pt, fill: c.muted))

  pill((278, -42), (512, -70), "No Critic LLM (~50% less train memory)", sub: "trades per-step precision for cheap batched rollouts", tone: "ok", size: 6.3pt)
})

// ============================================================================
// Figure 5: GRPO worked example (G = 4 rollouts, 2 right & 2 wrong)
// ============================================================================

#let fig-grpo-loop() = cetz.canvas(length: 1pt, {
  import cetz.draw: *

  let x-q = 34
  let x-roll = 148
  let x-ver = 266
  let x-adv = 368
  let x-upd = 472

  content((x-q, 66), head("1. PROMPT"), anchor: "center")
  content((x-roll, 66), head("2. ROLLOUT (DECODE)"), anchor: "center")
  content((x-ver, 66), head("3. VERIFY"), anchor: "center")
  content((x-adv, 66), head("4. GROUP NORM"), anchor: "center")
  content((x-upd, 66), head("5. UPDATE"), anchor: "center")

  pill((4, 14), (64, -14), "prompt q", sub: "same query", tone: "prompt", size: 6.8pt)

  let ys = (42, 14, -14, -42)
  let r-texts = ("o1: valid steps → right", "o2: alt path → right", "o3: slip mid-way → wrong", "o4: wrong setup → wrong")
  let r-vals = ("r1 = 1", "r2 = 1", "r3 = 0", "r4 = 0")
  let a-vals = ("A1 = +1", "A2 = +1", "A3 = −1", "A4 = −1")

  for i in range(4) {
    let y = ys.at(i)
    let is-ok = i < 2
    let t = if is-ok { "ok" } else { "bad" }
    let col = if is-ok { c.teal } else { c.danger }
    arrow((65, 0), (88, y), color: c.line)
    box-node((x-roll, y), r-texts.at(i), tone: if is-ok { "step" } else { "muted" }, w: 118, h: 18, size: 6.2pt, weight: 500)
    arrow((208, y), (235, y), color: c.line)
    box-node((x-ver, y), r-vals.at(i), tone: t, w: 58, h: 18, size: 6.6pt)
    arrow((296, y), (332, y), color: col)
    box-node((x-adv, y), a-vals.at(i), tone: t, w: 68, h: 18, size: 6.6pt)
    arrow((403, y), (424, if is-ok { 26 } else { -26 }), color: col)
  }

  content((x-adv, -64), txt("mean = 0.5, std = 0.5\nno critic network needed", size: 6.0pt, fill: c.muted))

  pill((426, 48), (520, 6), "Push prob ↑", sub: "reinforce o1, o2", tone: "ok", size: 6.8pt)
  pill((426, -6), (520, -48), "Push prob ↓", sub: "suppress o3, o4", tone: "bad", size: 6.8pt)

  content((473, -64), txt("bounded by clip (ε)\nand KL to π_ref (β)", size: 6.0pt, fill: c.muted))
})

// ============================================================================
// Figure 6: Systems view — 1 sequential chain (NL) vs N parallel chains (L)
// ============================================================================

#let fig-sys-comparison() = cetz.canvas(length: 1pt, {
  import cetz.draw: *

  content((0, 128), head("A. DECODE DEPENDENCY DEPTH & WEIGHT REUSE (SAME N·L OUTPUT TOKENS, N = 4)"), anchor: "west")

  content((0, 104), txt("1 long chain (N·L)", size: 6.8pt, fill: c.ink, weight: 700), anchor: "west")
  rect((82, 112), (114, 96), fill: c.orange1, stroke: .8pt + c.orange, radius: 1.5)
  content((98, 104), txt("Prefill", size: 6.0pt, fill: c.ink, weight: 600))
  for i in range(8) {
    let x0 = 116 + i * 36
    rect((x0, 112), (x0 + 34, 96), fill: c.blue1, stroke: .7pt + c.blue, radius: 1.5)
    content((x0 + 17, 104), txt("step " + str(i + 1), size: 5.6pt, fill: c.ink))
  }
  content((410, 104), txt("N·L serial steps (B = 1, mem-bound)", size: 6.2pt, fill: c.danger, weight: 600), anchor: "west")

  content((0, 64), txt("N parallel (each L)", size: 6.8pt, fill: c.ink, weight: 700), anchor: "west")
  rect((82, 72), (114, 56), fill: c.orange1, stroke: .8pt + c.orange, radius: 1.5)
  content((98, 64), txt("Prefill", size: 6.0pt, fill: c.ink, weight: 600))
  for b in range(4) {
    let y = 78 - b * 10
    rect((116, y + 4), (150, y - 4), fill: c.teal1, stroke: .6pt + c.teal, radius: 1)
    rect((152, y + 4), (186, y - 4), fill: c.teal1, stroke: .6pt + c.teal, radius: 1)
  }
  content((194, 64), txt("L serial steps (batch B = N reuses weights)", size: 6.2pt, fill: c.teal, weight: 600), anchor: "west")

  line((0, 34), (526, 34), stroke: .5pt + c.grey2)

  // Bottom Left: Suffix attention area
  content((0, 20), head("B. SUFFIX SELF-ATTENTION FLOPS"), anchor: "west")

  let tx = 16
  let ty = -86
  let ts = 76
  line((tx, ty + ts), (tx, ty), (tx + ts, ty), close: true, fill: c.danger.transparentize(82%), stroke: .9pt + c.danger)
  let sub = ts / 4.0
  for i in range(4) {
    let sx = tx + i * sub
    let sy = ty + ts - (i + 1) * sub
    line((sx, sy + sub), (sx, sy), (sx + sub, sy), close: true, fill: c.teal1, stroke: .8pt + c.teal)
  }
  content((tx + ts / 2, ty - 12), txt("long chain attends to full history", size: 6.0pt, fill: c.ink))
  content((tx + 24, ty + 16), txt("extra\nregion", size: 5.8pt, fill: c.danger, weight: 700))

  content((110, -20), txt("Teal: N isolated suffix triangles\n         ∝ N · L² / 2", size: 6.2pt, fill: c.teal, weight: 600), anchor: "west")
  content((110, -50), txt("Red: extra cross-history FLOPs\n         2 H q d · N(N − 1) L²", size: 6.2pt, fill: c.danger, weight: 600), anchor: "west")
  content((110, -76), txt("Linear layers & prompt attn are equal", size: 6.0pt, fill: c.muted), anchor: "west")

  // Bottom Right: KV Cache bar chart
  let kx = 282
  content((kx, 20), head("C. KV CACHE (P=4096, N=8, L=1024)"), anchor: "west")

  let bar(y, label, val-gb, max-gb, col, val-lbl) = {
    let bw = val-gb / max-gb * 132
    content((kx, y), txt(label, size: 6.2pt, fill: c.ink), anchor: "west")
    rect((kx + 94, y + 6), (kx + 94 + bw, y - 6), fill: col.transparentize(72%), stroke: .8pt + col, radius: 1.5)
    content((kx + 98 + bw, y), txt(val-lbl, size: 6.2pt, fill: col, weight: 700), anchor: "west")
  }
  bar(-6, "1 short chain (L)", 0.64, 5.0, c.muted, "0.64 GiB")
  bar(-28, "8 parallel (shared P)", 1.5, 5.0, c.teal, "1.50 GiB")
  bar(-50, "1 long chain (8L)", 1.5, 5.0, c.blue, "1.50 GiB")
  bar(-72, "8 parallel (no share)", 5.0, 5.0, c.danger, "5.00 GiB")
  content((kx, -92), txt("H=32, g=8, d=128, BF16 (k = 128 KiB/token)", size: 5.9pt, fill: c.muted), anchor: "west")
})

// ============================================================================
// Figure 7: Compute-optimal trade-offs (Amortized cost vs Q & Wu et al. MATH500)
// ============================================================================

#let fig-compute-optimal() = cetz.canvas(length: 1pt, {
  import cetz.draw: *

  let lx0 = 36
  let ly0 = 28
  let lw = 212
  let lh = 132
  let X1(u) = lx0 + u * lw
  let Y1(v) = ly0 + v * lh

  content((lx0 + lw / 2, ly0 + lh + 16), txt("(a) Amortized cost T/Q + c vs. query volume Q", size: 7.2pt, fill: c.ink, weight: 700))

  for v in (0.25, 0.5, 0.75, 1.0) {
    line((lx0, Y1(v)), (lx0 + lw, Y1(v)), stroke: (paint: c.grey2, thickness: .45pt, dash: "dotted"))
  }
  line((lx0, ly0), (lx0 + lw + 4, ly0), stroke: .8pt + c.ink)
  line((lx0, ly0), (lx0, ly0 + lh + 4), stroke: .8pt + c.ink)
  content((lx0 - 6, ly0 + lh / 2), txt("cost /\nquery", size: 6.2pt, fill: c.muted), anchor: "east")
  content((lx0 + lw / 2, ly0 - 20), txt("lifetime query volume Q (low → high)", size: 6.6pt, fill: c.muted))

  let us = range(0, 51).map(i => i / 50.0)
  let small-cost(u) = 0.34 + 0.18 * calc.exp(-4.2 * u)
  let large-cost(u) = 0.14 + 0.80 * calc.exp(-2.8 * u)

  line(..us.map(u => (X1(u), Y1(small-cost(u)))), stroke: 1.4pt + c.teal)
  line(..us.map(u => (X1(u), Y1(large-cost(u)))), stroke: 1.4pt + c.blue)

  let u-star = 0.485
  let y-star = small-cost(u-star)
  line((X1(u-star), ly0), (X1(u-star), Y1(y-star)), stroke: (paint: c.orange, thickness: .8pt, dash: "dashed"))
  circle((X1(u-star), Y1(y-star)), radius: 2.6, fill: c.orange, stroke: none)
  content((X1(u-star), ly0 - 9), txt("Q*", size: 7pt, fill: c.orange, weight: 700))

  content((X1(0.16), Y1(0.84)), txt("Large model direct\n(high T_b, low c_b)", size: 6.0pt, fill: c.blue, weight: 600), anchor: "west")
  content((X1(0.54), Y1(0.50)), txt("Small model + TTS\n(low T_s, high c_s)", size: 6.0pt, fill: c.teal, weight: 600), anchor: "west")
  content((X1(0.24), Y1(0.11)), txt("Small + TTS wins", size: 6.1pt, fill: c.teal, weight: 700))
  content((X1(0.75), Y1(0.07)), txt("Large wins", size: 6.1pt, fill: c.blue, weight: 700))

  // Right panel: Wu et al. (2024) Table 1 on MATH500
  let rx0 = 298
  let ry0 = 28
  let rw = 212
  let rh = 132
  let X2(f) = rx0 + (calc.log(f, base: 10) - 14.0) / 1.2 * rw
  let Y2(a) = ry0 + (a - 44.0) / 6.0 * rh

  content((rx0 + rw / 2, ry0 + rh + 16), txt("(b) MATH500: FLOPs vs. Accuracy (Wu et al.)", size: 7.2pt, fill: c.ink, weight: 700))

  for a in (45, 46, 47, 48, 49, 50) {
    line((rx0, Y2(a)), (rx0 + rw, Y2(a)), stroke: (paint: c.grey2, thickness: .45pt, dash: "dotted"))
    content((rx0 - 5, Y2(a)), txt(str(a) + "%", size: 6.4pt, fill: c.muted), anchor: "east")
  }
  content((rx0 - 5, Y2(44)), txt("44%", size: 6.4pt, fill: c.muted), anchor: "east")
  for (f, lbl) in ((1e14, "10¹⁴"), (3e14, "3×10¹⁴"), (1e15, "10¹⁵")) {
    line((X2(f), ry0), (X2(f), ry0 - 3), stroke: .7pt + c.muted)
    content((X2(f), ry0 - 10), txt(lbl, size: 6.4pt, fill: c.muted))
  }
  line((rx0, ry0), (rx0 + rw + 4, ry0), stroke: .8pt + c.ink)
  line((rx0, ry0), (rx0, ry0 + rh + 4), stroke: .8pt + c.ink)
  content((rx0 + rw / 2, ry0 - 20), txt("inference FLOPs per problem (log scale)", size: 6.6pt, fill: c.muted))

  let p7r = (X2(1.48e14), Y2(46.8))
  let p7i = (X2(1.00e15), Y2(45.5))
  let p34r = (X2(7.08e14), Y2(49.2))
  let p34i = (X2(1.21e15), Y2(46.7))

  line(p7r, p34r, stroke: (paint: c.teal, thickness: 1.1pt, dash: "dashed"))

  circle(p7r, radius: 3.2, fill: c.teal, stroke: white)
  content((p7r.at(0) + 5, p7r.at(1) - 13), txt("7B + REBASE (32)\n46.8%", size: 6.0pt, fill: c.teal, weight: 700), anchor: "west")

  circle(p34r, radius: 3.2, fill: c.teal, stroke: white)
  content((p34r.at(0) - 5, p34r.at(1) + 2), txt("34B + REBASE (32)\n49.2%", size: 6.0pt, fill: c.teal, weight: 700), anchor: "east")

  circle(p7i, radius: 3.0, fill: c.muted, stroke: white)
  content((p7i.at(0) - 5, p7i.at(1) - 10), txt("7B Indep. (256)\n45.5%", size: 5.9pt, fill: c.muted, weight: 600), anchor: "east")

  circle(p34i, radius: 3.0, fill: c.blue, stroke: white)
  content((p34i.at(0) - 5, p34i.at(1) - 9), txt("34B Indep. (64)\n46.7%", size: 5.9pt, fill: c.blue, weight: 600), anchor: "east")
})
