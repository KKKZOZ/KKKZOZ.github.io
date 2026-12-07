#import "@tola/source:0.0.0": tola-meta
#import "@tola-modules/nasapunk:0.0.0": callout, xref
#import "/figures/dspark-speculative-decoding.typ" as fig

#tola-meta((
  title: "DSpark 推测解码原理",
  date: "2026-12-05",
  summary: "DSpark 建立在 DFlash 的块并行 draft 之上。先讲 DFlash 怎样用一次前向生成一整块 draft，以及它留下的两个问题：块内 token 互相看不到对方的取值，每块都整块送去验证；再讲 DSpark 怎样用一个很小的顺序头和按吞吐决定验证长度的调度器解决它们。",
  tags: ("Speculative-Decoding", "LLM-Inference"),
  weight: 10,
  toc-depth: 2,
))

DSpark（#link("https://arxiv.org/abs/2607.05147")[arXiv 2607.05147]，北大与 DeepSeek，2026）是一种推测解码方法，它的 draft 模型建立在 DFlash（#link("https://arxiv.org/abs/2602.06036")[arXiv 2602.06036]，ICML 2026）之上。DFlash 让 draft 模型用一次前向生成一整块 token，draft 的耗时因此几乎不随块长增长。DSpark 保留了这一点，改的是 DFlash 留下的两个问题：

+ 同一块里的 token 是各自独立生成的，后一个看不到前一个取了什么，所以块越往后越容易被拒绝。
+ 不管 token 有多大把握，每块都整块送给目标模型验证。并发高时，这些多半会被拒绝的 token 占掉了验证批次的算力。

下面先用一段话回顾推测解码，再讲 DFlash 的做法和这两个问题，最后讲 DSpark 怎样解决它们。

= 推测解码 <speculative-decoding>

推测解码用一个小的 #strong[draft 模型]先猜后面的 $gamma$ 个 token，再让大的#strong[目标模型]（target）用一次前向同时算出这 $gamma$ 个位置上它自己的分布，从左往右检查：draft token 通过验证就接受，遇到第一个被拒绝的位置就停下，换成目标模型在这个位置采样的 token，后面的 draft 全部丢掉；如果 $gamma$ 个都通过了，目标模型这次前向多算出的最后一个位置也能白得一个 token。所以每轮至少产出 1 个 token，验证规则保证输出的分布和只用目标模型逐个解码完全一样（@fig-spec）。

#figure(fig.fig-spec(), caption: [推测解码的一轮，$gamma = 4$。前两个 draft 和目标模型一致，第三个不一致，于是这一轮产出 2 个 draft 加上目标模型自己的 1 个 token。]) <fig-spec>

记每轮平均产出的 token 数为#strong[接受长度] $tau$（包括目标模型给出的那 1 个），draft 和验证各花 $T_"draft"$ 和 $T_"verify"$，那么平均每个 token 的耗时是

$ L = (T_"draft" + T_"verify") / tau $

推测解码的各种改进，都是在这三项里做文章：让 $tau$ 变大，或者让 $T_"draft"$、$T_"verify"$ 变小。

= DFlash：用一次前向生成整块 draft <dflash>

== 自回归 draft 的成本随块长线性增长 <autoregressive-draft-cost>

常见的 draft 模型是自回归的：生成第 $k$ 个 draft token 时要用到第 $k - 1$ 个，所以 $gamma$ 个 token 要跑 $gamma$ 次前向。#xref("eagle-speculative-sampling-requires-rethinking-feature-uncertainty", body: [EAGLE]) 系列的 draft 模型只有 1 层，单次很快，但总耗时仍然是

$ T_"draft" = gamma dot t_"step" $

其中 $t_"step"$ 是 draft 模型前向一次的时间。块越长 draft 越贵，而越靠后的 token 越可能被拒绝，所以这类方法的块长一般只有 7、8 个 token。

