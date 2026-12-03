#import "@tola/source:0.0.0": tola-meta
#import "@tola-modules/nasapunk:0.0.0": callout, img, qa
#import "/figures/matrix-math.typ" as fig

#tola-meta((
  title: "Math for ML",
  date: "2026-03-18",
  summary: "ML 中常用的数学：向量内积与外积（以及外积与线性注意力的关系）、按行和按列理解矩阵乘法、L1/L2 范数与 KL 散度。",
  tags: ("Math",),
  weight: 10,
))

= 向量内积
== 物理意义
内积本质上是一个向量在另一个向量方向上的投影长度，与基准向量长度的乘积。

- 如果提取特征或求取分量，令 $upright(bold(u))$ 为单位向量（$parallel upright(bold(u)) parallel = 1$），则 $upright(bold(v)) dot.op upright(bold(u))$ 直接输出 $upright(bold(v))$ 在 $upright(bold(u))$ 方向上的标量投影。
- 工程应用： 在信号处理（如傅里叶变换）中，信号与正交基函数的内积，就是在提取该信号在特定频率上的能量分量。在经典力学中，功的计算 $W = upright(bold(F)) dot.op upright(bold(d))$ 就是提取力在位移方向上的有效分量并相乘。

由于内积公式中包含 $cos\(theta\)$，它是衡量高维空间中两个向量方向“一致性”或“对齐程度”的线性算子。

- 当 $upright(bold(a)) dot.op upright(bold(b)) > 0$ 时，夹角为锐角，两者存在正相关性。
- 当 $upright(bold(a)) dot.op upright(bold(b)) = 0$ 时，$cos\(theta\)= 0$，两向量正交（垂直）。在工程上，这意味着两个系统、信号或特征完全独立，互不干涉（即协方差为零）。
- 当 $upright(bold(a)) dot.op upright(bold(b)) < 0$ 时，夹角为钝角，存在负相关性。
- 工程应用： 在机器学习和数据挖掘中，将向量归一化后求内积，即为余弦相似度（Cosine Similarity），常用于衡量文本词向量的语义相似性或推荐系统中用户偏好的匹配度。

#callout(kind: "note", title: "NOTE")[
向量内积天然满足交换律，即 $upright(bold(a)) dot.op upright(bold(b)) = upright(bold(b)) dot.op upright(bold(a))$，即 $upright(bold(a))$ 投影在 $upright(bold(b))$ 上和 $upright(bold(b))$ 投影在 $upright(bold(a))$ 上的#strong[数值]是相等的

]
= 向量外积

上一节的内积 $u^T v$ 把两个同维向量压缩成一个标量；外积（Outer Product）正好相反，它把两个列向量 $u in bb(R)^m$ 和 $v in bb(R)^n$ 撑开成一张 $m times n$ 的矩阵：

$ A = u v^T = mat(delim: "[", u_1; u_2; dots.v; u_m) mat(delim: "[", v_1, v_2, dots.h, v_n) = mat(delim: "[", u_1 v_1, u_1 v_2, dots.h, u_1 v_n; u_2 v_1, u_2 v_2, dots.h, u_2 v_n; dots.v, dots.v, dots.down, dots.v; u_m v_1, u_m v_2, dots.h, u_m v_n) in bb(R)^(m times n) $

矩阵第 $i$ 行第 $j$ 列的元素就是 $A_(i j) = u_i v_j$。下面先看外积的两个基本性质——秩 1 结构与“联想记忆”算子行为——再看线性注意力如何利用它们把变长序列压缩成固定大小的状态矩阵。

== 秩 1 矩阵

只要 $u$ 和 $v$ 都不是零向量，外积 $u v^T$ 生成的矩阵，其秩（Rank）一定为 1。把上面的矩阵按列写开就能直接看出来：

$ u v^T = mat(delim: "[", v_1 u, v_2 u, dots.h, v_n u) $

矩阵的每一列都是 $u$ 的标量倍数，全部落在由 $u$ 张成的同一条一维直线上；按行看，每一行也都是 $v^T$ 的标量倍数。所以线性无关的行或列最多只有 1 个，秩为 1。

反过来，任何复杂的 $m times n$ 矩阵都可以拆成若干个秩 1 矩阵之和，例如奇异值分解（SVD）把矩阵写成 $M = sum_r sigma_r u_r v_r^T$。因此外积常被视作构建线性变换矩阵的#strong[原子操作]。但这里有一个硬上限：每叠加一个外积，矩阵的秩最多加 1，而一个 $m times n$ 矩阵的秩永远不会超过 $min\(m\, n\)$。这个上限决定了单个固定矩阵最多能无损装下多少条独立信息，下一节和线性注意力中都会直接碰到它。

== 联想记忆与投影算子

从算子（Operator）的视角看，外积 $A = u v^T$ 编码了一条有向的键值映射规则。假设我们用矩阵 $A$ 去右乘一个输入列向量 $x in bb(R)^n$，利用矩阵乘法的结合律重新加括号：

$ A x = \(u v^T\) x = u \(v^T x\) $

拆开括号后，计算分成清晰的两步：

- 先算内积 $v^T x$，得到一个标量，衡量输入 $x$ 与 $v$ 的方向对齐程度（即 $x$ 在 $v$ 方向上的投影分量）；
- 再用这个标量去缩放向量 $u$，作为输出。

