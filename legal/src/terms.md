**DRAFT FOR COUNSEL: not legal advice, not final, not published.**

**`{{support_email}}`** is one value, substituted at publish: **mhbnm@inkhk3.org for now** (the user, D8, 2026-11-24). It changes in one place later.

# Terms of Use (draft)

Plan references: §5 item 1 (Terms), §0.3 (the 18+ gate), §2.5, §3.3, §4.7, §4.8, U13, U15; **revised by `docs/plan-revision-us-privacy.md` §2, §4 and §5** (US support; the 14-day waiver for every buyer; automated deletion). Counsel approves before anything is linked in the app, on the page or in Checkout (go-live checklist line 8).

**Placeholders.** `[LLC legal name]` is the legal name of the LLC. `[Link customer terms URL]` and `[Link refund policy URL]` are filled from Link's site at M4b-2. `[effective date]` and `[terms version]` are set when counsel approves; the app's `terms_version` equals the value here.

Notes in square brackets and "counsel to confirm" are not part of the text to publish.

---

## 1. Who we are

These terms are between you and **[LLC legal name]** ("the LLC", "we", "us"), which provides the Ink Ḥkꜣ account and the apps that use it, starting with Astro Clock. Contact: **{{support_email}}** (shown as "Ink Ḥkꜣ Support").

## 2. Age

> You must be at least 18 years old, and old enough to make a binding contract where you live, to create an Ink Ḥkꜣ account or buy a subscription. If we learn that an account belongs to someone younger, we will close it and refund any subscription period not yet used.

[Wording as fixed by the plan, §0.3. Do not edit without counsel.]

## 3. What is free

Everything Astro Clock did before subscriptions stays free. An account is needed only for the paid features and for managing a subscription. Free features keep working whether or not you have an account, and whether or not a subscription lapses.

## 4. Insight, reflection and entertainment

Astro Clock is provided for insight, reflection and entertainment. It isn't a prediction or advice.

## 5. Your account

- You sign in with a passkey, an email code or Google. There is no password.
- You are responsible for the devices and sign-in methods you use. Keep your mailbox and passkeys safe.
- **Recovery.** We do not offer support-assisted recovery of access. Our support will not change an account's email, devices, grants or subscriptions on request; it will point you to the self-service sign-in and account pages. If you lose both your mailbox and every passkey you can still cancel and manage payment through Link (see section 7), but you lose the account. This is deliberate, to protect your account from takeover.
- **Devices.** One account may have up to **5 devices per app**. You can remove devices from the app or the account page. Removing devices is rate-limited (3 in 30 days; ask us if you need more) [counsel to confirm that the limit is stated].
- **A credential change** (a passkey or MFA change, an email change) signs out your devices. You will see one sign-in notice per app.

## 6. Paid features and licences

- Paid features are unlocked by a licence our servers issue to your device. The app refreshes it in the background.
- **30-day grace.** After your last successful refresh, paid features keep working for up to 30 days even if the device is offline. After that, paid features turn off until the app can check your subscription again; free features are never affected.
- A refund, a chargeback or a lapsed payment can end paid features sooner, as described in section 7 and in the Refund Policy.

## 7. Subscriptions, renewal and cancellation

