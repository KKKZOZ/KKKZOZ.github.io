#import "@tola/source:0.0.0": tola-meta
#import "@tola-modules/nasapunk:0.0.0": callout
#import "/figures/proxy-dns.typ" as fig

#tola-meta((
  title: "代理环境下的 DNS 解析",
  date: "2026-12-02",
  summary: "HTTP、SOCKS5h、Fake-IP 和 Sniffing 模式下 DNS 分别在哪一跳解析，为什么国内会出现 DNS 污染、出口在美国时怎么避免连回新加坡，以及实验室两跳 v2rayA 拓扑里的实际走向。",
  tags: ("Dev", "Network"),
  series: "代理与网络",
  part: 2,
  weight: 10,
  toc-depth: 2,
))

开着代理访问 `github.com` 时，有几个很实际的问题经常混在一起：DNS 到底是谁在查？为什么有时候会拿到一个奇怪的假 IP？出口明明在美国洛杉矶，为什么连到的却可能是新加坡的 CDN 节点？如果再套一层实验室转发拓扑——其他机器用 v2rayA 把流量交给一台代理服务器，再由这台服务器走 VLESS 出海——最终查 DNS 的又是哪一台？

这些问题背后其实只有一条主线：#strong[在代理链路里，域名能不能被原样传到最终发起连接的那台机器。] 谁最终向目标服务器发起 TCP 连接，就应该由谁用自己本地的 DNS 解析。这一条既决定了延迟，也决定了防污染和 CDN 选址。

= 传统 DNS 留下的两个隐患

一次普通的 DNS 查询大家都很熟悉：应用调用 `getaddrinfo("github.com")`，系统的 stub resolver 把请求发给递归解析器（比如宽带运营商 DNS、`223.5.5.5` 或 `8.8.8.8`），递归解析器再逐级向根服务器、顶级域服务器和权威服务器查询，最后把 A / AAAA 记录返回给应用，应用拿到 IP 后才调用 `connect()`。

和代理有关的麻烦，几乎都源于这套经典流程里的两个设计事实：

- #strong[明文 UDP 53、无认证]：查询里的域名和返回的 IP 都是明文，也不校验回包是不是真的来自目标解析器。只要链路上的旁路设备能看到数据包，就能抢先伪造一个假回包。这是国内 DNS 污染的根源。
- #strong[GeoDNS 按解析器位置选 IP]：像 Google、GitHub、Cloudflare 这类大型站点会在全球部署边缘节点。权威 DNS 服务器收到查询时，默认根据#strong[来问它的递归解析器的源 IP]判断“请求来自哪里”，再返回离那个位置最近的节点 IP。它并不知道真正发起 TCP 连接的是哪台机器。

不开代理时，本机查 DNS、本机连目标，这两个角色是同一台机器，通常没问题。一旦引入代理，“发起应用请求的机器”和“真正向目标网站建连的出口机器”分开了，DNS 放错位置就会立刻暴露出延迟、污染和绕路三个问题。

= 开代理后，DNS 到底是谁在查？

要回答“谁在查”，先得区分代理工作在哪一层：#strong[应用层代理]能直接看到域名，而#strong[透明代理 / TUN 模式]只能截到 IP 包。下面四种常见路径的差异见 @fig-who-resolves。

#figure(fig.fig-who-resolves(), caption: [访问 `github.com`（出口在 US LA）时，四种代理模式下的 DNS 解析位置。橙色 `DNS` 标记表示发生了真实 DNS 查询，`FAKE` 表示本地只从内存里回了一个 Fake-IP；隧道上的标签是代理协议里实际携带的目标地址。前两种只由远端出口查一次，第三种查两次，第四种由本地查完后把 IP 透传给远端。]) <fig-who-resolves>

== 应用层代理（HTTP CONNECT / SOCKS5h）：远端出口查

浏览器走系统代理（HTTP 代理），或者终端里执行 `curl -x http://127.0.0.1:1082 https://github.com` 时，应用自己#strong[根本不做 DNS 解析]。它会直接把域名写进代理握手请求里：

```http
CONNECT github.com:443 HTTP/1.1
Host: github.com:443
```

本地代理客户端（Shadowrocket、Clash、Xray、v2rayA 等）拿到域名后，先按分流规则判断走直连还是代理：

