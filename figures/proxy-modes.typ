// Figures for content/posts/tools/proxy-modes.typ, drawn with cetz.
// Conventions: 1pt per unit, y grows upward, <= 540pt wide.
// Colours: orange marks where traffic is captured (the hot path), blue the
// proxy core, teal what works or the core's own traffic, red what fails,
// grey plain kernel or host parts.

#import "@tola-modules/nasapunk:0.0.0": cetz
#import "@tola-modules/nasapunk:0.0.0": arrow, c, pill, tag, txt

// ============================================================================
// Shared helpers
// ============================================================================

#let txt = txt.with(size: 8.5pt)
#let head = tag.with(fill: c.ink, size: 7.5pt, weight: 700, tracking: .6pt)

#let tones = (
  plain: (white, .8pt + c.ink, c.muted),
  ok: (c.teal1, .8pt + c.teal, c.ink),
  px: (c.blue1, .8pt + c.blue, c.ink),
  phys: (c.grey1, .8pt + c.grey2, c.ink),
  hot: (c.orange1, 1.1pt + c.orange, c.ink),
  bad: (white, 1.1pt + c.danger, c.danger),
  ghost: (white, (paint: c.grey2, thickness: .8pt, dash: "dashed"), c.muted),
)

#let node(a, b, title, sub: none, tone: "plain", name: none, size: 7.4pt, sub-size: 6.3pt) = {
  let (bg, bd, ink) = tones.at(tone)
  cetz.draw.rect(a, b, fill: bg, stroke: bd, radius: 2, name: name)
  let (cx, cy) = ((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2)
  let title-ink = if tone == "bad" { c.danger } else if tone == "ghost" { c.muted } else { c.ink }
  if sub == none {
    cetz.draw.content((cx, cy), txt(title, size: size, fill: title-ink, weight: 700))
  } else {
    cetz.draw.content((cx, cy + 4.8), txt(title, size: size, fill: title-ink, weight: 700))
    cetz.draw.content((cx, cy - 5.2), txt(sub, size: sub-size, fill: ink))
  }
}

/// A light panel standing for a place, name in its top-left corner.
#let zone(a, b, name) = {
  import cetz.draw: *
  rect(a, b, fill: c.panel, stroke: none, radius: 3)
  let (x, y) = (calc.min(a.at(0), b.at(0)), calc.max(a.at(1), b.at(1)))
  content((x + 7, y - 8), head(name, fill: c.muted, size: 6.8pt), anchor: "west")
}

/// A small filled badge whose right edge sits at x - 3, centred on y.
#let badge(p, body, fill: c.orange, ink: white) = {
  let (x, y) = p
  cetz.draw.content((x - 3, y), anchor: "east", box(
    fill: fill, radius: 2pt, inset: (x: 3pt, y: 2pt),
    text(size: 5.6pt, weight: 800, tracking: .5pt, fill: ink, body),
  ))
}

#let ok-mark = text(fill: c.teal, weight: 700)[✓]
#let no-mark = text(fill: c.danger, weight: 700)[✗]

/// A sequence chart: `X` maps column keys to x, `heads` maps keys to
/// (title, sub, tone), `zones` are (key-from, key-to, name). A step is a
/// message (a, b, l, col, dash), a note on a lifeline (at, note, tone) or a
/// relay line (span: (a, b), label, col). Rows are numbered in the gutter.
#let seq(X, heads, steps, zones: (), pitch: 21, hw: 50) = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  let bot = -24 - steps.len() * pitch
  for (a, b, name) in zones { zone((X.at(a) - hw - 6, 38), (X.at(b) + hw + 6, bot - 4), name) }
  for (k, (title, sub, tone)) in heads {
    let x = X.at(k)
    line((x, -14), (x, bot), stroke: (paint: c.grey2, thickness: .7pt, dash: "dashed"))
    node((x - hw, 14), (x + hw, -14), title, sub: sub, tone: tone, size: 7.2pt)
  }
  for (i, st) in steps.enumerate() {
    let y = -32 - i * pitch
    circle((8, y), radius: 5.5, fill: c.ink, stroke: none)
    content((8, y), text(size: 5.8pt, weight: 700, fill: white, str(i + 1)))
    if "span" in st {
      let (a, z) = st.span
      line((X.at(a) + 1, y), (X.at(z) - 1, y), stroke: (paint: st.col, thickness: 1.4pt),
        mark: (start: "stealth", end: "stealth", fill: st.col, scale: .5))
      content(((X.at(a) + X.at(z)) / 2, y + 2), box(fill: white, inset: (x: 3pt, y: 1pt),
        txt(st.label, size: 6.4pt, fill: st.col, weight: 700)), anchor: "south")
    } else if "note" in st {
      let tone = st.at("tone", default: "plain")
      let (bg, bd, ink) = tones.at(tone)
      content((X.at(st.at), y), box(fill: bg, stroke: bd, radius: 2pt, inset: (x: 4pt, y: 2.6pt),
        text(size: 6.3pt, weight: 600, fill: if tone == "bad" { c.danger } else { c.ink }, st.note)))
    } else {
      let (xa, xb) = (X.at(st.a), X.at(st.b))
      let col = st.at("col", default: c.ink)
      let dash = st.at("dash", default: false)
      let tip = if xb > xa { xb - 1 } else { xb + 1 }
      arrow((xa, y), (tip, y), color: col, w: if dash { .8pt } else { 1.1pt }, dash: if dash { "dashed" } else { none })
      content(((xa + xb) / 2, y + 2), txt(st.l, size: 6.2pt, fill: col, weight: 600), anchor: "south")
    }
  }
})

// ============================================================================
// Figure 1: where each mode takes the traffic
// ============================================================================