DFlash 换了一种 draft 模型：它一次前向就给出整块里所有位置的预测，$T_"draft"$ 变成一次并行前向的时间 $t_"parallel"$。块长在适中的范围内时，这次前向的时间几乎不随块长变化，因为 draft 模型本来就小，多算十几个位置远远没有把 GPU 用满（@fig-draft-cost）。

#figure(fig.fig-draft-cost(), caption: [两种 draft 方式的一轮耗时，示意图，长度不按比例。DFlash 论文的测量是：5 层的 DFlash 生成 16 个 token，比 1 层的 EAGLE-3 生成 8 个 token 还快。]) <fig-draft-cost>

== DFlash 的 draft 模型 <dflash-draft-model>

DFlash 的 draft 模型是一个#strong[块扩散]（block diffusion）模型，只做一步去噪。具体来说（@fig-dflash）：

- #strong[输入是一块固定长度的 token。] Qwen3 上块长是 16：第一个位置是#strong[锚点] $x_0$，也就是上一轮目标模型最后给出的那个 token，它一定正确；后面 15 个位置都是 mask token。一次前向给出这 15 个位置的分布，从中采样得到这一轮的 draft。
- #strong[块内的注意力是双向的。] 每个 mask 位置都能看到块里的其他位置，但它们看到的只是 mask，看不到彼此最后会采样出什么。这一点是后面第一个问题的根源。
- #strong[条件来自目标模型的隐藏状态。] 从目标模型里均匀取 5 层（从第 2 层到倒数第 3 层），把这几层的隐藏状态拼起来，经过一个线性投影得到#strong[上下文特征]。这个特征被写进 draft 模型每一层注意力的 K 和 V 里，并缓存起来供后续轮次复用。EAGLE-3 也用目标模型的特征，但只把它当作 draft 模型的输入。
- #strong[draft 模型很浅。] 默认 5 层 Transformer；词嵌入和 LM head 直接用目标模型的，训练时冻结，只训练这 5 层。

#figure(fig.fig-dflash(), caption: [DFlash 的 draft 模型。目标模型 5 层的隐藏状态融合成上下文特征，作为每个 draft 层额外的 K 和 V；锚点 $x_0$ 加上 mask 组成一块，一次前向得到整块的预测 $hat(x)_1, hat(x)_2, dots$。]) <fig-dflash>

训练时，从目标模型自己生成的回答里随机选锚点，把锚点后面的位置换成 mask，让模型预测原来的 token。损失是按位置加权的交叉熵，第 $k$ 个位置的权重是

$ w_k = e^(-(k - 1) \/ eta) $

块长 16 时 $eta = 7$。#strong[权重随位置指数衰减，大致对应这个位置最终被用上的概率。] 位置 $k$ 只有在前 $k - 1$ 个都被接受时才有用。如果每个位置在前面都被接受的条件下被接受的概率都是 $alpha$，位置 $k$ 被用上的概率就是 $alpha^(k-1) = e^(-(k-1) ln(1 \/ alpha))$，同样按指数衰减。$eta = 7$ 相当于 $alpha = e^(-1\/7) approx 0.87$，此时第 15 个位置的权重只剩 $w_15 approx 0.14$。这是我的解读，论文只说要强调前面的位置；它的消融实验显示，这样加权比所有位置权重相同收敛更快，效果也更好。

在论文的主实验里（Qwen3-8B，Transformers 后端，温度 0，8 个任务取平均），DFlash 的接受长度 $tau = 6.49$，比逐个解码快 4.86 倍；同样设置下，EAGLE-3 用一棵 60 个 token 的 draft 树验证，$tau = 3.40$，快 2.02 倍。注意两者的验证方式不同：EAGLE-3 一次验证一棵树上的多条路径，DFlash 每轮只验证一条序列，#link(<single-sequence-verification>)[后面一节]会讲这个区别。

= DFlash 留下的两个问题 <dflash-limitations>

== 块内的 token 看不到彼此的取值 <intra-block-independence>

DFlash 的一次前向同时算出所有位置的分布。算第 2 个位置的分布 $q_2$ 时，第 1 个位置还没有采样，所以 $q_2$ 不可能依赖第 1 个位置最后取了哪个 token。整块的 draft 分布于是是各个位置分布的乘积：