- #strong[命中直连（DIRECT）]：由本地代理客户端向国内 DNS 查询 IP，再直接发起连接。
- #strong[命中代理（PROXY）]：本地代理客户端#strong[也不查 DNS]。VLESS、VMess、Trojan、Shadowsocks 等代理协议的头部都原生支持“地址类型为域名”（如 SOCKS5 里的 `ATYP=0x03`），本地客户端直接把字符串 `github.com` 加密发给远端出口服务器，由#strong[远端出口服务器]向自己本地的 DNS 解析出 IP 并建连。

#figure(fig.fig-seq-app(), caption: [HTTP CONNECT / SOCKS5h 模式下访问 `github.com` 的完整步骤，对应 @fig-who-resolves 的第一行。应用和本地代理都不查 DNS，域名写在 CONNECT 请求和 VLESS 头里一路到 LA 出口，只在第 4 步查一次。]) <fig-who-app>

这里有两个容易忽略的细节：

+ #strong[`socks5://` 和 `socks5h://` 的区别]：用 `curl --socks5 127.0.0.1:1080` 时，curl 会先在本机查完 DNS，再把 IP 发给代理；加上 `h`（`socks5h://` 或 `--socks5-hostname`）才会把域名交给代理，避免本地 DNS 泄漏。
+ #strong[命中 IP 类规则（如 `GEOIP,CN`）时的例外]：如果域名没命中前面的域名规则（`DOMAIN-SUFFIX` / `GEOSITE`），落到了靠后的 `GEOIP,CN` 或 `IP-CIDR` 规则，本地代理客户端不得不先查一次 DNS 拿到 IP，才能判断这个 IP 属不属于国内。但即便如此，只要最终判定走代理，主流客户端（例如 Xray 默认的 `domainStrategy: "AsIs"`）发给远端的依然是原始域名，而不是刚才查出来的 IP。

== 透明代理 / TUN 模式：域名的丢失与找回

TUN 模式（macOS 上的 `utun`、Linux 上的 `tun`）以及 Linux 常用的 `iptables` / `nftables` TPROXY 透明代理，面临一个根本限制：#strong[应用程序并不知道代理存在。]

程序会按常规流程先调用 `getaddrinfo("github.com")`，等系统返回一个真实的 IPv4/IPv6 地址，再调用 `connect(ip, 443)`。等数据包落进虚拟网卡或 TPROXY 时，IP 头部里只剩目标 IP，域名已经丢了。代理客户端怎么把域名找回来，决定了谁在查 DNS，也分出了三种常见实现：

1. #strong[Fake-IP（虚拟 IP，如 `198.18.0.0/15`）]：本地代理接管系统的 53 端口，收到 `github.com` 的查询后#strong[不去问任何上游 DNS]，而是在 1 ms 内直接从保留网段 `198.18.0.0/15`（RFC 2544 基准测试网段）里挑一个假 IP（比如 `198.18.0.42`）回给应用，同时在内存里记下 `198.18.0.42 <-> github.com`。应用随后向 `198.18.0.42:443` 建连，包进 TUN 后代理查内存表立刻还原出 `github.com`。走代理时直接把域名发给远端出口，由#strong[远端出口查真实 DNS]；走直连时再由本地代理查国内 DNS。

#figure(fig.fig-seq-fakeip(), caption: [TUN + Fake-IP 模式的完整步骤，对应 @fig-who-resolves 的第二行。第 1–3 步的 DNS 查询由本地代理从内存表直接回答，第 5 步再用同一张表把 `198.18.0.42` 还原成域名；真实查询只有第 7 步一次。]) <fig-who-fakeip>

2. #strong[Redir-Host + 流量嗅探（Sniffing）]：本地代理收到 DNS 查询时，真的向上游 DNS 查出一个真实 IP 回给应用。等应用向这个 IP 发起连接，包进入代理后，代理检查首包里的明文元数据——HTTPS 的 #strong[TLS ClientHello SNI] 或明文 HTTP 的 #strong[Host] 头——把域名重新“嗅探”出来，并用这个域名覆盖原本的目标 IP（在 Xray 里叫 `destOverride: ["http", "tls"]`）。走代理时同样把还原出的域名发给远端，远端再查一次 DNS。代价是#strong[同一条连接查了两次 DNS]。

#figure(fig.fig-seq-sniff(), caption: [TUN + Sniffing 模式的完整步骤，对应 @fig-who-resolves 的第三行。第 2 步先在本地查出一个真实 IP（这里假设拿到的是新加坡节点）；为了读到 SNI，第 6 步本地代理要先自己接下这条 TCP 连接，第 8 步再用域名替换掉这个 IP，所以 LA 出口在第 10 步还会再查一次。]) <fig-who-sniff>