也就是说，外积 $u v^T$ 存下了一条规则——#strong[当输入 $x$ 包含 $v$ 方向的分量时，就按对应比例输出 $u$]。这就是神经网络中#strong[联想记忆（Associative Memory）]的数学基础。特别地，当 $u = v$ 且 $v$ 是单位向量（$parallel v parallel_2 = 1$）时，$P = v v^T$ 就是一个严格意义上的#strong[正交投影算子]：它满足 $P^2 = v\(v^T v\)v^T = v v^T = P$，把任意向量 $x$ 投影到 $v$ 所在的直线上；而一般的 $u v^T$ 则是把 $v$ 方向的分量映射并缩放到 $u$ 方向。

更进一步，如果我们在同一个矩阵里#strong[叠加多条规则]会发生什么？假设存入两条规则 $A = u_1 v_1^T + u_2 v_2^T$，然后拿第一条规则的触发器 $x = v_1$（设 $parallel v_1 parallel_2 = 1$）去查询：

$ A v_1 = u_1 \(v_1^T v_1\) + u_2 \(v_2^T v_1\) = u_1 + \(v_2^T v_1\) u_2 $

这里会出现两种截然不同的结果：

- 当 $v_1$ 与 $v_2$ 正交（$v_2^T v_1 = 0$）时，第二项归零，查询精确返回 $u_1$，两条规则互不干扰；
- 当 $v_1$ 与 $v_2$ 不正交（$v_2^T v_1 eq.not 0$）时，第二项会混进结果里，产生#strong[串扰（Interference）]。

因为 $n$ 维空间里最多只能找出 $n$ 个两两正交的非零向量，所以往同一个矩阵里塞入超过 $n$ 条规则时，触发器之间必然线性相关，串扰也就无法避免。

== 线性注意力中的外积

标准缩放点积注意力（省略缩放因子 $sqrt(d)$）对长度为 $N$ 的序列计算 $upright("softmax")\(Q K^T\) V$，其中 $Q in bb(R)^(N times d)$、$K in bb(R)^(N times d)$、$V in bb(R)^(N times d_v)$，每一行分别对应一个 token 的查询、键和值。因为中间隔着非线性的 Softmax，必须先显式算出 $N times N$ 的注意力矩阵 $Q K^T$：训练和 prefill 阶段这一步的计算与中间显存开销都是 $O\(N^2\)$，推理阶段则需要缓存全部历史 token 的 KV Cache，显存占用随序列长度线性增长，为 $O\(N\(d + d_v\)\)$。

线性注意力（Linear Attention）去掉 Softmax（或先对 $Q$、$K$ 做核函数特征映射 $phi.alt\(dot.op\)$ 再相乘），这时三个矩阵之间只剩普通矩阵乘法，可以直接利用结合律改写计算顺序：

$ \(Q K^T\) V = Q \(K^T V\) $

把第 $i$ 个 token 的键和值写成列向量 $k_i in bb(R)^d$ 和 $v_i in bb(R)^(d_v)$，那么 $K$ 的第 $i$ 行是 $k_i^T$（因此 $K^T$ 的第 $i$ 列是 $k_i$），$V$ 的第 $i$ 行是 $v_i^T$。按“左矩阵的列乘以右矩阵的行再求和”展开矩阵乘法，$K^T V$ 正好是 $N$ 个外积之和：

$ S = K^T V = mat(delim: "[", k_1, k_2, dots.h, k_N) mat(delim: "[", v_1^T; v_2^T; dots.v; v_N^T) = sum_(i = 1)^N k_i v_i^T in bb(R)^(d times d_v) $

#figure(fig.fig-linear-attn-outer(), caption: [上：标准顺序 $(Q K^T) V$ 先构造随序列长度二次增长的 $N times N$ 注意力矩阵。下：改写为 $Q (K^T V)$ 后，$K^T V$ 将 $N$ 个秩 1 外积 $k_i v_i^T$ 累加进固定尺寸的 $d times d_v$ 状态矩阵 $S$。]) <fig-linear-attn-outer>

注意这里乘法方向与上一节互为转置：深度学习习惯把每个 token 存成行向量，所以这里把键 $k_i$ 放在外积左边、值 $v_i^T$ 放在右边，查询时用行向量 $q^T$ 从左边乘矩阵 $S$，而不是像上一节那样用列向量从右边乘。整个过程分两步发挥外积的作用：

+ #strong[状态压缩（State Compression）]：每一个 $k_i v_i^T$ 都是一个 $d times d_v$ 的秩 1 矩阵，把第 $i$ 个 token 的键（触发器）和值（内容）绑定成一条局部映射规则。对整个序列的 $N$ 个外积求和，就把变长的历史信息压缩进了固定尺寸的状态矩阵 $S in bb(R)^(d times d_v)$。相比标准注意力，它避开了 $O\(N^2\)$ 的注意力矩阵，推理期维护的历史状态也从 $O\(N\(d + d_v\)\)$ 的 KV Cache 降为与序列长度无关的固定 $O\(d dot.op d_v\)$（当 $d_v = d$ 时记作 $O\(d^2\)$）。在自回归生成中，每来一个新 token 只需原地累加前缀状态 $S_t = S_(t - 1) + k_t v_t^T$，不必重扫全部历史。

+ #strong[延迟查询的解析（Resolving the Deferred Query）]：状态矩阵 $S$ 准备好之后，当一个新的查询行向量 $q^T$ 读取信息时，由矩阵乘法的线性性质和结合律可得：

  $ q^T S = q^T (sum_(i = 1)^N k_i v_i^T) = sum_(i = 1)^N \(q^T k_i\) v_i^T $

  查询向量 $q^T$ 会与隐含在 $S$ 中的每一个 $k_i$ 做内积得到标量权重 $q^T k_i$，再用这组权重去线性组合对应的 $v_i^T$。

