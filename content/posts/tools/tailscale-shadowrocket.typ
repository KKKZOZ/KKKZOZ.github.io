#import "@tola/source:0.0.0": tola-meta
#import "@tola-modules/nasapunk:0.0.0": callout
#import "/figures/tailscale-shadowrocket.typ" as fig

#tola-meta((
  title: "Tailscale 与 Shadowrocket 的路由冲突",
  date: "2026-12-03",
  summary: "Mac 上同时开着 Tailscale 和 Shadowrocket，SSH 连 a6000 一直超时，修好路由表后浏览器又返回 503。记录排查路由表和系统代理的过程。",
  tags: ("Dev", "Network"),
  series: "代理与网络",
  part: 3,
  weight: 10,
  toc-depth: 2,
))

Mac 上同时开着 Tailscale 和 Shadowrocket，连 a6000 时碰到了两个接连出现的问题。

先是 `ssh a6000-tailscale` 一直超时，但在 `tailscale status` 里看 a6000 明明在线，`tailscale ping 100.125.65.4` 也能在 1 ms 内回包。把 SSH 修通之后，用浏览器打开 a6000 上跑着的 dev server `http://100.125.65.4:5173`，结果又直接返回 HTTP 503。

查完发现两件事其实都在同一个链路上：一个连接离开 macOS 之前，会先后经过#strong[系统代理]和#strong[内核路由表]，前者看程序自己读不读，后者由内核对每个包强制执行。SSH 不读系统代理，是在路由表这一步被送错了网卡；浏览器则是在系统代理这一步就被 Shadowrocket 截走了。

= 环境

#figure(
  table(
    columns: 3,
    table.header([接口 / 地址], [归属], [说明]),
    [`en10`], [USB 有线网卡], [`192.168.3.212`，网关 `192.168.3.1`],
    [`utun9`], [Tailscale（network extension）], [`100.101.194.82`],
    [`utun0`], [Shadowrocket（packet tunnel）], [`198.18.0.1`],
    [`127.0.0.1:1082`], [Shadowrocket HTTP 代理], [当前系统代理],
    [a6000], [远端 Tailscale 节点], [`100.125.65.4`],
  ),
  caption: [这台 Mac 上和排查有关的网卡与地址（Tailscale 1.104.7）。],
) <tab-env>

在 macOS 上，Tailscale 和 Shadowrocket 都会各自建一块 `utun` 虚拟网卡：进了 `utun9` 的包由 Tailscale 用 WireGuard 加密发往对端，进了 `utun0` 的包则由 Shadowrocket 按分流规则决定走代理还是直连。

= 系统代理与路由表

#figure(fig.fig-layers(), caption: [流量离开本机时经过的两个环节。系统代理只对会读取它的程序生效，路由表则由内核对每个包执行。每块 `utun` 虚拟网卡各自归属一个程序，Shadowrocket 的 HTTP 代理收到的请求也会交由同一套分流规则处理。]) <fig-layers>

#strong[系统代理]本质上只是一项系统配置，可以用 `scutil --proxy` 看到，里面写着代理地址（这里是 `127.0.0.1:1082`）和一份例外列表 `ExceptionsList`。系统并不会强制所有流量都走这里，读不读全看程序自己：

- Safari、Chrome 这类浏览器会读，目标在例外列表里就直连，不在就把请求交给代理；
- `ssh` 不读系统代理；
- `curl` 也不读系统设置，只认 `http_proxy` 这类环境变量。

#strong[路由表]则由内核强制执行，每一个发出去的包都要查。`netstat -rn` 打印出来的每一行都是一条路由，记录了目标网段、网关、标志位和出口网卡。匹配时内核按最长前缀匹配，比如发往 `100.125.65.4` 的包，`100.64/10` 和 `default` 都能命中，但 `100.64/10` 前缀更长，所以优先走它。

macOS 的路由表里还有一个细节：标志位带 `I`（`IFSCOPE`）的是 scoped 路由，它绑定在某块特定网卡上，只有显式绑定了这块网卡的 socket（比如 `nc -b utun9`）才会用到它。像 `ssh` 这样默认不绑定网卡的普通 `connect()` 调用，内核查表时只会匹配不带 `I` 的全局路由。

= 问题一：SSH 超时

== `tailscale ping` 不查路由表

`tailscale ping` 的包是由 Tailscale 自己的 network extension 直接走 WireGuard 隧道发出去的，根本不查内核路由表。它能通，只能说明两台机器之间的 Tailscale 隧道本身没断。

`ssh` 发起的是普通 TCP 连接，必须走路由表。用 `route get` 看一眼内核打算把包往哪发：

```bash
# Query which route and interface the kernel picks for 100.125.65.4 (-n: numeric IPs, no DNS lookup)
$ route -n get 100.125.65.4
    gateway: 192.168.3.1
  interface: en10
```

