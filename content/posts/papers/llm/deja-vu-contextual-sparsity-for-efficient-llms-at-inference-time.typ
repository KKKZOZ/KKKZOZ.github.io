#import "@tola/source:0.0.0": tola-meta
#import "@tola-modules/nasapunk:0.0.0": callout, img

#tola-meta((
  title: "Deja Vu Contextual Sparsity for Efficient LLMs at Inference Time",
  date: "2025-08-04",
  summary: "Deja Vu accelerates LLM inference by exploiting input-dependent sparsity in attention heads and MLP neurons through asynchronous cross-layer predictors, on-demand KV recomputation, kernel fusion, and coalesced weight layouts.",
  tags: ("arXiv-23", "LLM-Inference", "Theoretical"),
))

#quote(block: true)[
Intensive Reading
]

= Author Info
- #link("https://zichangliu.notion.site/")[Zichang Liu]：Research Scientist at Meta.
- #link("https://juewang725.github.io/")[Jue Wang, Ph.D]: Founder & President of Stylar AI (stylar.ai).
- #link("https://tridao.me/")[Tri Dao]: Assistant Professor of Computer Science at~#link("https://www.cs.princeton.edu/")[Princeton University]. Chief Scientist at~#link("https://together.ai/")[Together AI].

= Background
== LLM Inference Latency Breakdown
#img("/assets/images/pasted-image-20250804094821.png", alt: "pasted-image-20250804094821")
= Challenges
Speeding up inference-time sparse LLMs in wall-clock time while maintaining quality and in-context learning abilities remains a challenging problem.

While sparsity and pruning have been well-studied, they have not seen wide adoption on LLMs due to the poor quality and efficiency trade-offs on modern hardware such as GPUs:

- It is infeasible to retrain or iteratively prune models at the scale of hundreds of billions of parameters.
- It is challenging to find sparsity that preserves the in-context learning ability of LLMs.
- It is hard to achieve wall-clock time speed-up with unstructured sparsity due to its well-known difficulty with modern hardware.

= Insights
This paper envisions #strong[contextual sparsity], which are #strong[small, input-dependent sets of attention heads and MLP parameters that lead to (approximately) the same output as the full model for an input].

#strong[Contextual sparsity can be used for inference optimization due to the significant reduction of Memory I/O.]

There are three related challenges:

+ How to verify its existence?
+ How to predict the sparsity for a given input in advance?
+ How to achieve end-to-end wall-clock time speedup?

= Approaches
== Pre-trained LLMs are Contextually Sparse
这部分可以总结为三个 observations:

+ Contextual sparsity exists.
+ Token embeddings naturally form clusters after multi-layer processing, leading to a sparse distribution of attention scores.
+ Activations are slowly changing across layers.

论文通过一个简单的“双通道”实验验证了其存在性。首先，在第一次前向传播中，记录下对于给定输入，哪些注意力头和MLP神经元的输出范数较大，即哪些是“活跃”的。然后在第二次前向传播时，只使用这些被记录下来的“活跃”参数进行计算。实验发现，仅使用这一小部分参数，模型的性能与使用完整模型几乎没有差异。

平均而言，可以对注意力头施加高达 #strong[80%] 的稀疏度，对 MLP 神经元施加高达 #strong[95%] 的稀疏度。综合起来，对于一个给定的输入，总的结构化稀疏度约为 #strong[85%]。这证明了巨大的、可被利用的冗余是存在的。

MLP blocks 的上下文稀疏性很符合直觉，但注意力模块也存在这种特性，论文对此进行了深入研究。

#img("/assets/images/pasted-image-20250804095948.png", alt: "pasted-image-20250804095948")
论文发现注意力头可以分为两类：

- Heavy hitter heads: 这些头的注意力会高度集中在少数几个关键的输入词元上
- Uniform heads: 这些头的注意力分数则相对均匀地分布在所有词元上

#quote(block: true)[
只保留“重磅头”而去掉“均匀头”并不会影响模型的预测结果。
]

作者提出了一个核心假说：#strong[自注意力机制本质上是在执行一步“均值漂移聚类”算法]。