3. #strong[无 Fake-IP 且无 Sniffing（或非 HTTP/TLS 协议）]：比如 SSH、数据库连接这类协议，首包里没有 SNI 也没有 Host 头，嗅探还原不出域名。代理只能把本机查出来的真实 IP 原样发给远端，远端直接向这个 IP 建连，#strong[远端不再查 DNS]。

#figure(fig.fig-seq-ip(), caption: [嗅探不出域名时的完整步骤，对应 @fig-who-resolves 的第四行。SSH 是服务器先发 banner，客户端首包里没有可嗅探的域名，本地查出的新加坡 IP 就被原样送到 LA 出口，LA 出口不再查询，直接跨回太平洋去连。]) <fig-who-ip>

= 原理上，谁查 DNS 最快？

直接算一笔延迟账就能看清。假设你在国内 A 地，代理出口在美国洛杉矶（US LA），典型延迟如下：

- A 地到 US LA 出口的往返延迟 `RTT(A ↔ LA) = 150 ms`；
- A 地查询国内递归 DNS（如 `223.5.5.5`）耗时 `15 ms`；
- US LA 出口查询本地递归 DNS（机房 DNS 或 Anycast 的 `1.1.1.1` / `8.8.8.8`）耗时 `5 ms`。

对比访问代理域名（如 `github.com`）时的三种方案：

#figure(
  table(
    columns: 4,
    table.header([方案], [本地 DNS 耗时], [远端 DNS 耗时], [DNS 阶段引入的额外延迟]),
    [HTTP / SOCKS5h，或 TUN + Fake-IP（远端查）], [`0 ms`（不查 / 回假 IP `< 1 ms`）], [`5 ms`], [#strong[`~5 ms`]（零额外跨国 RTT）],
    [TUN + Redir-Host，本地经代理查境外 DoH], [`150 + 5 = 155 ms`], [若开启 Sniffing 再查一次：`5 ms`], [`155–160 ms`（白白多一次跨国 RTT）],
    [TUN + Redir-Host，本地查国内明文 DNS], [`15 ms`], [无（若透传 IP）或 `5 ms`（若 Sniffing）], [`15 ms`，但极易拿到污染 IP 或亚洲节点],
  ),
  caption: [访问代理域名时，三种 DNS 方案的延迟与风险对比（假设 A 地到 US LA 出口的 RTT 为 150 ms）。],
) <tab-latency>

为什么本地经代理查境外 DoH 慢了整整 150 ms？因为这两件事是#strong[串行]的：应用必须先发一个 DNS 请求穿过太平洋到 LA、等结果回到国内拿到真实 IP，然后应用才会发起 TCP/TLS 连接再次穿过太平洋到 LA。而在 HTTP / SOCKS5h 或 Fake-IP 模式下，域名直接搭着连接请求的顺风车一次送到 LA，LA 在机房本地花 5 ms 查完就立刻连上目标服务器，省掉了一整个跨国往返。

#figure(fig.fig-latency(), caption: [从应用调用 `getaddrinfo()` 到连接建立的时间线（A 地与 LA 出口之间 RTT 150 ms）。经代理查境外 DoH 时，DNS 和建连是两次串行的跨国往返；查国内 DNS 本身很快，但一旦拿到新加坡 IP，LA 出口还要再跨一次太平洋完成 TCP 握手。]) <fig-latency>

直连域名（国内站点）则反过来：本地查国内 DNS 只要 15 ms，而且拿到的是国内最近的 CDN；要是绕到美国去查，不仅多 150 ms，还可能拿到海外节点。

所以从原理上说，最快的分工非常简单：#strong[谁最终向目标服务器发起 TCP 连接，就由谁查 DNS。] 直连域名由本机查国内 DNS；代理域名由远端出口节点查出口本地 DNS。

= 国内常见的 DNS 污染是什么，如何避免？

在国内网络环境里，和 DNS 相关的干扰主要有两种：#strong[DNS 污染]和#strong[DNS 劫持]。

#figure(fig.fig-poisoning(), caption: [DNS 污染的旁路抢答过程。客户端向 `8.8.8.8` 发送明文 UDP 53 查询，国际出口上的旁路设备看到黑名单域名后，伪造源地址为 `8.8.8.8` 提前回发假 IP；客户端收到第一个匹配的回包即采信，后到的真实回包被直接丢弃。]) <fig-poisoning>

