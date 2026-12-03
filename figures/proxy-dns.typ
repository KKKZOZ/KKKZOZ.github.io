// Figures for content/posts/tools/proxy-dns.typ, drawn with cetz.
// Conventions: 1pt per unit, y grows upward, <= 540pt wide.
// Colours: blue for proxy components, teal for the good outcome, orange for
// a real DNS lookup, red for poisoning or a detour, grey for plain hosts.
// The orange "DNS" badge always marks the box that sends a real DNS query,
// so the figures can be compared at a glance.

#import "@tola-modules/nasapunk:0.0.0": cetz
#import "@tola-modules/nasapunk:0.0.0": arrow, c, lanes, pill, tag, txt, x-ticks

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

#let node(a, b, title, sub: none, tone: "plain", name: none, size: 7.6pt) = {
  let (bg, bd, ink) = tones.at(tone)
  cetz.draw.rect(a, b, fill: bg, stroke: bd, radius: 2, name: name)
  let (cx, cy) = ((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2)
  let title-ink = if tone == "bad" { c.danger } else if tone == "ghost" { c.muted } else { c.ink }
  if sub == none {
    cetz.draw.content((cx, cy), txt(title, size: size, fill: title-ink, weight: 700))
  } else {
    cetz.draw.content((cx, cy + 5), txt(title, size: size, fill: title-ink, weight: 700))
    cetz.draw.content((cx, cy - 5.5), txt(sub, size: 6.4pt, fill: ink))
  }
}

/// A light panel standing for a place (a host, a region), name in its top-left.
#let zone(a, b, name, sub: none) = {
  import cetz.draw: *
  rect(a, b, fill: c.panel, stroke: none, radius: 3)
  let (x, y) = (calc.min(a.at(0), b.at(0)), calc.max(a.at(1), b.at(1)))
  content((x + 7, y - 8), head(name, fill: c.muted, size: 6.8pt), anchor: "west")
  if sub != none { content((x + 7, y - 17), txt(sub, size: 6.2pt), anchor: "west") }
}

/// The badge on a box's top-right corner `p`: a real DNS query ("real"), a
/// fake-IP answer from memory ("fake").
#let badge(p, kind: "real") = {
  let (x, y) = p
  let (fill, stroke, ink, body) = if kind == "real" {
    (c.orange, none, white, "DNS")
  } else {
    (white, (paint: c.grey2, thickness: .7pt, dash: "dashed"), c.muted, "FAKE")
  }
  cetz.draw.content((x - 3, y), anchor: "east", box(
    fill: fill, stroke: stroke, radius: 2pt, inset: (x: 3pt, y: 2pt),
    text(size: 5.6pt, weight: 800, tracking: .5pt, fill: ink, body),
  ))
}

/// What a wire carries: a domain (good) or a bare IP (bad).
#let chip(p, body, good: true, name: none) = {
  let (fill, stroke, ink) = if good { (c.teal1, .7pt + c.teal, c.ink) } else { (white, .9pt + c.danger, c.danger) }
  cetz.draw.content(p, name: name, box(
    fill: fill, stroke: stroke, radius: 6pt, inset: (x: 5pt, y: 2.6pt),
    text(size: 6.4pt, weight: 600, fill: ink, raw(body)),
  ))
}

#let ok-mark = text(fill: c.teal, weight: 700)[✓]
#let no-mark = text(fill: c.danger, weight: 700)[✗]

/// Legend entries in one row, starting at (x, y): each is (swatch, label).
#let legend-row(x, y, items, gap: 18) = {
  import cetz.draw: *
  let cx = x
  for (sw, label, w) in items {
    sw(cx, y)
    content((cx + 4 + w, y), txt(label, size: 6.8pt), anchor: "west")
    cx += 4 + w + label.len() * 3.9 + gap
  }
}

// ============================================================================
// Figure 1: who resolves DNS in each proxy mode
// ============================================================================