/// Four modes as columns, the layers a connection passes as rows. The orange
/// box is where the traffic reaches the core; the last two rows say how the
/// core learns the original destination and whether UDP gets through.
#let fig-overview() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  let cols = ((84, 188), (198, 302), (312, 416), (426, 530))
  let names = ("system proxy", "redirect", "tproxy", "tun")
  let rows = ("app", "socket", "netfilter", "routing", "netif", "dst from", "udp")
  let pitch = 34
  rect((0, pitch / 2 + 20), (1, pitch / 2 + 19), stroke: none)

  for (r, name) in rows.enumerate() {
    let y = -r * pitch
    if calc.rem(r, 2) == 0 { rect((0, y + pitch / 2), (540, y - pitch / 2), fill: c.panel, stroke: none) }
    content((6, y), head(name, fill: c.muted, size: 6.6pt), anchor: "west")
  }
  for (i, (a, b)) in cols.enumerate() {
    content(((a + b) / 2, pitch / 2 + 9), head(names.at(i), size: 7pt))
  }

  // Per column: five boxes (title, sub, tone), then the "dst from" box,
  // then the UDP verdict (ok?, text).
  let data = (
    (
      ("app", "reads proxy settings", "plain"),
      ("connect 127.0.0.1:1082", "app picks the proxy", "hot"),
      ("not involved", none, "ghost"),
      ("→ lo", none, "ghost"),
      ("lo", none, "phys"),
      ("CONNECT / SOCKS5", "the app tells it", "ok"),
      (none, "only SOCKS5 UDP ASSOCIATE"),
    ),
    (
      ("app", "unaware of the proxy", "plain"),
      ("connect(dst)", none, "plain"),
      ("nat REDIRECT", "dst := 127.0.0.1:12345", "hot"),
      ("→ lo", none, "ghost"),
      ("lo", none, "phys"),
      ("SO_ORIGINAL_DST", "asks conntrack", "ok"),
      (false, "TCP only"),
    ),
    (
      ("app", "unaware of the proxy", "plain"),
      ("connect(dst)", none, "plain"),
      ("mangle TPROXY", "header unchanged", "hot"),
      ("fwmark 1 → table 100", "local route to lo", "plain"),
      ("lo", none, "phys"),
      ("socket's local addr", "IP_RECVORIGDSTADDR", "ok"),
      (true, "TCP + UDP"),
    ),
    (
      ("app", "unaware of the proxy", "plain"),
      ("connect(dst)", none, "plain"),
      ("not involved", none, "ghost"),
      ("default → tun0", "longest prefix match", "hot"),
      ("tun0 / utun", "fd read by the core", "phys"),
      ("IP header", "the raw packet", "ok"),
      (true, "TCP + UDP"),
    ),
  )

  for (i, (a, b)) in cols.enumerate() {
    let cx = (a + b) / 2
    let col = data.at(i)
    for r in range(6) {
      let y = -r * pitch
      let (title, sub, tone) = col.at(r)
      node((a, y + 12), (b, y - 12), title, sub: sub, tone: tone, size: 6.8pt, sub-size: 5.9pt)
      if tone == "hot" { badge((b, y + 12), "CAPTURE") }
      if r < 4 { arrow((cx, y - 12), (cx, y - pitch + 13), color: c.line, w: .7pt) }
    }
    let (ok, verdict) = col.at(6)
    let y = -6 * pitch
    let (mark, ink) = if ok == true { (ok-mark, c.teal) } else if ok == false { (no-mark, c.danger) } else { (text(fill: c.orange, weight: 700)[~], c.orange) }
    content((cx, y), txt([#mark #verdict], size: 6.8pt, fill: ink, weight: 700))
  }
})

// ============================================================================
// Figure 2: SOCKS5 CONNECT and UDP ASSOCIATE
// ============================================================================

#let fig-socks() = seq(
  (app: 78, px: 206, ex: 340, tg: 476),
  (app: ("app", "SOCKS5 client", "plain"), px: ("local proxy", "SOCKS5 :1082", "px"),
   ex: ("proxy server", "outbound", "px"), tg: ("targets", "github.com, 8.8.8.8", "plain")),
  (
    (a: "app", b: "px", l: "TCP: CMD=CONNECT github.com:443", col: c.teal),
    (a: "px", b: "app", l: "REP=0 succeeded", dash: true),
    (span: ("app", "tg"), label: "TCP bytes relayed, one stream", col: c.teal),
    (a: "app", b: "px", l: "TCP: CMD=UDP ASSOCIATE", col: c.orange),
    (a: "px", b: "app", l: "BND=127.0.0.1:41000", dash: true),
    (a: "app", b: "px", l: "UDP → :41000 [8.8.8.8:53|data]", col: c.orange),
    (a: "px", b: "ex", l: "datagram, in the tunnel", col: c.orange),
    (a: "ex", b: "tg", l: "UDP to 8.8.8.8:53", col: c.orange),
    (at: "px", note: "relay lives while the TCP control link stays open", tone: "px"),
  ),
  zones: (("app", "px", "this machine"),),
)

// ============================================================================
// Figure 3: netfilter hooks and where REDIRECT and TPROXY attach
// ============================================================================

/// Linux packet path. Local traffic enters at OUTPUT, forwarded traffic (LAN
/// clients, containers) at PREROUTING. TPROXY works only in PREROUTING, so
/// local packets are marked and looped through lo to get there.
#let fig-netfilter() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  let (yt, ym, yb) = (0, -62, -124)
  let box(xa, xb, y, title, sub: none, tone: "phys", name: none) = node((xa, y + 14), (xb, y - 14), title, sub: sub, tone: tone, name: name, size: 7pt)
  rect((0, yt + 44), (1, yt + 43), stroke: none)

  box(0, 84, yt, "local app", sub: "curl, ssh", tone: "plain", name: "app")
  box(112, 204, yt, "OUTPUT", name: "out")
  box(232, 322, yt, "reroute check", sub: "mark changed?", tone: "ghost", name: "rr")
  box(350, 440, yt, "POSTROUTING", name: "post")
  box(466, 540, yt, "eth0", sub: "to the router", tone: "plain", name: "eth")

  box(0, 84, yb, "LAN host", sub: "or docker0", tone: "plain", name: "lan")
  box(112, 204, yb, "PREROUTING", name: "pre")
  box(232, 322, yb, "routing", sub: "local or forward?", tone: "ghost", name: "rd")
  box(350, 440, yb, "FORWARD", name: "fwd")

  let yi = -186
  box(232, 322, ym, "lo", sub: "table 100: local 0/0", tone: "hot", name: "lo")
  box(232, 322, yi, "INPUT", name: "inp")
  box(350, 440, yi, "core :12345", sub: "IP_TRANSPARENT", tone: "px", name: "core")

  let a(p, q, col: c.line, w: .9pt, dash: none) = arrow(p, q, color: col, w: w, dash: dash)
  a("app.east", "out.west")
  a("out.east", "rr.west")
  a("rr.east", "post.west")
  a("post.east", "eth.west")
  a("lan.east", "pre.west")
  a("pre.east", "rd.west")
  a("rd.east", "fwd.west")
  a("rd.south", "inp.north")
  a("inp.east", "core.west", col: c.blue, w: 1.1pt)
  // forwarded packets leave through POSTROUTING too
  a("fwd.north", "post.south")
  // the loop that brings local packets to PREROUTING
  a("rr.south", "lo.north", col: c.orange, w: 1.3pt)
  content((281, (yt + ym) / 2 + 1), txt("fwmark 1", size: 6.2pt, fill: c.orange, weight: 700), anchor: "west")
  a((232, ym - 8), (205, yb + 15), col: c.orange, w: 1.3pt)
  content((214, (ym + yb) / 2 + 4), txt("back in", size: 6.2pt, fill: c.orange, weight: 700), anchor: "east")

  // where each rule may live
  let rule(p, body, col, anchor: "south") = content(p, txt(body, size: 6.2pt, fill: col, weight: 700), anchor: anchor)
  rule((158, yt + 26), "nat: REDIRECT", c.blue)
  rule((158, yt + 17), "mangle: MARK 1", c.orange)
  rule((158, yb - 18), "nat: REDIRECT", c.blue, anchor: "north")
  rule((158, yb - 27), "mangle: TPROXY", c.teal, anchor: "north")
  content((448, yi), txt("own sockets: SO_MARK 255,\nskipped by every rule", size: 5.8pt, fill: c.blue), anchor: "west")

  // legend: what the box styles mean
  let leg(y, tone, label) = {
    node((0, y + 6), (22, y - 6), "", tone: tone)
    content((30, y), txt(label, size: 6.2pt, fill: c.ink), anchor: "west")
  }
  leg(yi + 18, "phys", "netfilter hook (chain): rules run here")
  leg(yi, "ghost", "routing decision: no rules")
  leg(yi - 18, "plain", "process, host or interface")
})