$ q(x_1, dots, x_gamma) = product_(k=1)^gamma q_k (x_k) $

每个 $q_k$ 学到的，是在前面所有可能的取值上平均之后，位置 $k$ 的分布。当后文有几种合理的接法时，这样拼出来的块就会出问题。DSpark 论文的例子：上下文后面既可以接 "of course"，也可以接 "no problem"，各占一半。DFlash 两个位置的分布各自都是对的，但独立采样会以一半的概率拼出 "of problem" 或 "no course"（@fig-collision 左）。

#figure(fig.fig-collision(), caption: [两种合理接法各占一半时，两个位置独立采样（左）和第 2 个位置看到第 1 个位置的取值后再采样（右）。]) <fig-collision>

这会直接降低接受率。推测解码在温度大于 0 时用的验证规则是：位置 $k$ 的 draft token $x$ 以概率 $min(1, p_k (x) \/ q_k (x))$ 被接受，其中 $p_k$ 是目标模型在这个位置的分布。对 $x$ 取平均，位置 $k$ 的接受概率是

$ sum_x min(p_k (x), q_k (x)) = 1 - 1/2 norm(p_k - q_k)_1 $

也就是 1 减去两个分布的总变差距离。代入上面的例子：

+ 位置 1：$p_1 = q_1 = ("of": 0.5, "no": 0.5)$，接受概率是 1。
+ 位置 2，假设第 1 个位置采样到了 "of"：目标模型此时的分布是 $p_2 = ("course": 1, "problem": 0)$，而 draft 的分布仍是 $q_2 = ("course": 0.5, "problem": 0.5)$，接受概率是 $min(1, 0.5) + min(0, 0.5) = 0.5$。

两个位置的分布单独看都没有错，第 2 个 token 却有一半被拒绝。块越长，后面的位置要和前面越多的取值对上，损失越大。

#callout(kind: "note", title: [DFlash 和 EAGLE-3 的条件接受率曲线形状相反])[
  DSpark 论文测了每个位置的#strong[条件接受率]：只看前 $k - 1$ 个位置都被接受的那些轮次，统计其中第 $k$ 个位置也被接受的比例。在 Qwen3-4B 上，两种 draft 模型的曲线形状相反：

  - #strong[DFlash 起点高，往后下降。] 对话任务第 1 个位置是 0.72，EAGLE-3 只有 0.53。起点高是因为并行 draft 的耗时不随块长增长，可以用 5 层；EAGLE-3 每个 token 都要跑一次，只能用 1 层。往后下降（代码任务从 0.87 降到 0.78，对话任务从 0.72 降到 0.63）就是上面说的独立采样的代价。
  - #strong[EAGLE-3 起点低，往后不降反升]，对话任务升到 0.74。它每一步都以前面实际采样出的 token 为条件，前面的 token 确定了一种说法之后，后面的 token 更好猜。
]

== 每块都整块送去验证 <fixed-block-verification>

DFlash 每轮固定把整块 draft 送给目标模型验证。单个请求时这几乎不花钱：解码阶段的耗时主要在读权重，一次前向多算十几个位置，时间差不多。但服务时一个批次里有很多请求，每个请求贡献 $1 + gamma$ 个位置。批次大到目标模型的前向受算力限制之后，每多一个位置就多一份时间。而块尾的 token 恰恰最可能被拒绝：位置 $k$ 能被接受，前提是它前面 $k - 1$ 个都被接受了。

两篇论文里都能看到这个问题：

- DFlash 论文自己提到，块大时在算力受限的场景（例如大批次）下验证会变贵。它在 SGLang 和 B200 上的测量（Qwen3-8B，Math500）里，相对逐个解码的加速从并发 1 时的 5.1 倍降到并发 32 时的 2.8 倍。
- DSpark 论文统计了送去验证的 draft token 里有多少被接受（Qwen3-4B，固定块长）：数学 76.9%，代码 67.6%，对话只有 45.7%。也就是说在对话任务上，验证 draft 的算力有一半以上花在了最后被丢掉的 token 上。