/// Four modes as rows across three places: this machine (app, local proxy),
/// the tunnel, and the US LA exit. The DNS badge marks every real lookup;
/// the chip on the tunnel shows the address the proxy protocol carries.
/// `only` picks rows (0-based) so a section can repeat just its own mode(s).
#let fig-who-resolves(only: (0, 1, 2, 3), legend: true) = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  let (app-a, app-b) = (108, 196)
  let (px-a, px-b) = (232, 326)
  let (ex-a, ex-b) = (408, 532)
  let pitch = 50
  let bottom = -(only.len() - 1) * pitch - 8 - 18

  zone((100, 34), (334, bottom), "this machine")
  zone((400, 34), (540, bottom), "us la exit")
  content(((334 + 400) / 2, 26), head("tunnel", fill: c.muted, size: 6.8pt))
  content(((app-a + app-b) / 2, 14), txt("app", size: 6.6pt))
  content(((px-a + px-b) / 2, 14), txt("local proxy", size: 6.6pt))
  content(((ex-a + ex-b) / 2, 14), txt("proxy server", size: 6.6pt))

  // (label, sub, verdict, verdict colour,
  //  app box, app badge, wire label, wire colour, proxy box, chip, chip good?, atyp,
  //  exit box, exit badge)
  let rows = (
    ("HTTP / SOCKS5h", "app-layer proxy", "1 lookup, at exit", c.teal,
      ("no lookup", "CONNECT github.com", "ghost"), none, "domain", c.teal,
      ("rule → PROXY", "keeps the domain", "px"), "github.com", true, "ATYP domain",
      ("resolves here", "gets a US-West IP", "ok"), "real"),
    ("TUN + fake-IP", "198.18.0.0/15", "1 lookup, at exit", c.teal,
      ("getaddrinfo", "→ 198.18.0.42", "px"), "fake", "fake IP", c.teal,
      ("table lookup", "198.18.0.42 → domain", "px"), "github.com", true, "ATYP domain",
      ("resolves here", "gets a US-West IP", "ok"), "real"),
    ("TUN + sniffing", "real IP, SNI → domain", "2 lookups", c.orange,
      ("getaddrinfo", "waits for a real IP", "phys"), "real", "real IP", c.orange,
      ("sniff TLS SNI", "IP → github.com", "px"), "github.com", true, "ATYP domain",
      ("resolves again", "gets a US-West IP", "ok"), "real"),
    ("TUN, no sniffing", "SSH, raw TCP", "1 lookup, local", c.danger,
      ("getaddrinfo", "local resolver's IP", "phys"), "real", "real IP", c.danger,
      ("sees IP only", "forwards it as-is", "phys"), "140.82.112.3", false, "ATYP IPv4",
      ("no lookup", "dials the given IP", "bad"), none),
  )

  for (r, k) in only.enumerate() {
    let row = rows.at(k)
    let (label, sub, verdict, vcol, app, app-badge, wire, wcol, px, chip-body, good, atyp, ex, ex-badge) = row
    let y = -r * pitch - 8
    let (t, b) = (y + 14, y - 14)

    content((0, y + 8), head(label, size: 6.8pt), anchor: "west")
    content((0, y - 1), txt(sub, size: 6.4pt), anchor: "west")
    content((0, y - 10), txt(verdict, size: 6.4pt, fill: vcol, weight: 700), anchor: "west")

    node((app-a, t), (app-b, b), app.at(0), sub: app.at(1), tone: app.at(2))
    if app-badge != none { badge((app-b, t), kind: app-badge) }
    arrow((app-b, y), (px-a - 1, y), color: wcol, w: 1.2pt)
    content(((app-b + px-a) / 2, y + 3), txt(wire, size: 6.2pt, fill: wcol, weight: 600), anchor: "south")

    node((px-a, t), (px-b, b), px.at(0), sub: px.at(1), tone: px.at(2))
    arrow((px-b, y), (ex-a - 1, y), color: if good { c.teal } else { c.danger }, w: 1.2pt)
    chip(((px-b + ex-a) / 2, y), chip-body, good: good)
    content(((px-b + ex-a) / 2, y - 11), txt(atyp, size: 5.8pt), anchor: "north")

    node((ex-a, t), (ex-b, b), ex.at(0), sub: ex.at(1), tone: ex.at(2))
    if ex-badge != none { badge((ex-b, t), kind: ex-badge) }
  }

  if not legend { return }
  let ly = bottom - 16
  badge((128, ly), kind: "real")
  content((131, ly), txt("real DNS query", size: 6.8pt), anchor: "west")
  badge((248, ly), kind: "fake")
  content((251, ly), txt("answered from memory", size: 6.8pt), anchor: "west")
  chip((380, ly), "github.com")
  content((412, ly), txt("address carried by the tunnel", size: 6.8pt), anchor: "west")
})