- 均值漂移聚类的思想是不断将数据点移动到其邻近点的均值位置，最终收敛到数据密度的中心。
- 在自注意力中，一个词元的新嵌入向量，是其在所有历史词元上的加权平均。这个“权重”（即注意力分数）由查询向量和键向量的相似度决定。作者证明，这个更新过程的数学形式与均值漂移聚类的一次迭代非常相似。
- 因此，每一层自注意力实际上都在将语义上相似的词元在某个投影空间中拉得更近（即“聚类”）。不同的注意力头学习不同的投影空间，从而执行不同的聚类任务。这种动态解释了为何令牌嵌入经过多层处理后会自然地形成簇，从而导致注意力分数呈现稀疏分布。

由于 Transformer 结构中残差连接的存在，模型在连续层之间的激活向量变化非常缓慢，其方向（余弦相似度）非常高，通常在 0.99 左右。

#callout(kind: "note", title: "NOTE")[
这为 DEJAVU 系统的#strong[异步跨层预测器]提供了理论基础：既然第 $l$ 层的输入与第 $l + 1$ 层的输入几乎相同，那么我们就可以安全地使用第 $l$ 层的输入来提前预测第 $l + 1$ 层的稀疏模式，从而隐藏预测延迟。

]
== DEJAVU
DEJAVU 系统也可以分为三个部分：

+ 如何预测上下文稀疏性
+ 如何减少预测开销
+ 如何利用上下文稀疏性来加速推理

论文选择训练一个非常小的、两层的全连接神经网络作为 Sparsity Predictor. 这个预测器以当前层的输入为依据，来预测下一层中#strong[哪些 MLP 神经元或注意力头]将被激活。

在预测注意力时，可能会出现一种情况：假设有一个头 `h`，它在 `t` 时刻是#strong[非活跃]的（`h ∉ S_t`），但在 `t+1` 时刻变成了#strong[活跃]的（`h ∈ S_{t+1}`）。根据注意力机制，头 `h` 在 `t+1` 时刻需要与包括 `t` 时刻在内的所有历史词元进行计算。但由于它在 `t` 时刻被跳过了，其对应的 K 和 V 向量从未被计算和存储。

DEJAVU 采用了按需计算的机制：每次都将输入 `y` 的副本保存起来，K 和 V 向量完全是输入 `y` 经过特定权重矩阵线性变换后的结果，发现缺少时直接计算即可。

#callout(kind: "note", title: "EXAMPLE")[
假设系统正在处理第 `t` 个词元，它的输入嵌入是 `y_t`。

#strong[场景：在 `t` 时刻]

- DEJAVU的预测器判断：注意力头 `h_A` 是#strong[活跃]的，而头 `h_B` 是#strong[非活跃]的。
- #strong[系统操作]：
  - #strong[对于活跃头 `h_A`]：
    \1. 执行计算：KtA​=yt​⋅WKA​ 和 VtA​=yt​⋅WVA​。
    \2. 将计算出的 KtA​ 和 VtA​ 存入头 `h_A` 的KV缓存中。
  - #strong[对于非活跃头 `h_B`]：
    \1. #strong[不执行]任何矩阵乘法计算。
    \2. 将输入 `y_t` 的副本保存起来，并标记这是属于 `t` 时刻、为头 `h_B` 准备的。可以想象成一个“待办事项”列表：`ToDoCache[head=h_B, time=t] = y_t`。

#strong[场景：在未来的 `t+k` 时刻]

- 模型正在处理第 `t+k` 个词元，其输入嵌入为 `y_{t+k}`。
- DEJAVU 的预测器现在判断：头 `h_B` 变成了#strong[活跃]状态。
- #strong[系统操作（按需计算）]：
  + #strong[加载权重]：为了处理#strong[当前]的输入 `y_{t+k}`，GPU#strong[必须]将头 `h_B` 的权重矩阵 `W_K^B` 和 `W_V^B` 从慢速的显存（HBM）加载到快速的计算核心缓存（SRAM）中。#strong[这是最耗时的I/O操作，但它是必需的，不可避免]。
  + #strong[发现缺失]：头 `h_B` 在准备计算注意力时，检查自己的KV缓存，发现缺少了 `t` 时刻的K和V条目。
  + #strong[执行“补算”]：此时，权重矩阵 `W_K^B` 和 `W_V^B` 已经处于“就绪”状态（在快速缓存中）。系统立刻执行以下操作：
    - 从“待办事项”列表中取出之前保存的 `y_t`。
    - 利用#strong[已经加载好]的权重，进行一次额外的、快速的矩阵乘法：KtB​=yt​⋅WKB​ 和 VtB​=yt​⋅WVB​。
    - 将补算出的 KtB​ 和 VtB​ 填入KV缓存的正确位置。
  + #strong[计算当前]：同时，系统也用这些权重计算当前词元的K和V：Kt+kB​=yt+k​⋅WKB​ 和 Vt+kB​=yt+k​⋅WVB​。
  + #strong[完成计算]：现在头 `h_B` 的KV缓存是完整的了，可以顺利地完成对 `t+k` 时刻的注意力计算。

]
DEJAVU 设计了一种#strong[异步查找预测机制]：当计算第 `k` 层的注意力（Attention）时，系统可以 #strong[并行地] 使用第 `k` 层注意力模块的输入去预测第 `k` 层MLP模块的稀疏模式，以及第 `k+1` 层注意力模块的稀疏模式。因为相邻层的输入高度相似，用前一层的输入来预测后一层的稀疏模式依然足够准确，从而完美隐藏了预测带来的延迟。