// ============================================================================
// The six REDIRECT commands, placed on the packet path
// ============================================================================

/// Same two rows as the netfilter figure. The PROXY chain sits between them
/// like a subroutine: 1 creates it, 2-4 fill it top to bottom, 5 and 6 make
/// OUTPUT and PREROUTING jump into it. A packet leaves the chain at the first
/// rule that matches, either back to its caller (RETURN) or to the core.
#let fig-redirect-rules() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  let (yt, yb) = (0, -196)
  let box(xa, xb, y, title, sub: none, tone: "phys", name: none) = node((xa, y + 14), (xb, y - 14), title, sub: sub, tone: tone, name: name, size: 7pt)
  let num(p, n) = {
    circle(p, radius: 6, fill: c.ink, stroke: none)
    content(p, text(size: 6.2pt, weight: 700, fill: white, str(n)))
  }
  let a(p, q, col: c.line, w: .9pt, dash: none) = arrow(p, q, color: col, w: w, dash: dash)
  rect((0, yt + 22), (1, yt + 21), stroke: none)

  // the usual path, as in the netfilter figure
  box(0, 80, yt, "local app", sub: "curl, ssh", tone: "plain")
  box(104, 190, yt, "OUTPUT", name: "out")
  box(232, 420, yt, "routing, POSTROUTING", sub: "a packet that came back goes on as before", tone: "ghost")
  box(450, 540, yt, "eth0", sub: "to the router", tone: "plain")
  box(0, 80, yb, "LAN host", sub: "or docker0", tone: "plain")
  box(104, 190, yb, "PREROUTING", name: "pre")
  box(232, 420, yb, "routing", sub: "local or forward?", tone: "ghost")
  box(450, 540, yb, "FORWARD", sub: "or INPUT", tone: "phys")
  a((80, yt), (103, yt))
  a((190, yt), (231, yt))
  a((420, yt), (449, yt))
  a((80, yb), (103, yb))
  a((190, yb), (231, yb))
  a((420, yb), (449, yb))

  // 1: the chain itself, an empty box until 2-4 fill it
  let (zt, zb) = (-40, -158)
  rect((220, zt), (432, zb), fill: c.panel, stroke: (paint: c.grey2, thickness: .8pt), radius: 3)
  num((234, zt - 12), 1)
  content((246, zt - 12), head("chain PROXY in the nat table", size: 6.8pt), anchor: "west")

  // 2-4: rules, matched top to bottom
  let rules = (
    (2, "-m mark --mark 255", "RETURN", c.teal),
    (3, "-d 192.168.0.0/16", "RETURN", c.teal),
    (4, "-p tcp", "REDIRECT :12345", c.orange),
  )
  let ry(i) = zt - 36 - i * 28
  for (i, (n, m, t, col)) in rules.enumerate() {
    let y = ry(i)
    rect((230, y + 10), (422, y - 10), fill: white, stroke: .7pt + c.grey2, radius: 2)
    num((240, y), n)
    content((252, y), txt(m, size: 6.6pt, fill: c.ink), anchor: "west")
    content((414, y), txt("→ " + t, size: 6.6pt, fill: col, weight: 700), anchor: "east")
  }
  // order matters: the first match ends the walk
  a((226, ry(0) + 6), (226, ry(2) - 6), col: c.muted, w: .7pt)
  content((326, zb + 9), txt("no rule matches (UDP): fall off the end, back to the caller", size: 5.8pt, fill: c.muted))

  // where a packet goes when it leaves the chain
  box(450, 540, (ry(0) + ry(1)) / 2, "RETURN", sub: "back to the caller", tone: "ok")
  box(450, 540, ry(2), "core :12345", sub: "dst := 127.0.0.1", tone: "px")
  a((422, ry(0)), (449, (ry(0) + ry(1)) / 2 + 6), col: c.teal)
  a((422, ry(1)), (449, (ry(0) + ry(1)) / 2 - 6), col: c.teal)
  a((422, ry(2)), (449, ry(2)), col: c.orange, w: 1.2pt)

  // 5 and 6: the jumps that switch it on
  a((147, yt - 14), (219, zt - 22), col: c.orange, w: 1.2pt)
  num((183, (yt - 14 + zt - 22) / 2), 5)
  content((174, (yt - 14 + zt - 22) / 2), txt("-A OUTPUT -j PROXY", size: 6.2pt, fill: c.orange, weight: 700), anchor: "east")
  a((147, yb + 14), (219, zb + 22), col: c.orange, w: 1.2pt)
  num((183, (yb + 14 + zb + 22) / 2), 6)
  content((174, (yb + 14 + zb + 22) / 2), txt("-A PREROUTING -j PROXY", size: 6.2pt, fill: c.orange, weight: 700), anchor: "east")
})

// ============================================================================
// The thirteen TPROXY commands, placed on the packet path
// ============================================================================