// ============================================================================
// Per-mode sequence charts (one per proxy mode, same five columns)
// ============================================================================
// Columns, left to right: the app, the local proxy, the local resolver, the
// LA exit, the target. Each row is one numbered step; the gutter repeats the
// step number and, when the step is a DNS lookup, its badge.

#let seq-x = (app: 82, px: 186, loc: 290, ex: 394, gh: 494)

/// One sequence chart. `heads` maps a column key to (title, sub, tone);
/// a step is a message (a, b, label, colour, dash, badge), a note on one
/// lifeline (at, note, tone, badge) or a relay line across the chart
/// (span: (a, b), label, colour).
#let seq(heads, steps, pitch: 21) = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  let X = seq-x
  let bot = -24 - steps.len() * pitch

  zone((X.app - 52, 38), (X.px + 52, bot - 4), "this machine")
  zone((X.ex - 52, 38), (X.ex + 52, bot - 4), "us la")

  for (k, (title, sub, tone)) in heads {
    let x = X.at(k)
    line((x, -14), (x, bot), stroke: (paint: c.grey2, thickness: .7pt, dash: "dashed"))
    node((x - 46, 14), (x + 46, -14), title, sub: sub, tone: tone, size: 7.2pt)
  }

  for (i, st) in steps.enumerate() {
    let y = -32 - i * pitch
    circle((8, y), radius: 5.5, fill: c.ink, stroke: none)
    content((8, y), text(size: 5.8pt, weight: 700, fill: white, str(i + 1)))
    let b = st.at("badge", default: none)
    if b != none { badge((48, y), kind: b) }

    if "span" in st {
      let (a, z) = st.span
      let col = st.col
      line((X.at(a) + 1, y), (X.at(z) - 1, y), stroke: (paint: col, thickness: 1.4pt),
        mark: (start: "stealth", end: "stealth", fill: col, scale: .5))
      content(((X.at(a) + X.at(z)) / 2, y + 2), box(fill: white, inset: (x: 3pt, y: 1pt),
        txt(st.label, size: 6.4pt, fill: col, weight: 700)), anchor: "south")
    } else if "note" in st {
      let (bg, bd, ink) = tones.at(st.at("tone", default: "plain"))
      content((X.at(st.at), y), box(fill: bg, stroke: bd, radius: 2pt, inset: (x: 4pt, y: 2.6pt),
        text(size: 6.3pt, weight: 600, fill: if st.at("tone", default: "plain") == "bad" { c.danger } else { c.ink }, st.note)))
    } else {
      let (xa, xb) = (X.at(st.a), X.at(st.b))
      let col = st.at("col", default: c.ink)
      let tip = if xb > xa { xb - 1 } else { xb + 1 }
      arrow((xa, y), (tip, y), color: col, w: if st.at("dash", default: false) { .8pt } else { 1.1pt },
        dash: if st.at("dash", default: false) { "dashed" } else { none })
      content(((xa + xb) / 2, y + 2), txt(st.l, size: 6.2pt, fill: col, weight: 600), anchor: "south")
    }
  }
})

#let gh-us = ("github.com", "US-West 140.82.112.3", "plain")
#let gh-sg = ("github.com", "SG 20.205.243.166", "bad")
#let ex-head = ("LA exit", "proxy server", "px")
#let loc-off = ("local resolver", "not used", "ghost")
#let loc-on = ("local resolver", "223.5.5.5 / DoH", "phys")