内核把包发给了物理网卡 `en10` 和家里的路由器 `192.168.3.1`，压根没进 Tailscale 的 `utun9`。

== `100.64/10` 有两条路由

翻一下完整的 IPv4 路由表：

```bash
# Print the IPv4 routing table (-r: routing tables, -n: numeric addresses, -f inet: IPv4 only)
$ netstat -rn -f inet
Destination        Gateway            Flags               Netif
default            link#30            UCSg                utun0
default            192.168.3.1        UGScIg               en10
10                 192.168.3.1        UGSc                 en10
100.64/10          192.168.3.1        UGSc                 en10
100.64/10          link#29            UCSI                utun9
...
```

这里 `Flags` 列里出现的几个 macOS 路由标志位含义如下（详见 `man netstat`）：

#figure(
  table(
    columns: 3,
    table.header([标志位], [内核常量], [含义]),
    [`U`], [`RTF_UP`], [路由可用],
    [`G`], [`RTF_GATEWAY`], [经由网关（路由器）转发],
    [`S`], [`RTF_STATIC`], [由程序静态添加，非动态学习],
    [`C` / `c`], [`RTF_CLONING` / `RTF_PRCLONING`], [使用时按需克隆出主机路由],
    [`I`], [`RTF_IFSCOPE`], [绑定到指定网卡（scoped）],
  ),
  caption: [上面路由表中出现的 macOS 标志位。],
) <tab-flags>

看 `100.64/10` 这一段，表里出现了两条：

- 第一条经 `192.168.3.1` 走 `en10`，不带 `I`；
- 第二条走 `utun9`，带 `I`，是 Tailscale 的路由，但是 scoped 的。

`ssh` 默认没有绑定特定网卡，内核查表时只匹配不带 `I` 的全局路由，结果就落到了第一条上。

#figure(fig.fig-ssh-before(), caption: [修复前的三种测试路径。`ssh` 命中了不带 `I` 的 `100.64/10`，包从 `en10` 发给路由器后丢失；`nc -b utun9` 绑定了网卡，走带 `I` 的 scoped 路由；`tailscale ping` 不查路由表，直接走隧道。]) <fig-ssh-before>

路由器不认识 `100.125.65.4`，只能把它当公网地址往运营商那边转，包自然到不了 a6000，SSH 就一直卡到超时（如果包真到了 a6000、只是 22 端口没程序监听，通常会立刻收到 `Connection refused`）。

用 `nc -b utun9` 把 socket 绑到 `utun9` 试一下，让内核改走带 `I` 的第二条路由：

```bash
# Test TCP port 22 with default routing (-v: verbose, -z: scan without sending data, -G 5: 5s connect timeout)
$ nc -vz -G 5 100.125.65.4 22
nc: connectx to 100.125.65.4 port 22 (tcp) failed: Operation timed out
# Same test, but bind the socket to utun9 (-b utun9) so the kernel uses its scoped route
$ nc -vz -G 5 -b utun9 100.125.65.4 22
Connection to 100.125.65.4 port 22 [tcp/ssh] succeeded!
```

加上 `-b utun9` 立刻就通了，说明 Tailscale 和 a6000 本身都没问题，卡就卡在普通连接选到了第一条路由。

== 第一条路由是 Shadowrocket 加的

看了一下 Shadowrocket 配置文件的 `[General]` 段，里面有这样一行：

```ini
tun-excluded-routes = 10.0.0.0/8, 100.64.0.0/10, 127.0.0.0/8, 169.254.0.0/16, 172.16.0.0/12, 192.0.0.0/24, 192.0.2.0/24, 192.88.99.0/24, 192.168.0.0/16, 198.51.100.0/24, 203.0.113.0/24, 224.0.0.0/4, 255.255.255.255/32, 239.255.255.250/32
```

写在这里的网段不会进 Shadowrocket 的 TUN 隧道。为了让它们别落到 `default → utun0` 上，Shadowrocket 会给每个网段单独加一条走物理网关的路由。对照路由表里经 `192.168.3.1` 走 `en10` 的那几行（`10`、`100.64/10`、`172.16/12`、`192.0.0`、`192.0.2`、`192.88.99`、`192.168/16`、`198.51.100`、`203.0.113`），正好和这份列表一一对应。

这份列表里的网段都是 IANA 的特殊用途地址（RFC 6890），在公网上不会被路由。Shadowrocket 把流量送进 TUN，是为了交给远端代理服务器，而这些地址交给远端也没用：远端连不到这台 Mac 所在的 `192.168.3.x`，送过去要么失败，要么被规则判成 DIRECT 再绕一圈出来。按用途分一下：