#callout(kind: "note", title: "NOTE / 结合律无损，但状态容量受限于维度 d")[
这里要区分两组不同的对比基线。第一，在上面的恒等式里，左路 $q^T S$ 与右路 $sum_(i = 1)^N \(q^T k_i\) v_i^T$ 在数学上#strong[严格相等]，用结合律重排计算顺序本身不引入任何误差。第二，常说的“有损压缩”是相对于#strong[保留完整 KV Cache 的标准 Softmax Attention] 而言的：一旦序列长度 $N$ 超过键维度 $d$，这 $N$ 个 $d$ 维键向量就不可能两两正交，而且缺少 Softmax 的指数锐化来压制无关项，查询某一条历史记录时必然混入其他 token 的串扰。累加保证了全局历史都在 $S$ 里没有被截断，代价则是单条信息的精确检索能力受限于维度 $d$。

]

== 例子

下面用一个极简例子（序列长度 $N = 3$，特征维度 $d = 2$，值维度 $d_v = 2$）同时验证两件事：第一，先建状态矩阵 $S$ 再查（左路）与逐个算权重再加权（右路）结果严格一致；第二，当 $N = 3 > d = 2$ 时，信息串扰具体是怎样发生的。

设定以下列向量：

- 查询向量（Query）：$q = mat(delim: "[", 1; 2) arrow.r.double.long q^T = mat(delim: "[", 1, 2)$
- 第 1 个 token：$k_1 = mat(delim: "[", 1; 0)$，$v_1 = mat(delim: "[", 1; 1) arrow.r.double.long v_1^T = mat(delim: "[", 1, 1)$
- 第 2 个 token：$k_2 = mat(delim: "[", 0; 1)$，$v_2 = mat(delim: "[", 2; 0) arrow.r.double.long v_2^T = mat(delim: "[", 2, 0)$
- 第 3 个 token：$k_3 = mat(delim: "[", 1; 1)$，$v_3 = mat(delim: "[", 0; 2) arrow.r.double.long v_3^T = mat(delim: "[", 0, 2)$

下面分别按#strong[先构建状态矩阵 $S$]（等式左边）和#strong[先计算注意力权重]（等式右边）两条路径计算。

=== 左边：$q^T S$

先不看查询 $q$，把序列里所有 token 的键值对压缩进状态矩阵 $S$。

第一步，计算每个 token 的外积 $k_i v_i^T$（$2 times 1$ 乘以 $1 times 2$，得到 $2 times 2$ 矩阵）：

$ k_1 v_1^T = mat(delim: "[", 1; 0) mat(delim: "[", 1, 1) = mat(delim: "[", 1, 1; 0, 0)\, quad k_2 v_2^T = mat(delim: "[", 0; 1) mat(delim: "[", 2, 0) = mat(delim: "[", 0, 0; 2, 0)\, quad k_3 v_3^T = mat(delim: "[", 1; 1) mat(delim: "[", 0, 2) = mat(delim: "[", 0, 2; 0, 2) $

第二步，把三个 $2 times 2$ 矩阵直接相加，得到压缩后的状态矩阵 $S$：

$ S = sum_(i = 1)^3 k_i v_i^T = mat(delim: "[", 1, 1; 0, 0) + mat(delim: "[", 0, 0; 2, 0) + mat(delim: "[", 0, 2; 0, 2) = mat(delim: "[", 1, 3; 2, 2) $

第三步，用行向量 $q^T$ 左乘矩阵 $S$：

$ q^T S = mat(delim: "[", 1, 2) mat(delim: "[", 1, 3; 2, 2) = mat(delim: "[", 1 times 1 + 2 times 2, 1 times 3 + 2 times 2) = bold(mat(delim: "[", 5, 7)) $

=== 右边：$sum_(i = 1)^3 \(q^T k_i\) v_i^T$

不构建中间矩阵 $S$，直接让查询 $q$ 与每个 $k_i$ 算相似度，再用相似度加权对应的 $v_i^T$。

第一步，计算 $q^T$ 与各个 $k_i$ 的内积（标量相似度）：

$ q^T k_1 = mat(delim: "[", 1, 2) mat(delim: "[", 1; 0) = 1\, quad q^T k_2 = mat(delim: "[", 1, 2) mat(delim: "[", 0; 1) = 2\, quad q^T k_3 = mat(delim: "[", 1, 2) mat(delim: "[", 1; 1) = 3 $

第二步，用标量权重缩放对应的 $v_i^T$ 并求和：

$ sum_(i = 1)^3 \(q^T k_i\) v_i^T = 1 times mat(delim: "[", 1, 1) + 2 times mat(delim: "[", 2, 0) + 3 times mat(delim: "[", 0, 2) = mat(delim: "[", 1, 1) + mat(delim: "[", 4, 0) + mat(delim: "[", 0, 6) = bold(mat(delim: "[", 5, 7)) $

两条路径的结果完全一致。

=== 用同一组数看 $N > d$ 时的串扰

现在把问题换成精准检索：假设我们只想取出第 2 个 token 的值 $v_2^T = mat(delim: "[", 2, 0)$，于是拿它的键 $q = k_2 = mat(delim: "[", 0; 1)$ 作为查询向量。

