// Figures for content/posts/tools/tailscale-shadowrocket.typ, drawn with cetz.
// One Mac running Tailscale (utun9, 100.101.194.82) and Shadowrocket (utun0,
// 198.18.0.1, HTTP proxy on 127.0.0.1:1082) next to the USB Ethernet port
// en10 (192.168.3.212, router 192.168.3.1). The peer is a6000 at
// 100.125.65.4. Routing-table rows are copied from `netstat -rn -f inet`.
// Colours: teal for Tailscale, blue for Shadowrocket, grey for the physical
// port, orange for the path the figure is about, red for where it fails.
// Same conventions as /utils/figure.typ: 1pt per unit, y grows upward, < ~560pt wide.

#import "@tola-modules/nasapunk:0.0.0": cetz
#import "@tola-modules/nasapunk:0.0.0": arrow, c, legend, line-swatch, pill, tag, txt

// ============================================================================
// Shared pieces
// ============================================================================

#let txt = txt.with(size: 8.5pt)
#let head = tag.with(fill: c.ink, size: 7.5pt, weight: 700, tracking: .6pt)
#let hot-w = 1.8pt
#let hot = hot-w + c.orange

// fill, stroke and the colour of the sub line for each kind of box
#let tones = (
  plain: (white, .8pt + c.ink, c.muted),
  ts: (c.teal1, .8pt + c.teal, c.ink),
  sr: (c.blue1, .8pt + c.blue, c.ink),
  phys: (c.grey1, .8pt + c.grey2, c.ink),
  hot: (c.orange1, 1.1pt + c.orange, c.ink),
  bad: (white, 1.1pt + c.danger, c.danger),
  ghost: (white, (paint: c.grey2, thickness: .8pt, dash: "dashed"), c.muted),
)

/// A box from a to b with a bold title and an optional smaller line below.
// No `import cetz.draw: *` here: it would shadow `fill` and `stroke`.
#let node(a, b, title, sub: none, tone: "plain", name: none, size: 8pt) = {
  let (bg, bd, ink) = tones.at(tone)
  cetz.draw.rect(a, b, fill: bg, stroke: bd, radius: 2, name: name)
  let (cx, cy) = ((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2)
  let title-ink = if tone == "bad" { c.danger } else if tone == "ghost" { c.muted } else { c.ink }
  if sub == none {
    cetz.draw.content((cx, cy), txt(title, size: size, fill: title-ink, weight: 700))
  } else {
    cetz.draw.content((cx, cy + 5.5), txt(title, size: size, fill: title-ink, weight: 700))
    cetz.draw.content((cx, cy - 5.5), txt(sub, size: 6.8pt, fill: ink))
  }
}

/// A band across the figure with its name on the left.
#let band(y0, y1, x0, x1, name, sub) = {
  import cetz.draw: *
  rect((x0, y0), (x1, y1), fill: c.panel, stroke: none, radius: 2)
  let ym = (y0 + y1) / 2
  content((x0 + 8, ym + 5), head(name), anchor: "west")
  content((x0 + 8, ym - 6), txt(sub, size: 6.8pt), anchor: "west")
}

/// A few rows of `netstat -rn`: `o` is the top-left corner, `widths` the
/// column widths. `hot`: rows on the path, `dim`: rows the lookup skips.
#let rtable(o, rows, widths, hot: (), dim: (), h: 16) = {
  let (rect, content) = (cetz.draw.rect, cetz.draw.content)
  let (x, y) = o
  let cols = ("Destination", "Gateway", "Flags", "Netif")
  let xs = range(widths.len() + 1).map(i => x + widths.slice(0, i).sum(default: 0))
  for (k, name) in cols.enumerate() {
    content((xs.at(k) + 5, y + 7), txt(name, size: 6.8pt, weight: 600), anchor: "west")
  }
  for (r, row) in rows.enumerate() {
    let (paint, ink, weight) = if r in hot { (c.orange1, c.orange, 700) } else if r in dim { (c.grey1, c.muted, 400) } else { (c.panel, c.ink, 400) }
    for (k, cell) in row.enumerate() {
      rect((xs.at(k), y - r * h), (xs.at(k + 1), y - (r + 1) * h), fill: paint, stroke: .8pt + white)
      content((xs.at(k) + 5, y - (r + .5) * h), txt(cell, size: 7.8pt, fill: ink, weight: weight), anchor: "west")
    }
  }
}

