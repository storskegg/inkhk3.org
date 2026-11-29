**DRAFT FOR COUNSEL: not legal advice, not final, not published.**

**`{{support_email}}`** is one value, substituted at publish: **mhbnm@inkhk3.org for now** (the user, D8, 2026-11-24). It changes in one place later.

# Privacy Notice (draft)

Plan references: §5 item 2 (Privacy notice), §2 (the data inventory), §1.4 T9, §3.6, U4, U13, GEO G20, GEO m2; **revised by `docs/plan-revision-us-privacy.md` §2, §3, §5 and §7** (US focus; privacy rights handled as if GDPR and CCPA both bound us; automated deletion with a 14-day undo; backups of at most 28 days). Counsel approves before publication. Placeholders: `[LLC legal name]`, `[effective date]`. "Counsel to confirm" marks anything not settled by the plan.

---

## 1. Who is responsible

The controller is **[LLC legal name]** ("the LLC", "we"), contact **{{support_email}}**. We are based in the United States and the service is supported in the United States. **We have no representative in the EU or the UK.** We choose to handle every privacy request the way the strictest of the EU, UK and California rules would, wherever you live (section 6). [Counsel: whether that is "offering" to people in the EU or UK (GDPR Art. 3(2), Recital 23) and what follows without a representative: plan-revision §10 item 1.]

We hold as little personal data as we can. **Our own table holds no email address, legal name, postal address, phone number or payment data.**

## 2. What we use your data for, and on what basis

[Counsel to confirm every legal basis. The plan lists purposes; it does not assign bases.]