- #strong[DNS 污染（旁路抢答注入）]：因为传统 DNS 是明文 UDP 53 且不认证发送方，当你向境外 DNS（比如 `8.8.8.8`，甚至向一个根本没跑 DNS 服务的境外 IP）的 53 端口查询 `google.com` 时，国际出口链路上的旁路设备会复制这份明文请求，发现命中黑名单后，立刻#strong[伪造源 IP 为 `8.8.8.8`]、拼上相同的 Transaction ID，发回一个假的 A 记录。由于旁路设备离你比美国近得多（比如 30 ms vs 150 ms），假回包一定先到；系统收到第一个合法格式的回包就采信了，后面 150 ms 才到的真实回包直接被丢弃。
- #strong[为什么国内 DNS（`223.5.5.5`、`114.114.114.114`）查被墙域名也是假的？] 因为国内递归解析器自己去境外权威服务器查这些域名时，流量同样经过国际出口，同样被旁路抢答污染并缓存了下来。
- #strong[DNS 劫持（运营商透明改写）]：发生在本地宽带接入层。部分运营商会把所有发往外网的 UDP 53 流量强行重定向到自己的 DNS 服务器，用于省网缓存、屏蔽特定域名，或者把不存在的域名解析到广告页。

要避免 DNS 污染，核心只有两条路：

+ #strong[代理域名：根本不在本地查真实 DNS（最彻底）]。应用层代理直接把域名发给远端；TUN 模式开 Fake-IP，让域名封装在加密代理协议（VLESS / Trojan / Shadowsocks 等）里穿过国际出口，旁路设备既看不到明文 DNS，也看不到域名本身。
+ #strong[本地必须查 DNS 时：加密传输 + 国内外分流]。
  - 用 #strong[DoH（DNS over HTTPS，TCP 443）]、#strong[DoT（DNS over TLS，TCP 853）] 或 #strong[DoQ（DNS over QUIC）] 替代明文 UDP 53，链路上的旁路设备看不到查询内容，无法按域名注入。
  - 国内域名走国内 DoH/DoT（如阿里 `https://dns.alidns.com/dns-query`、腾讯 `https://doh.pub/dns-query`），既防本地运营商劫持，又保留国内 CDN 加速。
  - 如果确实需要在本地查国外域名（例如 Redir-Host 模式），境外 DoH/DoT（如 `1.1.1.1`、`8.8.8.8`）本身可能被 IP 封锁或 SNI 阻断，必须配置为#strong[走代理隧道]发出。

= 出口在美国，如何让 DNS 返回美国 IP 而不是新加坡？

假设你在 A 地，代理出口在美国洛杉矶（US LA），访问 `google.com` 或 `github.com` 时，DNS #strong[确实应该返回美国西海岸的服务器 IP，而不是新加坡或香港的 IP]。

原因很直接：流量已经不可避免地花 ~150 ms 跨过太平洋到了洛杉矶。如果 DNS 给的是美西节点，LA 出口花 2–10 ms 就能连上；如果 DNS 给的是新加坡节点，LA 出口就得再花 ~170 ms 跨过太平洋折返亚洲，单程延迟直接从 ~155 ms 暴涨到 ~320 ms（往返超过 600 ms），相当于绕了半个地球（@fig-geodns）。

#figure(fig.fig-geodns(), caption: [代理出口在 US LA 时的两种选址结果。由 LA 出口自己查 DNS 时拿到美西节点（上）；若由国内或亚洲侧 DNS 返回了新加坡 IP 并透传给 LA 出口，流量会在太平洋上折返一次（下）。]) <fig-geodns>

造成这种绕路，常见有两个原因：一是本地查完 DNS 后把 IP 直接透传给了 LA 出口（比如 `socks5://` 或没开 Fake-IP / Sniffing 的透明代理）；二是客户端虽然用了境外 DNS，但 DNS 请求走的节点在新加坡或香港，而实际代理流量走的却是 LA。

权威 DNS（GeoDNS）决定返回哪个地区的 IP，只看两样东西，所以控制返回地区也对应两种办法：

== 方法一：让 US LA 出口自己查 DNS（推荐）

默认情况下，权威 DNS 看的是#strong[来查询它的递归解析器的出口 IP]。只要把域名传到 US LA 出口服务器，让出口服务器自己向本地 DNS（机房自带 DNS，或者支持 Anycast 的 `1.1.1.1`、`8.8.8.8`——Anycast 会把查询自动路由到离 LA 最近的机房）发起解析，权威 DNS 看到的请求来源就是洛杉矶，自然会返回美西节点 IP。

