#import "@tola/source:0.0.0": tola-meta
#import "@tola-modules/nasapunk:0.0.0": callout, hint
#import "/figures/nfs-uid-gid.typ" as fig

#tola-meta((
  title: "NFS 中的 UID/GID 映射",
  date: "2026-11-30",
  summary: "为什么两台机器的用户编号不一致时，NFS 挂载会显示错误的所有者或拒绝访问，以及服务端能在哪些环节映射身份：squashing、NFSv4 名称映射和 Kerberos。",
  tags: ("Dev", "Linux"),
  weight: 10,
  toc-depth: 2,
))

两台各自独立配置的 Linux 机器，常常会给同一个人分配不同的用户 ID。一台机器上创建的第一个账号通常拿到 UID 1000，所以 alice 在这台机器上可能是 1000，在另一台 1000 已经分给别人的机器上却是 1002。用 NFS 把 alice 的家目录从一台机器挂载到另一台后，会同时出现两个问题：文件看起来属于别人，而且 alice 没法往自己的目录里写东西。

这两个现象都源于同一个事实：#strong[NFS 按数字识别用户，而不是按用户名。] 本文沿着这些数字走一遍——从客户端上的进程出发，一路到服务端的权限检查，再逐一看看哪些环节可以做身份映射：服务端的 squashing、NFSv4 名称映射以及 Kerberos。

全文沿用下面这个例子：

#figure(
  table(
    columns: 3,
    table.header([Account], [UID on the client], [UID on the server]),
    [alice], [1000], [1002],
    [bob], [1002], [—],
    [dave], [—], [1000],
  ),
  caption: [全文沿用的例子。服务端导出 `/home/alice`（所有者 `1002:1002`，权限位 `rwxr-x---`），客户端将其挂载到 `/mnt/alice`。],
) <tab-example>

= 内核眼里用户只是数字

#figure(fig.fig-local(), caption: [单机情况。权限检查只比较进程的数字和 inode 的数字；`/etc/passwd` 只在登录时以及 `ls` 这类工具里负责名字与数字的转换。]) <fig-local>

内核通过进程的#strong[凭证]（credential）来识别它：一个 UID、一个主 GID，以及一组附加 GID（supplementary GIDs）。而 inode 里存着所有者 UID、所属组 GID 和权限位（mode bits）。进程打开文件时，内核直接拿这些数字做比较，决定套用哪一组权限位：

```text
if cred.uid == 0:              root: allowed (almost always)
elif cred.uid == inode.uid:    use the owner bits   rwx
elif inode.gid in cred.gids:   use the group bits   r-x
else:                          use the other bits   ---
```

整个检查过程里根本没有用户名。用户名存放在 `/etc/passwd` 和 `/etc/group` 中（或通过 NSS 存在 LDAP 里），只在边界处发挥作用：`login` 启动 alice 的 shell 时把 `alice` 转换成 1002，`ls -l` 打印所有者时再把 1002 转回 `alice`。在 `/etc/passwd` 里给 alice 改名，完全不影响她能打开哪些文件；但只要改了她的 UID，她原来的所有文件都会立刻变得不属于她。

= 客户端发出了什么：AUTH_SYS

每一次 NFS 操作（如 `LOOKUP`、`READ` 或 `CREATE`）都是一次远程过程调用（RPC），每次调用的头部都会携带一份凭证，用来声明发起请求的身份。在默认的安全模式 `sec=sys`（称为 `AUTH_SYS`，早年也叫 `AUTH_UNIX`）下，这份凭证就是把发起调用的进程里的数字原封不动抄进去：

- `uid` 和 `gid`：进程的 UID 和主 GID。
- `gids`：最多 16 个附加 GID。
- `machinename` 和 `stamp`：客户端主机名和一个任意数字。服务端不会用它们做访问控制。

#figure(fig.fig-auth-sys(), caption: [alice 在客户端执行 `touch /mnt/alice/x`。RPC 调用携带的是她在客户端的 UID 1000；在服务端 1000 对应的是 dave，因此套用的是 `/home/alice` 的“other”权限位。]) <fig-auth-sys>

服务端拿到这些数字后，会在这次请求期间据此构造一个临时凭证，然后拿它对着自己本地的 inode 跑一遍和上面完全相同的权限检查。服务端既不知道 `alice` 这个名字，也不会去查客户端的 `/etc/passwd`——它根本看不到那个文件。在服务端眼里，这个请求来自 UID 1000，而在服务端 1000 就是 dave。

