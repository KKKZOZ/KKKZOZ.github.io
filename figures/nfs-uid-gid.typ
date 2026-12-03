// Figures for content/posts/tools/nfs-uid-gid.typ, drawn with cetz.
// One running example: a server exports /home/alice, owned by alice (uid
// 1002) on the server. On the client, uid 1000 is alice and uid 1002 is bob;
// on the server, uid 1000 is dave. The client is on the left, the server on
// the right, and the wire in between. Orange marks the number (or name) the
// figure is about; red marks a refused request.
// Same conventions as /utils/figure.typ: 1pt per unit, y grows upward, < ~560pt wide.

#import "@tola-modules/nasapunk:0.0.0": cetz
#import "@tola-modules/nasapunk:0.0.0": arrow, c, cells, legend, line-swatch, pill, tag, txt

// ============================================================================
// Shared pieces
// ============================================================================

#let txt = txt.with(size: 8pt)
#let head = tag.with(fill: c.ink, size: 7.5pt, weight: 700, tracking: .6pt)
#let hot-w = 1.6pt
#let dashed = (paint: c.grey2, thickness: .8pt, dash: "dashed")

/// A dashed host boundary with its name in the top-left corner.
#let host(x0, y0, x1, y1, name) = {
  import cetz.draw: *
  rect((x0, y0), (x1, y1), fill: none, stroke: dashed, radius: 4)
  content((x0 + 8, y0 - 9), head(name, fill: c.muted), anchor: "west")
}

/// A box from (x0, y0) to (x1, y1) with a bold title and left-aligned lines.
/// A line is a string or (string, colour).
// No `import cetz.draw: *` here: it would shadow `fill` and `stroke`.
#let card(x0, y0, x1, y1, title, lines, fill: white, stroke: .8pt + c.ink, pitch: 12) = {
  let (rect, content) = (cetz.draw.rect, cetz.draw.content)
  rect((x0, y0), (x1, y1), fill: fill, stroke: stroke, radius: 2)
  content((x0 + 7, y0 - 10), txt(title, fill: c.ink, weight: 700), anchor: "west")
  for (i, l) in lines.enumerate() {
    let (body, col) = if type(l) == array { l } else { (l, c.muted) }
    content((x0 + 7, y0 - 24 - i * pitch), txt(body, fill: col, weight: if col == c.muted { 400 } else { 600 }), anchor: "west")
  }
}

/// A two-column name / uid table, as in /etc/passwd; `hot`: rows to highlight.
#let passwd(o, rows, hot: ()) = {
  let (x, y) = o
  cetz.draw.content((x, y + 9), txt("/etc/passwd", size: 7pt), anchor: "west")
  cells((x, y), rows.len(), 2, 50, 15, gap: .8pt, labels: rows,
    paint: (r, k) => if r in hot { c.orange1 } else { c.grey1 },
    ink: (r, k) => if r in hot { c.orange } else { c.ink },
    weight: (r, k) => if r in hot { 700 } else { 400 })
}

// ============================================================================
// One machine: numbers in the check, names for people
// ============================================================================

#let fig-local() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  // process and inode, with the kernel's check between them
  card(0, 0, 160, -62, "process (alice's shell)", ("uid 1002", "gid 1002", "groups 1002, 27"), fill: c.blue1, stroke: .8pt + c.blue)
  card(380, 0, 540, -62, "inode of /home/alice", ("owner 1002", "group 1002", "mode rwxr-x---"))
  pill((270, -24), [permission check], name: "chk", tone: "dark", size: 7.5pt)
  arrow((160, -24), "chk.west")
  arrow((380, -24), "chk.east")
  content((270, -44), txt("uid 1002 = owner → rwx", fill: c.orange, weight: 700))
  // names live in /etc/passwd and only meet the numbers at the edges
  rect((0, -92), (540, -116), fill: c.grey1, stroke: .6pt + c.hair, radius: 2)
  content((8, -104), txt("/etc/passwd", fill: c.ink, weight: 700), anchor: "west")
  content((94, -104), txt("alice:x:1002:1002::/home/alice:/bin/bash", fill: c.ink), anchor: "west")
  arrow((60, -92), (60, -62), dash: "dashed")
  content((66, -77), txt("login: alice → 1002", size: 7pt), anchor: "west")
  arrow((460, -92), (460, -62), dash: "dashed")
  content((454, -77), txt("ls -l: 1002 → alice", size: 7pt), anchor: "east")
  content((270, -77), txt("not consulted by the check", size: 7pt))
})

