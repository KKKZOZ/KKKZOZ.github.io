#import "@tola/source:0.0.0": tola-meta
#import "@tola-modules/nasapunk:0.0.0": callout, fold
#import "/figures/proxy-modes.typ" as fig

#tola-meta((
  title: "系统代理、REDIRECT、TPROXY 与 TUN",
  date: "2026-12-01",
  summary: "从 v2rayA 的一段透明代理说明出发，看看系统代理、Linux 的 REDIRECT / TPROXY / TUN 和 macOS 的 Network Extension 各自怎么接管流量、为什么有的不支持 UDP，以及 Xray 和 v2ray-core 的来历。",
  tags: ("Dev", "Network"),
  series: "代理与网络",
  part: 1,
  weight: 10,
  toc-depth: 2,
))

v2rayA 设置页的“透明代理/系统代理实现方式”下面有一段说明（v2rayA 2.5.16）：

#quote(block: true)[
  tproxy：支持 udp，不支持 docker。redirect：docker 友好，不支持 udp；开启 DNS 接管时，还需要占用本地 53 端口以应对 dns 污染。tun：由核心打开 TUN 设备并接管默认路由；支持 Linux、Windows、macOS 与 UDP，自动排除 v2rayA 与核心自身，并可按进程名排除其他进程。Windows 与 macOS 上直接查询局域网 DNS 的应用仍会绕过它。
]

这段话的每一句都对应一个内核机制。为什么 redirect 不能代理 UDP，却又能接管 53 端口的 DNS？tproxy 和 tun 都支持 UDP，差在哪里？macOS 上没有 iptables，Shadowrocket 又是怎么做的？

先说清楚两个容易混的词。本文里的#strong[内核]只指操作系统内核（Linux 或 macOS 的 kernel），netfilter、路由表、TUN 设备都在里面。#strong[核心]（core）指真正干代理活的那个用户态进程，比如 Xray-core、v2ray-core，或者 v2rayA 自带的 `v2raya_core`：它监听本地端口、接收被截下来的连接、按规则分流，再用 VLESS、Shadowsocks 这些协议把流量发给代理服务器。v2rayA 和 Shadowrocket 的界面只是生成配置、管理核心的外壳。中文社区也常把核心叫“内核”，为了不和操作系统内核混在一起，本文统一叫核心；它们之间的来历放在#link(<sec-core>)[后面一节]。

代理客户端要先把流量拿到手，再弄清它原本要去哪里，几种方式的差别就在这两步上。至于拿到之后怎么发给代理服务器，那是代理协议的事，它决定了 UDP 能不能真正送出去。

= 四种方式一览

把四种方式放在一起对比（@fig-overview 和 @tab-modes），可以看到它们在接管位置、还原原始目的地址以及 UDP 支持上的差异：

#figure(fig.fig-overview(), caption: [四种方式接管流量的位置。系统代理由程序自己连到本地代理端口；REDIRECT 和 TPROXY 在 netfilter 里截下包；TUN 靠路由表把包送进虚拟网卡。]) <fig-overview>

#figure(
  table(
    columns: 5,
    table.header([方式], [在哪里拿到流量], [原始目的地址从哪来], [UDP], [平台]),
    [系统代理], [程序主动连本地代理端口], [程序在 CONNECT / SOCKS5 请求里写明], [只有 SOCKS5 UDP ASSOCIATE，且要程序支持], [Linux、macOS],
    [REDIRECT], [netfilter `nat` 表], [conntrack，`SO_ORIGINAL_DST`], [不支持（DNS 例外）], [Linux],
    [TPROXY], [netfilter `mangle` 表 + 策略路由], [包头没改，socket 的本地地址就是原始目的地址], [支持], [Linux],
    [TUN], [路由表把包送进虚拟网卡], [直接读 IP 包头], [支持], [Linux、macOS],
  ),
  caption: [四种方式在两步上的做法。],
) <tab-modes>

后三种透明代理和系统代理最大的区别，在于程序知不知道代理的存在。系统代理需要程序自己配合；透明代理对程序不可见，所以 `ssh`、游戏、Docker daemon 这类不读代理设置的程序也能照常接管。

= 系统代理：程序自己连代理

系统代理其实只是一份“建议”，程序读到后自己决定要不要用。

- #strong[Linux] 没有统一的系统级设置。命令行工具大多读环境变量，GNOME 程序读 `gsettings` 里的 `org.gnome.system.proxy`。
- #strong[macOS] 的代理设置存在 SystemConfiguration 里，用 `scutil --proxy` 能看到，用 `networksetup -setwebproxy` 能改（v2rayA 在 macOS 上开系统代理时调的就是这个命令）。走 CFNetwork / `URLSession` 的程序会读它，`curl`、`ssh` 不读。

```bash
# Most CLI tools read these; each program decides whether to honour them.
# v2rayA listens on 20170 (SOCKS5) and 20171 (HTTP) by default.
export http_proxy=http://127.0.0.1:20171
export https_proxy=http://127.0.0.1:20171
export all_proxy=socks5h://127.0.0.1:20170
export no_proxy=localhost,127.0.0.1,192.168.0.0/16
```

程序连上代理端口后，用代理协议告诉它目标是谁：

- #strong[HTTP 代理]：`CONNECT github.com:443`，之后这条 TCP 连接就变成一条透明隧道。HTTP 代理只能承载 TCP。
- #strong[SOCKS5]：除了 `CONNECT`，还有一个 `UDP ASSOCIATE` 命令（RFC 1928）。程序先在 TCP 控制连接上申请，代理回复一个 UDP 中继端口，之后程序把每个 UDP 包加上 `[目标地址|端口]` 头发到这个端口（@fig-socks）。

很多本地代理把两种协议放在同一个端口上。这台 Mac 上 Shadowrocket 的 `127.0.0.1:1082` 就同时支持两种协议：

```bash
$ curl -s -o /dev/null -w '%{http_code}\n' -x http://127.0.0.1:1082 https://www.google.com/generate_204
204
$ curl -s -o /dev/null -w '%{http_code}\n' --socks5-hostname 127.0.0.1:1082 https://www.google.com/generate_204
204
```

#figure(fig.fig-socks(), caption: [SOCKS5 的两种命令。`CONNECT`（第 1–3 步）承载一条 TCP 连接；`UDP ASSOCIATE`（第 4–8 步）先在 TCP 上申请中继端口，之后每个 UDP 包都带着目标地址发过去，控制连接一断，中继也就结束。]) <fig-socks>

所以系统代理在原理上能代理 UDP，实际上几乎只代理 TCP：要用 UDP ASSOCIATE，程序得自己实现它，而常见程序很少这样做。浏览器就是这样，配了代理之后会放弃跑在 UDP 上的 QUIC（HTTP/3），退回 TCP 上的 HTTP/2。

= Linux 透明代理的基础：netfilter