/// HTTP CONNECT / SOCKS5h: the app never resolves; the domain rides the
/// handshake to the exit, which resolves once.
#let fig-seq-app() = seq(
  (app: ("app", "browser / curl", "plain"), px: ("local proxy", "HTTP :1082", "px"),
   loc: loc-off, ex: ex-head, gh: gh-us),
  (
    (a: "app", b: "px", l: "CONNECT github.com:443", col: c.teal),
    (at: "px", note: "rule DOMAIN-SUFFIX → PROXY", tone: "px"),
    (a: "px", b: "ex", l: "ATYP=domain github.com:443", col: c.teal),
    (at: "ex", note: "LA resolver → 140.82.112.3", tone: "hot", badge: "real"),
    (a: "ex", b: "gh", l: "SYN :443"),
    (a: "px", b: "app", l: "200 Connection established", dash: true),
    (span: ("app", "gh"), label: "TLS bytes relayed end to end", col: c.teal),
  ),
)

/// TUN + fake-IP: the proxy answers DNS from a table, maps the fake address
/// back to the domain, and the exit resolves once.
#let fig-seq-fakeip() = seq(
  (app: ("app", "any program", "plain"), px: ("local proxy", "DNS 198.18.0.2 + TUN", "px"),
   loc: loc-off, ex: ex-head, gh: gh-us),
  (
    (a: "app", b: "px", l: "A github.com?", col: c.ink),
    (at: "px", note: "map 198.18.0.42 ↔ github.com", tone: "px", badge: "fake"),
    (a: "px", b: "app", l: "A 198.18.0.42", dash: true),
    (a: "app", b: "px", l: "SYN 198.18.0.42:443"),
    (at: "px", note: "198.18.0.42 → github.com, PROXY", tone: "px"),
    (a: "px", b: "ex", l: "ATYP=domain github.com:443", col: c.teal),
    (at: "ex", note: "LA resolver → 140.82.112.3", tone: "hot", badge: "real"),
    (a: "ex", b: "gh", l: "SYN :443"),
    (span: ("app", "gh"), label: "TLS bytes relayed end to end", col: c.teal),
  ),
)

/// TUN + sniffing: a real local lookup first, then the proxy accepts the TCP
/// connection itself, reads the SNI, drops the IP and sends the domain on.
#let fig-seq-sniff() = seq(
  (app: ("app", "any program", "plain"), px: ("local proxy", "DNS + TUN", "px"),
   loc: loc-on, ex: ex-head, gh: gh-us),
  (
    (a: "app", b: "px", l: "A github.com?"),
    (a: "px", b: "loc", l: "A github.com?", col: c.orange, badge: "real"),
    (a: "loc", b: "px", l: "20.205.243.166 (SG)", dash: true),
    (a: "px", b: "app", l: "A 20.205.243.166", dash: true),
    (a: "app", b: "px", l: "SYN 20.205.243.166:443"),
    (at: "px", note: "TUN stack accepts the TCP itself", tone: "px"),
    (a: "app", b: "px", l: "ClientHello SNI=github.com", col: c.teal),
    (at: "px", note: "dest := github.com, SG IP dropped", tone: "px"),
    (a: "px", b: "ex", l: "ATYP=domain github.com:443", col: c.teal),
    (at: "ex", note: "LA resolver → 140.82.112.3", tone: "hot", badge: "real"),
    (a: "ex", b: "gh", l: "SYN, then ClientHello"),
  ),
)

/// TUN, nothing to sniff (SSH): the local answer is the only answer; the
/// exit dials that IP, here a Singapore node, back across the Pacific.
#let fig-seq-ip() = seq(
  (app: ("app", "ssh git@github.com", "plain"), px: ("local proxy", "DNS + TUN", "px"),
   loc: loc-on, ex: ex-head, gh: gh-sg),
  (
    (a: "app", b: "px", l: "A github.com?"),
    (a: "px", b: "loc", l: "A github.com?", col: c.orange, badge: "real"),
    (a: "loc", b: "px", l: "20.205.243.166 (SG)", dash: true),
    (a: "px", b: "app", l: "A 20.205.243.166", dash: true),
    (a: "app", b: "px", l: "SYN 20.205.243.166:22"),
    (at: "px", note: "SSH: server speaks first, no SNI", tone: "phys"),
    (a: "px", b: "ex", l: "ATYP=IPv4 20.205.243.166:22", col: c.danger),
    (at: "ex", note: "no DNS lookup", tone: "bad"),
    (a: "ex", b: "gh", l: "SYN, ~170 ms RTT", col: c.danger),
    (span: ("app", "gh"), label: "SSH via LA to Singapore", col: c.danger),
  ),
)