- #strong[只存入前 2 个 token（$N = 2 = d$）时，可以精确无损召回]：此时 $k_1 = mat(delim: "[", 1; 0)$ 与 $k_2 = mat(delim: "[", 0; 1)$ 刚好正交，状态矩阵是 $S_(1:2) = k_1 v_1^T + k_2 v_2^T = mat(delim: "[", 1, 1; 2, 0)$。查询得到：
  $ k_2^T S_(1:2) = mat(delim: "[", 0, 1) mat(delim: "[", 1, 1; 2, 0) = mat(delim: "[", 2, 0) = v_2^T $
- #strong[加入第 3 个 token（$N = 3 > d$）后，$v_3$ 必然混进输出]：二维空间里放不下第 3 个两两正交的键，这里 $k_3 = mat(delim: "[", 1; 1) = k_1 + k_2$，与 $k_2$ 的内积为 $1 eq.not 0$。再用同一个查询 $q = k_2$ 去读完整状态 $S$，得到：
  $ k_2^T S = mat(delim: "[", 0, 1) mat(delim: "[", 1, 3; 2, 2) = mat(delim: "[", 2, 2) = v_2^T + v_3^T $

事实上，因为 $k_3 = k_1 + k_2$，对任意二维查询 $q in bb(R)^2$ 都有 $q^T k_3 = q^T k_1 + q^T k_2$。根本不存在一个线性查询 $q$ 能同时满足 $q^T k_2 = 1$ 且 $q^T k_1 = q^T k_3 = 0$。把 3 条键值规则压进只有 2 行的矩阵 $S$ 后，单条历史记录已经无法通过线性查询干净地剥离出来。
= 向量右乘矩阵
$ M upright(bold(v)) $

- Shape
  - 矩阵: (m, n)
  - 向量: (n, 1)
  - 结果: (m, 1)
- 代数意义: #strong[矩阵列向量的线性组合]
  - 当我们计算 $M upright(bold(v))$ 时，实际上是以向量 $upright(bold(v))$ 的各个元素作为权重，对矩阵 $M$ 的各个列向量进行线性加权求和

采用“行列”的方式进行计算，$M$ 的每一列 $M_i$ #strong[在不同的计算轮次中]都是与 $v_i$ 进行计算。

- $a_11\,a_21$ 总是和 $v_1$ 相乘

$ M = mat(delim: "[", a_11, a_12, a_13; a_21, a_22, a_23)\,quad upright(bold(v)) = mat(delim: "[", v_1; v_2; v_3) $

$ M upright(bold(v)) = mat(delim: "[", a_11 v_1 + a_12 v_2 + a_13 v_3; a_21 v_1 + a_22 v_2 + a_23 v_3) $

$ = v_1 mat(delim: "[", a_11; a_21) + v_2 mat(delim: "[", a_12; a_22) + v_3 mat(delim: "[", a_13; a_23) $

== 矩阵乘法: B 切分列向量
$ C = A B $

矩阵 $B$ 由 $n$ 个 $k times 1$ 的列向量 $upright(bold(b))_1\,upright(bold(b))_2\,dots.h\,upright(bold(b))_n$ 组成，即：

$ B = mat(delim: "[", upright(bold(b))_1, upright(bold(b))_2, dots.h, upright(bold(b))_n) $

当矩阵 $A$ 乘以矩阵 $B$ 时，实际上是矩阵 $A$ 分别去右乘矩阵 $B$ 的每一个列向量。结果矩阵 $C$ 的各个列，正是这些独立乘法的结果：

$ C = A B = A mat(delim: "[", upright(bold(b))_1, upright(bold(b))_2, dots.h, upright(bold(b))_n) = mat(delim: "[", A upright(bold(b))_1, A upright(bold(b))_2, dots.h, A upright(bold(b))_n) $

结果矩阵 $C$ 的第 $j$ 列（即 $A upright(bold(b))_j$），是矩阵 $A$ 的所有列向量的线性组合。

#callout(kind: "note", title: "NOTE / 助记")[
- 矩阵乘列向量得到列向量，计算方式为对矩阵的列做加权求和
- 把 B 矩阵看作列向量集合，B 的第 j 列就是对 A 的列做加权求和，结果存入 C 的第 j 列

]
== 矩阵右乘对角方阵
$ C = A D = A mat(delim: "[", lambda_1, 0, dots.h.c, 0; 0, lambda_2, dots.h.c, 0; dots.v, dots.v, dots.down, dots.v; 0, 0, dots.h.c, lambda_n) $

效果: #strong[对 A 的列进行缩放]

简单推导：

- 向量右乘矩阵 -\> 对矩阵的列进行线性组合 -\> 向量的各个元素代表对矩阵各个列的加权
- $D$ 每一列中只有一个数值不为 0 -\> 只对某一特定的列进行加权

= 向量左乘矩阵
$ upright(bold(u))^T M $

- Shape
  - 向量: (1, m)
  - 矩阵: (m, n)
  - 结果: (1, n)
- 代数意义: #strong[矩阵行向量的线性组合]
  - 当我们计算 $upright(bold(u))^T M$ 时，是以行向量 $upright(bold(u))^T$ 的各个元素作为权重，对矩阵 $M$ 的各个行向量进行线性加权求和。

采用“行列”的方式进行计算，$M$ 的每一行 $M_i$ #strong[在不同的计算轮次中]都是与 $u_i$ 进行计算。