与系统代理不同，透明代理不要求应用程序做任何配合：程序不知道代理的存在，照常直接往目标地址（比如 `140.82.112.3:443` 或 `8.8.8.8:53`）发包，代理对程序来说是“透明”的。要做到这一点，必须在内核层面把对应流量拦截下来，重定向给本机的代理核心。

这也带来了透明代理必须解决的三个难点，后面 REDIRECT、TPROXY 和 TUN 的差别全都在这里：

- #strong[怎么截住流量]：既要接管本机程序发出的包，在网关或宿主机场景下还要接管局域网设备、Docker 容器转发进来的包。
- #strong[怎么还原原始目的地址]：系统代理里，程序会在 `CONNECT` 或 SOCKS5 握手时明确把目标地址告诉核心；透明代理里程序什么都没说，核心拿到被截下来的连接或数据包后，必须有办法知道它原本要去哪——尤其是无连接的 UDP。
- #strong[怎么防止环路]：核心自己也是本机上的进程，它发往远端代理服务器的连接不能再被同一套机制截回给自己。

在 Linux 上，REDIRECT 和 TPROXY 都借助内核的 netfilter 框架解决这三个问题，TUN 则绕开 netfilter，改走虚拟网卡和路由表。下面先看 netfilter。

netfilter 是 Linux 内核网络协议栈里的一套钩子框架（从 2.4 内核起内置）。它在数据包经过协议栈的五个固定位置埋下钩子（hook）：每个包走到这里时，内核依次调用挂在上面的回调函数，决定放行、丢弃，还是改写后再继续传递。连接跟踪（conntrack）、防火墙和 NAT 都基于这套钩子工作。

`iptables` 和 `nftables` 是构建在 netfilter 之上的两代规则系统，各自包含内核里的规则引擎和用户态的命令行工具（`iptables` / `nft`）：

- #strong[iptables] 是传统实现，按“表 → 链 → 规则”组织。平时敲 `iptables` 命令只是把规则写进内核，命令执行完进程就退出，真正逐包匹配和执行的是内核；重启后内存里的规则会清空，所以发行版常用 `iptables-persistent`、`firewalld` 在开机时重新加载。
- #strong[nftables] 是新一代替代方案，同样挂在 netfilter 的五个钩子上，但用一套统一的内核引擎取代了分散的 `iptables` / `ip6tables` / `arptables`。现在很多发行版里的 `iptables` 命令其实是 `iptables-nft` 兼容层，接受旧语法，底层写进内核的已经是 nftables 规则。v2rayA 两种后端都支持。

这一套有几个固定的名词，后面会反复用到：

#figure(
  table(
    columns: 3,
    table.header([名词], [是什么], [例子]),
    [链（chain）], [对应内核里的钩子位置，决定规则在包的哪一段路程上生效], [`PREROUTING`、`INPUT`、`FORWARD`、`OUTPUT`、`POSTROUTING`],
    [表（table）], [按用途给规则分组，同一条链上不同表的规则按固定顺序执行，各表能用的动作也不同], [`raw`、`mangle`、`nat`、`filter`],
    [规则（rule）], [一个匹配条件加一个目标], [`-p tcp -d 192.168.0.0/16 -j RETURN`],
    [目标（target）], [匹配成功后对包做什么，写在 `-j` 后面], [`ACCEPT`、`DROP`、`RETURN`、`MARK`、`DNAT`、`MASQUERADE`、`REDIRECT`、`TPROXY`],
  ),
  caption: [netfilter / iptables 的几个基本名词。],
) <tab-netfilter-terms>

四张表里，平时写防火墙用得最多的是 `filter`（决定放行还是丢弃），透明代理主要用到 `nat` 和 `mangle`：

- #strong[`nat` 表]专门用来改写包的源或目的地址和端口（`DNAT`、`SNAT`、`REDIRECT`）。它依赖连接跟踪，#strong[只对每条连接的第一个包做匹配]，后续的包按记录好的映射自动改写。
- #strong[`mangle` 表]用来修改包的附加属性（如内核标记 `MARK`、TTL），也承载不改地址的 `TPROXY`。它#strong[逐包执行]——每个经过的包都会按规则匹配一遍；而且在 `OUTPUT` 链的 `mangle` 表里修改了标记后，内核会重新查一次路由，后面的 TPROXY 正是靠这一点让本机流量绕回 `PREROUTING`。

所以“REDIRECT 和 TPROXY 都是 netfilter 的规则目标”的意思是：它们是写在 `-j` 后面的两种动作，分别由内核模块 `xt_REDIRECT` 和 `xt_TPROXY` 实现，只能放在特定的表和链里。先看包在内核里怎么走（@fig-netfilter）：

- #strong[本机程序发出的包]从 `OUTPUT` 链进入，经过路由后从 `POSTROUTING` 出去。
- #strong[从别处进来的包]（局域网里把本机当网关的机器、`docker0` 上的容器）从 `PREROUTING` 进入，路由判断后要么交给本机（`INPUT`），要么转发（`FORWARD`）。

#figure(fig.fig-netfilter(), caption: [Linux 上一个包经过的 netfilter 链，以及两种规则能放的位置。大写的灰色方框是 netfilter 的五个钩子，也就是链，规则只能挂在这里；虚线框是内核的路由判断，属于路由子系统，不能挂规则，但它的结果受规则影响（比如改了标记就会重新查路由）；白色方框是程序、主机和网卡。REDIRECT 在 `nat` 表的 `OUTPUT` 和 `PREROUTING` 都能用；TPROXY 只能放在 `mangle` 表的 `PREROUTING`，所以本机流量要先打上标记，靠策略路由经 `lo` 绕回 `PREROUTING`（橙色）。核心自己的连接带着标记 255，被规则跳过。]) <fig-netfilter>

防环路在两种方式里的做法一样：让核心给自己的 socket 打上 `SO_MARK`（Xray 里是 `sockopt.mark: 255`），规则遇到这个标记就直接放行，避免核心发往代理服务器的连接再被截回来；同时把局域网、保留地址和代理服务器自己的 IP 排除掉。

== REDIRECT：改写目的地址

REDIRECT 属于 NAT（Network Address Translation，网络地址转换）。NAT 就是在包经过时改写 IP 头里的地址和端口，按改的是哪一端分两种：

- #strong[DNAT]（Destination NAT）改#strong[目的]地址，在包刚进来、还没查路由时做，所以放在 `PREROUTING`（本机发出的包放在 `OUTPUT`）。目的地址变了，后面的路由判断会按新地址把包送走。Docker 的 `-p 8080:80` 就是一条 DNAT：发到宿主机 8080 端口的包，目的地址被改成容器的 `172.17.0.2:80`。
- #strong[SNAT]（Source NAT）改#strong[源]地址，在包即将离开、路由已经定了之后做，放在 `POSTROUTING`。家用路由器把内网的 `192.168.x.x` 换成自己的公网地址就是 SNAT；`MASQUERADE` 是它的一个变体，自动取出口网卡当前的地址，适合地址会变的拨号或 DHCP 网络，Docker 容器出网用的就是它。