// ============================================================================
// Figure 2: the cost of resolving in the wrong place, as a timeline
// ============================================================================

/// Time until the connection to github.com is up, seen from the app, with a
/// 150 ms RTT between the client and the LA exit. Four ways to resolve.
#let fig-latency() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  let X(t) = 150 + t * 1.08
  let red1 = c.danger.lighten(72%)
  let rows = (
    ("SOCKS5h / fake-IP", ((0, 75, c.blue1, "to LA"), (75, 80, c.orange), (80, 85, c.teal2), (85, 160, c.blue1, "back"))),
    ("local DoH via proxy", ((0, 155, c.orange1, "DoH query, via LA and back"), (155, 230, c.blue1, "to LA"), (230, 235, c.teal2), (235, 310, c.blue1, "back"))),
    ("local CN DNS, US IP", ((0, 15, c.orange1), (15, 90, c.blue1, "to LA"), (90, 95, c.teal2), (95, 170, c.blue1, "back"))),
    ("local CN DNS, SG IP", ((0, 15, c.orange1), (15, 90, c.blue1, "to LA"), (90, 260, red1, "TCP handshake LA ↔ SG"), (260, 335, c.blue1, "back"))),
  )
  let (h, pitch) = (15, 26)
  lanes(rows, X, h: h, pitch: pitch, size: 7.5pt, body-size: 6.6pt)

  // totals at the end of each lane
  let ends = ((160, c.teal), (310, c.orange), (170, c.ink), (335, c.danger))
  for (i, (t, col)) in ends.enumerate() {
    content((X(t) + 4, -i * pitch - h / 2), txt(str(t) + " ms", size: 7pt, fill: col, weight: 700), anchor: "west")
  }
  // the 5 ms + 5 ms at the exit is too thin to label in place
  arrow((X(80), 12), (X(80), 1), w: .6pt)
  content((X(80), 13), txt("DNS + TCP at LA, 5 ms each", size: 6.4pt), anchor: "south")

  // axis
  let yb = -3 * pitch - h - 6
  line((X(0), yb), (X(340), yb), stroke: .6pt + c.line)
  x-ticks((0, 50, 100, 150, 200, 250, 300), X, y: yb, size: 6.8pt)
  content((X(340), yb - 22), txt("ms since getaddrinfo()", size: 6.6pt), anchor: "east")

  // legend
  let ly = yb - 40
  let sw(fill) = (x, y) => rect((x, y + 4), (x + 11, y - 4), fill: fill, stroke: none)
  legend-row(0, ly, (
    (sw(c.orange1), "DNS lookup", 11),
    (sw(c.blue1), "client ↔ LA, 75 ms one way", 11),
    (sw(c.teal2), "TCP handshake at LA", 11),
    (sw(red1), "detour to Singapore", 11),
  ))
})

// ============================================================================
// Figure 3: DNS poisoning (off-path injection race)
// ============================================================================