这也是为什么前面推荐的“传域名给远端（HTTP/SOCKS5h / Fake-IP / Sniffing）”是一举三得：#strong[没有额外跨国 DNS RTT、彻底绕开国内污染、CDN 地域自动与代理出口对齐。] 如果你以后把出口从美国切到日本或新加坡，不需要改任何 DNS 配置，返回 IP 会自动跟着出口变。

== 方法二：EDNS Client Subnet（ECS，RFC 7871）

如果你因为某些原因必须在本地查真实 DNS（例如某些分流架构或非代理场景），可以在 DNS 请求里附带一个 #strong[EDNS Client Subnet（ECS）] 扩展字段，主动告诉递归解析器和权威服务器：“请把我当成来自 `xxx.xxx.xxx.0/24` 这个网段来选节点”。

比如在 Xray 的 `dns` 配置里，可以为境外 DNS 指定一个 US LA 的网段作为 `clientIp`：

```json
{
  "dns": {
    "servers": [
      {
        "address": "https://8.8.8.8/dns-query",
        "clientIp": "104.28.200.0" // Hint GeoDNS to return US-West IPs
      }
    ]
  }
}
```

但 ECS 有明显的局限：

- #strong[不是所有递归 DNS 都支持]：Google `8.8.8.8` 支持 ECS，但 Cloudflare `1.1.1.1` 出于隐私考虑明确不支持 ECS（会自动丢弃客户端传的 `clientIp`）。
- #strong[不是所有权威 DNS 都会理会]：部分 CDN 或小站点只看递归解析器 IP，或者只按 Anycast 路由，不看 ECS。
- #strong[切节点需要跟着改]：出口从 LA 换到东京后，如果忘了改 `clientIp`，又会开始绕路。

因此 ECS 只是本地解析场景下的补救手段；只要链路允许，把域名交给出口节点解析永远是最省心也最准确的。

= 实验室两跳 v2rayA 拓扑：到底是谁在查 DNS？

回到实验室里很常见的一种拓扑：

- #strong[Hop 1 · 其他节点（Worker）]：部署 v2rayA，只负责把流量转发给实验室里的代理服务器；
- #strong[Hop 2 · 代理服务器（Server）]：部署 v2rayA，配置了分流规则，将需要出海的流量用 VLESS 协议发往海外节点；
- #strong[Hop 3 · 海外出口（VPS，如 US LA）]：运行 Xray 服务端，接收 VLESS 流量并访问目标网站。

v2rayA 的底层是 Xray-core / v2ray-core，它在 Linux 上既提供应用层代理端口（默认 SOCKS5 `20170`、HTTP `20171`），也提供基于 `iptables` / `nftables` 的透明代理（TPROXY / REDIRECT）。在这个三跳链路里，到底是谁查了 DNS，完全取决于 #strong[Worker 这一跳有没有把“域名”保住并传给 Server]（@fig-lab-v2raya）。

#figure(fig.fig-lab-v2raya(), caption: [实验室两跳 v2rayA 拓扑的两种结果。只要域名能从 Worker 传到 Server（Case A），直连流量由 Server 查国内 DNS，代理流量由海外 VLESS 出口查当地 DNS；若只有 IP 被透传过去（Case B），Worker 本地的 DNS 结果会一路决定海外出口连向哪个 IP。]) <fig-lab-v2raya>

把 Worker 上最常见的四种配置拆开来看：

