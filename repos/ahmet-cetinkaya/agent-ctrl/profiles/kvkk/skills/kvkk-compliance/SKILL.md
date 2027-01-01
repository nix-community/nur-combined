---
name: kvkk-compliance
description: Design and review software for Turkish personal data law (KVKK, no. 6698). Use when a product for people in Turkey collects, stores, sends abroad or deletes personal data, or needs an aydınlatma metni, açık rıza, cookie panel, VERBİS check, data subject request or breach plan. Not legal advice.
---

# KVKK Compliance

Facts checked: 2026-12-29

The rules here are a snapshot of the official texts on that date; [step 0](#0-freshness) compares it with today. **This is not legal advice.** It helps an engineer find obligations and prepare drafts; a lawyer confirms the legal basis, the published texts, the transfer contracts and every filing. Say this at the top of each report and each draft text.

## Ground rules

- Cite the article or the Board decision for every finding. When no source in the references supports a claim, write "not verified"; never fill the gap from GDPR. KVKK is a separate law: other legal bases, a registry (VERBİS), its own standard contracts.
- Values that change (VERBİS thresholds, fines, adequacy decisions, principle decisions) are in [changing-values.md](references/changing-values.md) with their date.
- Separate three things in the output: what the law requires, what the Authority recommends, and what is only good engineering.
- Never put real personal data into a report, test, log or prompt. Show the field and the location, not the value.
- Do not file, sign, send or publish anything. Prepare the draft and name who must act.

## Workflow

### 0. Freshness

Do this at every use, before the first finding. It covers the five pages of the [freshness table](references/changing-values.md#freshness-check); open any other official source when a finding rests on it.

1. Open each page and compare it with its row: a newer change of the law, a newer principle decision, another limit, another fine table, a first adequacy decision.
2. On a difference, use the official text, name the difference in the report, and propose the edit to this skill. Do not edit the skill during a review.
3. Write the result in the `Sources` line of the report. When there is no network, or a page does not open, write "sources as of <date>, not checked again" with the name of the page. When a fetch service returns a saved copy, give the date of the copy.
4. Each fact file has a `Facts checked:` date. When one is older than 6 months, put a warning at the top of the report, even when the five pages show no difference: the rest of the file was not compared.

### 1. Scope and roles

Establish who decides the purpose and means (*veri sorumlusu*, controller) and who processes on their behalf (*veri işleyen*, processor), who the people are (*ilgili kişi*: customers, employees, visitors), and where the organisation is established. Ask when the repository does not show it. A developer or host who runs the server can be a processor: see [who runs the server](references/obligations.md#who-runs-the-server). Processing by a natural person for purely personal or household activity is out of scope (art. 28/1-a).

### 2. Data inventory

Read the schema, forms, API payloads, logs, analytics, third-party SDKs, backups and environment names. Fill one row per activity:

| Activity | People | Data | Special category? | Purpose | Legal basis (article) | Stored where | Recipients | Abroad? | Retention |
|---|---|---|---|---|---|---|---|---|---|

The formal inventory is mandatory only for controllers that must register in VERBİS (Registry Regulation art. 5/1-ç). Keep the table anyway: every later step reads it. Remove fields that no purpose needs (art. 4/2-ç).

### 3. Legal basis

Choose one basis per activity from [obligations.md](references/obligations.md#legal-basis). Look for a basis in art. 5/2 or 6/3 first and ask for *açık rıza* (explicit consent) only when none fits; asking for consent that is not needed misleads people. Special category data needs an art. 6/3 basis; contract and legitimate interest are not in that list.

### 4. Notice and consent

Give the *aydınlatma metni* (information notice) at collection, whatever the basis. Keep it separate from consent, and never ask people to accept or approve the notice. Marketing messages need their own approval under law no. 6563. Rules: [obligations.md](references/obligations.md#information-notice); Turkish drafts: [texts-tr.md](references/texts-tr.md).

### 5. Cookies and similar storage

Classify each cookie with the two tests in [obligations.md](references/obligations.md#cookies). Load everything that needs consent only after an active opt-in, and make refusal as easy as acceptance.

### 6. Sharing and transfers abroad

Give each recipient in Turkey its own basis ([art. 8](references/obligations.md#sharing-inside-turkey)). Then list every foreign host, SDK, API and support access, then follow [transfers.md](references/transfers.md). A server in the EU is abroad. Consent is not a basis for a regular transfer.

### 7. Security, retention and deletion

Check the measures in [obligations.md](references/obligations.md#security), and the stricter list for special category data. Give every data category a period and a job that enforces it; include backups, search indexes, file storage and processors. Record each deletion.

### 8. Requests and breaches

Check that a person can apply, that somebody answers within 30 days, and that a written breach plan can meet 72 hours. See [obligations.md](references/obligations.md#data-subject-requests).

### 9. VERBİS

Compare headcount, balance sheet total and main activity with [changing-values.md](references/changing-values.md#verbis-exemptions). An exemption removes only the registration duty and the duties tied to it.

## Report

```text
Not legal advice.
Sources: <pages opened on date; differences found> | sources as of <date>, not checked again: <pages>
<warning when a fact file is older than 6 months>
Roles: <controller, processors>
Findings, most severe first:
  <severity> <title> — <file:line> — <article or decision> — required | recommended | engineering
    Now: <what happens>   Fix: <smallest change>   Who: developer | controller | lawyer
    Blocks go-live: yes | no | only if <undecided fact>
Inventory: <table or path>
Transfers: <service, country, mechanism, notified on>
For the lawyer: <open legal questions>
Not checked: <areas and why>
```

Severity: **high** when processing has no basis, special category data is exposed, data goes abroad without a mechanism, or a duty that applies is not met at all, for example no information notice; **medium** when a duty is only partly met; **low** for the rest.

Blocks go-live *(engineering, not a term of the law)*: **yes** when real people's data would be processed unlawfully from the first day, for example no basis, no notice at collection, or a transfer without a mechanism. **Only if** marks a conditional finding: the deployment is not decided yet, such as a proxy the code expects or a host that is not chosen. Name the fact that decides it and who knows it, and give the severity that applies when it is true.

## Boundaries

- Turkish texts in the references are drafts with `[...]` fields. Never leave a field unfilled in a shipped page, and never copy another company's notice.
- For an implementation, follow the project's own security workflow in addition to this skill.
- Sector rules (health, banking, telecom, employment) can be stricter. Name them as an open question instead of guessing.