NAT 离不开 conntrack（连接跟踪）。`nat` 表的规则只拿每条连接的#strong[第一个包]去匹配，匹配到之后，conntrack 把“原地址 ↔ 新地址”的映射记下来；这条连接后续的包直接按映射改写，回程的包则反向改写回去，不再查规则。所以发起连接的一方完全察觉不到地址被改过。

@fig-conntrack 用一条被 REDIRECT 的 TCP 连接把这个过程按包画了出来：

#figure(fig.fig-conntrack(), caption: [一条连接在 conntrack 里只有一个条目。第一个包查 `nat` 表、命中 REDIRECT，把改写记进条目（1）；之后的包和回包都只查条目，按 ORIGINAL 方向改目的地址、按 REPLY 方向改回源地址（2、3）；核心用 `SO_ORIGINAL_DST` 查的也是这个条目（4）。底部是条目本身，REPLY 一行的源地址和端口（橙色）和 ORIGINAL 倒过来不一样，这就是内核知道“这条连接被改过”的依据。]) <fig-conntrack>

REDIRECT 是一种特殊的 DNAT：它不需要指定新地址，而是固定把目的地址改成#strong[本机]（本机发出的包改成 `127.0.0.1`，转发进来的包改成收到它的那块网卡的地址），只改端口。

```bash
# 目标：把 TCP 交给核心的端口，但放过核心自己的流量和局域网。
# 参数说明：-t nat 操作 nat 表；-N 新建一条链；-A 往链末尾追加一条规则；
# -j 指定匹配后执行的动作（target）。

# 在 nat 表里新建一条自定义链 PROXY。
# 下面要把同一组规则同时挂到 OUTPUT 和 PREROUTING 上，单独建链方便复用
iptables -t nat -N PROXY

# 带标记 255 的包是核心自己发的（对应 Xray 的 sockopt.mark: 255）。
# RETURN 表示跳出 PROXY 链、不做处理，免得核心连代理服务器的连接又被截回给自己
iptables -t nat -A PROXY -m mark --mark 255 -j RETURN

# 目的地址在局域网（192.168.0.0/16）的包直接放行，不交给核心
iptables -t nat -A PROXY -d 192.168.0.0/16 -j RETURN

# 其余所有 TCP 包：目的地址改成本机的 12345 端口，也就是核心监听的端口。
# UDP 不匹配这一条，原样放过
iptables -t nat -A PROXY -p tcp -j REDIRECT --to-ports 12345

# 把 PROXY 链挂到 OUTPUT：本机程序发起的连接都会经过它
iptables -t nat -A OUTPUT -j PROXY

# 再挂到 PREROUTING：处理从别的机器进来的包
# （把本机当网关的局域网设备、docker 容器）
iptables -t nat -A PREROUTING -j PROXY
```

#figure(fig.fig-redirect-rules(), caption: [这六条命令在包路径上的位置。①建一条空链 `PROXY`；②③④往链里依次加规则，包从上往下逐条匹配，命中第一条就停下：带标记 255 的和发往局域网的 `RETURN`，回到调用它的链照常走；其余 TCP 被 REDIRECT 到核心的 12345 端口；UDP 三条都不匹配，走到链末尾同样回去。⑤⑥把 `PROXY` 挂到 `OUTPUT` 和 `PREROUTING` 上，在这之前没有任何包会进入 `PROXY`。]) <fig-redirect-rules>

```json
{
  "port": 12345,
  "protocol": "dokodemo-door",
  "settings": { "network": "tcp", "followRedirect": true },
  "streamSettings": { "sockopt": { "tproxy": "redirect" } }
}
```

包头被改写之后，核心收到的连接目的地址是 `127.0.0.1:12345`。原来的目的地址只留在 conntrack（连接跟踪表）里。核心 `accept()` 拿到连接后，调用 `getsockopt(fd, SOL_IP, SO_ORIGINAL_DST, ...)`，内核按这条连接去 conntrack 里查，把改写前的地址返回给它。回程的包由 conntrack 反向改写，程序看到的回复仍然来自 `140.82.112.3`。

UDP 的问题就出在这一步。`SO_ORIGINAL_DST` 是按一条已连接的 TCP socket 去查的，而 UDP 没有“连接”：所有 UDP 包都送到同一个监听 socket 上，`recvfrom()` 只告诉核心包从哪来，不告诉它原本要去哪。核心收到一个 DNS 包，却不知道它原本是发给 `8.8.8.8` 还是 `1.1.1.1` 的。

但有一种 UDP 不在乎原始目的地址：DNS。不管程序问的是哪个 DNS 服务器，本地 DNS 模块都可以直接回答。所以 v2rayA 在 redirect 模式下开启 DNS 接管时，会把 UDP 53 重定向到本地 53 端口，这就是说明里“需要占用本地 53 端口”的原因。其他 UDP 流量（QUIC、游戏）在 redirect 模式下不经过代理。

至于说明里的“docker 友好”，和 `nat` 表只看每条连接的第一个包有关，放到后面的 #link(<sec-docker>)[Docker 一节]再讲。

== TPROXY：不改包，换 socket

REDIRECT 的局限来自“改写目的地址”本身：原地址丢在包头之外，只能按连接去 conntrack 里查，所以无连接的 UDP 走不通。TPROXY（Transparent Proxy）反过来做——#strong[不改包头]，直接把目的地址原本不是本机的包（比如发往 `8.8.8.8:53`）交给本机监听在某个端口上的 socket。

正常情况下，内核看到一个目的地址不是本机的包，不会把它交给本地 socket，而是按路由表转发出去。要让“不改包头却送进本机”成立，需要三件事配合：

+ #strong[用策略路由把包判定为本机流量]：包在路由判断时，必须被认作发给本机的，内核才会走 `INPUT` 把它交给本地 socket，而不是走 `FORWARD` 转发出去。做法是给需要代理的包打上一个内核标记（`fwmark`，下面用 `1`），再用 `ip rule` 规定带这个标记的包改查 100 号路由表；表里只有一条路由 `local 0.0.0.0/0 dev lo`，把任意目的地址都当成本机地址，经回环接口 `lo` 投递。
+ #strong[在 `PREROUTING` 里用 TPROXY 指定目标 socket]：TPROXY 只能挂在 `mangle` 表的 `PREROUTING` 链上，命中后不改包头，直接把包绑定到核心监听的 12345 端口，同时打上标记 `1`，让紧接着的路由判断按 100 号表把它送进本机。核心那一侧的监听 socket 要打开 `IP_TRANSPARENT` 选项，内核才允许它收发不属于本机地址的包。
+ #strong[本机流量先在 `OUTPUT` 打标记，经 `lo` 绕回 `PREROUTING`]：从局域网设备或容器进来的包天然经过 `PREROUTING`，但本机程序发出的包只走 `OUTPUT`，不经过 `PREROUTING`。所以本机流量要在 `OUTPUT` 的 `mangle` 表里先打上标记 `1`；`mangle` 表改完标记后内核会重新查一次路由，命中的还是 100 号表的 `local 0.0.0.0/0 dev lo`，包从 `lo` 发出再从 `lo` 收进来，这一圈之后就进了 `PREROUTING`，再由同一条 TPROXY 规则交给核心。