#figure(
  table(
    columns: 4,
    table.header([Worker 转发方式与设置], [发给 Server 的是什么], [最终谁查 DNS（代理流量）], [评价]),
    [应用代理（`http_proxy=http://server:20171` 或 `socks5h://server:20170`）], [域名], [#strong[海外 VPS 出口]（直连由 Server 查）], [最干净，Worker 甚至不需要跑 v2rayA],
    [Worker 透明代理（TPROXY）+ 防污染选 #strong[FakeDNS]], [域名（Worker 回假 IP 后还原）], [#strong[海外 VPS 出口]（直连由 Server 查）], [透明代理里最优：零本地真实查询、无污染、不绕路],
    [Worker 透明代理 + 真实 IP + 默认开启 #strong[Sniffing]（HTTP/HTTPS）], [Worker 先查本地 DNS，但 Sniffing 从 TLS SNI 还原出域名发给 Server], [#strong[海外 VPS 出口]再查一次（共查两次）], [HTTP/HTTPS 不会连假 IP 也不绕路，但多一次本地查询；若本地 DNS 被污染且 Worker 先做了 IP 分流可能误判],
    [Worker 透明代理 + 无 FakeDNS + 未命中 Sniffing（关闭 Sniffing，或 SSH / 纯 TCP）], [Worker 查出的真实 IP], [#strong[Worker 本地 DNS]（IP 一路透传，VPS 不再查）], [最容易踩坑：一旦 Worker 用了实验室国内 DNS，就会污染或绕路],
  ),
  caption: [实验室两跳 v2rayA 拓扑中，四种常见配置下的实际 DNS 解析位置。],
) <tab-lab-cases>

这里有两个工程上很值得注意的细节：

+ #strong[v2rayA 默认开启 Sniffing]：v2rayA 给透明代理 inbound 生成 Xray 配置时，默认会打开 `sniffing: { enabled: true, destOverride: ["http", "tls"] }`。所以即便你在 Worker 上没开 FakeDNS、只是普通透明代理转发给 Server，对于 `curl https://github.com`、`pip`、`git clone https://...` 这类 HTTPS 流量，Worker（或 Server）仍会从 TLS ClientHello 的 SNI 里把域名还原出来，最终还是由海外 VPS 解析。但如果你访问的是 `ssh`、`git@github.com` 或其他非 HTTP/TLS 协议，Sniffing 嗅不到域名，就会立刻退化成表里第四行的“IP 透传”，此时 Worker 自己的 DNS 就成了瓶颈。
+ #strong[Server 这一跳的分流与直连]：只要传到 Server 的是域名，Server 的 v2rayA 就会按自己的规则分流——命中大陆白名单（DIRECT）时由 #strong[Server 自己查国内 DNS 并直连]；命中代理（VLESS 出站）时，Xray 默认的 `domainStrategy: "AsIs"` 会把域名原样塞进 VLESS 协议头，Server 不需要为目标站点的连接选 IP，真正做解析的是#strong[海外 VPS 出口]。

#callout(kind: "info", title: "怎么验证你的实验室环境到底是谁在查？")[
  不需要猜，看一眼 Server 上 Xray 的访问日志就能确认。在 Server 上查看 v2rayA 生成的配置或日志（默认日志通常在 `/var/log/v2raya/v2raya.log` 或 `journalctl -u v2raya`，开启 access log 后可见每条连接的 `accepted` 目标）：

  - 如果 Server 收到的是 `tcp:github.com:443`（域名），说明 Worker 已经把域名保住了；再看出口路由命中 `proxy`，那么最终就是海外 VPS 在查 DNS。
  - 如果 Server 收到的是 `tcp:140.82.114.4:443`（纯 IP），说明 Worker 把本地查出来的 IP 透传了过来；如果 Server 没能通过 Sniffing 改写回域名，海外 VPS 就会直接连这个 IP。

  在 Worker 上用 `dig +short github.com` 也能顺手确认：如果返回 `198.18.x.x`，说明 FakeDNS 已经生效。
]

= 小结：不同场景怎么选

#figure(
  table(
    columns: 3,
    table.header([场景], [推荐做法], [效果]),
    [浏览器 / 支持代理环境变量的 CLI], [用 HTTP 代理或 `socks5h://`（不要用 `socks5://`）], [域名直达出口，零本地 DNS 延迟],
    [本机透明代理 / TUN（Shadowrocket、Clash、v2rayA）], [开启 #strong[Fake-IP / FakeDNS] + 国内外分流规则], [直连走本地国内 DNS，代理交由远端出口解析，防污染且不绕路],
    [不能用 Fake-IP 的透明代理场景（如部分游戏或对真实 IP 敏感的工具）], [保持 #strong[Sniffing] 开启，并用国内 DoH + 经代理的境外 DoH 做分流 DNS], [HTTP/HTTPS 仍由远端重查选最优节点；非 TLS 流量也能避开污染],
    [实验室多节点共享一台 v2rayA Server], [Worker 优先用 FakeDNS 透明代理（或直接走 Server 的 HTTP/SOCKS5h 端口），Server 负责分流与 VLESS 出站], [管理简单，所有节点自动享受“国内 Server 直连、海外 VPS 本地解析”],
  ),
  caption: [不同使用场景下的 DNS 配置建议。],
) <tab-summary>