#let ok = text(fill: c.teal, weight: 700)[✓]
#let no = text(fill: c.danger, weight: 700)[✗]

// ============================================================================
// The two layers a connection goes through
// ============================================================================

/// The system proxy is a setting each app reads (or not); the routing table
/// is applied by the kernel to every packet. Each utun belongs to one app.
#let fig-layers() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  let (x0, x1) = (0, 540)
  // apps
  node((150, 0), (240, -22), "ssh · curl", name: "ssh")
  node((290, 0), (380, -22), "browser", name: "br")
  content((x0, -11), head("apps", fill: c.muted), anchor: "west")

  // layer 1: system proxy
  band(-38, -76, x0, x1, "1 · system proxy", "scutil --proxy, read by the app")
  pill((335, -57), [host in ExceptionsList?], name: "q", tone: "dark", size: 7pt)
  node((418, -44), (536, -70), "Shadowrocket proxy", sub: "127.0.0.1:1082", tone: "sr", name: "px")
  arrow((335, -22), "q.north")
  arrow("q.east", "px.west", color: c.blue)
  content((410, -50), txt("no", size: 7pt, fill: c.blue, weight: 600), anchor: "south-east")
  // ssh and curl do not look at it
  arrow((195, -22), (195, -100))
  content((199, -57), txt("not read", size: 7pt, style: "italic"), anchor: "west")
  arrow("q.south", (335, -100))
  content((339, -88), txt("yes", size: 7pt, weight: 600), anchor: "west")

  // layer 2: routing table
  band(-100, -138, x0, x1, "2 · routing table", "kernel, every packet")
  content((265, -119), txt("longest prefix match over unscoped routes", size: 7.5pt, fill: c.ink, weight: 600))

  // interfaces, each owned by one process
  let iy = (-162, -190)
  node((60, iy.at(0)), (190, iy.at(1)), "en10 · USB Ethernet", sub: "192.168.3.212", tone: "phys", name: "en")
  node((210, iy.at(0)), (340, iy.at(1)), "utun9 · Tailscale", sub: "100.101.194.82", tone: "ts", name: "ts")
  node((360, iy.at(0)), (490, iy.at(1)), "utun0 · Shadowrocket", sub: "198.18.0.1 (TUN)", tone: "sr", name: "sr")
  content((x0, -176), head("netif", fill: c.muted), anchor: "west")
  for (x, n) in ((125, "en"), (275, "ts"), (425, "sr")) { arrow((x, -138), n + ".north") }

  // where each interface leads
  let ny = (-214, -242)
  node((60, ny.at(0)), (190, ny.at(1)), "router 192.168.3.1", sub: "LAN, then the ISP", tone: "phys", name: "rt")
  node((210, ny.at(0)), (340, ny.at(1)), "tailscaled", sub: "WireGuard to a peer", tone: "ts", name: "wg")
  node((360, ny.at(0)), (536, ny.at(1)), "Shadowrocket rules", sub: "proxy server or direct", tone: "sr", name: "rules")
  content((x0, -228), head("next", fill: c.muted), anchor: "west")
  arrow("en.south", "rt.north")
  arrow("ts.south", "wg.north")
  arrow("sr.south", (425, ny.at(0)))
  // the proxy hands its requests to the same engine, not to the routing table
  arrow((520, -70), (520, ny.at(0)), color: c.blue, dash: "dashed")
  content((516, -150), txt("own\nsockets", size: 6.8pt, fill: c.blue), anchor: "east")
})

// ============================================================================
// Problem 1: ssh follows the unscoped route out of en10
// ============================================================================