/// Sequence chart: an off-path box on the international link copies a
/// plaintext UDP 53 query and races a forged answer back before the real one.
#let fig-poisoning() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  let (xc, xg, xd) = (80, 280, 470)
  let bot = -172

  node((20, 14), (140, -14), "client (China)", sub: "stub resolver")
  node((215, 14), (345, -14), "border gateway", sub: "off-path, copies UDP 53", tone: "bad")
  node((410, 14), (530, -14), "8.8.8.8 (US)", sub: "real recursive DNS", tone: "px")
  for x in (xc, xg, xd) {
    line((x, -14), (x, bot), stroke: (paint: c.grey2, thickness: .7pt, dash: "dashed"))
  }

  // 1. the query: it is copied, not dropped, and still reaches 8.8.8.8
  let (q0, q1) = (-40, -64)
  let qy(x) = q0 + (q1 - q0) * (x - xc) / (xd - xc)
  arrow((xc, q0), (xd - 1, q1), color: c.ink, w: 1.1pt)
  content((175, qy(175) + 6), txt("A google.com?  id=0x4a1f, UDP 53, plaintext", size: 6.8pt, fill: c.ink, weight: 600),
    anchor: "south", angle: -3.5deg)
  circle((xg, qy(xg)), radius: 3, fill: c.danger, stroke: none)
  content((xg + 6, qy(xg) + 4), txt("name on the blocklist", size: 6.4pt, fill: c.danger, weight: 600), anchor: "south-west")

  // 2. the forged answer, from 200 pt away instead of 390
  let (f0, f1) = (qy(xg), -90)
  arrow((xg, f0), (xc + 1, f1), color: c.danger, w: 1.5pt)
  let fy(x) = f1 + (f0 - f1) * (x - xc) / (xg - xc)
  content((160, fy(160) + 4), txt("forged: src=8.8.8.8, fake IP", size: 6.8pt, fill: c.danger, weight: 700),
    anchor: "south", angle: 10.7deg)

  // 3. the real answer
  let (r0, r1) = (-72, -150)
  arrow((xd, r0), (xc + 1, r1), color: c.blue, w: 1pt, dash: "dashed")
  content((300, r0 + (r1 - r0) * 170 / 390 + 3), txt("real answer, real IP", size: 6.8pt, fill: c.blue, weight: 600),
    anchor: "south", angle: 10.8deg)

  // arrival times on the client's lifeline
  content((xc - 7, q0), txt("0 ms", size: 6.6pt), anchor: "east")
  content((xc - 7, f1), txt("30 ms", size: 6.6pt, fill: c.danger, weight: 700), anchor: "east")
  content((xc - 7, r1), txt("150 ms", size: 6.6pt), anchor: "east")
  pill((xc + 6, f1 - 13), [first to arrive: accepted #no-mark], tone: "orange", anchor: "west", size: 6.4pt)
  pill((xc + 6, r1 - 13), [too late: dropped], tone: "muted", anchor: "west", size: 6.4pt)
})

// ============================================================================
// Figure 4: GeoDNS and the trans-Pacific detour
// ============================================================================