把同一套规则套到客户端的每个用户上，结果如下：

#figure(
  table(
    columns: 4,
    table.header([Client user], [UID sent], [Server account], [Access to `/home/alice`]),
    [alice], [1000], [dave], [other bits `---`: denied],
    [bob], [1002], [alice], [owner bits `rwx`: full access],
    [root], [0], [nobody (65534)], [other bits `---`: denied],
  ),
  caption: [在 `sec=sys` 下，客户端各用户在服务端分别对应谁。root 会被下文介绍的 `root_squash` 映射为 `nobody`。],
) <tab-who>

于是 bob 可以读写 alice 的文件，而 alice 自己反而不行。这里并没有出什么 bug：服务端只是老老实实照着收到的数字办事。

这也暴露了 `AUTH_SYS` 的信任前提。凭证里既没有密码也没有签名，客户端发来什么数字，服务端就信什么数字。只要谁在客户端上有 root 权限，就可以用 `su` 切换到任意 UID 去读对应用户的文件。客户端这一侧唯一的访问控制，就是 `/etc/exports` 里的主机白名单。

#hint[
  `AUTH_SYS` 最多只能携带 16 个附加组。如果一个用户属于超过 16 个组，多出来的组在 NFS 上会被丢弃。启动 `rpc.mountd` 时加上 `--manage-gids`，可以让服务端忽略客户端发来的组列表，改为在服务端自己的组数据库里按 UID 查询该用户所属的组——当然，查的依然是服务端的编号。
]

= 响应方向：所有者同样以数字返回

数字在反方向上也是同样流动的。请求里带着发起者的数字，而响应里带着每个文件的属性——包括所有者和所属组——在 NFSv3 中同样是数字。客户端收到后，用它自己的 `/etc/passwd` 把数字翻译出来显示：

#figure(fig.fig-v3-lanes(), caption: [请求里携带的是发起者（UID 1000，服务端将其认作 dave）。响应里携带的是文件所有者（1002，客户端将其显示为 bob）。]) <fig-v3-lanes>

所以在客户端上会看到：

```text
$ ls -ld /mnt/alice
drwxr-x--- 12 bob  bob  4096 Nov 30 10:02 /mnt/alice
$ ls -lnd /mnt/alice
drwxr-x--- 12 1002 1002 4096 Nov 30 10:02 /mnt/alice
$ touch /mnt/alice/x
touch: cannot touch '/mnt/alice/x': Permission denied
```

`ls -n` 会直接打印数字而不做名称转换，是查看服务端究竟发回了什么的最快方式。如果客户端上 1002 没分配给任何人，普通的 `ls -l` 也会直接显示 `1002`。

这两个方向是相互独立的，后面会看到这一点很关键：#strong[修好 `ls` 的显示，并不会改变服务端检查权限时用的身份。] 访问权限由服务端说了算，Linux 客户端会通过 `ACCESS` 调用向服务端询问结果，并将其缓存起来。

= Squashing：服务端唯一内置的映射

Linux NFS 服务端可以通过 `/etc/exports` 里的选项，按导出目录、按客户端改写收到的数字：

- `root_squash`（默认）：把 UID 0 改成 `anonuid`，把 GID 0 改成 `anongid`。
- `no_root_squash`：UID 0 保持为 0，客户端的 root 在这个导出目录上就是 root。
- `all_squash`：把所有 UID 都改成 `anonuid`，把所有 GID 都改成 `anongid`。
- `anonuid=N`、`anongid=N`：squash 的目标编号，默认是 65534（`nobody`）。

#figure(fig.fig-squash(), caption: [三种导出选项下，客户端各用户在服务端实际以哪个账号执行。只有 `all_squash` 会改写 alice 的请求，但它同时也会把客户端上的所有用户都变成 alice。]) <fig-squash>

用 `all_squash` 并把 `anonuid` 设成 alice 在服务端的 UID，就能解决上面的例子：

```text
# /etc/exports on the server
/home/alice  client(rw,sync,no_subtree_check,all_squash,anonuid=1002,anongid=1002)
```

```bash
sudo exportfs -ra   # reload /etc/exports
sudo exportfs -v    # check the options in effect
```