#callout(kind: "info", title: "为什么不能省掉第一步？")[
  单看目的，第二步在 `PREROUTING` 里把包交给核心，第三步让本机流量绕进 `PREROUTING`，似乎已经够了。但没有第一步，后两步都会卡住：

  - #strong[第二步卡在路由判断]：`TPROXY` 不改目的 IP，只把包绑定到核心的 socket 并打上 `mark 1`。包离开 `PREROUTING` 查主路由表时，目的地址仍然不是本机，内核会把它送去 `FORWARD` 转发走，根本进不了 `INPUT`。
  - #strong[第三步卡在不会自己拐弯]：`OUTPUT` 里的规则只做了 `MARK --set-mark 1`，贴一个数字标签本身并不会让包走 `lo`。

  第一步的策略路由（`fwmark 1 → 100 号表 → local 0.0.0.0/0 dev lo`）一次解决这两个问题：后两步只负责给包贴 `mark 1`，第一步决定内核见到 `mark 1` 后怎么拐弯——在 `PREROUTING` 之后把它送进 `INPUT`，在 `OUTPUT` 之后把它经 `lo` 绕回 `PREROUTING`。
]

这三部分在包路径上的位置见 @fig-tproxy-rules（分别标为 `PART 1`–`PART 3`）；如果想逐条对照具体写法，可以展开图后的 13 条命令，和图中的圆圈编号 ①–⑬ 一一对应。

#figure(fig.fig-tproxy-rules(), caption: [TPROXY 的三个部分在包路径上的位置，圆圈编号 ①–⑬ 与下方折叠代码中的命令顺序一致。`PART 1`（①②）是策略路由：带标记 1 的包查 100 号表，被当成发给本机。`PART 2`（③–⑦）建 `XRAY` 链并挂到 `PREROUTING`：别的机器进来的 TCP、UDP 被 TPROXY 交给 12345 端口上的核心，同时打上标记 1，于是路由判断为本机，经 `INPUT` 送到核心。`PART 3`（⑧–⑬）建 `XRAY_SELF` 链并挂到 `OUTPUT`：本机程序的包只被打上标记 1，重新查路由时被 ①② 送到 `lo`，从 `lo` 收进来后经过 `PREROUTING`，再由 ⑤⑥ 交给核心（橙色）。带标记 255 的核心自身流量和发往局域网的包在各自链里 `RETURN`，照常发出。]) <fig-tproxy-rules>

#fold(title: [完整的 13 条 TPROXY 配置命令（对应图中 ①–⑬）])[
```bash
# 第一部分（PART 1，①–②）：策略路由，让带标记 1 的包被当成发给本机的包。

# ① 凡是带标记（fwmark）1 的包，不查主路由表，改查 100 号路由表
ip rule add fwmark 1 table 100

# ② 100 号表里只有一条路由：任何目的地址（0.0.0.0/0）都算“本机地址”，经 lo 投递。
# 于是包不会被转发出去，而是交给本机上的某个 socket
ip route add local 0.0.0.0/0 dev lo table 100

# 第二部分（PART 2，③–⑦）：处理从别的机器进来的流量（局域网设备、容器），TCP 和 UDP 都交给核心。
# TPROXY 只能用在 mangle 表的 PREROUTING 链里，所以这里用 -t mangle。

# ③ 在 mangle 表里新建一条自定义链 XRAY
iptables -t mangle -N XRAY

# ④ 目的地址在局域网的包照常处理，不交给核心
iptables -t mangle -A XRAY -d 192.168.0.0/16 -j RETURN

# ⑤ 其余 TCP 包：不改包头，直接交给 12345 端口上的 socket（核心）；
# 同时打上标记 1，让上面的 ip rule 把它路由到本机，而不是转发出去
iptables -t mangle -A XRAY -p tcp -j TPROXY --on-port 12345 --tproxy-mark 1

# ⑥ UDP 同样处理。这正是 REDIRECT 做不到的
iptables -t mangle -A XRAY -p udp -j TPROXY --on-port 12345 --tproxy-mark 1

# ⑦ 把 XRAY 链挂到 PREROUTING：别的机器进来的包，
# 以及下面经 lo 绕回来的本机包，都从这里进入
iptables -t mangle -A PREROUTING -j XRAY

# 第三部分（PART 3，⑧–⑬）：处理本机程序发出的流量。先打标记，让它经 lo 绕回 PREROUTING。

# ⑧ 再建一条链，专门处理本机程序发出的包
iptables -t mangle -N XRAY_SELF

# ⑨ 核心自己的 socket 带标记 255，放过它，避免形成环路
iptables -t mangle -A XRAY_SELF -m mark --mark 255 -j RETURN

# ⑩ 发往局域网的包直接发出
iptables -t mangle -A XRAY_SELF -d 192.168.0.0/16 -j RETURN

# ⑪ 其余 TCP 包打上标记 1。标记变了，内核会重新查一次路由：
# ip rule 把它送进 100 号表，包从 lo 发出又从 lo 收进来，这次就经过 PREROUTING 了
iptables -t mangle -A XRAY_SELF -p tcp -j MARK --set-mark 1

# ⑫ UDP 同样打标记
iptables -t mangle -A XRAY_SELF -p udp -j MARK --set-mark 1

# ⑬ 把 XRAY_SELF 链挂到 OUTPUT：本机程序发出的包都从这里开始
iptables -t mangle -A OUTPUT -j XRAY_SELF
```
]

包原封不动到了核心的 `IP_TRANSPARENT` socket 上，原始目的地址的获取方式也因此变得简单（@fig-redirect-tproxy）：

- #strong[TCP]：`accept()` 出来的 socket，本地地址就是原始目的地址，`getsockname()` 即可。
- #strong[UDP]：给监听 socket 打开 `IP_RECVORIGDSTADDR`，每个包都通过 `recvmsg()` 的辅助数据带上原始目的地址。回复时，核心新建一个 `IP_TRANSPARENT` socket 并绑定到 `8.8.8.8:53` 上发出去，程序看到的回复就像真的来自 `8.8.8.8`。

#figure(fig.fig-redirect-tproxy(), caption: [REDIRECT 改写了包的目的地址，原始地址只留在 conntrack 里，按连接查询，所以只适合 TCP；TPROXY 不改包头，原始地址随 socket 或随每个 UDP 包一起交给核心。]) <fig-redirect-tproxy>

