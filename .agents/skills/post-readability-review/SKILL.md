---
name: post-readability-review
description: >-
  Use this skill when the user asks to review a blog post or section for
  readability, diagnose why a section is hard to understand, analyze a post
  section-by-section from the reader's mental-model perspective
  ("分析一下这篇 post 有没有难懂的地方", "逐节审查可读性", "问题出在哪里"),
  or rewrite confusing sections of a Typst blog post.
---

# Post Readability Review (Mental-Model Method)

Review technical blog posts in this repository by tracing the **reader's mental
model** section by section, rather than producing a dry laundry list of typos
or cross-section symbol nitpicks.

> **Core section rule:** Open with the claim or question the section answers,
> guide the reader there with explicit intuitive bridges (contrasting with
> earlier mental models, explaining why each step is done, and showing how to
> read figures), and close only with numbers and takeaways tied to the main
> thread.

## Step 1: Audit Each Section Individually

Read the target post along with its corresponding figure definitions (if any) so
you see the exact labels, axes, and diagrams the reader sees. Analyze **each
section separately** (`Sec 1`, `Sec 2`, …). Do not lump issues into generic
cross-section buckets. For each section, check five cognitive breakpoints:

1. **Map & Motivation**: Does the reader know *what problem is being solved* or
   *where the derivation is headed* before encountering math or tables? Flag
   sections written in the author's internal derivation or experiment-log order
   instead of the reader's learning order.
2. **Mental-Model Continuity**: Does the conceptual frame flip silently?
   Examples: remaining-error water-filling vs. marginal-gain cutoff; pruning
   inputs vs. pruning channels; stacking two optimizations vs. abandoning one
   for another; equal-question vs. equal-task averaging.
3. **Intuitive Bridges & Figure Keys**: Are there unexplained "magic numbers"
   (e.g., quantile constants or pre-chosen simulation rates), compressed
   algebraic leaps, or multi-layered figures (log–log plots, architecture
   diagrams) that lack a plain-language key for how to read them?
4. **Assumptions, Units & Reconciliation**: Do simplifying assumptions (e.g.,
   equal row norms), units (`bpw` vs. `row-bpw`, weight-only bytes vs. total
   memory traffic), or baselines drift mid-section? Do analytical formulas
   reconcile with the measured tables that follow?
5. **Takeaway Focus**: Does the ending land cleanly on the core findings, or
   get muddied by secondary averaging variants, unintroduced metrics, or
   misaligned bullet lead-ins?

Be honest: if a section is already clear and well-paced, say so explicitly and
explain why it works. Never invent flaws.

## Step 2: Present the Diagnosis

- Reply in the user's language (usually Chinese for review discussions).
- For each section, start with a **one-sentence cognitive diagnosis** that
  captures the reading experience (what feels smooth vs. where the reader loses
  the thread).
- Follow with concise bullets pairing each **breakpoint** with **where the
  reader gets stuck** (citing concrete section/line references and exact
  numbers or figures).
- Do **not** edit post files during a review unless the user asks to rewrite.

## Step 3: Rewrite and Verify (When Requested)

When the user asks to revise a section:

1. Follow `AGENTS.md`: keep the post in its own language, use plain and calm
   engineering prose, split overloaded sentences into complete short ones (or
   lists when enumerating parallel components/conditions), and use complete
   statements for bold lead-ins.
2. Preserve existing Typst labels referenced elsewhere, and suffix new figure
   labels (e.g., `<fig-foo-1123>`) if the same label exists in another post
   (Tola shares a global label namespace across the site).
3. After editing, check whether `tola dev` is already running on the default
   port (`http://127.0.0.1:5277/`). If it is, wait for `tola dev` to rebuild
   and spot-check the rendered HTML on the dev server (large posts can take up
   to a minute; if it fails to update, run `tola build` to inspect any Typst
   compile error). If `tola dev` is not running, run `tola build` to verify
   that the site compiles cleanly.