一个直接的办法是给每个 token 估一个置信度，低于固定阈值的不送去验证。DSpark 论文指出固定阈值没有考虑负载：并发低时多验证几个 token 几乎不花钱，应该多送；并发高时同样的 token 会挤占别的请求，应该少送。

= DSpark

DSpark 在 DFlash 式的并行骨干上加了三样东西（@fig-dspark）：

- 一个#strong[顺序头]，让每个位置在采样时看到前一个位置的取值，对应第一个问题。
- 一个#strong[置信度头]，估计每个 draft token 能通过验证的概率。
- 一个#strong[调度器]，根据置信度和当前负载决定每个请求送多少个 token 去验证。后两样一起对应第二个问题。

#figure(fig.fig-dspark(), caption: [DSpark 的一轮，块长 $gamma = 5$。骨干只跑一次；顺序头从左往右采样，每一步把前一个 token 带来的偏置 $B$ 加到 $U_k$ 上；置信度 $c_k$ 的累乘 $a_k$ 交给调度器，这里调度器决定只验证前 3 个。]) <fig-dspark>

== 顺序头把前一个 token 的取值加回 logits <sequential-head>

骨干和 DFlash 一样跑一次前向，给每个位置 $k$ 一组 logits $U_k$ 和隐藏状态 $h_k$。不同的是，DSpark 不直接从 $U_k$ 采样，而是从左往右逐个采样，每一步在 $U_k$ 上加一个依赖于已采样 token 的偏置 $B_k$：

$ p_k (v | x_0, x_(<k)) = op("softmax")_v (U_k (v) + B_k (x_(<k), v)) $

其中 $v$ 是词表里的一个 token。默认的偏置只看前一个 token，论文叫它 #strong[Markov 头]：

$ B_k (v) = (W_1 [x_(k-1)] W_2)_v, quad W_1 in RR^(V times r), quad W_2 in RR^(r times V) $

$V$ 是词表大小，$r = 256$。$W_1 [x_(k-1)]$ 是查表取出 $x_(k-1)$ 对应的一行（一个 $r$ 维向量），再乘 $W_2$ 投影回整个词表。它相当于一张低秩的二元组表：前一个 token 是什么，下一个 token 该往哪些词偏。

放回上面的例子：骨干给第 2 个位置的 $U_2$ 在 "course" 和 "problem" 上一样高。第 1 个位置采样到 "of" 后，$W_1["of"] W_2$ 抬高 "course"；采样到 "no" 后，$W_1["no"] W_2$ 抬高 "problem"。于是第 2 个位置的分布跟着第 1 个位置走，只会拼出两个真实的短语（@fig-collision 右）。

一轮 draft 的过程如下，置信度头放在下一节讲：

```python
# One DSpark drafting round with the Markov head.
# x0: the anchor token; g: block length; ctx: target context feature.
h, U = backbone(ctx, [x0] + [MASK] * (g - 1))  # one pass for all g positions
draft, conf, prev = [], [], x0
for k in range(g):                             # serial, but each step is tiny
    logits = U[k] + W1[prev] @ W2              # (V,) + (r,) @ (r, V)
    x = sample(softmax(logits))
    c = sigmoid(w @ concat(h[k], W1[prev]))    # confidence head
    draft.append(x); conf.append(c)
    prev = x
```

这里还有一个小改动：DSpark 把锚点所在的位置也当作预测位置，$gamma$ 个输入位置给出 $gamma$ 个 draft，DFlash 则是锚点位置只作输入。

顺序部分很便宜。每一步只是查一行 $W_1$，再做一次 $256 times V$ 的向量乘矩阵。Qwen3 的词表 $V = 151936$，一步约 $3.9 times 10^7$ 次乘加，大约是 Qwen3-4B 处理一个 token（约 $4 times 10^9$ 次乘加）的 1%。论文在批大小 128 下测量，块长从 4 增加到 16 时，顺序头只给整轮耗时增加 0.2% 到 1.3%。

