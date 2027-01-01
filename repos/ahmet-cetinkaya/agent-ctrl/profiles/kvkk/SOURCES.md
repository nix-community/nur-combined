# Sources

- Origin: written for this catalog on 2026-12-29. No text or code was copied from another skill.
- Facts: the official texts listed in [changing-values.md](skills/kvkk-compliance/references/changing-values.md#official-sources), read on 2026-12-29.
- Not legal advice, and not reviewed by a lawyer.

## Limits of the reading

- Every fact comes from an official page, read on 2026-12-29 through a fetch service. Some of its copies are a few weeks older; the oldest is the VERBİS question guide of 2026-09-20.
- Decisions 2026/347, 2026/921, 2026/266 and 2026/2035: read in the Authority's announcement, because the Official Gazette holds a scan.
- Decisions 2026/1301, 2026/1095 and 2026/348: only the title was read.

## Skills that were compared and not taken

| Repository (commit) | License | Why not |
|---|---|---|
| [anylogy/kvkk](https://github.com/anylogy/kvkk) (6ac8bfce) | Apache-2.0 | Best coverage, but it gives every controller the 6-month deletion interval and the formal inventory duty, asks consent for all analytics, and misses the principle decisions of 2025 and 2026 |
| [zeusgromx/kvkk-audit](https://github.com/zeusgromx/kvkk-audit) (e3c58bd3) | MIT | Good code checks for websites; retention, special category data and transfers are only short lists |
| [enesgok1/claude-skills](https://github.com/enesgok1/claude-skills) (7b689fad), `kvkk-kontrol-listesi` | none found for this skill | Sound short checklist without articles or decisions; no license to copy it |
| [aydincan/turk-hukuku-ve-claude](https://github.com/aydincan/turk-hukuku-ve-claude) (0d491583) | Apache-2.0 or MIT | Written for lawyers, 23 skills in two plugins |
| [asimokat/imzala-eklenti](https://github.com/asimokat/imzala-eklenti) (431dfd84) | MIT | For lawyers; needs the imzala.net service |
| [mukul975/Privacy-Data-Protection-Skills](https://github.com/mukul975/Privacy-Data-Protection-Skills) (9b2ef9ea) | Apache-2.0 | Teaches the law before the 2024 change for articles 6 and 9 |
| [cesareth/hermes-turkce-skills](https://github.com/cesareth/hermes-turkce-skills) (ef0e3a3c) | MIT | No 2024 changes; 2024 fines |
| [AlterLab-IEU/AlterLab-Academic-Skills](https://github.com/AlterLab-IEU/AlterLab-Academic-Skills) (ef837de0), `alterlab-kvkk-dmp` | MIT | Only for research data plans |
| [lawve-ai/awesome-legal-skills](https://github.com/lawve-ai/awesome-legal-skills) (26ccd97a), `kvkk-dsr-validity-mert-can-boyar` | mixed, per skill | Only the form of data subject requests |

## Upkeep

The skill compares five official pages at every use (its step 0) and proposes an edit when one differs. That does not renew the rest: a `Facts checked:` date moves only when somebody has read all sources of that file again. `bun scripts/skill-upstreams/cli.js check` reports a file whose date is older than 6 months. The fine table is new at the start of each year.