- $a_11\,a_12\,a_13$ 总是和 $u_1$ 相乘

$ upright(bold(u))^T = mat(delim: "[", u_1, u_2)\,quad M = mat(delim: "[", a_11, a_12, a_13; a_21, a_22, a_23) $

$ upright(bold(u))^T M = mat(delim: "[", u_1 a_11 + u_2 a_21, u_1 a_12 + u_2 a_22, u_1 a_13 + u_2 a_23) $

$ = u_1 mat(delim: "[", a_11, a_12, a_13) + u_2 mat(delim: "[", a_21, a_22, a_23) $

== 矩阵乘法: A 切分为行向量
矩阵 $A$ 由 $m$ 个 $1 times k$ 的行向量 $upright(bold(a))_1^T\,upright(bold(a))_2^T\,dots.h\,upright(bold(a))_m^T$ 组成，即：

$ A = mat(delim: "[", upright(bold(a))_1^T; upright(bold(a))_2^T; dots.v; upright(bold(a))_m^T) $

当矩阵 $A$ 乘以矩阵 $B$ 时，实际上是矩阵 $A$ 的每一个行向量分别去左乘矩阵 $B$。结果矩阵 $C$ 的各个行，正是这些独立乘法的结果：

$ C = A B = mat(delim: "[", upright(bold(a))_1^T; upright(bold(a))_2^T; dots.v; upright(bold(a))_m^T) B = mat(delim: "[", upright(bold(a))_1^T B; upright(bold(a))_2^T B; dots.v; upright(bold(a))_m^T B) $

结果矩阵 $C$ 的第 $i$ 行（即 $upright(bold(a))_i^T B$），是矩阵 $B$ 的所有行向量的线性组合

#callout(kind: "note", title: "NOTE / 助记")[
- 行向量乘矩阵得到行向量，计算方式为对矩阵的行做加权求和
- 把 A 矩阵看作行向量集合，A 的第 i 行就是对 B 的行做加权求和，结果存入 C 的第 i 行

]
== 矩阵左乘对角方阵
$ C = D A = mat(delim: "[", lambda_1, 0, dots.h.c, 0; 0, lambda_2, dots.h.c, 0; dots.v, dots.v, dots.down, dots.v; 0, 0, dots.h.c, lambda_n) A $

效果: #strong[对 A 的行进行缩放]

简单推导：

- 向量左乘矩阵 -\> 对矩阵的行进行线性组合 -\> 向量的各个元素代表对矩阵各个行的加权
- $D$ 每一行中只有一个数值不为 0 -\> 只对某一特定的行进行加权

= 范数

== L1 范数
The $L_1$ norm calculates the sum of the absolute values of all elements within a vector or matrix.

Calculation: For a weight vector $w$ with $n$ elements, the $L_1$ norm is defined as:

$ parallel w parallel_1 = sum_(i = 1)^n\|w_i\| $

#callout(kind: "info", title: "INFO / Related to LLM")[
Pruning Context: When applying the $L_1$ norm to a structural group (like a specific attention channel), you take the absolute value of every single parameter in that channel and sum them up. A low $L_1$ norm indicates that the parameters in that group are collectively very close to zero.

]

== L2 范数
The $L_2$ norm calculates the standard Euclidean distance of the weight vector from the origin. It is the square root of the sum of the squared values of the elements.

Calculation: For the same weight vector $w$, the $L_2$ norm is defined as:

$ parallel w parallel_2 = sqrt(sum_(i = 1)^n w_i^2) $

#figure(fig.fig-l1-l2(), caption: [The same vector under $L_1$ and $L_2$: squaring shrinks elements below 1 and amplifies those above 1.]) <fig-l1-l2>

#callout(kind: "info", title: "INFO / Related to LLM")[
Pruning Context: Because the $L_2$ norm squares each parameter before summing them, #strong[it disproportionately heavily weights larger parameters]. A structural group with just a few very large weights will have a high $L_2$ norm, even if the rest of the weights are near zero. Conversely, a group with consistently small weights will have a low $L_2$ norm and will be targeted for pruning.

]
#figure(fig.fig-pruning-groups(), caption: [Two groups of weights: $L_1$ and $L_2$ disagree on which one is smaller and should be pruned.]) <fig-pruning-groups>

=== $L_2$ 误差
$L_2$ 误差（$L_2$ Error，或基于 $L_2$ 范数的误差）是一种用于衡量两个向量、矩阵或张量之间差异的标准指标。在几何意义上，它等价于多维空间中的欧几里得距离

给定一个真实值张量 $Y$ 和一个预测值（或近似值）张量 $hat(Y)$，假设它们被展平为包含 $n$ 个元素的向量。$L_2$ 误差的计算方式是将它们对应位置元素的差值进行平方，然后求和，最后对总和开平方根。其标准的数学公式表示为：

$ E = parallel Y - hat(Y) parallel_2 = sqrt(sum_(i = 1)^n\(Y_i - hat(Y)_i\)^2) $

平方的特性：使得正负误差不会相互抵消，且由于平方项的存在，它会对较大的个别偏差施加极其严厉的惩罚（例如，差值为 2 的惩罚是 4，而差值为 10 的惩罚高达 100）。

= KL 散度

KL 散度（Kullback–Leibler Divergence）用来衡量两个概率分布 $P$ 和 $Q$ 有多不一样。在机器学习里，$P$ 通常是真实分布或原版大模型，$Q$ 通常是我们的预测分布或压缩后的近似模型。用一句话概括它的直觉：

