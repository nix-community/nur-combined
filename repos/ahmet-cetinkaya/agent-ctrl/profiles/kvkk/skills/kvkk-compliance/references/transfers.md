# Transfers Abroad

Facts checked: 2026-12-29

Art. 9 of law no. 6698 as changed by law no. 7499, and the transfer regulation of 10 July 2024. In force since 1 June 2024; the old consent route ran beside it only until 1 September 2024 (provisional art. 3).

## Is it a transfer?

A controller or processor that is subject to KVKK sends personal data to a controller or processor abroad, or makes it accessible to one (regulation art. 4/1-e). According to the Authority's transfer guide:

- Yes: storage in a cloud abroad; remote access from abroad, even only viewing on a screen, for example support staff.
- No: a person gives data directly to a foreign company that runs the site itself. KVKK still applies to that company, and a later hand-over to its own processor abroad is a transfer.

- Cookies: when a site in Turkey uses cookies through companies abroad and data goes abroad that way, art. 9 and the transfer regulation apply (cookie guide, section 8).

For a third-party script, font or pixel without a cookie, the guides give no direct answer. Treat it as a transfer until a lawyer decides otherwise, and self-host what you can.

Typical finds in code: hosting region, managed database, object storage, CDN, e-mail and SMS providers, analytics, error tracking, session replay, push notifications, maps, captcha, payment, AI APIs, support tools, backups.

## Which route?

First check whether a treaty or another law already rules the transfer (9/10; the guide puts this step first). Then: a basis in art. 5 or 6 for the processing itself, and the first route that is available:

1. **Adequacy decision** (9/1) for the country, sector or organisation. See [changing-values.md](changing-values.md#adequacy-decisions) for the current state.
2. **Appropriate safeguard** (9/4), when people can also use their rights and effective remedies in that country:
   - standard contract published by the Board: no permission needed, but notification;
   - binding corporate rules, approved by the Board;
   - written undertaking, with permission of the Board;
   - agreement between public bodies that is not a treaty, with permission of the Board.
3. **Exception** (9/6), only when 1 and 2 are not possible and the transfer is *arızi*: irregular, once or a few times, not continuous, and outside the ordinary course of business (regulation art. 16/1). The listed cases include informed explicit consent and necessity for a contract with the person.

A hosted database, a daily backup, an analytics tag or an AI API in a product is continuous. Route 3, and with it consent, does not fit.

When a transfer would seriously harm the interests of Turkey or of the person, it needs the permission of the Board, after the opinion of the public body concerned (9/9).

The same safeguards apply to onward transfers (9/8). Public bodies cannot use exceptions a, b and c for public law activities (9/7).

## Standard contract

Four published types: controller to controller (1), controller to processor (2), processor to processor (3), processor to controller (4). A product that uses a foreign cloud service is usually type 2.

- Use the Board's text unchanged; only optional and alternative clauses can be chosen, and annexes filled in. The Turkish text prevails.
- Both parties, or their authorised signatories, sign the Turkish text and write the date of signature. No earlier effective date.
- **Notify the Authority within 5 business days after the signatures are complete**: on paper, by KEP, or in the standard contract notification module. The contract can name who notifies; otherwise the exporter does.
- Attach proof of signing authority and a notarised Turkish translation of each foreign document. Foreign official documents need an apostille or consular legalisation.
- Notify changes of the parties or of the content, and the end of the contract, in the same way (regulation art. 14/8). This includes a new onward recipient and, in types 2 and 3, a changed sub-processor. Cloud providers change these often: watch their sub-processor list *(engineering)*.
- A missed notification has its own fine for the controller or the processor (18/1-d, 18/2).

A provider's EU standard clauses or data processing addendum is not this contract.

## Record

| Service | Data | Country | Role | Basis (5 or 6) | Route (9) | Signed | Notified | Onward |
|---|---|---|---|---|---|---|---|---|

Reduce first: turn the service off, choose hosting in Turkey, remove identifying fields, or mask before sending. Encryption alone does not end the transfer.