- **Who sells it.** Payments for subscriptions are handled by **Link**: "Sold through Link, LLC" (Stripe's affiliate), which is the merchant of record and sends your receipts, invoices, refund notices and renewal reminders. Link's customer terms are at [Link customer terms URL]. [Counsel to confirm the merchant-of-record wording, and what Link's terms require us to say.]
- **Where it is supported.** The service is **supported in the United States and available elsewhere as is.** Checkout accepts payments from anywhere Link sells to; we do not block anyone. We answer in English and charge in US dollars.
- **Renewal.** A subscription renews every [interval] at [price, tax-inclusive] until you cancel. The price you see before Checkout is the total [counsel to confirm].
- **Cancelling.** You can cancel in the app, at app.inkhk3.org, in Link's Customer Portal, or on Link's site. Cancelling never requires a recent sign-in.
  - "End at the period's end" (the default): paid features last to the end of the period you paid for; no refund.
  - "End now": paid features end at once. For an annual plan we refund the amount paid minus the months used, counted at the plan's monthly list price, never below zero. Monthly plans get no refund on "End now" beyond any refund Link grants. [If partial refunds cannot be made through Link, an annual "End now" will give no refund and the app will say so plainly; counsel to confirm.]
  - Until the end date you may resume.
- **Your right to withdraw, and access now.** Before Checkout you tick a box that says: "I want access now. I understand I lose my 14-day right of withdrawal once access starts." We record the version of that wording and the time you ticked it with your consent. Checkout does not open until you have ticked it. You get a confirmation of it on the payment receipt, or by email from us if the receipt cannot carry it. [Counsel: the wording, and how it sits beside Link's own capture and its 60-day floor: plan-revision §10 item 2.]
- **Refunds.** See the Refund Policy. Link's own policy (currently 60 days, [Link refund policy URL]) is the floor and may apply even where ours is stricter.
- **Price changes.** Existing subscribers keep their price unless we tell you in advance and the law and Link's terms allow the change [counsel to confirm; who sends price-change notices is verified at M4b-2].
- **Payment failure.** If a renewal payment fails, Link retries for about 14 days; paid features continue for that period and then end if payment is not made. [Counsel to confirm the wording.]
- **Under the plain-Stripe fallback.** If we sell through plain Stripe instead of Link, **only US cards are accepted** (a rule in our card checks, stated here), a first purchase is refundable on request within 14 days once a year, the waiver is asked the same way, and the Refund Policy's fallback section applies.

## 8. Deleting your account

- You can ask to delete your account in the app or at app.inkhk3.org. It needs a recent sign-in. We acknowledge it at once, on the screen and by email.
- **14 days to change your mind.** Your account **stays fully usable for 14 days** after you ask: your apps, licences and devices keep working. You can undo the request by signing in and choosing Undo, and we email you that it was cancelled. Renewal stops when you ask, and the 14 days do not pause the clock on our side: **everything is done within 28 days of your request**, at the latest.
- **After a credential change.** We always accept the request. If a sign-in method changed in the last 7 days, the 14 days may run to 7 days after that change, and never past 21 days from your request, so that someone who took over your sign-in cannot delete the account before you notice.
- **By email.** A request that starts by email counts from the email's arrival. You must sign in to prove it is you; if you do in the last 7 days before the 28th day, the deletion runs at once and cannot be undone. With no sign-in by day 28 we close the request as "identity not verified".
- **At the end.** We revoke your devices, refund, redact your customer record at the processor, delete your sign-in user and erase your data. An annual plan's unused months are counted to the day the deletion completes, and the refund is paid then; monthly plans get no refund beyond what Link grants. If an outside service is stuck, we still erase everything else by day 28 and retry the rest.
- Chargebacks after deletion are accepted by us as a cost. Data kept after deletion is described in the Privacy Notice.
- Chargebacks after deletion are accepted by us as a cost. Data kept after deletion is described in the Privacy Notice.

## 9. Acceptable use

[Counsel heading: acceptable use, no reverse engineering beyond law, no sharing of licences beyond the device limit, no abuse of the service. Plan note: referral rewards are capped and clawed back on refund; discount codes wait for M4b-2.]

## 10. Changes to these terms

We may update these terms. The app and the page ask you to accept a new version before you continue (`needs_terms`). [Counsel to confirm notice periods.]

## 11. Counsel's headings (to be drafted by counsel)

### 11.1 Warranty disclaimer

[Counsel.]

### 11.2 Limitation of liability

[Counsel. Consumer-law limits to be confirmed.]

### 11.3 Disputes

[Counsel: dispute resolution, any arbitration or class-waiver (counsel to confirm that any is lawful for consumers), and customer rights to go to the courts or authorities where they live.]

### 11.4 Governing law

[Counsel: the LLC's state, and mandatory consumer law of the customer's country.]

### 11.5 Right of withdrawal and digital content

[Counsel: the waiver's wording and mechanics for every buyer, with the consent, the acknowledgement and the durable-medium confirmation (plan-revision §4, §10 item 2); the CRD and Art. 16(m) under Managed Payments and §312k BGB under Link, which stay on the plan's counsel list (step 1). Under Managed Payments the withdrawal right is Link's; whether our capture is needed, allowed, or duplicates theirs is for counsel and M4b-2.]

## 12. Contact and notices

{{support_email}}. [Legal notice and imprint: see `legal-notice.md`; counsel decides before any page goes live.]