代价是配置麻烦不少：内核得有 `xt_TPROXY` 模块，进程需要 `CAP_NET_ADMIN` 权限，还得配策略路由，排除规则也要在 `PREROUTING` 和 `OUTPUT` 里各写一份。

== TUN：内核把包交给用户态

TUN 不碰 netfilter。核心创建一块虚拟网卡（Linux 上打开 `/dev/net/tun`，macOS 上是 `utun`），再加一条默认路由指向它。之后所有按路由表走的包，内核都写进这块网卡，核心从文件描述符上 `read()` 出完整的 IP 包（@fig-tun）。

#figure(fig.fig-tun(), caption: [TUN 模式的数据路径。程序的包经内核协议栈和路由表进入 `tun0`，核心读出原始 IP 包，用用户态 TCP/IP 协议栈还原成连接，再从绑定到物理网卡的 socket 发出，绕开指向 `tun0` 的默认路由。]) <fig-tun>

因为拿到的是原始 IP 包，这种做法有三个直接后果：

- #strong[原始目的地址就在包头里]：TCP、UDP 都一样，不需要额外的内核查询。
- #strong[核心要自己实现一套 TCP/IP 协议栈]：读到的是一个个 IP 包，得把 TCP 的握手、重传、窗口在用户态重新跑一遍，才能还原出一条字节流交给代理协议。常见实现有 gVisor 的 netstack 和 lwIP，这也是 TUN 比 TPROXY 多出来的开销。
- #strong[防环路靠绑定网卡]：核心自己的连接要绑到物理网卡上（Linux 用 `SO_BINDTODEVICE`，macOS 用 `IP_BOUND_IF`），走那块网卡的 scoped 路由，而不是指向 `tun0` 的默认路由。这和本系列#link("/posts/tools/tailscale-shadowrocket/")[第三篇]里 `nc -b utun9` 的原理一样。v2rayA 说明里的“自动排除 v2rayA 与核心自身，并可按进程名排除其他进程”，做的就是这件事。

说明最后一句“Windows 与 macOS 上直接查询局域网 DNS 的应用仍会绕过它”，原因也在路由表：局域网网段会被排除在 TUN 路由之外（就像 Shadowrocket 的 `tun-excluded-routes`），程序直接问 `192.168.3.1:53` 时，包按更具体的局域网路由走物理网卡，根本不进 `tun0`。

v2rayA 2.5.16 自带的核心 `v2raya_core` 基于 Xray-core 26.10.31，里面就有 `proxy/tun` 这个模块，由核心自己打开 TUN 设备、自己装路由。

= macOS：Network Extension 与 MacPacketTunnel

macOS 没有 netfilter。BSD 系的 `pf` 防火墙能做类似 REDIRECT 的 `rdr`，原始目的地址通过 `/dev/pf` 的 `DIOCNATLOOK` 查询，mitmproxy 的透明模式就用它，但代理客户端很少走这条路。Apple 提供的正式接口是 #strong[Network Extension（NE）] 框架，和代理相关的主要有两种：

- #strong[Packet Tunnel Provider]：系统给扩展一块 `utun`，扩展收发 IP 包，本质上就是 TUN。Shadowrocket、Tailscale 都用它。
- #strong[Transparent Proxy Provider]：系统按“流”（一条 TCP 连接或一组 UDP 收发）把流量交给扩展，扩展拿到的不是 IP 包。

== MacPacketTunnel 是什么

Shadowrocket 的主程序只负责界面和配置，真正处理流量的是装在 `Shadowrocket.app/Contents/PlugIns/` 里的一个 app extension。看它的 `Info.plist`：

```bash
$ plutil -p /Applications/Shadowrocket.app/Contents/PlugIns/MacPacketTunnel.appex/Contents/Info.plist | grep -A2 NSExtensionPoint
    "NSExtensionPointIdentifier" => "com.apple.networkextension.packet-tunnel"
    "NSExtensionPrincipalClass" => "DLWPacketTunnelProvider"
```

扩展点 `com.apple.networkextension.packet-tunnel` 说明它是一个 Packet Tunnel Provider，入口类 `DLWPacketTunnelProvider` 是 `NEPacketTunnelProvider` 的子类。在系统看来，它是一个 VPN：

```bash
$ scutil --nc list
* (Connected)  D7A8C1EB-...  VPN (com.liguangming.Shadowrocket) "Shadowrocket"  [VPN:com.liguangming.Shadowrocket]
* (Connected)  1CFE89DF-...  VPN (io.tailscale.ipn.macsys)      "Tailscale"     [VPN:io.tailscale.ipn.macsys]
$ scutil --nc show "Shadowrocket" | grep NEProvider
  NEProviderBundleIdentifier : com.liguangming.Shadowrocket.PacketTunnel
```

所以它会出现在“系统设置 → VPN”里。点“连接”之后，扩展进程不是由 Shadowrocket 主程序启动的：它的父进程是 `launchd`（PID 1），由系统的 Network Extension 子系统（`nesessionmanager` 等守护进程）按这份 VPN 配置拉起，以当前用户身份运行。

```bash
$ ps -axo pid,ppid,user,comm | grep -E 'nesessionmanager|MacPacketTunnel'
  398     1 root     /usr/libexec/nesessionmanager
22336     1 kkkzoz   /Applications/Shadowrocket.app/Contents/PlugIns/MacPacketTunnel.appex/Contents/MacOS/MacPacketTunnel
```

Tailscale 的独立版用的是另一种打包方式：system extension（`systemextensionsctl list` 里能看到 `io.tailscale.ipn.macsys.network-extension`），由系统而不是 App Store 的 app extension 机制管理，但提供的同样是 packet tunnel。

== 一个扩展进程，两个入口

用 `lsof` 看这个进程打开的东西：

```bash
$ lsof -nP -p 22336
... TCP 127.0.0.1:1082 (LISTEN)
... systm [ctl com.apple.net.utun_control id ...]
... /Users/kkkzoz/Library/Group Containers/group.com.liguangming.Shadowrocket/default.db.rule
... MacPacketTunnel.appex/Contents/Resources/GeoLite2-Country.mmdb
```

- `127.0.0.1:1082` 是那个 HTTP + SOCKS5 混合端口，系统代理指向的就是它。
- `utun_control` 是 `utun` 的控制 socket，也就是 `utun0` 背后的文件描述符。NE 给扩展的 `packetFlow`（`readPackets` / `writePackets`）读写的就是它。
- 规则库放在 App Group 共享容器里，主程序写配置、扩展读配置；`GeoLite2` 数据库用于 `GEOIP` 规则。

也就是说，Shadowrocket 的系统代理和 TUN 其实是同一个进程里的两个入口，后面接的是同一套规则引擎（@fig-mac-ne）。