/// Numbers follow the command order in the post. 1-2 are policy routing,
/// 3-7 the XRAY chain hung under PREROUTING, 8-13 the XRAY_SELF chain hung
/// under OUTPUT. Local packets get mark 1, are rerouted to lo by 1-2 and come
/// back through PREROUTING, where 5-6 hand them to the core.
#let fig-tproxy-rules() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  let (yt, yb) = (0, -236)
  let box(xa, xb, y, title, sub: none, tone: "phys", name: none) = node((xa, y + 14), (xb, y - 14), title, sub: sub, tone: tone, name: name, size: 7pt)
  let num(p, n) = {
    circle(p, radius: 6, fill: c.ink, stroke: none)
    content(p, text(size: if n > 9 { 5.4pt } else { 6.2pt }, weight: 700, fill: white, str(n)))
  }
  let a(p, q, col: c.line, w: .9pt, dash: none) = arrow(p, q, color: col, w: w, dash: dash)
  let chain(x0, x1, top, n, title, rules, part: none, part-col: c.orange) = {
    let bot = top - 30 - rules.len() * 24
    rect((x0, top), (x1, bot), fill: c.panel, stroke: (paint: c.grey2, thickness: .8pt), radius: 3)
    num((x0 + 13, top - 12), n)
    content((x0 + 25, top - 12), head(title, size: 6.6pt), anchor: "west")
    if part != none {
      badge((x1 - 5, top - 12), part, fill: part-col)
    }
    for (i, (k, m, t, col)) in rules.enumerate() {
      let y = top - 34 - i * 24
      rect((x0 + 8, y + 9), (x1 - 8, y - 9), fill: white, stroke: .7pt + c.grey2, radius: 2)
      num((x0 + 18, y), k)
      content((x0 + 29, y), txt(m, size: 6.3pt, fill: c.ink), anchor: "west")
      content((x1 - 14, y), txt("→ " + t, size: 6.3pt, fill: col, weight: 700), anchor: "east")
    }
  }
  rect((0, yt + 22), (1, yt + 21), stroke: none)

  // top row: local traffic
  box(0, 76, yt, "local app", sub: "curl, ssh", tone: "plain")
  box(96, 180, yt, "OUTPUT")
  box(230, 320, yt, "reroute check", sub: "mark changed?", tone: "ghost")
  box(350, 436, yt, "POSTROUTING")
  box(462, 540, yt, "eth0", sub: "unmarked only", tone: "plain")
  a((76, yt), (95, yt))
  a((180, yt), (229, yt))
  a((320, yt), (349, yt))
  a((436, yt), (461, yt))

  // bottom row: forwarded traffic, and local traffic on its second pass
  box(0, 76, yb, "LAN host", sub: "or docker0", tone: "plain")
  box(96, 180, yb, "PREROUTING")
  box(230, 320, yb, "routing", sub: "mark 1: local", tone: "ghost")
  box(350, 436, yb, "INPUT")
  box(462, 540, yb, "core :12345", sub: "IP_TRANSPARENT", tone: "px")
  a((76, yb), (95, yb))
  a((180, yb), (229, yb))
  a((320, yb), (349, yb))
  a((436, yb), (461, yb), col: c.blue, w: 1.1pt)

  // 8-13: XRAY_SELF under OUTPUT (Part 3)
  chain(0, 212, -44, 8, "chain XRAY_SELF, mangle", (
    (9, "-m mark --mark 255", "RETURN", c.teal),
    (10, "-d 192.168.0.0/16", "RETURN", c.teal),
    (11, "-p tcp", "MARK 1", c.orange),
    (12, "-p udp", "MARK 1", c.orange),
  ), part: "PART 3", part-col: c.orange)
  a((138, yt - 14), (138, -43), col: c.orange, w: 1.2pt)
  num((138, -29), 13)
  content((126, -29), txt("-A OUTPUT -j XRAY_SELF", size: 6pt, fill: c.orange, weight: 700), anchor: "east")
  // marked packets go back to OUTPUT and on to the reroute check
  a((212, -140), (244, yt - 15), col: c.orange, w: 1.2pt)

  // 1-2: policy routing (Part 1)
  let (px0, px1, pt) = (262, 440, -66)
  rect((px0, pt), (px1, pt - 84), fill: c.orange1, stroke: (paint: c.orange, thickness: .9pt), radius: 3)
  content((px0 + 8, pt - 12), head("policy routing", size: 6.6pt, fill: c.orange), anchor: "west")
  badge((px1 - 5, pt - 12), "PART 1", fill: c.orange)
  for (i, (k, body)) in ((1, "ip rule: fwmark 1 → table 100"), (2, "table 100: local 0.0.0.0/0 dev lo")).enumerate() {
    let y = pt - 36 - i * 24
    rect((px0 + 8, y + 9), (px1 - 8, y - 9), fill: white, stroke: .7pt + c.grey2, radius: 2)
    num((px0 + 18, y), k)
    content((px0 + 29, y), txt(body, size: 6.3pt, fill: c.ink), anchor: "west")
  }
  a((300, yt - 14), (300, pt - 1), col: c.orange, w: 1.2pt)
  content((306, (yt - 14 + pt) / 2), txt("fwmark 1", size: 6.2pt, fill: c.orange, weight: 700), anchor: "west")

  // lo, and the loop back into PREROUTING
  box(462, 540, -108, "lo", sub: "out, then in", tone: "hot")
  a((px1, -108), (461, -108), col: c.orange, w: 1.2pt)
  line((501, -122), (501, -204), (160, -204), stroke: (paint: c.orange, thickness: 1.2pt))
  a((160, -204), (160, yb + 15), col: c.orange, w: 1.2pt)
  content((330, -198), txt("back in through lo", size: 6.2pt, fill: c.orange, weight: 700), anchor: "south")

  // 3-7: XRAY under PREROUTING (Part 2)
  chain(0, 212, -276, 3, "chain XRAY, mangle", (
    (4, "-d 192.168.0.0/16", "RETURN", c.teal),
    (5, "-p tcp", "TPROXY :12345", c.blue),
    (6, "-p udp", "TPROXY :12345", c.blue),
  ), part: "PART 2", part-col: c.blue)
  a((118, yb - 14), (118, -275), col: c.orange, w: 1.2pt)
  num((118, -262), 7)
  content((106, -262), txt("-A PREROUTING -j XRAY", size: 6pt, fill: c.orange, weight: 700), anchor: "east")
  // TPROXY picks the socket and sets mark 1, so 1-2 route the packet locally
  a((212, -336), (262, yb - 15), col: c.blue, w: 1.2pt)
  content((246, -300), txt("socket :12345 chosen,\nmark 1 set", size: 6pt, fill: c.blue, weight: 600), anchor: "west")

  // legend mapping the 3 conceptual parts to the numbered commands (1-13)
  let (lx0, lx1, lt, lb) = (352, 540, -276, -378)
  rect((lx0, lt), (lx1, lb), fill: white, stroke: (paint: c.grey2, thickness: .8pt, dash: "dashed"), radius: 3)
  content((lx0 + 8, lt - 12), head("3 parts & commands", size: 6.4pt, fill: c.muted), anchor: "west")
  let legend-row(y, label, col, title, detail) = {
    badge((lx0 + 44, y), label, fill: col)
    content((lx0 + 46, y + 4), txt(title, size: 6.2pt, fill: c.ink, weight: 700), anchor: "west")
    content((lx0 + 46, y - 5.5), txt(detail, size: 5.8pt, fill: c.muted), anchor: "west")
  }
  legend-row(-306, "PART 1", c.orange, "policy routing (1–2)", "fwmark 1 → local via lo")
  legend-row(-334, "PART 2", c.blue, "PREROUTING (3–7)", "TPROXY :12345 + mark 1")
  legend-row(-362, "PART 3", c.orange, "OUTPUT loop (8–13)", "mark 1 → reroute via lo")
})