论文把这种结构叫做#strong[半自回归]：重的部分（骨干）一次并行算完，只有轻的部分（偏置）是自回归的。由于每一步仍然是一个普通的 softmax，每个 draft token 的概率 $q_k (x_k)$ 是精确的，上面的验证规则可以照常使用，输出仍然无损。

论文还试了一个 RNN 头，它的偏置除了前一个 token，还看 $h_k$ 和一个循环状态。它只在块较长时比 Markov 头略好一点，所以默认用 Markov 头。

#strong[加上顺序头后，接受长度比 DFlash 高 16% 到 18%。] @tab-tau 是论文离线评测的宏平均，三种 draft 模型在同一框架里重新训练：

#figure(
  table(
    columns: 5,
    align: (left, right, right, right, right),
    table.header([目标模型], [EAGLE-3], [DFlash], [DSpark], [DSpark 比 DFlash]),
    [Qwen3-4B], [3.61], [4.06], [*4.73*], [+16.3%],
    [Qwen3-8B], [3.80], [4.07], [*4.81*], [+18.4%],
    [Qwen3-14B], [3.68], [4.04], [*4.78*], [+18.3%],
  ),
  caption: [接受长度 $tau$ 在 9 个评测集上的平均（GSM8K、MATH、AIME25、MBPP、HumanEval、LiveCodeBench、MT-Bench、Alpaca、Arena-Hard）。块长 7，温度 1.0，关闭调度器，每块都整块验证；三者都只验证一条序列，EAGLE-3 也不用树；DFlash 和 DSpark 各 5 层，EAGLE-3 为 1 层。$tau$ 包括目标模型给出的 1 个 token。],
) <tab-tau>

论文里另外两个观察：2 层的 DSpark 在所有任务类别上都超过 5 层的 DFlash；块越长，DSpark 相对 DFlash 的提升越大，数学任务从约 16% 增加到约 30%，符合“块越长，独立采样损失越大”的分析。需要注意，这些都是接受长度，不是端到端的加速比。

== 置信度头估计每个 token 通过验证的概率 <confidence-head>

置信度头是一个线性层加 sigmoid，输入和顺序头一样，是骨干的隐藏状态和前一个 token 的 $W_1$ 嵌入：

$ c_k = sigma(w^top [h_k ; W_1 [x_(k-1)]]) $

$c_k$ 估计的是：前 $k - 1$ 个 token 都已被接受时，第 $k$ 个 token 被接受的概率，也就是 3.1 节说的条件接受率。训练时它的目标不是 0/1 的“是否被接受”，而是前面推导出的接受概率本身：

$ c_k^* = 1 - 1/2 norm(p_k^d - p_k^t)_1 $

$p_k^d$ 和 $p_k^t$ 分别是 draft 和目标模型在位置 $k$ 的分布。这个目标可以从两个分布直接算出来，比 0/1 标签噪声小。

第 $k$ 个 token 最终能留下来，要求前 $k$ 个都被接受，所以它的#strong[存活概率]是累乘：

$ a_k = product_(i=1)^k c_i $

调度器用的是 $a_k$，所以 $a_k$ 要#strong[校准]：预测 0.8 的那些 token，实际应该有约 80% 留下来。衡量偏差的指标是 ECE（expected calibration error），把预测值分桶后，每个桶里预测概率和实际频率之差的加权平均。原始的置信度头偏乐观，ECE 在 3% 到 8%。论文对每个位置做一次温度缩放，逐个位置搜索让累乘 $a_k$ 的 ECE 最小的温度，校准后平均 ECE 约 1%。

DSpark 的骨干、顺序头和置信度头一起训练，目标模型、词嵌入和 LM head 冻结。总损失是

$ cal(L) = 0.1 dot cal(L)_"ce" + 0.9 dot cal(L)_"tv" + 1.0 dot cal(L)_"conf" $