/// A rough map: Asia on the left, US West on the right. Every request crosses
/// the Pacific once to reach the LA exit; who resolved the name decides
/// whether it stays in LA or crosses back to Singapore.
#let fig-geodns() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  zone((0, 30), (200, -128), "asia")
  zone((340, 30), (540, -128), "us west")
  content((270, 22), head("pacific", fill: c.muted, size: 6.8pt))

  node((16, 4), (124, -24), "client (A)", sub: "proxy out via LA", name: "cli")
  node((384, 4), (500, -24), "LA exit", sub: "dials what it is told", tone: "px", name: "la")
  node((420, -66), (532, -94), [GitHub US-West #ok-mark], sub: "exit's DNS picked it", tone: "ok", name: "us")
  node((76, -66), (188, -94), [GitHub Singapore #no-mark], sub: "local DNS picked it", tone: "bad", name: "sg")

  // every request: client -> LA
  arrow("cli.east", "la.west", color: c.ink, w: 1.3pt)
  content((254, -6), txt("~150 ms RTT", size: 7pt, fill: c.ink, weight: 700), anchor: "south")
  content((254, -14), txt("paid once in every case", size: 6.2pt), anchor: "north")

  // good: stays in LA
  arrow((470, -24), (470, -65), color: c.teal, w: 1.5pt)
  content((476, -44), txt("~5 ms", size: 7pt, fill: c.teal, weight: 700), anchor: "west")

  // bad: back across the Pacific
  arrow((400, -24), (189, -80), color: c.danger, w: 1.5pt)
  content((300, -52 + 3), txt("~170 ms RTT, back across", size: 7pt, fill: c.danger, weight: 700), anchor: "south", angle: 14.8deg)

  // totals
  pill((476, -110), [≈ 155 ms], tone: "teal", size: 6.8pt)
  content((132, -110), box(
    fill: white, stroke: .8pt + c.danger, radius: 7pt, inset: (x: 6pt, y: 3.5pt),
    text(size: 6.8pt, weight: 600, fill: c.danger)[≈ 320 ms],
  ))
})

// ============================================================================
// Figure 5: two-hop lab v2rayA topology
// ============================================================================

/// Worker -> lab server -> overseas VPS. Case A keeps the domain across both
/// hops; Case B passes a bare IP. The DNS badges show who resolves.
#let fig-lab-v2raya() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  let (w-a, w-b) = (10, 104)
  let (s-a, s-b) = (196, 300)
  let (v-a, v-b) = (382, 530)

  zone((0, 44), (316, -176), "lab network")
  zone((372, 44), (540, -176), "overseas")
  content(((w-a + w-b) / 2, 22), txt("worker · v2rayA", size: 6.6pt))
  content(((s-a + s-b) / 2, 22), txt("server · v2rayA", size: 6.6pt))
  content(((v-a + v-b) / 2, 22), txt("VPS · Xray (US LA)", size: 6.6pt))

  // case A: the domain survives both hops
  let ya = -16
  content((w-a, ya + 22), txt("A · domain kept: HTTP / SOCKS5h, FakeDNS, or sniffing hits", size: 6.6pt, fill: c.teal, weight: 700), anchor: "west")
  node((w-a, ya + 14), (w-b, ya - 14), "forwards", sub: "github.com", tone: "px")
  arrow((w-b, ya), (s-a - 1, ya), color: c.teal, w: 1.2pt)
  chip(((w-b + s-a) / 2, ya), "github.com")
  node((s-a, ya + 14), (s-b, ya - 14), "routes", sub: "DIRECT or VLESS", tone: "px")
  arrow((s-b, ya), (v-a - 1, ya), color: c.teal, w: 1.2pt)
  chip(((s-b + v-a) / 2, ya), "github.com")
  content(((s-b + v-a) / 2, ya - 11), txt("VLESS", size: 5.8pt), anchor: "north")
  node((v-a, ya + 14), (v-b, ya - 14), "resolves here", sub: "gets a US-West IP", tone: "ok")
  badge((v-b, ya + 14))

  // the DIRECT branch at the server
  let yd = -76
  arrow(((s-a + s-b) / 2, ya - 14), ((s-a + s-b) / 2, yd + 15), color: c.grey2, w: 1pt)
  content(((s-a + s-b) / 2 + 4, (ya + yd) / 2), txt("CN rule", size: 6.2pt), anchor: "west")
  node((s-a, yd + 14), (s-b, yd - 14), "DIRECT", sub: "baidu.com, CN CDN", tone: "phys")
  badge((s-b, yd + 14))

  // case B: a bare IP all the way
  let yb = -146
  content((w-a, yb + 22), txt("B · IP passthrough: no FakeDNS, nothing to sniff (SSH, raw TCP)", size: 6.6pt, fill: c.danger, weight: 700), anchor: "west")
  node((w-a, yb + 14), (w-b, yb - 14), "resolves here", sub: "lab DNS answer", tone: "hot")
  badge((w-b, yb + 14))
  arrow((w-b, yb), (s-a - 1, yb), color: c.danger, w: 1.2pt)
  chip(((w-b + s-a) / 2, yb), "140.82.112.3", good: false)
  node((s-a, yb + 14), (s-b, yb - 14), "routes by IP", sub: "nothing to rewrite", tone: "phys")
  arrow((s-b, yb), (v-a - 1, yb), color: c.danger, w: 1.2pt)
  chip(((s-b + v-a) / 2, yb), "140.82.112.3", good: false)
  node((v-a, yb + 14), (v-b, yb - 14), "no lookup", sub: "dials the worker's IP", tone: "bad")
})
