---
name: scientific-thinking-scholar-evaluation
description: Structured scholarly-work evaluation for papers, proposals, literature reviews, methods sections, evidence quality, citation support, and research-writing feedback. Use when reviewing a paper, proposal, or thesis chapter, or comparing papers for quality.
metadata:
  origin: community
---

# Scholar Evaluation

Name the artifact (empirical, theoretical, review, proposal, thesis) and the scope: comprehensive, targeted, or comparative. Read the methods and results before you judge the abstract's claims.

## Rubric

Score 1 (major validity problems) to 5 (publication-ready). Use `N/A` for a dimension that does not apply; do not lower the score for it. Each score needs a quote or a section number.

| Dimension | Question that decides the score |
| --- | --- |
| Problem | Does the question match the claimed contribution? |
| Context | Is the closest prior work named and compared? |
| Method | Could another researcher repeat it, and does it answer the question? |
| Data | Are the sample, exclusions, and missing data justified? |
| Analysis | Are baselines fair, and is uncertainty reported? |
| Interpretation | Do the claims stay within the evidence, null results included? |
| Limitations | Are they specific to this study? |
| Writing | Can a reader follow the argument and the notation? |
| Citations | Does each cited source support its claim? |

## Checks

- Trace the two or three strongest claims to their evidence, and open the sources they cite.
- Look for the usual gaps: tuning on the test set, a weak baseline, multiple comparisons, a causal claim from correlation, or a subgroup chosen after the fact.
- Citation count, venue, and author reputation are not evidence of quality.

## Output

1. Overall assessment: score, your confidence, and 3 to 5 sentences.
2. The score table with evidence and revision priority.
3. Critical issues that affect validity, separate from suggestions.
4. Concrete edits, and what you could not verify.