三项都按 $w_k = e^(-(k-1) \/ gamma)$ 对位置加权。$cal(L)_"ce"$ 是对目标 token 的交叉熵；$cal(L)_"tv"$ 是 $norm(p_k^d - p_k^t)_1$，直接压低总变差距离，也就是直接提高接受概率；$cal(L)_"conf"$ 是 $c_k$ 对 $c_k^*$ 的二元交叉熵。训练数据是 Open-PerfectBlend 的 130 万条提示，回答由各个目标模型重新生成。

== 调度器按整批的吞吐决定验证长度 <batch-scheduler>

有了每个 token 的存活概率，调度器要决定每个请求送多少个 token 去验证。问题是这样的：

- #strong[已知]：批次里有 $R$ 个请求，请求 $r$ 的第 $j$ 个 draft token 的存活概率是 $a_(r,j)$；还有一张在引擎启动时测好的表 $"SPS"(B)$，即目标模型一次前向要处理 $B$ 个位置时，每秒能跑几步（steps per second）。
- #strong[要选]：每个请求的验证长度 $ell_r in {0, 1, dots, gamma}$。
- #strong[要最大化]：整批每秒产出的 token 数 $Theta = tau dot "SPS"(B)$，其中

$ B = sum_r (1 + ell_r), quad tau = sum_r (1 + sum_(j <= ell_r) a_(r,j)) $

$B$ 里的 1 是每个请求必有的那个位置，$tau$ 里的 1 是目标模型每轮必给的那个 token。

把请求 $r$ 的验证长度从 $j - 1$ 加到 $j$，$B$ 增加 1，期望产出 $tau$ 增加 $a_(r,j)$。所以每个 token 的“收益”就是它的存活概率，而“成本”对所有 token 都一样，是 $B$ 加 1 带来的 SPS 下降。调度器因此是贪心的：

```python
# Choose verification lengths l[r] for R requests.
# a[r][j]: survival probability of request r's (j+1)-th draft token.
# SPS[B]: steps/s of a verify pass over B positions, profiled at startup.
cands = sorted(((a[r][j], r, j + 1)
                for r in range(R) for j in range(g)), reverse=True)
l, B, tau = [0] * R, R, float(R)
best = tau * SPS[B]
for a_rj, r, j in cands:        # highest survival first
    B, tau = B + 1, tau + a_rj
    if tau * SPS[B] <= best:    # throughput drops: stop here
        break
    best, l[r] = tau * SPS[B], j
```

同一个请求里 $a_(r,j)$ 随 $j$ 单调不增，所以按存活概率从高到低取，取到的总是每个请求的一段前缀。

用两个请求走一遍。假设 $"SPS"$ 在批次小时几乎不变，之后开始下降：

#figure(
  table(
    columns: 8,
    align: center,
    table.header([$B$], [2], [3], [4], [5], [6], [7], [8]),
    [$"SPS"(B)$], [100], [99], [98], [96], [90], [80], [70],
  ),
  caption: [假设的 SPS 表，只用于这个例子。],
) <tab-sps>

请求 A 的置信度是 $(0.95, 0.9, 0.9)$，存活概率 $a_A = (0.95, 0.86, 0.77)$；请求 B 的置信度是 $(0.6, 0.5, 0.4)$，存活概率 $a_B = (0.6, 0.3, 0.12)$。按存活概率排序后依次加入：

#figure(
  table(
    columns: 5,
    align: (left, right, right, right, left),
    table.header([取出的 token], [$B$], [$tau$], [$Theta$], [结果]),
    [（起点）], [2], [2.00], [200.0], [],
    [A 的第 1 个，0.95], [3], [2.95], [292.1], [$Theta$ 上升，保留],
    [A 的第 2 个，0.86], [4], [3.81], [373.4], [$Theta$ 上升，保留],
    [A 的第 3 个，0.77], [5], [4.58], [439.7], [$Theta$ 上升，保留],
    [B 的第 1 个，0.60], [6], [5.18], [*466.2*], [$Theta$ 上升，保留],
    [B 的第 2 个，0.30], [7], [5.48], [438.4], [$Theta$ 下降，停止],
  ),
  caption: [调度器在两个请求上的每一步。$Theta = tau dot "SPS"(B)$，起点是两个请求都不验证 draft 的情况：$B = 2$，$tau = 2$。],
) <tab-trace>