// ============================================================================
// AUTH_SYS: the call carries the client's numbers
// ============================================================================

#let fig-auth-sys() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  host(0, 0, 140, -178, "client")
  host(400, 0, 540, -178, "server")
  // client
  passwd((20, -38), (("alice", "1000"), ("bob", "1002")), hot: (0,))
  card(12, -92, 128, -140, "alice's shell", (("uid 1000 · gid 1000", c.orange),), fill: c.blue1, stroke: .8pt + c.blue)
  content((70, -158), txt("touch /mnt/alice/x", size: 7pt, fill: c.ink))
  // the RPC call on the wire
  let fx = 160
  let fw = 44
  let fields = ("flavor", "machine", "uid", "gid", "gids")
  let vals = ("AUTH_SYS", "client", "1000", "1000", "1000")
  content((fx, -72), txt("RPC call header · credential", size: 7pt, fill: c.ink, weight: 700), anchor: "west")
  cells((fx, -100), 1, 5, fw, 18, gap: .8pt, labels: (vals,), size: 7pt,
    col-labels: fields.map(f => txt(f, size: 6.5pt)),
    paint: (r, k) => if k == 2 { c.orange1 } else { c.panel },
    ink: (r, k) => if k == 2 { c.orange } else { c.ink },
    weight: (r, k) => if k == 2 { 700 } else { 400 })
  content((fx, -130), txt("then the operation: CREATE dir=fh(/home/alice) name=x", size: 6.5pt), anchor: "west")
  content((fx, -142), txt("no password, no signature: the server believes it", size: 6.5pt, fill: c.ink), anchor: "west")
  arrow((128, -116), (fx - 4, -116))
  arrow((fx + 5 * fw + 4, -116), (412, -116))
  // server
  passwd((420, -38), (("dave", "1000"), ("alice", "1002")), hot: (0,))
  card(412, -92, 528, -140, "/home/alice", ("1002:1002", "rwxr-x---"))
  content((470, -152), txt("1000 = dave: neither", size: 7pt, fill: c.danger, weight: 600))
  content((470, -164), txt("owner nor group → EACCES", size: 7pt, fill: c.danger, weight: 600))
})

// ============================================================================
// Two directions: who is asking (call) vs who owns the file (reply)
// ============================================================================

/// `v4`: NFSv4 with name-based id mapping on, so the reply carries
/// `alice@lab.example` and each end translates it with idmapd.
#let two-lanes(v4: false) = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  host(0, 0, 150, -148, "client")
  host(390, 0, 540, -148, "server")
  let (y1, y2) = (-44, -112)
  content((270, y1 + 26), head("call · who is asking", fill: c.muted))
  content((270, y2 + 26), head("reply · who owns the file", fill: c.muted))
  // the call: the same numbers in both versions
  card(12, y1 + 16, 138, y1 - 16, "alice's shell", ("uid 1000",), fill: c.blue1, stroke: .8pt + c.blue, pitch: 0)
  arrow((138, y1), (402, y1))
  content((270, y1 + 7), txt("AUTH_SYS uid 1000", fill: c.orange, weight: 700))
  card(402, y1 + 16, 528, y1 - 16, "1000 is dave", (("→ EACCES", c.danger),), pitch: 0)
  // the reply: a number in v3, a name in v4
  card(402, y2 + 16, 528, y2 - 16, "/home/alice", ("owner 1002",), pitch: 0)
  arrow((402, y2), (138, y2))
  if v4 {
    content((270, y2 + 7), txt("owner \"alice@lab.example\"", fill: c.orange, weight: 700))
    content((270, y2 - 9), txt("idmapd: 1002 → alice → 1000", size: 7pt))
    card(12, y2 + 16, 138, y2 - 16, "ls -l shows", (("alice  (uid 1000)", c.orange),), pitch: 0)
  } else {
    content((270, y2 + 7), txt("owner 1002", fill: c.orange, weight: 700))
    content((270, y2 - 9), txt("client's passwd: 1002 → bob", size: 7pt))
    card(12, y2 + 16, 138, y2 - 16, "ls -l shows", (("bob  (uid 1002)", c.orange),), pitch: 0)
  }
})