/// Before the fix. An ordinary socket (ssh) matches the unscoped
/// 100.64/10 row and leaves through en10; the router has no route to 100.x.
/// A socket bound to utun9 (nc -b) uses the scoped row; tailscale ping never
/// looks at the table.
#let fig-ssh-before() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  let rows = (
    ("default", "link#30", "UCSg", "utun0"),
    ("default", "192.168.3.1", "UGScIg", "en10"),
    ("10", "192.168.3.1", "UGSc", "en10"),
    ("100.64/10", "192.168.3.1", "UGSc", "en10"),
    ("100.64/10", "link#29", "UCSI", "utun9"),
  )
  let (tx, h) = (138, 16)
  let widths = (70, 74, 56, 42)
  let tx1 = tx + widths.sum()
  let rc(r) = -(r + .5) * h
  content((tx, 24), txt("netstat -rn -f inet, before the fix (excerpt)", size: 7.5pt, fill: c.ink, weight: 700), anchor: "west")
  rtable((tx, 0), rows, widths, hot: (3,), dim: (4,))
  content((tx + 3, -5 * h - 9), txt([`I` = IFSCOPE: only for sockets bound to utun9], size: 6.8pt, fill: c.muted), anchor: "west")

  // ssh: unscoped lookup
  node((0, rc(3) + 13), (112, rc(3) - 13), "ssh a6000-tailscale", sub: "100.125.65.4:22 · timeout", tone: "bad", name: "ssh")
  line((112, rc(3)), (tx - 2, rc(3)), stroke: hot, mark: (end: "stealth", fill: c.orange, scale: .5))
  line((tx1, rc(3)), (402, rc(3)), stroke: hot, mark: (end: "stealth", fill: c.orange, scale: .5))
  node((404, rc(3) + 11), (448, rc(3) - 11), "en10", tone: "hot")
  line((448, rc(3)), (466, rc(3)), stroke: hot, mark: (end: "stealth", fill: c.orange, scale: .5))
  node((468, rc(3) + 13), (540, rc(3) - 13), "router", sub: "192.168.3.1", tone: "hot")
  content((504, rc(3) - 18), align(center, txt([#no no route to 100.x \ packet lost], size: 7pt, fill: c.danger, weight: 600)), anchor: "north")

  // probes that do reach a6000
  let (by, py) = (-128, -160)
  node((404, -118), (540, -150), "Tailscale extension", sub: [WireGuard → a6000 #ok], tone: "ts", name: "ext")
  node((0, by + 11), (112, by - 11), "nc -b utun9 … 22", sub: "connected", tone: "ts", name: "nc")
  line((112, by), (124, by), (124, rc(4)), (tx - 2, rc(4)), stroke: 1.2pt + c.teal, mark: (end: "stealth", fill: c.teal, scale: .5))
  line((tx1, rc(4)), (390, rc(4)), (390, by), (402, by), stroke: 1.2pt + c.teal, mark: (end: "stealth", fill: c.teal, scale: .5))
  content((128, -114), txt("bound socket: scoped row", size: 6.8pt, fill: c.teal), anchor: "west")
  node((0, py + 11), (112, py - 11), "tailscale ping", sub: "pong", tone: "ts", name: "tp")
  arrow((112, py), (402, py), color: c.teal, w: 1.2pt, dash: "dashed")
  content((257, py + 3), txt("sent from inside the extension: no route lookup", size: 6.8pt, fill: c.teal), anchor: "south")
})

// ============================================================================
// Problem 2: the browser hands the request to Shadowrocket's proxy
// ============================================================================

/// After the routing fix. The browser checks the proxy exceptions, finds no
/// 100.64.0.0/10, and asks Shadowrocket, which answers 503. ssh and curl do
/// not read the setting and reach a6000 through utun9.
#let fig-proxy-before() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  let (y1, y2) = (0, -54)
  // browser lane
  node((0, y1 + 13), (118, y1 - 13), "browser", sub: "http://100.125.65.4:5173", name: "br")
  pill((182, y1), [in ExceptionsList?], name: "q", tone: "dark", size: 7pt)
  node((262, y1 + 13), (392, y1 - 13), "Shadowrocket proxy", sub: "127.0.0.1:1082", tone: "hot", name: "px")
  node((424, y1 + 13), (540, y1 - 13), "HTTP 503", sub: "empty body", tone: "bad", name: "r1")
  line("br.east", "q.west", stroke: hot, mark: (end: "stealth", fill: c.orange, scale: .5))
  line("q.east", "px.west", stroke: hot, mark: (end: "stealth", fill: c.orange, scale: .5))
  content((246, y1 + 4), txt("no", size: 7pt, fill: c.orange, weight: 700), anchor: "south")
  line("px.east", "r1.west", stroke: hot, mark: (end: "stealth", fill: c.orange, scale: .5))

  // ssh / curl lane
  node((0, y2 + 13), (118, y2 - 13), "ssh · curl", sub: "same host", name: "cl")
  node((262, y2 + 13), (392, y2 - 13), "routing table", sub: "100.64/10 → utun9", tone: "ts", name: "rt")
  node((424, y2 + 13), (540, y2 - 13), [a6000 #ok], sub: "ssh ok · curl 200", tone: "ts", name: "r2")
  arrow("cl.east", "rt.west", color: c.teal, w: 1.2pt)
  content((190, y2 + 3), txt("system proxy not read", size: 6.8pt, fill: c.teal, style: "italic"), anchor: "south")
  arrow("rt.east", "r2.west", color: c.teal, w: 1.2pt)

  // the exceptions the browser checked
  let ey = -104
  content((0, ey + 16), txt("ExceptionsList (scutil --proxy), before", size: 7.5pt, fill: c.ink, weight: 700), anchor: "west")
  let chips = ("10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16", "198.18.0.0/15", "*.local", "localhost", "…")
  let x = 0
  for ch in chips {
    let w = ch.len() * 4.6 + 12
    rect((x, ey + 8), (x + w, ey - 8), fill: c.panel, stroke: .6pt + c.hair, radius: 2)
    content((x + w / 2, ey), txt(ch, size: 7.5pt, fill: c.ink))
    x += w + 5
  }
  let w = 76
  rect((x + 6, ey + 8), (x + 6 + w, ey - 8), fill: white, stroke: (paint: c.danger, thickness: .9pt, dash: "dashed"), radius: 2)
  content((x + 6 + w / 2, ey), txt("100.64.0.0/10", size: 7.5pt, fill: c.danger, weight: 700))
  content((x + 6 + w / 2, ey - 12), txt("missing", size: 6.8pt, fill: c.danger), anchor: "north")
})

// ============================================================================
// After the fix: where each kind of traffic goes
// ============================================================================

/// One lane per kind of destination: what the proxy layer does with it, the
/// route that matches, and where it leaves the Mac.
#let fig-after() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  let cols = ((0, 104), (128, 252), (276, 400), (424, 540))
  let heads = ("destination", "1 · system proxy", "2 · route", "exit")
  for (i, (a, b)) in cols.enumerate() {
    content(((a + b) / 2, 26), head(heads.at(i), fill: c.muted))
  }
  let lanes = (
    // (cells as (title, sub, tone), arrow colour, arrow width)
    ((("tailnet 100.x", "ssh, browser", "hot"), ("skipped", "100.64.0.0/10, *.ts.net", "ts"), ("100.64/10 → utun9", "UCS: now unscoped", "ts"), ("tailscaled", "WireGuard to peer", "ts")), c.orange, hot-w),
    ((("LAN 192.168.3.x", "e.g. 3090, NAS", "plain"), ("skipped", "192.168.0.0/16", "phys"), ("192.168.3 → en10", "UCS: on-link", "phys"), ("LAN host", "direct over en10", "phys")), c.line, .9pt),
    ((("internet", "browser", "plain"), ("127.0.0.1:1082", "Shadowrocket proxy", "sr"), ("no lookup", "handled by Shadowrocket", "ghost"), ("Shadowrocket", "rules: proxy or direct", "sr")), c.blue, .9pt),
    ((("internet", "ssh, git, other apps", "plain"), ("not read", "app ignores it", "ghost"), ("default → utun0", "Shadowrocket TUN", "sr"), ("Shadowrocket", "rules: proxy or direct", "sr")), c.blue, .9pt),
  )
  for (r, (cells, col, w)) in lanes.enumerate() {
    let y = -r * 44
    for (i, (title, sub, tone)) in cells.enumerate() {
      let (a, b) = cols.at(i)
      node((a, y + 14), (b, y - 14), title, sub: sub, tone: tone, size: 7.8pt)
      if i < 3 {
        line((b, y), (cols.at(i + 1).at(0) - 2, y), stroke: w + col, mark: (end: "stealth", fill: col, scale: .5))
      }
    }
  }
})