为了利用上下文稀疏性来加速推理，DEJAVU 采用了两种技术：

- #strong[Kernel Fusion]: 使用 Triton 等工具编写了自定义的 GPU 核，将“索引稀疏参数”和“进行矩阵乘法”这两个步骤融合成一个单一操作。
- #strong[Memory Coalescing]: 为了确保在读取稀疏的权重矩阵列时也能保持高效，DEJAVU 对部分权重矩阵（如 MLP 的第二层线性层和注意力头的输出投影矩阵）的存储格式进行了优化（改为列主序），确保内存访问是连续的，从而最大化利用 GPU 的内存带宽。

要理解内存合并技术，需要理解 MLP 层的计算，可以参考#link("/posts/papers/llm/llm-preliminaries/#MLP layer")[这里]的解释。

#quote(block: true)[
W\_up 的第 $i$ 列和 W\_down 的第 $i$ 行是联系在一起的。
]

在存储 MLP 的两个权重矩阵时，如果都采用同一种矩阵存储格式（行主序或者列主序），对于稠密计算没有影响，但是对于稀疏计算，需要先通过索引读取分散的列时，如果是在#strong[行主序中取列]和在#strong[列主序中取行]都会导致非合并内存访问，性能急剧下降。

个人觉得这个改变存储格式的方法没有 #link("/posts/papers/llm/llm-in-a-flash-efficient-large-language-model-inference-with-limited-memory/")[LLM-Flash] 中 \"col-row bundling\" 优雅和实用。

= Evaluation
#img("/assets/images/pasted-image-20250804155616.png", alt: "pasted-image-20250804155616")
在语言建模（WikiText, C4）和七个下游的零样本/五样本（Zero-Shot/Five-Shot）任务中，DEJAVU 可以在高达 #strong[75%] 的稀疏度下，几乎不造成任何准确率下降 。

#img("/assets/images/pasted-image-20250804155700.png", alt: "pasted-image-20250804155700")
- #strong[消融实验设置]：
  + 只对 MLP 模块应用稀疏化（85%稀疏度），Attention 模块保持密集。
  + 只对 Attention 模块应用稀疏化（50%稀疏度），MLP 模块保持密集。
- #strong[实验发现（表 4）]：在这两种独立的稀疏化设置下，模型在所有零样本任务和语言建模任务上的准确率均#strong[没有出现下降] 。
- #strong[结果分析]：
  - 这组实验有力地证明了 DEJAVU 的 #strong[模块化有效性]。它表明，为 MLP 设计的稀疏预测器和为 Attention 设计的稀疏预测器都是独立且成功的。
  - 这也验证了论文第三部分的核心洞察：上下文稀疏性在 MLP 层（因ReLU等激活函数）和 Attention 层（因令牌聚类效应）中是#strong[独立存在]的。DEJAVU 成功地分别捕捉并利用了这两种不同来源的稀疏性。

= Thoughts
== When Reading
contextual sparsity 能不能和 speculative encoding 联系起来？

= Related Works
- #link("/posts/papers/llm/llm-in-a-flash-efficient-large-language-model-inference-with-limited-memory/")[LLM in a flash Efficient Large Language Model Inference with Limited Memory]
- #link("/posts/papers/llm/powerinfer-2-fast-large-language-model-inference-on-a-smartphone/")[PowerInfer-2 Fast Large Language Model Inference on a Smartphone]
- #link("/posts/papers/llm/powerinfer-fast-large-language-model-serving-with-a-consumer-grade-gpu/")[PowerInfer Fast Large Language Model Serving with a Consumer-grade GPU]