#figure(
  table(
    columns: 3,
    table.header([地址段], [用途], [不进 TUN 的理由]),
    [`10/8`、`172.16/12`、`192.168/16`], [RFC 1918 私网], [局域网设备、公司内网，只有本地能到],
    [`100.64/10`], [RFC 6598 运营商 NAT（CGNAT）], [有的运营商分给用户的 WAN 地址就在这段，网关也在这段],
    [`127/8`], [loopback], [本机],
    [`169.254/16`], [link-local], [DHCP 失败时自动分配的地址，只在本链路有效],
    [`224/4`、`239.255.255.250`、`255.255.255.255`], [组播、SSDP、广播], [mDNS、AirPlay、UPnP 发现、DHCP，必须从物理网卡发出去],
    [`192.0.2/24`、`198.51.100/24`、`203.0.113/24`], [文档专用（TEST-NET）], [不该出现在真实流量里],
    [`192.0.0/24`、`192.88.99/24`], [IETF 协议保留、6to4 中继（已废弃）], [同上],
  ),
  caption: [`tun-excluded-routes` 默认值里各网段的用途。],
) <tab-excluded>

这份列表基本就是 Clash、Surge 等工具通用的 bogon（保留地址）列表。`100.64/10` 放进去，考虑的是运营商 NAT，没考虑 Tailscale 也借用了这一段：Tailscale 给设备分配地址时挑中它，正是因为普通局域网一般不会用到。两边撞在一起，同一个网段就多出了两条路由。

后面把 Shadowrocket 这条去掉之后，Tailscale 那条路由的标志位自己就从 `UCSI` 变成了 `UCS`，不再带 `I`。看来 scoped 并不是 Tailscale 主动设的，而是因为同一个前缀在全局路由表里只能有一条非 scoped 路由，Shadowrocket 先占了这个位置，Tailscale 那条就只能退成 scoped。

= 问题二：浏览器返回 503

从 `tun-excluded-routes` 里去掉 `100.64.0.0/10` 之后，`route get` 指向了 `utun9`，SSH 也连上了，但浏览器打开 `http://100.125.65.4:5173` 还是 503。用 `curl` 分别测了一下直连和走系统代理：

#figure(
  table(
    columns: 2,
    table.header([命令], [结果]),
    [`route -n get 100.125.65.4`], [`interface: utun9`],
    [`curl --noproxy '*' http://100.125.65.4:5173/`], [200],
    [`curl -x http://127.0.0.1:1082 http://100.125.65.4:5173/`], [503，响应体为空],
  ),
  caption: [修好路由后，同一个地址直连返回 200，走系统代理返回 503。],
) <tab-proxy-test>

直连 200、走代理 503，问题就在代理这边。看一下系统代理的配置：

```bash
$ scutil --proxy
  HTTPEnable : 1
  HTTPProxy : 127.0.0.1
  HTTPPort : 1082
  ExceptionsList : <array> {
    0 : captive.apple.com
    1 : localhost
    2 : 192.168.3.1.dns
    3 : *.local
    4 : 172.16.0.0/12
    5 : 10.0.0.0/8
    6 : 198.18.0.0/15
    7 : 192.168.0.0/16
  }
```

监听 `127.0.0.1:1082` 的正是 Shadowrocket 的 `MacPacketTunnel` 进程。`ExceptionsList` 来自 Shadowrocket 配置里的 `skip-proxy`，里面漏了 `100.64.0.0/10`，所以浏览器直接把请求转给了 Shadowrocket，而 `ssh` 和默认状态下的 `curl` 不读系统代理，因此没受影响。

#figure(fig.fig-proxy-before(), caption: [修好路由后的情况。浏览器在 `ExceptionsList` 里没找到 `100.64.0.0/10`，把请求发给了 Shadowrocket 代理并收到 503；`ssh` 和 `curl` 不读系统代理，按路由表走 `utun9` 到达 a6000。]) <fig-proxy-before>

至于 Shadowrocket 为什么会回 503，我没再深究：可能是规则把请求转给了远端代理节点（远端当然访问不到 tailnet），也可能是它的直连出口绑在物理网卡上，又踩进了前面一样的路由坑。反正 tailnet 的流量本来就不该进代理。

= 修复

两处都改在 Shadowrocket 配置的 `[General]` 段里：

```diff
 [General]
 bypass-system = true
-skip-proxy = 192.168.0.0/16, 10.0.0.0/8, 172.16.0.0/12, localhost, *.local, captive.apple.com
+skip-proxy = 192.168.0.0/16, 10.0.0.0/8, 172.16.0.0/12, 100.64.0.0/10, *.ts.net, localhost, *.local, captive.apple.com
-tun-excluded-routes = 10.0.0.0/8, 100.64.0.0/10, 127.0.0.0/8, 169.254.0.0/16, ...
+tun-excluded-routes = 10.0.0.0/8, 127.0.0.0/8, 169.254.0.0/16, ...
 dns-server = system
 fallback-dns-server = system
```

