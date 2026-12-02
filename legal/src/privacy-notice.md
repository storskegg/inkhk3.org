**DRAFT FOR COUNSEL: not legal advice, not final, not published.**

**`{{support_email}}`** is one value, substituted at publish: **mhbnm@inkhk3.org for now** (the user, D8, 2026-11-24). It changes in one place later.

# Privacy Notice (draft)

Counsel's notes on this text, its drafting references and the open questions are in `counsel-notes.md` (Privacy Notice). This file holds only the text to publish.

---

## 1. Who is responsible

The controller is **Fra. M.H.B.N.M.** ("we"), contact **{{support_email}}**. We are based in the United States and the service is supported in the United States. **We have no representative in the EU or the UK.** We choose to handle every privacy request the way the strictest of the EU, UK and California rules would, wherever you live (section 6).

We hold as little personal data as we can. **Our own table holds no email address, legal name, postal address, phone number or payment data.**

## 2. What we use your data for, and on what basis

| Purpose | Data | Legal basis |
|---|---|---|
| Create and run your account; sign you in | Account id, sign-in identity links, the 18+ confirmation and terms version | Contract |
| Issue and refresh the apps' licences; limit devices | Device records (see the retention table) | Contract; legitimate interests in preventing licence sharing |
| Security, abuse prevention and rate limits | Audit records, hashed counters | Legitimate interests |
| Send the mail you need (sign-in codes; for a deletion, an acknowledgement, a "deletion cancelled" notice and a completion notice; a minor-closure notice; a breach notice) | Your email, fetched from the sign-in provider at send time and **never stored by us** | Contract; legal obligation where applicable |
| Receive QA Feedback from testers, and keep proof that they agreed to how it is handled (section 7) | The sealed report (we cannot read it), its record, the consent receipt | Contract (the tester's own request to take part); legitimate interests |
| Meet legal duties and answer and prove your privacy requests | The privacy-request log (a keyed hash of your account id, the request, its time and its outcome), the audit record | Legal obligation; legitimate interests |

We do not use your data for advertising or profiling, and we send no marketing.

## 3. Who receives it

| Recipient | Role | What |
|---|---|---|
| The sign-in provider | Processor | Your email and verification state, passkey credentials and TOTP secrets, its own sign-in logs, and your password, which you enter on its pages: we never receive or hold it |
| Amazon Web Services | Processor | Hosting: our tables, functions, queues, keys, logs and mail sending (SES) |
| Proton | Processor | Support mail to and from {{support_email}} |

We do not take payments, so no payment provider receives your data.

## 4. Transfers outside your country

We operate from the United States and host in AWS's US East (N. Virginia) region (us-east-1). Your data therefore goes to the US.

## 5. How long we keep it

This is the full list of the data we hold. "Exported" means it is in your export file.

| Data | Why | Kept for | Exported | On deletion |
|---|---|---|---|---|
| Account id, status (active, restricted, pending deletion, disabled), created and updated times | Identity, operations | Lifetime | yes | Deleted; the privacy-request log keeps a keyed hash of the account id and the events for 24 months |
| The 18+ confirmation, the terms version, your history of accepting terms | The 18+ gate, terms updates | Lifetime | yes | Moved to the deletion vault when you ask to delete (a plain "confirmed" marker and the current terms version stay for the gate); gone when the vault's key is destroyed at the end of the 14 days |
| Sign-in identity links (the sign-in provider's name and your id there) | Match a sign-in to your account | Lifetime | yes | Deleted |
| Role assignments; per-account feature settings | Authorization, features | Until removed | yes | Deleted |
| Grants (free access) | Entitlements | Until revoked | yes | Deleted |
| **The deletion vault**: one encrypted record per deletion request holding the descriptive history (terms and consent history, age confirmation, referrals, discount redemptions), and its one-time key kept in a different table | Let you undo a deletion within 14 days | From your request until the end of the 14 days (and in any case deleted by day 28) | no | The key is destroyed first, so the record is unreadable; then the record is deleted |
| **A pending external step**: only the sign-in reference, for a step an outside service has not yet finished | Finish the step | Only while the step is stuck, retried until done | no | Deleted when the step succeeds |
| Markers on grants and referrals saying which effects have run: the kind of effect and the id of what caused it | Make sure an effect never runs twice | With the item | no | With the item |
| Our own health-check account (not a person's): an entitlement no app recognises, and its device key, kept in our own configuration store; left out of device limits and metrics | Health check | Standing | n/a | n/a |
| Discount redemptions, referrals | Limits, rewards | Discount's life + 1 year; 2 years | yes | Ids replaced by the privacy-request log's keyed hash |
| Devices: id, the app it belongs to, its public key, platform, OS model string (never a hostname or free text), key tier (hardware or software), build type, app version, first seen, last refresh (written at most daily), and a record of the licences issued to the device | Device limit, revocation | 180 days after last refresh | yes | Deleted |
| Ordering counters: counters and times, no personal data | Process changes in order | With the object | no | Deleted with the object |
| Background jobs: kind, key, state, due time, attempts | Outbound effects, deletions, discount ends | 30 days after done | own privacy jobs | Kept 30 days with the keyed hash only |
| Audit: actor, action, target, time, request id, before and after (no personal data fields) | Security record | 1 year | own actions | Ids replaced by the keyed hash |
| Rate-limit counters: a keyed hash of the IP address or account, and the time window | Rate limits and abuse prevention | Minutes | no | Expire |
| **The privacy-request log**: one append-only entry per event (requested, acknowledged, cancelled, completed, refused, and each other right), the time, the channel, the request id and the outcome; kept under a keyed hash of your account id, **with no account id and no email**. Its "completed" entry is the record that you were deleted. A copy of the log, with no personal data, is also kept with the backups | Prove we answered your requests; re-apply deletions after a restore; **not** any check on you | **24 months** | no | n/a |
| **QA Feedback report record** (testers only): id, account, app, app version, kind, size, time, state, triage label, the name of the key it was sealed to; for a rejected one, the reason | Run the feedback queue; show testers their own reports | Untriaged 30 days; triaged 30 days after triage; a rejected line until dismissed | yes | Deleted with the account |
| **QA Feedback sealed file** (ciphertext only; we cannot read it) | Let the owner read the report | As the record | no (until file sync) | Deleted with the account |
| **Feedback consent receipt**: account id, text version, the text's hash, time, key name, our signature | Prove the tester agreed | The life of the account, then 3 years | yes | Kept 3 years after deletion, then deleted |
| Catalogue, roles, feature settings, discount definitions | Configuration | Indefinite | no | n/a |

Anything with an expiry time is treated as gone from the moment it expires, even though it is physically deleted within a few days of expiry.

**Backups.** *Point-in-time recovery keeps 28 days; the weekly exports to a separate account are locked and deleted at 26 days.* So **backups taken before your request are gone within 28 days of it, and those taken while your account was still in use are gone within 28 days of completion.** They are never used except for disaster recovery, and **any recovery re-applies your deletion** before the service comes back. A copy taken during the 14 days holds the fields your account was still using, and it lasts until the end of the 14 days plus 28 days.

**Deleting your account.** When you ask, we acknowledge it at once on the page and by email. **Your account stays fully usable for 14 days** (your apps, licences and devices keep working) and you can undo the request by signing in and choosing Undo; we tell you by email that it was cancelled. At the end of the 14 days we destroy the vault's key, revoke every device, delete your sign-in user, and erase everything else. **Everything is done within 28 days of your request**, even if an outside service is stuck: then we keep only the one minimal reference described above, and retry. If a recent sign-in change made the request look like a takeover, the 14 days may be extended to at most 21 days from the request. A request that starts by email counts from the email's arrival, and you must sign in to prove it is you; if you sign in during the last 7 days the deletion runs at once and cannot be undone, and we say so on the screen. If you used QA Feedback, one short consent receipt is kept for 3 years (section 7).

**Logs.** Our operational logs (request ids, no request bodies) are kept 14 days.

**Devices and your export.** Your export contains your device records in full, including each device's cached licence and its refresh identifiers.

**The privacy-request log.** We keep, for **24 months**, a log of your privacy requests under a keyed hash of your account id: what you asked, when, through which channel, and what we did. It holds no email and no account id. It is used to prove we answered, and to re-apply deletions after a restore, and not for any check on you.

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
| Breach | We tell affected users within 72 hours of becoming aware where the risk is high, and the authorities that apply |

| Your right | How |
|---|---|
| Access and portability | The export in the app and at app.inkhk3.org (a JSON file), and this notice |
| Deletion | The app or the page: the 14-day undo and the 28-day limit above |
| Correction | Your name and email are at the sign-in provider's hosted pages, where you can change them. We hold nothing else a person would correct; anything else, write to us and we log it |
| **Restriction** | Write to us. We set your account to **restricted**: we keep your data in storage and do nothing else with it. Licences stop refreshing and new devices cannot be added; no processing job touches the account. **Deletion and export still work**, and a deletion request overrides the restriction. We lift it when you ask |
| Objection | We do no marketing, profiling or sale. If you object to the remaining processing under legitimate interests (security logs), write to us; we decide case by case and log it |
| Do not sell or share (California) | We neither sell nor share personal information |
| No discrimination | Using a right never changes your price or features |

You may complain to your data protection authority or your state's attorney general.

## 7. QA Feedback (testers only)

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

**Who reads it.** **Only the owner, the lead engineer,** opens a report, on the owner's own computer. **The owner may share parts of a report with others who help fix the problem.**

**How long we keep it.**

| What | Kept for |
|---|---|
| A report nobody has dealt with (not yet "triaged") | **30 days, then deleted** (the sealed file and its record) |
| A triaged report (the owner has dealt with it) | **30 days after it was triaged, then deleted** |
| A report we turned down (it arrived incomplete or damaged) | The sealed file is deleted at once. A short line (its id, kind, size, the reason and the time) stays **until you dismiss it** in the app |
| A report you delete yourself | Deleted when you do it: the sealed file, then its record |
| All your reports, when you delete your account | Deleted with the account (section 5) |

Our short-term backups follow section 5.

**How much you can send.** **20 reports a day, 200 a month, and 5 GiB a month in total.** A report above 16 MiB waits for Wi-Fi or another unmetered connection, unless you choose "Send now". There is no limit on the size of one report.

**The consent receipt.** When you agree, our server records a receipt: **your account id, the version and a fingerprint (hash) of the exact text you agreed to, the time, and the name of the key that signed it, with our server's digital signature.** It holds nothing else about you. The signature lets us prove later that you agreed to that text and that we have not changed the record.
**When you delete your account, we keep that receipt for 3 years as proof of your agreement, then delete it.**

**Opting out.** Early-access accounts can turn QA Feedback off at any time on the account page, or simply not send. Reports already sent are kept until their normal deletion above. You can delete them yourself in the app.

**Your export.** Your export lists your **report records** (when, which app, the kind, the size, the state) and your consent receipt. **It does not contain the sealed files** (only the owner can open them, and a file you cannot open is no use to you; this changes when file sync arrives). The copy that stays on your device is yours.

## 8. Email

We send transactional mail through Amazon SES from `no-reply@mail.app.inkhk3.org`. We fetch your address from the sign-in provider when we send and **do not store it**. We log each message by message id only. There are no tracking pixels; SES open and click tracking is off.

### Passkeys

Passkeys you add are tied to this service; if the service ever moves, you'll sign in once with an email code and add them again. We never hold a passkey's private key: it stays on your device or in your password manager, and the sign-in provider holds only the public part.

## 9. A residual risk we tell you about

A password can be guessed or stolen, so we require at least 16 characters of mixed kinds, and the sign-in provider slows repeated wrong passwords. It can still reveal whether an address has an account (account enumeration). We limit code sends by address.

## 10. Children

You must be 18 or older to create an account (see the Terms). If we learn an account belongs to someone younger we close it and erase it.

## 11. Changes

We will tell you about material changes in the app and at app.inkhk3.org. The version and effective date of this notice are set when it is published.