| Purpose | Data | Basis (counsel to confirm) |
|---|---|---|
| Create and run your account; sign you in | Account id, sign-in identity links, the 18+ confirmation and terms version | Contract |
| Issue and refresh licences for paid features; limit devices | Device records (see the retention table) | Contract; legitimate interests in preventing licence sharing |
| Take payment and manage your subscription | Payment links, subscription state | Contract |
| Security, abuse prevention and rate limits | Audit records, hashed counters | Legitimate interests |
| Record that you asked for access now and accepted that the 14-day right of withdrawal ends once access starts | The waiver's version and the time, kept in your consent record | Contract; legal obligation where applicable [counsel: plan-revision §10 item 2] |
| Send the mail you need (sign-in codes; for a deletion, an acknowledgement, a "deletion cancelled" notice and a completion notice; a minor-closure notice; the waiver confirmation if the payment receipt cannot carry it; a breach notice; price-change notices where required) | Your email, fetched from the sign-in provider at send time and **never stored by us** | Contract; legal obligation where applicable |
| Receive QA Feedback from testers, and keep proof that they agreed to how it is handled (section 7) | The sealed report (we cannot read it), its record, the consent receipt | Contract (the tester's own request to take part); legitimate interests; counsel to confirm |
| Meet legal duties and answer and prove your privacy requests | The privacy-request log (a keyed hash of your account id, the request, its time and its outcome), the audit record | Legal obligation; legitimate interests |

We do not use your data for advertising or profiling, and we send no marketing.

## 3. Who receives it

| Recipient | Role | What |
|---|---|---|
| The sign-in provider (auth vendor) [name to be added once chosen at M10] | Processor | Your email and verification state, passkey credentials and TOTP secrets, social identities (scope `openid email` only), its own sign-in logs. There are no passwords |
| Amazon Web Services | Processor | Hosting: our tables, functions, queues, keys, logs and mail sending (SES) |
| Proton | Processor | Support mail to and from {{support_email}} |
| Google | Independent controller | If you choose "Sign in with Google" |
| Link, LLC ("Sold through Link, LLC", Stripe's affiliate) and Stripe | Independent controllers (Link as merchant of record) | Your email, country and postal code, payment method, transactions and invoices, under their legal retention. A Link account is optional where guest checkout exists [to be verified at M4b-2] |

Link's terms and privacy information: [Link customer terms URL]. You can ask Link to delete your data; that cancels the subscription and deletes the Stripe objects. Until counsel and M4b-2 settle what the merchant of record allows, when you delete your account we **redact** your customer record at the processor rather than delete it.

## 4. Transfers outside your country

We operate from the United States and host in AWS's US East (N. Virginia) region (us-east-1). Your data therefore goes to the US. [Counsel to confirm the transfer mechanism for the EU and UK (for example the EU-US Data Privacy Framework status of each recipient, or standard contractual clauses) and the wording.]

## 5. How long we keep it

This is our data inventory, §2.1, reproduced from the plan. "Exported" means it is in your export file.

| Data | Why | Kept for | Exported | On deletion |
|---|---|---|---|---|
| `user_id` (ULID), status (`active`, `restricted`, `pending_deletion`, `disabled`), created and updated times | Identity, operations | Lifetime | yes | Deleted; the privacy-request log keeps `HMAC(k_tomb, user_id)` and the events for 24 months |
| `age_confirmed_at`, `terms_version`, terms accepted history | The 18+ gate, terms updates | Lifetime | yes | Moved to the vault when you ask to delete (a plain "confirmed" marker and the current terms version stay for the gate); gone when the vault's key is destroyed at the end of the 14 days |
| Identity links: `iss`, `sub` | Map a token to the user | Lifetime | yes | Deleted |
| Role assignments; per-user flag overrides | Authorization, flags | Until removed | yes | Deleted |
| Processor links: a **set** of (`processor`, `customer_id`) (GEO #11, GLYPH S4) | Billing | Lifetime | yes | Deleted after the processor redaction; **only under the plain-Stripe fallback** a per-charge tax record (amount, currency, date, refund; keyed by a hash; no customer id) is kept for the tax period. Under Link we keep no tax record of our own |
| Subscription projections: `ProcessorState`, plan and price version, `paid_through`, fence counters | Entitlements | Lifetime; 90 days after ending | yes | Deleted |
| Entitlement holds (refunds, disputes) | Revocation (T4) | Until released, then 90 days | yes | Deleted |
| Grants (comps, lifetime purchases) | Entitlements (GEO #16) | Until revoked | yes | Deleted |
| Checkout refs, with the **consent record**: terms version, price version, time (UI R3), **and the waiver's version and the time you accepted it** | Bind checkouts to users; prove consent | The ref: hours. The consent record: kept with the subscription projection for its life | yes | Deleted with the projection; the vault holds a copy of the consent history for the 14 days |
| **The deletion vault** (`acct-vault`): one encrypted record per deletion request holding the descriptive history (terms and consent history, age confirmation, referrals, discount redemptions), and its one-time key kept in a different table | Let you undo a deletion within 14 days | From your request until the end of the 14 days (backstop expiry at day 28) | no | The key is destroyed first, so the record is unreadable; then the record is deleted |
| **A pending external step** (`EXTPENDING#`): only the sign-in or processor reference, or the refund owed, for a step an outside service has not yet finished | Finish the step | Only while the step is stuck, retried until done | no | Deleted when the step succeeds. A refund still owed is a debt we keep the processor reference for, until it is paid |
| `effects_done` on projections, holds and referrals: effect kind and the causing object's stable id (ASTRO D1) | Effects never run twice | With the item | no | With the item |
| The probe account: a probe-only entitlement no app recognises; its device key in SSM under the probe's path; excluded from slots and metrics (GEO G14) | Health check | Standing | n/a | n/a |
| Discount redemptions, referrals | Limits, rewards | Discount's life + 1 year; 2 years | yes | Ids replaced by the privacy-request log's HMAC |
| Devices: id, **`app` (bound from the OIDC client, U10)**, **ES256 public key**, platform (open enum), **OS model string** (never a hostname or free text), key tier (hardware or software), build type, app version, first seen, last refresh (written at most daily), `jti_current`, `jti_prev` and `minted_by` (the refresh id that minted `jti_current`) (CLOCK S-M1, N-M1; final sign-offs) | Device limit, revocation | 180 days after last refresh | yes | Deleted |
| Webhook dedupe `EVT#`: processor, event id, kind, object id, time; **no payload** | Idempotency | 30 days (TTL) | no | Expire |
| Fence items `FENCE#`: counters and times, no PII | Ordering | With the object | no | Deleted with the object |
| Jobs `JOB#`: kind, deterministic key, state, due time, attempts | Outbound effects, deletions, discount ends | 30 days after done | own privacy jobs | Kept 30 days with the HMAC only |
| Audit: actor, action, target, time, request id, before and after (no PII fields) | Security record | 1 year | own actions | Ids replaced by the HMAC |
| Rate-limit counters (`acct-ratelimit` table): HMAC(IP or user), window number | T5 | Minutes (TTL, and filtered in code) | no | Expire |
| **The privacy-request log**, `PRQ#`: one append-only item per event (requested, acknowledged, cancelled, completed, refused, and each other right), the time, the channel, the request id and the outcome; keyed by `HMAC(k_tomb, user_id)`, **no account id and no email**. It replaces the former tombstone: the `completed` event is the record that you were deleted. A copy of the log, with no personal data, is also kept in the backup bucket | Prove we answered your requests; re-apply deletions after a restore; **not** fraud checks (U13) | **24 months** | no | n/a |
| **QA Feedback report record** (testers only): id, account, app, app version, kind, size, time, state, triage label, the name of the key it was sealed to; for a rejected one, the reason | Run the feedback queue; show testers their own reports | Untriaged 30 days; triaged 30 days after triage; a rejected line until dismissed | yes | Deleted with the account |
| **QA Feedback sealed file** (ciphertext only; we cannot read it) | Let the owner read the report | As the record | no (until file sync) | Deleted with the account |
| **Feedback consent receipt**: account id, text version, the text's hash, time, key name, our signature | Prove the tester agreed | The life of the account, then 3 years | yes | Kept 3 years after deletion, then deleted |
| Catalogue (plans with **immutable price versions**), roles, flags, discount definitions | Configuration | Indefinite | no | n/a |

**Every item carries a schema version `v`** (GLYPH O4). **Every TTL'd item is also filtered on expiry in code,** because TTL deletes within days, not on time (GLYPH D4). Point-in-time recovery keeps items for **28 days**, and **the weekly off-account exports are locked and expired at 26 days**; the privacy notice says both (GEO m2; plan-revision §0.2, §7).

**Backups.** *Point-in-time recovery keeps 28 days; the weekly exports to a separate account are locked and deleted at 26 days.* So **backups taken before your request are gone within 28 days of it, and those taken while your account was still in use are gone within 28 days of completion.** [The plan-revision's own wording, §7, to be used as written.] They are never used except for disaster recovery, and **any recovery re-applies your deletion** before the service comes back. A copy taken during the 14 days holds the fields your account was still using, and it lasts until the end of the 14 days plus 28 days. [Counsel: whether a copy that is "never used except for disaster recovery, and any recovery re-applies the deletion", and is gone by then, is an adequate erasure: plan-revision §10 item 4.]

**Deleting your account.** When you ask, we acknowledge it at once on the page and by email. **Your account stays fully usable for 14 days** (your apps, licences and devices keep working) and you can undo the request by signing in and choosing Undo; we tell you by email that it was cancelled. Renewal stops at the request, and an annual plan's unused months are counted to the day the deletion completes and refunded then. At the end of the 14 days we destroy the vault's key, revoke every device, refund, redact your customer record at the processor, delete your sign-in user, and erase everything else. **Everything is done within 28 days of your request**, even if an outside service is stuck: then we keep only the one minimal reference described above, and retry. If a recent sign-in change made the request look like a takeover, the 14 days may be extended to at most 21 days from the request. A request that starts by email counts from the email's arrival, and you must sign in to prove it is you; if you sign in during the last 7 days the deletion runs at once and cannot be undone, and we say so on the screen. If you used QA Feedback, one short consent receipt is kept for 3 years (section 7).

**Logs.** Our operational logs (request ids, no request bodies) are kept 14 days.

**Devices and your export.** Your export contains your device records in full, including each device's cached licence and its refresh identifiers (`jti` values).

**The privacy-request log.** We keep, for **24 months**, a log of your privacy requests under a keyed hash of your account id: what you asked, when, through which channel, and what we did. It holds no email and no account id. It is used to prove we answered, and to re-apply deletions after a restore, and not for any check on you. [Counsel: plan-revision §10 item 7.]

**At the processor.** Under Link and Stripe's own retention. Where we sell through plain Stripe instead of Link (the fallback), we keep a per-charge tax record for the tax period [counsel and the accountant to confirm: plan-revision §10 item 3].

**On your device.** The sign-in refresh token, the licence, the device key, the trusted-time anchor and the cached "signed in as" address stay on your device. Signing out and deleting wipe them.

## 6. Your rights

We handle every privacy request **as if both the GDPR and the CCPA bound us, and the stricter rule wins**. The same rights apply to everyone, wherever they live.

| | What we do |
|---|---|
| Acknowledge | **At once.** For a deletion, on the screen and by email. For an email to {{support_email}}, by an automatic reply that says what happens next and links the self-service page |
| Complete | **Within 28 days of the request, never extended.** For an email request the 28 days count from the email's arrival. If you never sign in to prove it is you, we close the request as "identity not verified" at day 28 and tell you |
| Fees | **None, ever** |
| Verifying you | **A sign-in** (a recent one for export and deletion). We hold no email address, so we cannot look you up or disclose anything by email |
| Records | The privacy-request log, kept 24 months |
| Breach | We tell affected users within 72 hours of becoming aware where the risk is high, and the authorities that apply [through counsel] |

| Your right | How |
|---|---|
| Access and portability | The export in the app and at app.inkhk3.org (a JSON file), and this notice |
| Deletion | The app or the page: the 14-day undo and the 28-day limit above |
| Correction | Your name and email are at the sign-in provider's hosted pages, where you can change them. We hold nothing else a person would correct; anything else, write to us and we log it |
| **Restriction** | Write to us. We set your account to **restricted**: we keep your data in storage and do nothing else with it. Renewal is stopped, so nothing is charged; licences stop refreshing and new devices cannot be added; no processing job touches the account. **Deletion and export still work**, and a deletion request overrides the restriction. We lift it when you ask. [Counsel: is "storage only, renewal stopped" adequate? plan-revision §10 item 8] |
| Objection | We do no marketing, profiling or sale. If you object to the remaining processing under legitimate interests (security logs), write to us; we decide case by case and log it |
| Do not sell or share (California) | We neither sell nor share personal information |
| No discrimination | Using a right never changes your price or features |

You may complain to your data protection authority or your state's attorney general. [Counsel to confirm the wording; plan-revision §3, §10.]

## 7. QA Feedback (testers only)

**[Draft for the user's approval; counsel to confirm.]**

QA Feedback is a screen in our own apps for the people who help us test them. **Only some accounts see it:** the owner, developer, QA and early-access accounts. Everyone else never sends us a report, and none of this section applies to them.

**What you agree to.** Before your first report the app shows you this sentence and asks you to agree to it:

> **Your feedback is end-to-end encrypted so that it can only be read by you and the lead engineer.**

**What a report can hold.** What you choose to write and attach:

- your note, and whether it is a bug, an idea or something else;
- the app, its version and build, and your device's model and operating system (on the web, only the word "browser" and the platform, never the browser's full identification text);
- screenshots and photos, sent as PNG at their full size **with their metadata removed on your device** (camera details, place and time stamps and thumbnails never leave it; the image's own colour profile is kept so it looks right);
- logs and app-state files you attach;
- your approximate location, **exactly as your phone gives it to the app, with no further rounding**, if your phone's setting allows it.

Nothing is sent unless you press Send, and you see each attachment first. The report you sent also stays on your own device, in the app's outbox and history, for as long as the app keeps it.

**End-to-end encrypted: we cannot read it.** The report is sealed on your device to a key that only the owner holds. **Our servers store only the sealed file (ciphertext) and cannot read it.** What our servers can see is limited to: your account, which app, its version, the kind of report, its size and time, whether it arrived intact, and which key it was sealed to. We cannot see your note, your images or your location. The keys are not on our servers.

**Who reads it.** **Only the owner, the lead engineer,** opens a report, on the owner's own computer. **The owner may share parts of a report with the team to fix the problem.** [Counsel: whether sharing parts of a report with a third party that processes them for us must be disclosed here, and how. The user's choice is to leave such processors unnamed until counsel says otherwise.]

**How long we keep it.**

| What | Kept for |
|---|---|
| A report nobody has dealt with (not yet "triaged") | **30 days, then deleted** (the sealed file and its record) |
| A triaged report (the owner has dealt with it) | **30 days after it was triaged, then deleted** |
| A report we turned down (it arrived incomplete or damaged) | The sealed file is deleted at once. A short line (its id, kind, size, the reason and the time) stays **until you dismiss it** in the app |
| A report you delete yourself | Deleted when you do it: the sealed file, then its record |
| All your reports, when you delete your account | Deleted with the account (section 5) |

Our short-term backups follow section 5. [Counsel and ACCT to confirm: whether the storage bucket keeps old versions of a deleted file, and if it does, for how long.]

**How much you can send.** **20 reports a day, 200 a month, and 5 GiB a month in total.** A report above 16 MiB waits for Wi-Fi or another unmetered connection, unless you choose "Send now". There is no limit on the size of one report.

**The consent receipt.** When you agree, our server records a receipt: **your account id, the version and a fingerprint (hash) of the exact text you agreed to, the time, and the name of the key that signed it, with our server's digital signature.** It holds nothing else about you. The signature lets us prove later that you agreed to that text and that we have not changed the record.
**When you delete your account, we keep that receipt for 3 years as proof of your agreement, then delete it.** [Draft for the user's approval; counsel to confirm.]

**Opting out.** Early-access accounts can turn QA Feedback off at any time on the account page, or simply not send. Reports already sent are kept until their normal deletion above. You can delete them yourself in the app.

**Your export.** Your export lists your **report records** (when, which app, the kind, the size, the state) and your consent receipt. **It does not contain the sealed files** (only the owner can open them, and a file you cannot open is no use to you; this changes when file sync arrives). The copy that stays on your device is yours.

## 8. Email

We send transactional mail through Amazon SES from `no-reply@mail.app.inkhk3.org`. We fetch your address from the sign-in provider when we send and **do not store it**. We log each message by message id only. There are no tracking pixels; SES open and click tracking is off.

### Passkeys

Passkeys you add are tied to this service; if the service ever moves, you'll sign in once with an email code and add them again. We never hold a passkey's private key: it stays on your device or in your password manager, and the sign-in provider holds only the public part.

## 9. A residual risk we tell you about

Passwordless sign-in removes password guessing, but the sign-in provider can still reveal whether an address has an account (account enumeration). We limit code sends by address and by IP. [Counsel to confirm the wording; ASTRO #1.]

## 10. Children

You must be 18 or older to create an account or buy (see the Terms). If we learn an account belongs to someone younger we close it, refund the unused period and erase it.

## 11. Changes

We will tell you about material changes in the app and at app.inkhk3.org. Version: **[terms version]**, effective **[effective date]**.