结果是请求 A 验证 3 个，请求 B 只验证 1 个（@fig-schedule）。B 的第 2 个 token 只有 0.3 的概率留下来，而把它放进批次会让 SPS 从 90 降到 80，不划算。

#figure(fig.fig-schedule(), caption: [左：两个请求每个 draft token 的存活概率，圆圈里是调度器取它们的顺序，绿色的被送去验证。右：每加入一个 token 后整批的 $Theta$。]) <fig-schedule>

如果负载低，SPS 表在 $B = 8$ 之前都几乎是平的，同样的存活概率会让 6 个 token 全部送去验证；负载越高，SPS 下降得越早，验证长度自动缩短。这正是固定阈值做不到的。

#callout(kind: "info", title: [为什么遇到第一个下降就停])[
  按论文的说法，提前停止让“是否验证某个 token”和它后面的 token 无关，这是保持无损所需要的。原因在于 $a_(r,j+1)$ 里的 $c_(j+1)$ 要用到 $W_1 [x_j]$，也就是依赖 $x_j$ 本身。如果为了找全局最优，因为验证 $x_(j+1)$ 划算才把 $x_j$ 也送去验证，那么 $x_j$ 是否被验证就取决于 $x_j$ 是哪个 token，输出分布会偏向那些让下一步置信度高的 token。按存活概率从高到低取、一遇到下降就停，决定 $x_j$ 时只用到不低于 $a_(r,j)$ 的值，而 $a_(r,j)$ 只依赖 $x_(<j)$。代价是：只有当 $Theta$ 随加入的 token 数先升后降（单峰）时，这样得到的才是全局最优。
]

== 在 DeepSeek-V4 上部署 <deepseek-v4-deployment>

论文还把 DSpark 部署在 DeepSeek-V4-Flash 和 V4-Pro 的线上服务里。draft 骨干是 3 层 MoE，块长 $gamma = 5$。为了不让调度拖慢流水线，线上版本用两步之前的置信度估计下一步的批次容量，再按当前的累乘置信度取前 $K$ 个 token。

对比的基线是只预测 1 个 token 的 MTP（MTP-1），不是 DFlash：

- 负载适中时（V4-Flash 低于 200 个并发请求），每个请求的验证长度从 MTP-1 固定的 2 个位置扩大到大约 4 到 6 个，负载升高后再缩回来。
- 在相同的单用户速度下，V4-Flash 在 80 tokens/s 时整体吞吐高 51%，V4-Pro 在 35 tokens/s 时高 52%。
- 在相同的整体吞吐下，单用户速度高 57% 到 85%。

= DFlash 和 DSpark 只验证一条序列 <single-sequence-verification>

到目前为止，每轮验证的都是一条 draft 序列，目标模型接受它的一段前缀。EAGLE 系列默认用的是#strong[树验证]：draft 模型每一步保留 top-$k$ 个候选，展开成一棵树；目标模型用一次前向验证树上的所有路径，注意力 mask 按树的形状设置，每个节点只看得到自己的祖先；最后接受通过验证的最长路径。DFlash 论文对比的 EAGLE-3 就是这样配置的：draft 7 步，每步 top-$k$ = 10，整棵树 16 或 60 个 token。

DFlash 和 DSpark 都只验证一条序列（chain）：

- DSpark 论文的离线评测写明所有 draft 模型都用 chain，包括 EAGLE-3。线上的调度器给每个请求选一个验证长度，也就是一段前缀。
- DFlash 论文没有明说，但它每轮只生成一个块，全文也没有讨论树。

两篇论文都没有正面解释为什么不用树。DSpark 给了下面第 2 条理由，其余几条是我从两种 draft 方式的机制推出来的。