// ============================================================================
// Conntrack: one entry per connection, written by the first packet
// ============================================================================

/// One REDIRECTed TCP connection, row by row: the first packet walks the nat
/// rules and saves an entry; later packets and replies are rewritten from the
/// entry alone; the core reads the original destination back from it. The
/// entry itself is drawn at the bottom, the way `conntrack -L` prints it.
#let fig-conntrack() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  let (L, M, R) = ((0, 146), (176, 364), (394, 540))
  let mid(x) = (x.at(0) + x.at(1)) / 2
  let pitch = 56
  rect((0, 44), (1, 43), stroke: none)

  content((mid(L), 30), head("what the app sees"))
  content((mid(M), 30), head("kernel: nat rules + conntrack"))
  content((mid(R), 30), head("what the core sees"))

  let pkt(xs, y, src, dst, hl: none) = {
    rect((xs.at(0), y + 16), (xs.at(1), y - 16), fill: white, stroke: .8pt + c.grey2, radius: 2)
    let line-of(k, v, dy) = content((xs.at(0) + 10, y + dy), anchor: "west", txt(k + " " + v, size: 6.6pt,
      fill: if hl == k { c.orange } else { c.ink }, weight: if hl == k { 700 } else { 400 }))
    line-of("src", src, 5.5)
    line-of("dst", dst, -5.5)
  }
  let kbox(y, title, sub, tone) = {
    let (bg, bd, ink) = tones.at(tone)
    rect((M.at(0), y + 20), (M.at(1), y - 20), fill: bg, stroke: bd, radius: 2)
    content((mid(M), y + 10), txt(title, size: 7pt, fill: c.ink, weight: 700))
    content((mid(M), y - 5), align(center, txt(sub, size: 6.2pt, fill: ink)))
  }
  let step(y, n) = {
    circle((M.at(0) + 11, y + 10), radius: 5.5, fill: c.ink, stroke: none)
    content((M.at(0) + 11, y + 10), text(size: 5.8pt, weight: 700, fill: white, str(n)))
  }
  let a(p, q, col: c.line, dash: none) = arrow(p, q, color: col, w: 1pt, dash: dash)

  let app = "192.168.3.10:51000"
  let gh = "140.82.112.3:443"
  let core = "127.0.0.1:12345"

  // 1. the first packet creates the entry
  let y = 0
  pkt(L, y, app, gh)
  kbox(y, "1st packet (SYN): no entry", "walk the nat rules, REDIRECT hits,\nrewrite dst and save an entry", "hot")
  pkt(R, y, app, core, hl: "dst")
  a((L.at(1), y), (M.at(0) - 1, y))
  a((M.at(1), y), (R.at(0) - 1, y), col: c.orange)

  // 2. later packets follow the entry
  y = -pitch
  pkt(L, y, app, gh)
  kbox(y, "later packets: entry found", "rewrite the same way,\nthe nat rules are not consulted", "ok")
  pkt(R, y, app, core, hl: "dst")
  a((L.at(1), y), (M.at(0) - 1, y))
  a((M.at(1), y), (R.at(0) - 1, y), col: c.teal)

  // 3. replies are rewritten back
  y = -2 * pitch
  pkt(R, y, core, app)
  kbox(y, "replies: match the REPLY tuple", "undo the rewrite on the source,\nthe reply seems to come from github", "ok")
  pkt(L, y, gh, app, hl: "src")
  a((R.at(0), y), (M.at(1) + 1, y))
  a((M.at(0), y), (L.at(1) + 1, y), col: c.teal)

  // 4. the core asks where the connection was going
  y = -3 * pitch
  node((R.at(0), y + 16), (R.at(1), y - 16), "getsockopt(SO_ORIGINAL_DST)", sub: "on the accepted socket", tone: "px", size: 6.8pt)
  kbox(y, "lookup by this connection", "return the ORIGINAL dst:\n" + gh, "px")
  a((R.at(0), y + 6), (M.at(1) + 1, y + 6), col: c.blue)
  a((M.at(1), y - 6), (R.at(0) - 1, y - 6), col: c.blue, dash: "dashed")
  content((mid(L), y), txt("the app never sees\n" + core, size: 6.4pt, fill: c.muted))

  // the entry, as conntrack -L prints it
  let (top, bot) = (-3 * pitch - 36, -3 * pitch - 120)
  rect((0, top), (540, bot), fill: c.panel, stroke: none, radius: 3)
  content((8, top - 9), head("one conntrack entry: tcp ESTABLISHED", fill: c.muted, size: 6.8pt), anchor: "west")
  let cols = (16, 96, 196, 296, 386)
  let hdr = ("", "src", "dst", "sport", "dport")
  for (i, h) in hdr.enumerate() { content((cols.at(i), top - 26), txt(h, size: 6.4pt, fill: c.muted, weight: 700), anchor: "west") }
  let row(yy, cells, hot: ()) = for (i, v) in cells.enumerate() {
    content((cols.at(i), yy), txt(v, size: 6.8pt, fill: if i in hot { c.orange } else { c.ink }, weight: if i in hot or i == 0 { 700 } else { 400 }), anchor: "west")
  }
  row(top - 42, ("ORIGINAL", "192.168.3.10", "140.82.112.3", "51000", "443"))
  row(top - 58, ("REPLY", "127.0.0.1", "192.168.3.10", "12345", "51000"), hot: (1, 3))
  for (n, yy) in ((1, 0), (2, -pitch), (3, -2 * pitch), (4, -3 * pitch)) { step(yy, n) }
  content((16, top - 74), txt("REPLY is the reply the kernel expects. It is not ORIGINAL reversed, which is how the kernel knows the connection was NATed.", size: 6pt, fill: c.muted), anchor: "west")
})

// ============================================================================
// Figure 4: REDIRECT rewrites the packet, TPROXY does not
// ============================================================================