#figure(fig.fig-mac-ne(), caption: [Shadowrocket 在 macOS 上的结构。浏览器读系统代理，经回环地址连到扩展的 1082 端口；其他程序的包按路由表进入 `utun0`，由扩展通过 `packetFlow` 读出；两条路汇到同一个规则引擎。路由、DNS 和系统代理都是扩展通过 `NEPacketTunnelNetworkSettings` 交给 macOS 去设置的；扩展自己发出的连接不会再进自己的隧道。]) <fig-mac-ne>

== 路由、DNS、系统代理是谁设的

扩展启动时，会构造一个 `NEPacketTunnelNetworkSettings` 交给 `setTunnelNetworkSettings()`，macOS 按它去改路由表、DNS 和代理设置。Shadowrocket 是闭源的，我看不到它填了什么，但从外部看到的现象和这个 API 的字段一一对应：

#figure(
  table(
    columns: 3,
    table.header([NE 字段], [Shadowrocket 配置], [这台 Mac 上看到的]),
    [`NEIPv4Settings.addresses`], [TUN 地址], [`utun0` 上的 `198.18.0.1`],
    [`includedRoutes`], [默认路由], [`default → utun0`（`UCSg`）],
    [`excludedRoutes`], [`tun-excluded-routes`], [`10/8`、`192.168/16` 等 `→ 192.168.3.1 en10`（`UGSc`）],
    [`NEDNSSettings`], [Shadowrocket 的 DNS 地址], [`scutil --dns` 里绑定 `utun0` 的 `198.18.0.2`],
    [`NEProxySettings`], [HTTP 代理端口], [`scutil --proxy` 里的 `127.0.0.1:1082`],
    [`NEProxySettings.exceptionList`], [`skip-proxy`], [`scutil --proxy` 里的 `ExceptionsList`],
  ),
  caption: [`NEPacketTunnelNetworkSettings` 的字段、对应的 Shadowrocket 配置，以及本机能观察到的结果。],
) <tab-ne>

这也解释了#link("/posts/tools/tailscale-shadowrocket/")[第三篇]里会遇到的两个现象：`tun-excluded-routes` 会变成经物理网关的路由，`skip-proxy` 会变成系统代理的例外列表。它们都是同一个扩展通过同一次调用交给 macOS 的。

扩展自己发往代理服务器的连接，NE 不会把它们再送回这条隧道，所以不需要像 Linux TUN 那样手动绑定网卡。

== v2rayA 在 macOS 上

v2rayA 在 macOS 上没有 tproxy 和 redirect（它们依赖 iptables），只有系统代理和 TUN 两种：

- #strong[系统代理]：用 `networksetup -setwebproxy` 等命令改系统设置，指向核心的端口。
- #strong[TUN]：不经过 Network Extension，而是以 root 身份运行的核心直接打开 `utun` 并调用 `route` 命令装路由。`v2raya_core` 里能看到 `buildDarwinSystemRoutes`、`execDarwinRoute` 这样的函数名。

两种做法的区别在于谁管理这块网卡：NE 的 `utun` 由系统按 VPN 配置管理，会出现在“系统设置 → VPN”里；v2rayA 的 `utun` 由一个 root 守护进程自己管理，系统并不把它当作 VPN。

= Docker：容器和 daemon 分开看 <sec-docker>

Docker 上的流量要分成两类，因为它们进入内核的位置不同（@fig-docker-path）：

- #strong[dockerd]（拉镜像、推镜像、`docker login`）是宿主机上的一个普通进程，由 systemd 启动。它的包和本机其他程序一样从 `OUTPUT` 进入。
- #strong[bridge 网络里的容器]（默认网络、`docker build` 里的 `RUN`）有自己的网络命名空间。它的包经 veth 和 `docker0` 网桥进入宿主机，从 `PREROUTING` 进入，再被转发（`FORWARD`），最后在 `POSTROUTING` 被 `MASQUERADE` 改成宿主机的源地址。`--network host` 的容器没有自己的命名空间，行为和宿主机进程一样。

#figure(fig.fig-docker-path(), caption: [Linux 宿主机上 Docker 流量的两条入口。dockerd 从 `OUTPUT` 进入（蓝），bridge 容器经 `docker0` 从 `PREROUTING` 进入（橙）。用 `-p` 暴露的端口，容器的回包同样经过 `PREROUTING`。]) <fig-docker-path>

#figure(fig.fig-docker-matrix(), caption: [四种方式对三类 Docker 流量的效果。透明代理对 dockerd 和 host 网络的容器都不需要任何 Docker 侧设置；系统代理三类都要单独配置。]) <fig-docker-matrix>

== 系统代理：三类都要单独配

系统代理对 Docker 几乎都不生效，原因各不相同：

- #strong[dockerd] 由 systemd 启动，不继承你 shell 里的 `http_proxy`。要在 systemd 的 drop-in 里设环境变量，或者写进 `/etc/docker/daemon.json` 的 `proxies`：

```bash
# /etc/systemd/system/docker.service.d/http-proxy.conf
[Service]
Environment="HTTP_PROXY=http://127.0.0.1:20171"
Environment="HTTPS_PROXY=http://127.0.0.1:20171"
Environment="NO_PROXY=localhost,127.0.0.1"
```

- #strong[bridge 容器]不继承宿主机的环境变量。`~/.docker/config.json` 的 `proxies` 字段会让 docker CLI 在创建容器和构建镜像时把 `HTTP_PROXY` 等变量注入进去。注意代理地址不能写 `127.0.0.1`：在容器里它指向容器自己。要写宿主机在 `docker0` 上的地址（默认 `172.17.0.1`），或者用 `--add-host=host.docker.internal:host-gateway`。同时代理要监听在 `0.0.0.0` 而不是只监听回环地址；v2rayA 默认生成的入站就监听 `0.0.0.0`。

```json
{
  "proxies": {
    "default": {
      "httpProxy": "http://172.17.0.1:20171",
      "httpsProxy": "http://172.17.0.1:20171",
      "noProxy": "localhost,127.0.0.1,172.16.0.0/12"
    }
  }
}
```

- #strong[host 网络的容器]共享宿主机的回环地址，`127.0.0.1` 可以用，但环境变量仍要自己传进去。

== REDIRECT：为什么“docker 友好”

REDIRECT 下三类流量都能被接管：dockerd 在 `OUTPUT`，容器在 `PREROUTING`，都不需要改 Docker 的任何配置。代价是只有 TCP，容器里的 UDP（包括发往外部 DNS 的查询，除非开了 DNS 接管）直接出去。

“友好”的关键在于：#strong[`nat` 表只对每条连接的第一个包做匹配]，之后的包由 conntrack 按已经记下的映射处理，不再查规则。Docker 自己的端口映射（`-p 8080:80` 对应 `nat` 表里的 `DNAT`）和出网伪装（`MASQUERADE`）也在 `nat` 表里，两边各自只处理新连接，互不干扰。

最典型的例子是 `-p` 暴露的端口。外部客户端连到宿主机的 8080，Docker 的 `DNAT` 把它转给容器；容器的回包从 `docker0` 进来，同样经过 `PREROUTING`，目的地址是外部客户端的公网 IP。这个回包属于一条已经存在的连接，`nat` 表根本不会拿它去匹配 REDIRECT 规则，所以不会被误抓。