这样配置之后，`client` 发往这个导出目录的每一次请求都会以 1002 的身份执行，通过 NFS 新建的文件在服务端上的所有者也都是 1002。代价在于这是一种多对一的映射：客户端上的 bob 和 root 同样会变成 alice，服务端不再区分客户端的不同用户，用户的附加组也会全部丢弃。这种做法适合单人从单台机器使用一个目录，不适合多人共用的共享目录。

Linux 内核态 NFS 服务端没有按用户逐一映射的对照表（比如“1000 → 1002，1001 → 1001”），`exports(5)` 里不存在这样的选项。早年的一个用户态 NFS 服务端曾经支持过这种映射（`map_static`），但取代它的内核态服务端从未提供过这一功能。

= NFSv4：属性里传名字，凭证里仍是数字

NFSv4 改变了响应这一侧。文件属性里的所有者和所属组变成了 `user@domain` 形式的字符串，两端各自通过 `idmapd`（较新客户端上为 `nfsidmap`）并结合 `/etc/idmapd.conf` 中的 `Domain` 配置来做转换。服务端把 1002 转成 `alice@lab.example`，客户端收到后再把 `alice@lab.example` 转成自己本地的 alice，也就是 1000。

这看起来像是我们想要的映射，但它#strong[只作用于文件属性]。在 `sec=sys` 下，RPC 请求里携带的凭证依然是 `AUTH_SYS`，装的还是客户端的数字：

#figure(fig.fig-v4-lanes(), caption: [开启名称映射的 NFSv4。响应里现在传的是名字，所以 `ls` 会把所有者显示为 alice；但请求里携带的依然是 UID 1000，服务端照样拒绝。]) <fig-v4-lanes>

此时 `ls -l` 会显示 `/mnt/alice` 的所有者是 alice，但 `touch` 依然失败。这是排查起来最让人困惑的状态，因为你看到的每一处信息都写着这个目录属于 alice。

还有两个细节可以解释为什么很多环境下甚至压根看不到名字：

- 在 Linux 上，对于 `sec=sys` 挂载，客户端和服务端默认都开启了 `nfs4_disable_idmapping=1`：它们在属性里直接发送数字字符串（如 `"1002"`），而不是 `user@domain`。这样就能让文件属性和请求凭证保持同一套编号体系，行为和 NFSv3 一致。这个开关是内核模块参数，客户端位于 `/sys/module/nfs/parameters/nfs4_disable_idmapping`，服务端位于 `/sys/module/nfsd/parameters/nfs4_disable_idmapping`。
- 如果启用了名称映射但两端的 `Domain` 配置不一致，所有者字符串就无法被翻译，最终会显示为 `nobody`。

总结来说，NFSv4 的名称映射能让 UID 不同的机器正确显示文件所有者，但它不会改变服务端眼中“究竟是谁发起了请求”。

= Kerberos：由服务端映射 Principal

要改变服务端认定的请求者身份，凭证本身就不能再传客户端的数字。使用 `sec=krb5` 时，RPC 凭证变成一个基于 Kerberos 票据（ticket）建立的 `RPCSEC_GSS` 上下文。Kerberos KDC 已经验证过用户身份，服务端拿到的是一个 #strong[principal]（如 `alice@LAB.EXAMPLE`），再由服务端自己把它映射到本地账号：

#figure(fig.fig-krb5(), caption: [使用 `sec=krb5` 时，客户端 UID 只用来决定读取哪张票据。服务端将票据中的 principal 映射到自己的本地账号，并用自己的数字做权限检查。]) <fig-krb5>

+ 在客户端，`rpc.gssd` 根据发起调用的 UID 找到对应的票据缓存（如 `/tmp/krb5cc_1000`），里面存着 `alice@LAB.EXAMPLE` 的票据。
+ RPC 请求携带的是该 principal 对应的 GSS 上下文，而不是 UID 数字。
+ 在服务端，`gssproxy`（较老的环境里是 `rpc.svcgssd`）把 principal 映射到本机用户。默认规则会去掉 realm，于是 `alice@LAB.EXAMPLE` 变成 `alice`，再查服务端自己的 `/etc/passwd` 得到 1002。