/// Side by side: the header the app sent, the header the core sees, and how
/// the core gets the original destination back for TCP and for UDP.
#let fig-redirect-tproxy() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  let hdr(x, y, src, dst, dst-tone: "plain") = {
    node((x, y + 11), (x + 112, y - 11), src, tone: "phys", size: 6.6pt)
    node((x + 112, y + 11), (x + 236, y - 11), dst, tone: dst-tone, size: 6.6pt)
  }
  let panel(x0, title, rule, dst2, dst2-tone, tcp, tcp-ok, udp, udp-ok, extra) = {
    zone((x0, 28), (x0 + 260, -196), title)
    content((x0 + 12, 6), txt("sent by the app", size: 6.4pt), anchor: "west")
    hdr(x0 + 12, -10, "src 10.0.0.2:51000", "dst 140.82.112.3:443")
    arrow((x0 + 130, -22), (x0 + 130, -50), color: c.orange, w: 1.2pt)
    content((x0 + 136, -36), txt(rule, size: 6.4pt, fill: c.orange, weight: 700), anchor: "west")
    content((x0 + 12, -56), txt("what the core receives", size: 6.4pt), anchor: "west")
    hdr(x0 + 12, -72, "src 10.0.0.2:51000", dst2, dst-tone: dst2-tone)
    content((x0 + 12, -98), head("tcp", fill: c.muted, size: 6.4pt), anchor: "west")
    node((x0 + 44, -88), (x0 + 248, -112), tcp.at(0), sub: tcp.at(1), tone: if tcp-ok { "ok" } else { "bad" }, size: 6.6pt, sub-size: 5.9pt)
    content((x0 + 12, -132), head("udp", fill: c.muted, size: 6.4pt), anchor: "west")
    node((x0 + 44, -122), (x0 + 248, -146), udp.at(0), sub: udp.at(1), tone: if udp-ok { "ok" } else { "bad" }, size: 6.6pt, sub-size: 5.9pt)
    content((x0 + 12, -170), extra, anchor: "west")
  }
  panel(0, "redirect", "nat REDIRECT", "dst 127.0.0.1:12345", "hot",
    ("getsockopt(SO_ORIGINAL_DST)", "conntrack still knows the old dst"), true,
    ("one socket, many flows", "no per-datagram lookup"), false,
    txt("conntrack rewrites replies back\nso the app sees 140.82.112.3", size: 6.2pt))
  panel(280, "tproxy", "mangle TPROXY", "dst 140.82.112.3:443", "ok",
    ("getsockname() on the accepted socket", "its local address is the old dst"), true,
    ("recvmsg + IP_RECVORIGDSTADDR", "dst arrives with every datagram"), true,
    txt("reply from a socket bound to\n8.8.8.8:53 with IP_TRANSPARENT", size: 6.2pt))
})

// ============================================================================
// Figure 5: TUN
// ============================================================================

/// The kernel routes packets to tun0; the core reads raw IP packets, turns
/// them into streams with a user-space TCP/IP stack, and sends them out on a
/// socket bound to the physical interface so they do not loop.
#let fig-tun() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  rect((0, 30), (540, -46), fill: c.panel, stroke: none, radius: 3)
  rect((0, -62), (540, -140), fill: c.panel, stroke: none, radius: 3)
  content((7, 22), head("user space", fill: c.muted, size: 6.8pt), anchor: "west")
  content((7, -70), head("kernel", fill: c.muted, size: 6.8pt), anchor: "west")

  let (yu, yk) = (-8, -104)
  node((16, yu + 14), (106, yu - 14), "app", sub: "connect(dst)", name: "app")
  node((226, yu + 14), (350, yu - 14), "user-space TCP/IP", sub: "packets → streams", tone: "px", name: "stk")
  node((380, yu + 14), (524, yu - 14), "outbound socket", sub: "rules, then VLESS", tone: "px", name: "obs")

  node((16, yk + 14), (106, yk - 14), "TCP/IP stack", tone: "phys", name: "ks")
  node((130, yk + 14), (226, yk - 14), "routing", sub: "default → tun0", tone: "hot", name: "rt")
  node((250, yk + 14), (330, yk - 14), "tun0 / utun", tone: "phys", name: "tun")
  node((440, yk + 14), (524, yk - 14), "eth0 / en0", sub: "to proxy server", tone: "phys", name: "eth")

  arrow("app.south", "ks.north", color: c.orange, w: 1.3pt)
  arrow("ks.east", "rt.west", color: c.orange, w: 1.3pt)
  arrow("rt.east", "tun.west", color: c.orange, w: 1.3pt)
  arrow((290, yk + 14), (290, yu - 15), color: c.orange, w: 1.3pt)
  content((294, (yu + yk) / 2), txt("read(): raw IP packets", size: 6.2pt, fill: c.orange, weight: 700), anchor: "west")
  arrow("stk.east", "obs.west", color: c.blue, w: 1.2pt)
  arrow((482, yu - 14), (482, yk + 15), color: c.teal, w: 1.3pt)
  content((486, (yu + yk) / 2 + 6), txt("bound socket:", size: 6.2pt, fill: c.teal, weight: 700), anchor: "west")
  content((486, (yu + yk) / 2 - 3), txt("skips tun0", size: 6.2pt, fill: c.teal, weight: 700), anchor: "west")
  content((436, yk - 20), txt("SO_BINDTODEVICE (Linux)\nIP_BOUND_IF (macOS)", size: 5.9pt), anchor: "north-west")
})

// ============================================================================
// Figure 6: how UDP crosses the tunnel
// ============================================================================