#strong[如果世界是按 $P$ 来出题的，把 $P$ 换成近似模型 $Q$ 之后，平均每次预测会多付出多少额外损失。]

== 为什么单个事件的损失是 $-log q$

理解 KL 散度之前，先看单个词（或单个事件）$x$ 出现时，为什么模型的预测损失写成 $-log q\(x\)$。

假设语言模型看到上文“今天天气真\_\_\_”，真实出现的下一个词是“好”，模型给“好”分配的概率是 $q$。我们想设计一个合理的惩罚分数（损失），它需要同时满足三条直觉：

- 猜得越准（$q arrow.r 1$），损失应该越接近 $0$；
- 猜得越离谱（$q arrow.r 0$），惩罚应该暴涨（如果模型说正确答案的概率只有 $0.001$，结果它真的出现了，应该重罚）；
- 连续预测一整句话时，联合概率是每个词的概率#strong[相乘]（$q_1 times q_2 times dots.h$），但几百个小数连乘很快会下溢成 $0$、梯度也会消失；换成每个词的损失#strong[相加]，既数值稳定，又能按词独立求梯度，还方便除以词数算平均损失。

把乘法变成加法、把 $1$ 变成 $0$、且在 $q arrow.r 0$ 时冲向正无穷的函数，就是 $-log q$。这就是单个事件上的#strong[负对数似然（NLL，Negative Log-Likelihood）]；平时常看的困惑度就是 $upright("PPL") = e^(upright("平均 NLL"))$。

从信息论的#strong[数据压缩]视角看，$-log_2 q$ 刚好还是最优编码所需的比特数：如果 4 个词的出现概率分别是 $1/2, 1/4, 1/8, 1/8$，为了省总流量，高频词分配短码 `0`（$1$ bit $= -log_2(1/2)$），低频词分配长码 `110`、`111`（$3$ bits $= -log_2(1/8)$）。如果对数底数换成自然常数 $e$（即 $ln$），单位就从 bit 变成 #strong[nat]，含义完全相同。

#figure(fig.fig-nll-curve(), caption: [左：概率 $q$ 越接近 0，损失 $-log_2 q$ 增长越陡峭。右：在最优前缀编码中，概率为 $q$ 的词正好占 $-log_2 q$ 个 bit。]) <fig-nll-curve>

== 熵与交叉熵：从单个事件到整个分布

知道了单个事件的代价是 $-log q$，下一步就是算#strong[整个分布上的平均代价]：把每个事件的单次代价，按它在真实世界 $P$ 里实际出现的频率 $P(x)$ 做加权平均。

- #strong[熵（Entropy）$H(P)$]：如果用真实分布 $P$ 自己来预测（或设计最优编码），事件 $x$ 出现时的代价是 $-log P(x)$，按 $P(x)$ 加权平均就是：

  $ H(P) = - sum_(x in cal(X)) P(x) log P(x) $

  它衡量的是真实分布 $P$ 本身的不确定性，也是任何模型在 $P$ 上能达到的#strong[理论最低平均损失]（或最短平均编码长度）。
- #strong[交叉熵（Cross-Entropy）$H(P, Q)$]：如果真实世界按 $P$ 出题，但我们手里只有近似模型 $Q$，那么每次事件 $x$ 出现时，模型付出的代价变成 $-log Q(x)$，再按真实频率 $P(x)$ 加权平均，就得到交叉熵：

  $ H(P, Q) = - sum_(x in cal(X)) P(x) log Q(x) $

  之所以叫“#strong[交叉]”，是因为公式里混用了两个分布：#strong[权重来自真实分布 $P$（谁来出题），单次代价来自模型分布 $Q$（谁来答题）]。它的含义就是：用 $Q$ 的想法去预测或编码真实世界 $P$，平均每个事件要花多少损失（或多少 bit）。

== 从交叉熵到 KL 散度

用近似模型 $Q$ 预测的平均损失是 $H(P, Q)$，而用真实分布 $P$ 自己的理论最低平均损失是 $H(P)$。两者相减，就是把 $P$ 换成 $Q$ 之后#strong[平均每次多付出的额外损失]，也就是 KL 散度：

$ D_(K L)(P parallel Q) = H(P, Q) - H(P) = sum_(x in cal(X)) P(x) (- log Q(x) - (- log P(x))) = sum_(x in cal(X)) P(x) log frac(P(x), Q(x)) $

对单个事件 $x$ 而言，$(-log Q(x)) - (-log P(x)) = log frac(P(x), Q(x))$ 是它多付出的损失；再按 $P(x)$ 加权平均，就回到上面的总式。这个定义带来三个非常关键的性质：

- #strong[按 $P(x)$ 加权]：$P$ 觉得高频出现的词，$Q$ 猜偏了惩罚就很重；$P(x) approx 0$ 的冷门词，$Q$ 稍微偏一点几乎不算账。
- #strong[恒非负（$D_(K L) >= 0$），且仅当 $Q = P$ 时为 0]：对某一个具体事件，如果 $Q(x) > P(x)$，那一项的贡献会是负的；但把所有事件按 $P(x)$ 加权加起来，总和永远不会小于 0（换句话说，交叉熵 $H(P, Q)$ 永远不会比理论下限 $H(P)$ 更低）。
- #strong[对“把可能当成不可能”极度敏感]：相比直接算概率绝对差 $|P - Q|$，KL 看的是比值 $log(P/Q)$。如果某词真实概率有 $0.1$，近似模型把它压成 $0.0001$，绝对差只有 $0.0999$，但比值暴跌 $1000$ 倍，KL 会立刻报警。同时注意它不对称：$D_(K L)(P parallel Q) eq.not D_(K L)(Q parallel P)$。