== TPROXY：回包也会被抓

TPROXY 规则在 `mangle` 表里，而 `mangle` 表#strong[每个包都要过一遍]。上面那个 `-p` 连接的回包，源地址是容器、目的地址是一个公网 IP，看上去和容器主动访问外网的包一模一样。如果规则只按目的地址排除局域网，这个回包就会被 TPROXY 交给核心；核心手里没有对应的连接，暴露的端口就不通了。

所以 TPROXY 下用 Docker 要多做一点：

- 只对新连接打标记，或者用 `-m socket` 让已有连接的包直接放行；
- 或者干脆按网卡排除容器，v2rayA 的“不经过透明代理的网卡前缀”就是做这个的，输入框的占位提示正是 `docker*, veth*`。但这样容器的流量就完全不走代理了。

我猜这就是 v2rayA 写“tproxy 不支持 docker”的原因，但没有在它的规则里逐条核实。dockerd 和 host 网络的容器不受这个问题影响，它们从 `OUTPUT` 进入，走的是本机流量那条路。

== TUN：取决于转发流量进不进 tun0

dockerd 和 host 网络的容器在 TUN 下和普通进程一样被接管。bridge 容器的包是#strong[转发]流量，它会不会进 `tun0`，取决于核心怎么装路由：如果只是在主路由表里加默认路由，转发流量按路由表走，同样会进 `tun0`，`MASQUERADE` 会把源地址改成 `tun0` 的地址；如果核心用策略路由只接管本机发出的流量，容器的包就会绕过它。v2rayA 设置里单独有一个“IP 转发”开关，也是为了处理这类流量。

和 TPROXY 类似，暴露到公网的端口也要留意：回包按目的地址查路由，命中的是指向 `tun0` 的默认路由，而不是进来时的 `eth0`。这是所有接管默认路由的方案共有的问题；只在局域网里访问时不受影响，因为局域网网段一般会被排除在 TUN 路由之外。

== macOS 上的 Docker Desktop

macOS 上的容器跑在一个 Linux 虚拟机里（`docker info` 显示内核是 `7.0.14-linuxkit`），容器和 daemon 的流量最终都由宿主机上的 Docker Desktop 后台进程替它们发出去。所以 macOS 上要看的是 Docker Desktop 自己的代理设置：

```bash
$ docker info | grep -i proxy
 HTTP Proxy: http.docker.internal:3128
 HTTPS Proxy: http.docker.internal:3128
```

daemon 在虚拟机里连的是 Docker Desktop 内置的代理 `http.docker.internal:3128`，再由它转发给宿主机这边配置的上游。这台 Mac 的设置文件（`~/Library/Group Containers/group.com.docker/settings-store.json`）里，上游被手动设成了 Shadowrocket 的混合端口：

#figure(
  table(
    columns: 3,
    table.header([设置项], [值], [含义]),
    [`ProxyHTTPMode`], [`manual`], [手动指定上游，而不是跟随系统代理],
    [`OverrideProxyHTTP` / `HTTPS`], [`http://localhost:1082`], [daemon 的请求经内置代理转给 Shadowrocket],
    [`ContainersOverrideProxyTransparentPorts`], [`80,443`], [从名字看，容器发往这两个端口的连接会被透明地交给同一个代理],
    [`VpnKitTransparentProxy`], [`true`], [同上，开启容器的透明代理],
  ),
  caption: [这台 Mac 上 Docker Desktop 与代理相关的设置。],
) <tab-docker-desktop>

`localhost:1082` 在这里能用，是因为连接它的是宿主机上的 Docker Desktop 进程，不是容器；Shadowrocket 的 1082 只监听 `127.0.0.1`，容器自己是连不到的。容器发往其他端口的流量，由 Docker Desktop 后台进程从宿主机发出，在 Shadowrocket 的 TUN 看来就是一个普通程序的连接，会按路由进 `utun0`。最后这一点是我根据结构推断的，没有抓包验证。

= IPv6：每种方式都要再做一遍

前面的规则和路由默认都只写了 IPv4。在内核里，IPv4 和 IPv6 是两套各自独立的东西：`iptables` 只管 IPv4，IPv6 要用 `ip6tables`；路由表也是两张，`ip route` 看不到 `ip -6 route` 里的内容（macOS 上要看 `netstat -rn -f inet6`）。

所以只做了 IPv4 的透明代理，到了有原生 IPv6 的网络里就会漏。域名同时有 A 和 AAAA 记录时，程序按 Happy Eyeballs（RFC 8305）通常先试 IPv6；IPv6 的包不会命中任何 `iptables` 规则，也没有路由指向 `tun0`，于是沿着物理网卡的 IPv6 默认路由直连出去，分流规则和代理都被绕开了。常见的表现是同一个网站时好时坏，或者查 IP 的网站显示的是本地运营商的 IPv6 地址。

各种方式受的影响不一样：

- #strong[系统代理]：基本不受影响。程序连的是 `127.0.0.1` 上的代理端口，域名放在 HTTP `CONNECT` 或 SOCKS5 请求里交给代理，本机根本不去解析 AAAA。不读代理设置的程序本来就不走代理，IPv4 还是 IPv6 都一样。
- #strong[REDIRECT 和 TPROXY]：要用 `ip6tables` 把规则再写一份，排除的网段也换成 `fe80::/10`、`fc00::/7` 这类 IPv6 地址。TPROXY 的策略路由同样要再配一遍：`ip -6 rule add fwmark 1 table 100` 和 `ip -6 route add local ::/0 dev lo table 100`。核心的监听地址要写 `::`，同时接收两种协议的连接。从 v2rayA 二进制里的命令模板看，它检测到系统支持 IPv6 时，会用 `ip6tables` 把 `TP_PRE`、`TP_OUT`、`TP_RULE` 这几条链和 53 端口的 DNS 劫持再建一遍，策略路由也有对应的 `ip -6` 版本。
- #strong[TUN]：要给 `tun0` 也分一个 IPv6 地址，再加一条 `::/0`（或 `::/1` 加 `8000::/1`）指向它，否则 IPv6 照样走物理网卡。

还有一种更省事的做法：从 DNS 这一层下手，不让程序拿到真实的 IPv6 地址。Shadowrocket 就是这么做的。这台 Mac 上，它的 DNS（`198.18.0.2`）对 AAAA 查询返回的是 IPv4 映射地址：

```bash
$ dig +short AAAA github.com @198.18.0.2
::ffff:198.18.0.6
$ dig +short A github.com @198.18.0.2
198.18.0.6
```

`::ffff:198.18.0.6` 是 `198.18.0.6` 套上 IPv6 外壳的写法，程序用双栈 socket 连它时，内核发出去的其实是发往 `198.18.0.6` 的 IPv4 包，照样落进 `utun0`。所以哪怕程序优先用 IPv6，按域名发起的连接也逃不出去。