/// Three lanes: native UDP, UDP framed inside a TCP/TLS stream, and QUIC.
/// The right column says what a lost packet costs.
#let fig-udp-carry() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  let (x0, x1) = (132, 408)
  let lanes = (
    ("native UDP", "Shadowsocks, WireGuard"),
    ("UDP in a stream", "VLESS, VMess, Trojan"),
    ("QUIC based", "Hysteria2, TUIC"),
  )
  let pitch = 52
  rect((0, 38), (1, 37), stroke: none)
  content(((x0 + x1) / 2, 26), head("between the local core and the server", fill: c.muted, size: 6.8pt))
  content((474, 26), head("a lost packet", fill: c.muted, size: 6.8pt))
  for (i, (t, s)) in lanes.enumerate() {
    let y = -i * pitch
    content((0, y + 5), head(t, size: 6.8pt), anchor: "west")
    content((0, y - 6), txt(s, size: 6.2pt), anchor: "west")
  }
  let pkt(x, y, w, body, fill: c.teal1, stroke: .7pt + c.teal) = {
    rect((x, y + 8), (x + w, y - 8), fill: fill, stroke: stroke, radius: 1.5)
    content((x + w / 2, y), txt(body, size: 5.8pt, fill: c.ink, weight: 600))
  }

  // lane 1: each datagram is its own UDP packet
  for k in range(3) { pkt(x0 + 8 + k * 92, 0, 78, "UDP [addr|data]") }
  content((474, 0), txt("dropped, like UDP", size: 6.4pt, fill: c.teal, weight: 700))

  // lane 2: frames inside one reliable stream
  let y2 = -pitch
  rect((x0, y2 + 13), (x1, y2 - 13), fill: c.blue1, stroke: .8pt + c.blue, radius: 12)
  content((x0 + 14, y2 + 18), txt("one TCP/TLS stream", size: 5.8pt, fill: c.blue), anchor: "south-west")
  for k in range(3) {
    let x = x0 + 14 + k * 86
    let bad = k == 1
    pkt(x, y2, 76, if bad { "lost → resent" } else { "[len|addr|data]" },
      fill: if bad { white } else { c.teal1 }, stroke: if bad { (paint: c.danger, thickness: .8pt, dash: "dashed") } else { .7pt + c.teal })
  }
  content(((x0 + x1) / 2, y2 - 18), txt("frame 3 waits for frame 2 (head-of-line blocking)", size: 5.9pt, fill: c.danger), anchor: "north")
  content((474, y2 + 4), txt("resent by TCP;", size: 6.4pt, fill: c.danger, weight: 700))
  content((474, y2 - 6), txt("later frames wait", size: 6.4pt, fill: c.danger, weight: 700))

  // lane 3: QUIC packets carrying datagrams
  let y3 = -2 * pitch
  for k in range(3) { pkt(x0 + 8 + k * 92, y3, 78, "QUIC [datagram]", fill: c.orange1, stroke: .7pt + c.orange) }
  content((474, y3 + 4), txt("datagram: dropped", size: 6.4pt, fill: c.teal, weight: 700))
  content((474, y3 - 6), txt("stream: resent alone", size: 6.4pt, fill: c.ink, weight: 600))
})

// ============================================================================
// Figure 7: where the cores come from
// ============================================================================

/// Lineage of the cores and the two clients this post uses. Arrows point
/// from a project to the one built on it.
#let fig-lineage() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  let (y1, y2) = (0, -86)
  rect((0, 26), (1, 25), stroke: none)
  node((0, y1 + 16), (112, y1 - 16), "V2Ray", sub: "Project V, 2015", tone: "phys", name: "v2")
  node((150, y1 + 16), (276, y1 - 16), "v2fly/v2ray-core", sub: "community, 2019", tone: "px", name: "fly")
  node((150, y2 + 16), (276, y2 - 16), "XTLS/Xray-core", sub: "fork, Nov 2020", tone: "px", name: "xray")
  node((318, y2 + 16), (448, y2 - 16), "v2raya_core", sub: "Xray 26.10.31 based", tone: "ok", name: "vac")

  arrow("v2.east", "fly.west", color: c.ink, w: 1pt)
  arrow((213, y1 - 16), (213, y2 + 17), color: c.ink, w: 1pt)
  content((217, (y1 + y2) / 2), txt("forked", size: 6.4pt, fill: c.ink, weight: 600), anchor: "west")
  arrow("xray.east", "vac.west", color: c.teal, w: 1.2pt)

  // what each line added
  let notes(x, y, lines, col) = {
    for (k, l) in lines.enumerate() { content((x, y - k * 9.5), txt(l, size: 6.2pt, fill: col), anchor: "west") }
  }
  notes(290, y1 + 6, ("+ VLESS, first shipped here", "+ v5 config format"), c.muted)
  notes(150, y2 - 26, ("+ XTLS, then Vision flow", "+ REALITY", "+ XUDP, XHTTP", "+ TUN inbound"), c.blue)
  notes(318, y2 - 26, ("+ proxy/tun with its own", "  routes on Linux, macOS", "  and Windows"), c.teal)

  // the clients
  node((470, y2 + 16), (540, y2 - 16), "v2rayA", sub: "web UI", tone: "plain", name: "va")
  arrow("vac.east", "va.west", color: c.teal, w: 1.2pt)
  node((470, y1 + 16), (540, y1 - 16), "Shadowrocket", sub: "own engine", tone: "ghost", name: "sr")
  content((505, y1 - 22), txt("closed source", size: 6pt), anchor: "north")
})

// ============================================================================
// Figure 8: Shadowrocket's MacPacketTunnel on macOS
// ============================================================================

/// One extension process owns both entry points: the loopback mixed port
/// that the system proxy points at, and the utun0 packets it reads through
/// packetFlow. macOS applies the routes, DNS and proxy the extension asks
/// for in NEPacketTunnelNetworkSettings.
#let fig-mac-ne() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  let (r0, r1, r2, r3) = (0, -62, -124, -186)
  zone((0, 36), (104, -208), "apps")
  zone((114, 36), (312, -208), "macos")
  zone((324, 36), (540, -208), "macpackettunnel.appex")

  let b(xa, xb, y, t, sub: none, tone: "plain", name: none, size: 7pt) = node((xa, y + 14), (xb, y - 14), t, sub: sub, tone: tone, name: name, size: size, sub-size: 5.9pt)
  b(8, 96, r0, "browser", sub: "reads system proxy", name: "br")
  b(8, 96, r1, "ssh / curl", sub: "ignore it", name: "ssh")
  b(8, 96, r2, "any app", sub: "DNS query", name: "q")

  b(124, 302, r0, "system proxy", sub: "127.0.0.1:1082 + exceptions", tone: "phys", name: "sp")
  b(124, 206, r1, "routing", sub: "default → utun0", tone: "phys", name: "rt")
  b(220, 302, r1, "utun0", sub: "198.18.0.1", tone: "phys", name: "tun")
  b(124, 302, r2, "resolver 198.18.0.2", sub: "scoped to utun0", tone: "phys", name: "dns")
  b(124, 302, r3, "NEPacketTunnelNetworkSettings", sub: "routes, DNS, proxy, excludes", tone: "ghost", name: "set", size: 6.4pt)

  b(334, 540, r0, "mixed port 127.0.0.1:1082", sub: "HTTP + SOCKS5", tone: "px", name: "mx")
  b(334, 508, r1, "packetFlow", sub: "utun_control socket", tone: "px", name: "pf")
  b(334, 540, r2, "rule engine", sub: "default.db.rule, GeoLite2", tone: "px", name: "eng")
  b(334, 446, r3, "DLWPacketTunnel-", sub: "Provider", tone: "px", name: "prov", size: 6.6pt)
  b(458, 540, r3, "en10", sub: "own sockets", tone: "ok", name: "en")

  let hot = (p, q) => arrow(p, q, color: c.orange, w: 1.2pt)
  hot("br.east", "sp.west")
  hot("sp.east", "mx.west")
  content((318, r0 + 3), txt("lo", size: 6pt, fill: c.orange, weight: 700), anchor: "south")
  hot("ssh.east", "rt.west")
  hot("rt.east", "tun.west")
  hot("tun.east", "pf.west")
  hot("q.east", "dns.west")
  hot((261, r2 + 14), (261, r1 - 15))
  // both entries meet the same engine
  arrow((524, r0 - 14), (524, r2 + 15), color: c.blue, w: 1.1pt)
  arrow((421, r1 - 14), (421, r2 + 15), color: c.blue, w: 1.1pt)
  arrow((499, r2 - 14), (499, r3 + 15), color: c.teal, w: 1.3pt)
  content((503, (r2 + r3) / 2), txt("not looped back", size: 5.9pt, fill: c.teal, weight: 700), anchor: "west")
  // configuration, not traffic
  arrow("prov.west", "set.east", color: c.blue, w: .9pt, dash: "dashed")
  content((318, r3 + 3), txt("set...()", size: 5.6pt, fill: c.blue), anchor: "south")
  arrow((213, r3 + 14), (213, r2 - 15), color: c.blue, w: .9pt, dash: "dashed")
  content((217, (r2 + r3) / 2), txt("applied by macOS", size: 5.9pt, fill: c.blue), anchor: "west")
})