== 手算例子

取 4 个离散结果，真实分布 $P = [0.5, 0.2, 0.2, 0.1]$，预测分布 $Q = [0.4, 0.3, 0.2, 0.1]$，使用自然对数 $ln$（单位为 nats）逐项计算：

- $x_1$：$0.5 times ln(0.5 / 0.4) = 0.5 times ln(1.25) approx +0.1116$（$Q$ 低估了高频项，带来正损失）
- $x_2$：$0.2 times ln(0.2 / 0.3) = 0.2 times ln(0.6667) approx -0.0811$（$Q$ 高估了该项，单项为负）
- $x_3$：$0.2 times ln(0.2 / 0.2) = 0$
- $x_4$：$0.1 times ln(0.1 / 0.1) = 0$

#figure(fig.fig-kl-example(), caption: [KL 散度逐项拆解：单项 $P(x) ln(P(x) \/ Q(x))$ 可以为负，但总和恒不小于 0。]) <fig-kl-example>

四项相加：

$ D_(K L)(P parallel Q) = 0.1116 + (- 0.0811) + 0 + 0 = 0.0305 upright(" nats") $

== 在机器学习与 LLM 中的常见用途

范数（L1 / L2）通常用来约束或裁剪网络权重，而 KL 散度主要用来对齐代表概率分布的网络输出：

- #strong[交叉熵损失（Cross-Entropy Loss）]：在标准分类或语言模型预训练里，每个位置只有一个确定的标准答案 $y$，真实分布 $P$ 是 one-hot 向量（$P(y) = 1$，其余词都是 $0$）。把它代进 $D_(K L)(P parallel Q) = H(P, Q) - H(P)$：
  - $P$ 自身的熵 $H(P) = 0$：正确答案那一项是 $1 times log 1 = 0$，其余项 $P(x) = 0$（信息论约定 $0 log 0 = 0$，不会发生的事件不贡献损失），说明真实答案没有不确定性；
  - 交叉熵 $H(P, Q)$ 只剩正确答案那一项：其余词都乘了 $P(x) = 0$ 被消掉，总和直接退化成 $-log Q(y)$。

  合起来就是 $D_(K L)(P parallel Q) = -log Q(y) - 0 = -log Q(y)$。因此训练时最小化交叉熵损失 $-log Q(y)$，在数值和梯度上都完全等价于最小化 $D_(K L)(P parallel Q)$。
- #strong[知识蒸馏（Knowledge Distillation）]：把大模型（teacher，$P$）压缩成小模型（student，$Q$）时，老师给出的是软标签分布，此时 $H(P) > 0$，但因为 $P$ 固定不变、不参与求导，最小化 $D_(K L)(P parallel Q)$ 与最小化交叉熵 $H(P, Q)$ 的梯度仍然完全一致。这样做可以让小模型不仅学到“最高概率的那个答案”，还把大模型对所有次优候选词的相对置信度一起学下来。
- #strong[量化与稀疏化的敏感度评估]：评估裁剪某一个层对 LLM 的破坏时，用 $D_(K L)(P parallel Q)$ 比真实文本上的 $Delta upright("NLL")$ 稳定得多，具体原因见下一节。

== 为什么量化与稀疏评估常用 KL 而不是 $Delta upright("NLL")$

给 LLM 做逐层量化或稀疏敏感度分析时，目标是衡量“只改某一个层”带来的微小分布偏移，而手头的校准集通常只有几十到几百条样本。在这种场景下，真实文本上的 $Delta upright("NLL") = (-log Q(y)) - (-log P(y))$ 信噪比很差，而 $D_(K L)(P parallel Q)$ 要干净得多。

#strong[先看一个直观例子。] 假设上文是“今天天气真\_\_\_”，原版全精度模型 $P$ 和近似模型 $Q$ 给出的候选词概率如下：

#table(
  columns: 4,
  align: (left, right, right, left),
  [*候选词 $x$*], [*原模型 $P(x)$*], [*近似模型 $Q(x)$*], [*变化方向*],
  [好], [$0.50$], [$0.40$], [被低估],
  [不错], [$0.30$], [$0.45$], [被高估],
  [热], [$0.15$], [$0.10$], [被低估],
  [差], [$0.05$], [$0.05$], [不变],
)

显然 $Q$ 已经偏离了 $P$。注意，在这个位置做一次前向计算，原模型 $P$ 和近似模型 $Q$ 其实都已经通过 softmax 算出了#strong[整个词表]的完整概率向量（实际 LLM 词表通常有十几万维，上表简化成了 4 个词）。区别在于两种指标怎么用这条向量：

- #strong[$Delta upright("NLL")$ 只从十几万个概率里挑 1 个格来看，其余全部扔掉]：它去查语料里这一句实际写出的下一个词 $y$，只取 $P(y)$ 和 $Q(y)$ 这一对数算差值：
  - 如果语料里写的是“今天天气真#strong[好]”，就只看“好”这一行，$Delta upright("NLL") = ln(0.50 \/ 0.40) = +0.223$（觉得量化变差了）；
  - 如果语料里写的是“今天天气真#strong[不错]”，就只看“不错”这一行，$Delta upright("NLL") = ln(0.30 \/ 0.45) = -0.405$（变成#strong[负数]，看起来竟然像量化让模型变好了）。