IPv6 路由表里也能看到 Shadowrocket 留的痕迹：`utun0` 上有一个 `fd00:1234:ffff::10` 地址，还有一条 `5368:6164:6f77:726f:636b:6574:f000:0/104` 指向 `utun0`。这个前缀按十六进制拆开是 ASCII 的 `Shadowrocket`，从形式上看是留给 IPv6 假 IP 用的地址段。但表里没有指向 `utun0` 的 `::/0`，这意味着程序如果直接拿一个 IPv6 字面地址去连，在有 IPv6 的网络里是不会进隧道的。我现在的网络没有公网 IPv6，这一点没法实测。

= UDP：三段都要支持

一个 UDP 包能被代理出去，要三段都支持：

+ #strong[接管]：本地能不能把 UDP 拿到手，并知道原始目的地址。系统代理只有 SOCKS5 UDP ASSOCIATE 一条路；REDIRECT 不行；TPROXY 和 TUN 可以（@tab-modes）。
+ #strong[传输]：代理协议能不能把 UDP 带到服务器。
+ #strong[出口]：服务器能不能替你把 UDP 发出去。Xray 的 `freedom` 出站可以。

第二段是最容易被忽略的。不同协议带 UDP 的方式差别很大（@fig-udp-carry）：

- #strong[原生 UDP]：Shadowsocks 的 UDP relay、WireGuard，每个 UDP 包在本地和服务器之间仍是一个独立的 UDP 包。丢了就丢了，和直连的行为一致。
- #strong[塞进一条流里]：VLESS、VMess、Trojan 跑在 TCP（或 TLS、WebSocket 等）上，UDP 包被加上长度和地址头，一个接一个写进这条流。流是可靠、有序的，一个包丢了会被 TCP 重传，后面的包都要等它，这就是队头阻塞。对 QUIC 这种自带重传的协议，相当于 TCP 套 TCP。
- #strong[基于 QUIC]：Hysteria2、TUIC 跑在 QUIC 上，UDP 包走 QUIC 的 datagram，不会互相阻塞。

#figure(fig.fig-udp-carry(), caption: [本地核心和代理服务器之间，三类协议携带 UDP 的方式。原生 UDP 和 QUIC datagram 丢包就是丢包；塞进 TCP/TLS 流的 UDP 包丢了会被重传，后面的包要等它。]) <fig-udp-carry>

Xray 在“塞进流里”这一类上还有一个扩展 XUDP：多个 UDP 会话复用同一条连接，每个包都带着自己的目标地址，这样服务器端可以实现 Full Cone NAT（同一个本地端口发往任意目标的包共用一个出口端口），游戏和 P2P 软件需要这种行为。

接管到了，不等于能送出去。这台 Mac 开着 Shadowrocket 的 TUN 时，`dig @1.1.1.1` 会超时，`tailscale netcheck` 也报告 `UDP: false`，说明 UDP 包已经进了 `utun0`，却没能经由当前节点送出去。原因可能在节点协议，也可能在 Shadowrocket 的设置，我没有继续查。

#callout(kind: "info", title: "redirect 模式下的 QUIC")[
  redirect 模式不接管 UDP，浏览器发往 UDP 443 的 QUIC 包会绕过代理直接出去。如果被墙或被丢弃，浏览器会退回 TCP，再被 REDIRECT 接管；如果没被丢弃，这部分流量就直连了。很多透明代理配置会直接丢弃 UDP 443，逼浏览器走 TCP。
]

= 代理核心：v2ray-core、Xray-core 与 v2rayA <sec-core>

很多人会把两者的先后顺序搞反：其实不是 v2ray-core 基于 Xray 做的增强，而是 Xray-core 从 v2ray-core 分出来的。

- #strong[V2Ray] 是 2015 年开始的 Project V 的核心，作者在 2019 年停止维护后，社区以 #strong[v2fly/v2ray-core] 的名义继续开发。
- 2020 年，VLESS 协议首先在 v2fly 里发布；之后围绕 XTLS 产生分歧，同年 11 月 XTLS 项目把它分出来，成为 #strong[XTLS/Xray-core]。
- 此后 Xray 加入了不少 v2fly 没有的东西：XTLS 的 Vision 流控（处理 TLS 里再套 TLS 时的流量特征）、REALITY（服务器借用一个真实网站的 TLS 握手，不需要自己的域名和证书）、XUDP、XHTTP，以及近两年的 TUN 入站。版本号也改成了按日期编的 `26.x.x` 这种形式。
- v2fly 这边推出了 v5 配置格式，更新节奏更保守。两者的 JSON 配置（`inbounds`、`outbounds`、`routing`）大体兼容。

#figure(fig.fig-lineage(), caption: [核心之间的关系，箭头从一个项目指向基于它的项目。v2rayA 现在带的是自己的、基于 Xray-core 的核心；Shadowrocket 闭源，用的是自己的引擎。]) <fig-lineage>

v2rayA 本身不是核心，而是一个管理核心的 Web 界面：它生成核心的配置，并负责 iptables / nftables 规则或 TUN 路由。早期版本可以选择用 v2ray-core 还是 Xray-core；现在 Homebrew 上的描述是“Web client for its own Xray-based core”，`v2raya_core version` 输出 `V2RAYA_CORE 2.5.16 (based on xray-core 26.10.31)`，里面能看到 `proxy/tun`、`proxy/hysteria`、`transport/internet/reality`、`transport/internet/splithttp` 等模块。

Shadowrocket 是闭源的，它支持的协议列表和 Xray 有很多重合，但内部是不是基于 Xray 我无从判断。

= 怎么选

#figure(
  table(
    columns: 3,
    table.header([场景], [方式], [原因]),
    [只给浏览器和命令行用], [系统代理 / 环境变量], [最简单，不碰内核；只代理 TCP，不读设置的程序不受影响],
    [Linux 单机，需要代理 UDP（QUIC、游戏、DNS）], [TPROXY 或 TUN], [两者都能拿到 UDP 的原始目的地址；TPROXY 走内核协议栈，开销更小],
    [Linux 上大量使用 Docker], [REDIRECT；或 TPROXY 只标记新连接，或排除 `docker*`、`veth*`], [REDIRECT 只看新连接，不会误抓 `-p` 端口的回包；代价是 UDP 不走代理],
    [实验室里给其他机器当出口网关], [TPROXY + `ip_forward`], [转发流量本来就经过 `PREROUTING`，不需要本机流量那段绕路],
    [macOS], [Shadowrocket（NE packet tunnel），或 v2rayA 的系统代理 / TUN], [Shadowrocket 一个扩展同时提供系统代理和 TUN；v2rayA 的 TUN 由 root 进程直接管理 `utun`],
  ),
  caption: [不同场景下的选择。],
) <tab-choose>
