# Obligations

Facts checked: 2026-12-29

"Art." means law no. 6698 unless another text is named. *(recommended)* marks advice of the Authority, *(engineering)* marks advice of this skill; the rest is a duty or the Authority's reading of one. Links are in [changing-values.md](changing-values.md#official-sources).

## Contents

- [Principles](#principles)
- [Who runs the server](#who-runs-the-server)
- [Legal basis](#legal-basis)
- [Sharing inside Turkey](#sharing-inside-turkey)
- [Information notice](#information-notice)
- [Explicit consent](#explicit-consent)
- [Cookies](#cookies)
- [Commercial messages](#commercial-messages)
- [Security](#security)
- [Retention and deletion](#retention-and-deletion)
- [Data subject requests](#data-subject-requests)
- [Data breach](#data-breach)

## Principles

Art. 4/2, always and together: lawful and fair; accurate and up to date where needed; specific, explicit and legitimate purposes; relevant, limited and proportionate; kept only as long as the law or the purpose needs. A valid basis does not repair a disproportionate feature.

## Who runs the server

A processor is a person or company outside the controller's organisation that processes data on its behalf and on its instructions (art. 3/1-ğ; publication no. 106). Storing alone is enough: the Authority's own example is a cloud provider.

- An employee of the controller runs the server: no separate processor.
- An outside developer or firm hosts the product for the controller: processor. According to publication no. 106, p. 6, the controller authorises it with a processing contract; both are jointly responsible for the security measures (12/2).
- An outside developer only maintains a server of the controller and can see the data: the publication gives no direct example. Treat the developer as a processor until a lawyer decides otherwise *(engineering)*.
- The developer decides why data is collected, which data, and for how long: controller, also as a natural person.

## Legal basis

**Ordinary data, art. 5.** Explicit consent, or one of these without consent (5/2):

| Item | Basis | Typical use |
|---|---|---|
| a | Expressly provided for in laws | Statutory records |
| b | Protecting life or physical integrity when the person cannot consent | Emergency |
| c | Necessary for, and directly related to, making or performing a contract with the person | Order, delivery, account |
| ç | Necessary for the controller's legal obligation | Invoice |
| d | Made public by the person | Only within the purpose for which the person made it public *(recommended)* |
| e | Necessary to establish, exercise or protect a right | Dispute evidence |
| f | Necessary for the controller's legitimate interests, without harm to the person's fundamental rights | Fraud prevention, after weighing both sides *(recommended)* in writing *(engineering)* |

**Special category data, art. 6.** The list is closed: race, ethnic origin, political opinion, philosophical belief, religion, sect or other beliefs, appearance and dress, membership of an association, foundation or trade union, health, sexual life, criminal conviction and security measures, biometric and genetic data.

Since 1 June 2024 (law no. 7499) one regime covers all of them. Processing is prohibited unless one of these applies (6/3):

- a) explicit consent;
- b) expressly provided for in laws;
- c) protecting life or physical integrity when the person cannot consent;
- ç) made public by the person, in line with the will to make it public;
- d) necessary to establish, exercise or protect a right;
- e) public health, preventive medicine, diagnosis, treatment, care, or planning, management and financing of health services, by persons under a secrecy duty or authorised institutions;
- f) necessary for legal obligations in employment, occupational health and safety, social security, social services and social assistance;
- g) members and regular contacts of non-profit political, philosophical, religious or trade union bodies, within the conditions of the item.

The Board's measures are mandatory in addition (6/4); see [Security](#security). Texts that still quote the old art. 6/2, or a separate rule for health and sexual life, are out of date.

Watch for special category data that arrives by accident: scans of identity documents, free text fields, photos, health notes in an appointment.

## Sharing inside Turkey

Art. 8. Handing personal data to a third party in Turkey is processing with its own basis: explicit consent, or one of the items in art. 5/2, or for special category data one of the items in art. 6/3 together with sufficient measures. The basis for collecting the data does not automatically cover sharing it. Other laws on transfers stay in force (8/3).

Record each recipient with its purpose and basis *(engineering)*, and name the recipient groups in the notice. Transfers abroad follow [transfers.md](transfers.md) in addition.

## Information notice

*Aydınlatma metni*, art. 10 and the notice communiqué.

Minimum content (communiqué art. 4): identity of the controller and its representative; purpose; to whom and why data may be transferred; method of collection and legal basis; the rights in art. 11.

Rules (communiqué art. 5 and 6):

- Required on every basis, not only with consent, and not only on request. The controller bears the burden of proof. Store which version was shown and when *(engineering)*.
- Name the exact basis from art. 5 or 6, the recipient groups with the purpose, and whether collection is automatic or not.
- Plain language. No vague purposes, no "may also be used for".
- A new purpose needs a new notice before the processing starts.
- When data does not come from the person: within a reasonable time; at first contact when it is used to contact them; at the first transfer when it is transferred.

Exceptions, art. 28/2: the notice, the rights in art. 11 (except compensation) and the VERBİS registration do not apply when processing is necessary to prevent or investigate a crime, concerns data that the person made public, or is necessary for certain duties of public bodies or the financial interests of the State. The processing must still fit the purpose and principles of the law and be proportionate. Leave the decision to a lawyer.

Principle decision 2026/347 (Official Gazette 24 March 2026):

- Notice and consent are separate texts with separate headings. On one page they stand one below the other, with a separate statement for each.
- When the basis is not consent, give only the notice and show no consent text.
- For the notice, record only that it was read and understood ("okudum, anladım"). Do not ask for acceptance or consent to the notice ("kabul ediyorum", "onaylıyorum").
- Name the data and its categories with the purpose and the legal basis. Keep the text short and plain; refer to art. 11 instead of copying all of it. Do not use another controller's text.

## Explicit consent

Art. 3: about a specific subject, based on information, given with free will. The controller proves it.

- Active opt-in; no preselected box. One choice per purpose.
- Not a condition for a service that does not need the data.
- Withdrawable at any time. After withdrawal stop the processing that relied on it.
- Store who, what text version, when, which channel, and the withdrawal *(engineering; it serves the burden of proof)*.
- In employment the imbalance of power makes free will doubtful. Principle decision 2026/2035 says the same for monitoring company e-mail. Principle decision 2026/921: biometric time tracking of employees fails even with consent, because cards, PINs or sheets do the job.
- Principle decision 2025/1072: one SMS code must not approve a membership contract, data processing and marketing together. Say what the code is for, in the SMS too, and collect each consent separately.

## Cookies

The Authority's cookie guide (2025 edition) is guidance on how it reads the law. It covers cookies; it says that it gives no direction on pixels, fingerprints, local storage and beacons. Apply the general rules to those.

No consent is needed when the cookie passes one of two tests:

- **A:** used only to carry the communication over the network, for example load balancing.
- **B:** strictly necessary for a service that the user explicitly asked for, for example a session, a login for the current browser session, security, a cart, or the stored cookie choice.

Two limits of test B:

- **Login that survives closing the browser** is outside B by itself. The person must ask for it, for example with an unticked "Beni hatırla (çerez kullanır)" box. Never use a login cookie for tracking or advertising.
- **Preferences** such as language or results per page are inside B only after the person's explicit click, and for the session. The click alone is no wish to keep them longer; say so next to the control, or ask.

The notice is still required.

**First-party analytics** can fall under B, without consent. The guide's conditions: the purpose is limited to measuring the audience of this site; the cookies produce anonymous statistics only; no tracking across sites or apps. Its measures *(recommended)*: mask identifying data such as the IP address, a reasonable lifetime, nothing to third parties. Meet all of them before you skip consent *(engineering)*. A usual hosted third-party analytics tag does not meet this, so treat it as consent-based.

Consent is needed for social plug-in tracking and for behavioural advertising.

Panel:

- Nothing that needs consent loads before the choice. Entering, scrolling or closing is not consent.
- "Kabul et", "Reddet" and "Tercihler" with equal colour, size and font on the first layer. The guide calls this good practice.
- A cookie wall can make the consent invalid.
- Withdrawing must stay possible at any time. A small control on every page serves that *(recommended)*. Remember the choice; do not ask at each visit *(recommended)*.
- State name, purpose, lifetime and first or third party for each cookie *(recommended)*.
- Do not ask for consent when A or B applies; the guide calls that contrary to fairness.

## Commercial messages

Law no. 6563 and its regulation on commercial messages ("regulation" below); separate from KVKK consent.

- Prior approval for marketing by SMS, e-mail or call. It cannot be preselected (regulation art. 7/8) or a condition for the product (7/9).
- Register approvals taken elsewhere in İYS within 3 business days. An approval that is not in İYS is invalid (7/11-12).
- Every message carries an easy, free refusal. Stop within 3 business days and report the refusal to İYS in the same period (9/6, 10/1).
- Merchants and tradespeople need no prior approval, but their addresses go into İYS first and a refusal binds (6/3, 6/6).
- Keep the approval record for 3 years after the approval ends (13/2).
- An approval taken electronically is confirmed to the person within 24 hours, with a way to refuse; not needed for approvals through İYS (7/3). Never ask for approval by sending a commercial message (7/4).
- Each message names the sender; merchants add the MERSİS number (8/2).
- Messages about change, use or maintenance of something already supplied need no separate approval (6/1). Notices about a running subscription or membership, collection, debt reminders, information updates, purchase and delivery need none either, but they **must not promote any product or service** (6/2). Keep advertising out of the first group too *(engineering)*.

## Security

Art. 12/1: all necessary technical and administrative measures against unlawful processing and access, and for safekeeping. The controller is jointly responsible with its processor (12/2) and must check, or have checked, that its own organisation follows the law (12/3). Check the processor too *(engineering)*; when the processor sends data abroad, making sure that it takes the measures is a duty (transfer regulation art. 7/2).

For all personal data, as engineering practice: TLS; least privilege; strong password hashing; no personal data in logs, URLs or error trackers; encrypted backups; no production data in test environments; a processing contract that states the security measures, the hours for a breach notice, and the return or deletion of the data; rate limits on login and lookup.

For special category data the Board's decision 2018/10 **requires**, among others:

- a separate written policy and procedure;
- for staff: training, confidentiality agreements, defined scope and duration of access, periodic access checks, immediate removal on leaving;
- electronic storage: cryptographic protection, keys in a secure and different place, secure logs of all actions on the data, security updates and tests with recorded results, at least two-step authentication for remote access;
- physical storage: protection against fire, flood and theft, and access control;
- transfer: by e-mail only encrypted, from a corporate address or KEP; portable media encrypted, with the key kept elsewhere; between servers in different places through a VPN or sFTP; paper protected and marked as confidential.

Identity card copies: principle decision 2025/2120 ends them in hotels. Ask the same question of proportionality elsewhere *(engineering)*.

## Retention and deletion

Art. 7 and the deletion regulation.

- When all processing conditions have ended, delete, destroy or anonymise, on your own initiative or on request.
- **Controller with a retention and destruction policy** (mandatory when it must register in VERBİS, regulation art. 5/1): at the first periodic destruction after the duty arises; the interval is at most 6 months (art. 11/1-2).
- **Controller without that duty:** within 3 months after the duty arises (art. 11/3). Most small products are here.
- On a request, when all conditions have ended: finish within 30 days and tell the person; also inform third parties who received the data (art. 12).
- Record every deletion and keep the record for at least 3 years (art. 7/3).
- Deleted means inaccessible and unusable for the users concerned; destroyed means for anybody; anonymous means not linkable even when matched with other data. A hashed or pseudonymous identifier is still personal data.
- Records that another law requires stay for that period only, separated from active use. Name the law and the period. Traffic log duties under law no. 5651 bind hosting and access providers; do not assume that a normal application is one.

## Data subject requests

Art. 11, 13, 14 and the application communiqué.

Rights: learn whether data is processed; ask for information; learn the purpose and whether use matches it; know the recipients in Turkey and abroad; correction; deletion or destruction; have both reported to recipients; object to a result against the person that comes only from automated analysis; compensation.

- Channels (communiqué art. 5/1): in writing, registered e-mail (KEP), secure electronic signature, mobile signature, the e-mail address already known to the controller, or an application made for this purpose.
- Mandatory content (5/2): name; signature if on paper; Turkish identity number, or nationality and passport or identity number for foreigners; address for service; contact details if any; subject. The request must be in Turkish (4/2). Do not ask for a copy of an identity document by default *(engineering)*.
- Answer as soon as possible and **within 30 days**, free. A fee is possible only over 10 pages (1 TRY per extra page) or for the cost of a medium (art. 7).
- The answer states the controller, the applicant's details, the subject and the explanation; a refusal gives reasons (art. 6).
- The person can complain to the Board within 30 days after learning the answer, and at the latest 60 days after the application (law art. 14/1), but only after applying to the controller first (14/2).

Engineering: a request log with arrival date and due date, an export of one person's data over all stores, a deletion that reaches processors.

## Data breach

Art. 12/5, Board decisions 2019/10 and 2019/271. A breach is personal data obtained by others by unlawful means.

- **Board: without delay and within 72 hours after learning of it**, with the official form. Missing details can follow in stages. A late notice explains the delay.
- **People affected:** as soon as reasonably possible after they are identified; directly when contact details exist, otherwise for example on the website.
- The notice to people says, in plain language: when it happened; which data categories, with special category data named separately; possible consequences; measures taken and advised; contact channel.
- A processor tells the controller without delay. Put a number of hours into the contract *(engineering)*.
- Record every breach, its effects and the measures, ready for the Board.
- Have a written breach response plan: whom to report to inside, who is responsible for the notices and for judging the consequences. Review it at regular intervals (2019/10).
- A controller abroad has the same duty when people in Turkey are affected and use the service in Turkey.