// ============================================================================
// Figure 9: Docker on a Linux host
// ============================================================================

/// The daemon is a host process and enters at OUTPUT; a bridge container's
/// packets cross veth and docker0 and enter at PREROUTING, then are
/// forwarded and masqueraded. nat rules see only the first packet of a
/// connection, mangle rules see every packet, replies included.
#let fig-docker-path() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  let (yt, ym, yb) = (0, -48, -96)
  zone((0, 36), (112, -150), "container")
  zone((124, 36), (540, -150), "host")
  let b(xa, xb, y, t, sub: none, tone: "phys", name: none) = node((xa, y + 14), (xb, y - 14), t, sub: sub, tone: tone, name: name, size: 7pt, sub-size: 5.9pt)

  b(8, 104, yb, "app", sub: "apt, pip, curl", tone: "plain", name: "app")
  b(136, 226, yt, "dockerd", sub: "pull, push", tone: "plain", name: "dd")
  b(136, 226, yb, "docker0", sub: "bridge over veth", name: "br")
  b(250, 330, yt, "OUTPUT", name: "out")
  b(250, 330, yb, "PREROUTING", name: "pre")
  b(354, 434, ym, "routing", sub: "FORWARD if not local", name: "rt")
  b(458, 540, ym, "POSTROUTING", sub: "MASQUERADE", name: "post")

  arrow("app.east", "br.west", color: c.orange, w: 1.2pt)
  content((120, yb + 3), txt("veth", size: 5.9pt, fill: c.orange, weight: 700), anchor: "south")
  arrow("br.east", "pre.west", color: c.orange, w: 1.2pt)
  arrow((330, yb + 6), (354, ym - 8), color: c.orange, w: 1.2pt)
  arrow("dd.east", "out.west", color: c.blue, w: 1.2pt)
  arrow((330, yt - 6), (354, ym + 8), color: c.blue, w: 1.2pt)
  arrow("rt.east", "post.west", color: c.line, w: 1pt)
  content((499, ym - 18), txt("eth0, or tun0\nin TUN mode", size: 5.9pt), anchor: "north")

  content((290, yt + 18), txt("nat REDIRECT · mangle MARK", size: 6pt, fill: c.blue, weight: 700), anchor: "south")
  content((290, yb - 18), txt("nat REDIRECT · mangle TPROXY", size: 6pt, fill: c.orange, weight: 700), anchor: "north")

  // published ports: replies come back through PREROUTING
  node((136, -124), (532, -144), "", tone: "bad")
  content((334, -134), txt("replies of a -p connection pass PREROUTING too: nat skips them, mangle does not", size: 5.9pt, fill: c.danger, weight: 600))
})

// ============================================================================
// Figure 10: what each mode does for each kind of Docker traffic
// ============================================================================

#let fig-docker-matrix() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  let x0 = 112
  let w = 107
  let h = 34
  rect((0, h / 2 + 22), (1, h / 2 + 21), stroke: none)
  let cols = ("system proxy", "redirect", "tproxy", "tun")
  let rows = (
    ("bridge container", "default network, build RUN"),
    ("--network host", "shares the host netns"),
    ("dockerd", "pull, push, login"),
  )
  // (tone, title, sub) per row, per column
  let cells = (
    (
      ("hot", "configure it", "config.json + host IP"),
      ("ok", "TCP captured", "at PREROUTING"),
      ("hot", "TCP + UDP", "but -p replies too"),
      ("hot", "routed to tun0", "if the core takes it"),
    ),
    (
      ("hot", "env vars", "127.0.0.1 works"),
      ("ok", "TCP captured", "at OUTPUT"),
      ("ok", "TCP + UDP", "OUTPUT, mark, lo"),
      ("ok", "TCP + UDP", "like any process"),
    ),
    (
      ("hot", "configure it", "systemd or daemon.json"),
      ("ok", "TCP captured", "at OUTPUT"),
      ("ok", "captured", "at OUTPUT"),
      ("ok", "captured", "like any process"),
    ),
  )
  for (j, name) in cols.enumerate() {
    content((x0 + j * w + w / 2, h / 2 + 10), head(name, size: 7pt))
  }
  for (i, (t, s)) in rows.enumerate() {
    let y = -i * h
    content((0, y + 5), head(t, size: 6.6pt), anchor: "west")
    content((0, y - 6), txt(s, size: 5.9pt), anchor: "west")
    for (j, (tone, title, sub)) in cells.at(i).enumerate() {
      let xa = x0 + j * w
      node((xa + 2, y + h / 2 - 2), (xa + w - 2, y - h / 2 + 2), title, sub: sub, tone: tone, size: 6.6pt, sub-size: 5.8pt)
    }
  }
  let ly = -3 * h + 4
  rect((x0, ly + 4), (x0 + 11, ly - 4), fill: c.teal1, stroke: .7pt + c.teal)
  content((x0 + 15, ly), txt("works with no Docker-side setup", size: 6.4pt), anchor: "west")
  rect((x0 + 200, ly + 4), (x0 + 211, ly - 4), fill: c.orange1, stroke: .7pt + c.orange)
  content((x0 + 215, ly), txt("needs setup or has a catch", size: 6.4pt), anchor: "west")
})