这才是真正的按用户映射：alice 在客户端是 1000、在服务端是 1002，bob 的请求会带着 bob 的票据，没有票据的用户则会被直接拒绝。如果 principal 和服务端账号连名字都不一样，还可以配置映射规则——具体取决于服务端由哪个守护进程处理，例如在 `krb5.conf` 里写 `auth_to_local`，或在 `idmapd.conf` 里写 `[Static]` 映射表。同时，在 `sec=krb5` 下 NFSv4 的文件属性也会使用名称映射，因此 `ls` 也能显示正确的所有者。

代价则是需要维护一整套 Kerberos 基础设施：

- 一台 KDC，以及为 NFS 服务端和每一台客户端主机签发 principal 和 keytab。
- 每台机器都必须有同步的时钟和正常解析的 DNS 主机名。
- 票据会过期（MIT Kerberos 默认最长 24 小时）。交互式用户需要手动执行 `kinit`；无人值守的后台任务则需要 keytab，并配合 `k5start` 或 `gssproxy` 这类工具持续续期。

在此身份映射机制之上，`sec=krb5i` 和 `sec=krb5p` 还会分别为传输流量加上完整性校验和加密。

= 让两端的数字保持一致

另一条出路是直接消除差异：让 alice 在两台机器上拥有相同的 UID。这是 NFS 的标准做法，也是集群通常会把账号集中存放在目录服务（例如 LDAP，或配合 SSSD 的 FreeIPA）里的原因——这样每台机器看到的都是同一套数字。

只有两台机器时，这是一次性的改动。要把客户端上的 alice 从 1000 改到 1002：

```bash
# on the client, with alice logged out; 1002 must be free
getent passwd 1002; getent group 1002
sudo groupmod -g 1002 alice
sudo usermod -u 1002 alice    # also re-owns the files under ~alice
# files elsewhere still carry the old numbers
sudo find / -xdev -user 1000 -exec chown -h 1002 {} +
sudo find / -xdev -group 1000 -exec chgrp -h 1002 {} +
```

在上面的例子里，客户端的 1002 已经被 bob 占了，所以得先把 bob 挪到一个空闲的 UID 上。反过来在服务端把 alice 改成 1000 也会撞上 dave。两台机器各自独立运行得越久，这类编号冲突就会越多——这也是为什么最好在第一次配置 NFS 导出之前就统一好 UID。

#callout(kind: "info", title: "其他文件系统")[
  NFS 之外，有些文件系统在设计上就支持身份映射：
  - #strong[Lustre] 提供 nodemap 机制，可以在服务端按客户端配置 UID/GID 映射表（`lctl nodemap_add_idmap --idmap 1000:1002`）。不过它是一套独立的并行文件系统，数据必须迁移进去。
  - #strong[SMB]（Samba）通过用户名和密码认证，服务端会以自己本地对应的账号来执行请求，也可以用 `force user` 统一指定为某个固定账号。
  - #strong[sshfs] 通过 SSH 以服务端上的某个账号登录，加上 `-o idmap=user` 后，该账号的文件在本地会显示为当前本地用户所有。
]

= 小结

#figure(
  table(
    columns: 4,
    table.header([Method], [Where the server's identity comes from], [Per user], [Cost]),
    [Matching UIDs], [The client's numbers, now equal to the server's], [Yes], [Renumber accounts once, or run a directory service],
    [`all_squash` + `anonuid`], [The export option], [No: one account for everyone], [One line in `/etc/exports`],
    [NFSv4 name mapping], [Still the client's numbers; only `ls` output changes], [Display only], [`idmapd.conf` on both ends],
    [`sec=krb5`], [A Kerberos principal, mapped by the server], [Yes], [KDC, keytabs, clocks, tickets],
  ),
  caption: [处理 NFS 客户端与服务端 UID 不一致的几种方法，按服务端权限检查的依据分类。],
) <tab-summary>

- 单人从单台机器使用一个导出目录时，用 `all_squash` 并将 `anonuid` 和 `anongid` 设为该用户在服务端的账号是最省事的做法，同时记得把导出范围限制到这台客户端。
- 涉及多用户或多台机器时，让两端的 UID 保持一致：机器少就手动对齐，规模大了就上目录服务。
- 如果 UID 无法修改，或者客户端不可信、不能依赖 `AUTH_SYS`，就用 `sec=krb5`。在所有方案里，只有它是由服务端而非客户端来决定请求者身份的。