+ #strong[用并行 draft 建树，子节点不随父节点变化。] 建树要在每个分叉点，按父节点选的 token 算出子节点的分布。自回归的 draft 本来就逐步生成，对每个分支各跑一次即可，每个父节点有自己的子节点。DFlash 一次前向只给每个位置一个分布，而且它不依赖前一个位置选了什么（3.1 节）。用它建树，每个父节点下面挂的都是同一组候选，相当于把位置 1 和位置 2 的 top-$k$ 两两组合，像 "of problem" 这样的组合会成倍增加（@fig-tree）。要让子节点依赖父节点，就得对每个分支各跑一次 draft，一次前向的优势也就没了。

+ #strong[树要验证的 token 多，并发高时会降低吞吐。] DSpark 论文评价树验证时说，验证 token 太多会降低服务的整体吞吐。这和 DSpark 的出发点一致：高并发时验证算力宝贵，应该少验证、只验证有把握的 token，而不是多分支撒网。它的调度器也是按 chain 设计的：存活概率 $a_(r,j)$ 沿一条前缀累乘，每多验证一个 token 的收益恰好是 $a_(r,j)$。换成树，问题就变成在整批里挑一组子树，论文没有讨论。

+ #strong[draft 模型越强，树带来的收益越小。] 树的作用是对冲 draft 的不确定性：EAGLE-3 只有 1 层，每一步猜中的把握不大，多留几个候选能补回不少接受长度。DFlash 只验证一条 16 个位置的序列，$tau = 6.49$，已经超过 EAGLE-3 用 60 个 token 的树得到的 3.40。再加树，接受长度能提高的空间更小，验证成本却照样要付。

+ #strong[一条序列在推理引擎里更容易实现。] 树验证需要树形的注意力 mask。DFlash 论文提到，SGLang 的 Spec-v2（让调度和 GPU 执行重叠）不支持 EAGLE-3 的树形 draft，而 DFlash 在 SGLang 上的实验正是开着 Spec-v2 跑的。

#figure(fig.fig-tree(), caption: [两层、每层保留 2 个候选的 draft 树。左：自回归 draft 对每个分支各跑一次，"of" 和 "no" 下面的候选不同。右：直接用并行 draft 每个位置的分布建树，每个父节点下面都是同一组候选，四条路径里有两条不成短语。]) <fig-tree>

这不等于并行 draft 不能用树。DSpark 的相关工作提到，DDTree、TAPS 和 JetSpec 都在把块并行 draft 的单条序列扩展成可验证的树；#link("https://arxiv.org/abs/2604.12989")[arXiv 2604.12989] 就是直接用 DFlash 每个位置的分布建树。这是一个还在进行的方向。

= 小结 <summary>

三种 draft 方式的差别：

#figure(
  table(
    columns: 4,
    align: left,
    table.header([], [EAGLE-3], [DFlash], [DSpark]),
    [draft 怎么生成], [自回归，每个 token 一次前向], [一次并行前向生成整块], [一次并行前向，加一个很小的顺序头],
    [块内后一个 token 能否看到前一个], [能], [不能], [能，通过前一个 token 的偏置],
    [draft 耗时], [随块长线性增长], [几乎不随块长变化], [几乎不随块长变化，顺序头约增加 1%],
    [验证什么], [一棵树上的多条路径（也可以只验证一条序列）], [一条序列，整块], [一条序列，长度按存活概率和负载逐请求决定],
  ),
  caption: [三种 draft 方式的对比。],
) <tab-summary>

- EAGLE-3 的每个 draft token 都能看到前面的 token，但 draft 成本随块长线性增长，块只能短。
- DFlash 用一次前向生成整块，块可以长到 16，代价是块内 token 相互独立，越往后越容易被拒绝；而且无论把握大小都整块验证，在高并发下浪费验证算力。
- DSpark 用一个只看前一个 token 的低秩偏置找回块内依赖，几乎不增加 draft 时间；再用校准过的存活概率和启动时测好的 SPS 表，按整批吞吐决定每个请求验证多少个 token。

DSpark 没有解决的是 draft 端的固定成本：不管请求多难，骨干都要生成完整的一块。对接受率本来就很低的请求，这部分计算收不回来。论文把按难度提前退出的 draft 留作未来工作。