- #strong[从 `tun-excluded-routes` 去掉 `100.64.0.0/10`]：Shadowrocket 不再往路由表里塞 `100.64/10 → en10`，Tailscale 的路由恢复成唯一的全局 `100.64/10`，SSH 这类普通连接就会走 `utun9`。
- #strong[在 `skip-proxy` 加上 `100.64.0.0/10` 和 `*.ts.net`]：这两项会同步进系统的 `ExceptionsList`，浏览器访问 tailnet 地址时跳过代理直接发起连接，再由路由表送进 `utun9`。`*.ts.net` 是为了把 MagicDNS 的域名（比如 `a6000.<tailnet>.ts.net`）也一并放行。

保存后重连 Shadowrocket，再检查一遍路由表和系统代理：

```bash
$ netstat -rn -f inet | grep -E '^(default|100\.|10 |172.16)'
default            link#30            UCSg                utun0
default            192.168.3.1        UGScIg               en10
default            192.168.3.1        UGScIg                en0
default            link#29            UCSIg               utun9
10                 192.168.3.1        UGSc                 en10
100.64/10          link#29            UCS                 utun9
100.100.100.100/32 link#29            UCS                 utun9
100.101.194.82     100.101.194.82     UH                  utun9
172.16/12          192.168.3.1        UGSc                 en10
$ route -n get 100.125.65.4 | grep interface
  interface: utun9
$ scutil --proxy | grep -E '100.64|ts.net'
    0 : *.ts.net
    6 : 100.64.0.0/10
```

#figure(
  table(
    columns: 3,
    table.header([检查项], [修改前], [修改后]),
    [`100.64/10` 路由], [`en10`（全局）+ `utun9`（带 `I`，scoped）], [仅 `utun9`（全局）],
    [`route -n get 100.125.65.4`], [`en10`], [`utun9`],
    [`ssh a6000-tailscale`], [超时], [正常连接],
    [`ExceptionsList` 包含 `100.64.0.0/10`], [否], [是],
    [浏览器打开 `http://100.125.65.4:5173`], [HTTP 503], [正常打开],
  ),
  caption: [修改前后的对比。浏览器那一行的“修改前”是在修好路由之后测的。],
) <tab-before-after>

修完后各类流量的走向如下：

#figure(fig.fig-after(), caption: [修复后各类流量的走向。橙色路径是修好的 tailnet 流量：跳过系统代理，命中全局 `100.64/10` 路由进入 `utun9`。公网流量依然由 Shadowrocket 接管，浏览器走 HTTP 代理，其他程序走 TUN。]) <fig-after>

这样改唯一的小副作用是：`100.64.0.0/10` 里不属于 tailnet 的地址（比如运营商分配的 CGNAT 地址）也会进 `utun9`，而 Tailscale 不会转发没有对应节点的流量。不过日常家用网络里基本用不到直接访问这类地址。

= 排查用到的命令

#figure(
  table(
    columns: 2,
    table.header([命令], [用途]),
    [`route -n get <ip>`], [查看普通 socket 访问该地址时会走哪块网卡],
    [`netstat -rn -f inet`], [查看完整 IPv4 路由表，标志位 `I` 表示 scoped 路由],
    [`nc -vz -b utun9 <ip> <port>`], [绑定指定网卡发起连接，用于测试对应的 scoped 路由],
    [`tailscale ping <ip>`], [只测两端 Tailscale 进程之间的隧道，不经过内核路由表],
    [`scutil --proxy`], [查看系统代理设置及 `ExceptionsList`],
    [`curl --noproxy '*'` vs `curl -x <proxy>`], [对比同一请求直连和走代理的结果],
    [`lsof -nP -iTCP:<port> -sTCP:LISTEN`], [查看监听代理端口的是哪个进程],
    [`ifconfig utunN`、`ps -o lstart -p <pid>`], [确认某块 `utun` 网卡归属哪个程序、何时启动],
  ),
  caption: [排查过程中用到的命令，按使用顺序排列。],
) <tab-commands>

#callout(kind: "info", title: "TIMEOUT 与 REFUSED")[
  同一时间另一台机器 a100 的 SSH 也连不上。强制走 `utun9` 后，a6000 通了，a100 却立刻报 `Connection refused`。`refused` 说明包已经送到了对端，只是 22 端口上没有服务在监听。查下来，tailnet 里叫 a100 的节点其实是跑在 Docker 容器里的 `tailscaled`（`--tun=userspace-networking`），容器里压根没装 sshd。

  排查这类问题时这两个报错很好区分：超时多半是包没送到，先查本机路由；`Connection refused` 说明包已经到了对端，直接查对端服务就行。
]