- #strong[KL 散度不管语料里写了哪个词，直接把这十几万个格全部用上]：它把 $P$ 和 $Q$ 已经算好的整条词表概率向量逐项对比，再按 $P(x)$ 加权求和（上表 4 个词全部参与计算）：

$ D_(K L)(P parallel Q) = 0.50 ln(0.50 \/ 0.40) + 0.30 ln(0.30 \/ 0.45) + 0.15 ln(0.15 \/ 0.10) + 0 = +0.0508 $

也就是说，同样做一次前向计算，$Delta upright("NLL")$ 扔掉了绝大部分词表输出，只靠语料碰巧写到的那 1 个词来估计偏移；而 KL 散度把当前位置整个输出分布的偏移一次性全部量完，并且恒大于等于 $0$，不会因为碰巧抽到被高估的词而翻转符号。

#strong[从泰勒展开看“消掉一阶噪声”。] 设裁剪单个层带来的扰动很小，把近似模型写成 $Q(x) = P(x) + delta(x)$，其中 $delta(x)$ 的量级为 $O(epsilon)$。因为 $P$ 和 $Q$ 都是合法概率分布、总和均为 $1$，所以必然有 $sum_x delta(x) = 0$。对单次 $Delta upright("NLL")(y)$ 在 $delta(y) = 0$ 附近做二阶泰勒展开：

$ Delta upright("NLL")(y) = log frac(P(y), P(y) + delta(y)) approx underbrace(- frac(delta(y), P(y)), upright("一阶采样噪声 ") O(epsilon)) + underbrace(frac(1, 2) (frac(delta(y), P(y)))^2, upright("二阶真实偏离 ") O(epsilon^2)) $

当扰动很小时（比如 $epsilon = 0.01$），单次 $Delta upright("NLL")$ 里可正可负的一阶项量级是 $0.01$，比真正反映分布破坏的二阶项（$0.0001$）大两个数量级；只有把非常长的文本平均起来，正负一阶噪声才能慢慢抵消。

而 KL 散度对上式按原模型 $P(x)$ 在整个词表上求期望，一阶项直接变成：

$ sum_(x in cal(X)) P(x) (- frac(delta(x), P(x))) = - sum_(x in cal(X)) delta(x) = 0 $

一阶采样噪声在单个 token 位置上就被#strong[精确消成 0]，剩下的全是恒正的二阶偏离信号：

$ D_(K L)(P parallel Q) approx frac(1, 2) sum_(x in cal(X)) frac(delta(x)^2, P(x)) $

因此在工程上做逐层量化、剪枝或稀疏敏感度排序时，用 $D_(K L)(P parallel Q)$ 只需要很小的校准集（几十到几百条样本），就能给出稳定、无负值的各层敏感度排序，而 $Delta upright("NLL")$ 或 $Delta upright("PPL")$ 在同等样本量下很容易被采样噪声淹没。

= ML
== Linear
`nn.Linear(in_features=m, out_features=n)`

$ y = x W^top $

如果输入向量 $x$ 的形状是 $\(1\,m\)$，你想得到一个形状为 $\(1\,n\)$ 的输出 $y$，逻辑上最自然的权重矩阵 $W_(upright("logical"))$ 形状就应该是 $\(m\,n\)$。此时公式就是完美的 $y = x W_(upright("logical"))$

在 PyTorch 中，当我们实例化一个标准的线性层 `nn.Linear(in_features=m, out_features=n)` 时，它在底层初始化的权重矩阵 $W_(p h y s i c a l)$（即 `layer.weight`）的形状并不是 $\(m\,n\)$，而是 $\(n\,m\)$。

所以为了方便理解，公式可以写为

$ y = x W_(p h y s i c a l)^top $

#qa(
  [为什么 PyTorch 把逻辑上 $(m, n)$ 的矩阵存放为 $(n, m)$ 呢？],
  open: true,
)[
  因为 PyTorch 底层按照 row-major 的顺序在连续的内存空间中存储多维数组：

  - 如果按逻辑形态存为 $(m, n)$，计算第 $i$ 个神经元时就需要跨步（Stride）去读取矩阵的第 $i$ 列，这会导致非连续的访存跳跃，严重拖慢计算速度；
  - 如果物理权重存储为 $(n, m)$，那么这矩阵的第 $i$ 行刚好包含了这 $m$ 个所需的权重，且它们在物理内存中是完全连续的。

  #figure(fig.fig-linear-layout(), caption: [按行优先（row-major）存储时，逻辑形状 $(m, n)$ 读一列需要跨步 $n$；PyTorch 存成 $(n, m)$ 后，每个输出神经元所需的 $m$ 个权重刚好连续排在一行里。]) <fig-linear-layout>

  #html.hr()

  从数学记号的历史惯例看，两者也是一致的：

  - 在传统的线性代数中，数据点默认被定义为#strong[列向量] $(m, 1)$，为了让结果为 $(n, 1)$，$W$ 的 shape 就应该为 $(n, m)$：$y = W x$；
  - 在深度学习时代，多条数据被习惯性地按照行堆叠存放，每个数据变为了行向量 $(1, m)$。将 $y = W x$ 的两边同时转置，就得到了 $y^top = x^top W^top$，也就是 $y = x W^top$（其中 $x$ 为 $(1, m)$，$W^top$ 为 $(m, n)$）。
]