#let fig-v3-lanes() = two-lanes()
#let fig-v4-lanes() = two-lanes(v4: true)

// ============================================================================
// Squashing: the server rewrites the numbers it received
// ============================================================================

#let fig-squash() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  let rows = (("0", "root"), ("1000", "alice"), ("1002", "bob"))
  let opts = ("root_squash (default)", "all_squash,anonuid=1002", "no_root_squash")
  // resulting server uid for (row, option)
  let out = (
    (("65534", "nobody"), ("1002", "alice"), ("0", "root")),
    (("1000", "dave"), ("1002", "alice"), ("1000", "dave")),
    (("1002", "alice"), ("1002", "alice"), ("1002", "alice")),
  )
  let (x0, cw, ch) = (126, 138, 26)
  content((x0 - 10, 14), txt("client sends", size: 7pt), anchor: "east")
  content((x0 + 1.5 * cw, 30), txt("server runs the request as", size: 7pt))
  cells((x0, 0), 3, 3, cw, ch, gap: 1pt,
    labels: (r, k) => {
      let (u, n) = out.at(r).at(k)
      [#u · #n]
    },
    paint: (r, k) => if out.at(r).at(k).at(0) != rows.at(r).at(0) { c.orange1 } else { c.grey1 },
    ink: (r, k) => if out.at(r).at(k).at(0) != rows.at(r).at(0) { c.orange } else { c.ink },
    weight: (r, k) => if out.at(r).at(k).at(0) != rows.at(r).at(0) { 700 } else { 400 },
    row-labels: rows.map(((u, n)) => txt([uid #u (#n)], fill: c.ink)),
    col-labels: opts.map(o => txt(o, size: 7pt, fill: c.ink, weight: 700)))
  legend(x0 - 110, -3 * ch - 18, "rewritten by the export option; gids follow anongid the same way", cetz.draw.rect((x0 - 110, -3 * ch - 14), (x0 - 99, -3 * ch - 22), fill: c.orange1, stroke: none))
})

// ============================================================================
// Kerberos: the server maps a principal, not a number
// ============================================================================

#let fig-krb5() = cetz.canvas(length: 1pt, {
  import cetz.draw: *
  host(0, 0, 540, -72, "client")
  host(0, -100, 540, -172, "server")
  // client chain
  let y1 = -42
  pill((70, y1), [alice · uid 1000], name: "p", tone: "pale", size: 7.5pt)
  pill((232, y1), [/tmp/krb5cc_1000], name: "cc", size: 7.5pt)
  pill((432, y1), [alice\@LAB.EXAMPLE], name: "pr", tone: "orange", size: 7.5pt)
  arrow("p.east", "cc.west")
  arrow("cc.east", "pr.west")
  content(("p.east", 50%, "cc.west"), txt("rpc.gssd", size: 6.5pt), anchor: "south", padding: 3)
  content(("cc.east", 50%, "pr.west"), txt("ticket for", size: 6.5pt), anchor: "south", padding: 3)
  // wire
  arrow((432, y1 - 10), (432, -132 + 10), color: c.orange, w: hot-w)
  content((422, -86), txt("RPCSEC_GSS (sec=krb5): a context, not uid numbers", size: 7pt, fill: c.orange, weight: 600), anchor: "east")
  // server chain
  let y2 = -142
  pill((432, y2), [alice\@LAB.EXAMPLE], name: "sp", tone: "orange", size: 7.5pt)
  pill((248, y2), [local user alice], name: "lu", size: 7.5pt)
  pill((70, y2), [uid 1002 · gid 1002], name: "id", tone: "pale", size: 7.5pt)
  arrow("sp.west", "lu.east")
  arrow("lu.west", "id.east")
  content(("sp.west", 50%, "lu.east"), txt("gssproxy: drop realm", size: 6.5pt), anchor: "south", padding: 3)
  content(("lu.west", 50%, "id.east"), txt("server's passwd", size: 6.5pt), anchor: "south", padding: 3)
  content((70, y2 - 18), txt("= owner of /home/alice → rwx", size: 7pt, fill: c.ink, weight: 600))
})
