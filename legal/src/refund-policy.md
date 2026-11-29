**DRAFT FOR COUNSEL: not legal advice, not final, not published.**

**`{{support_email}}`** is one value, substituted at publish: **mhbnm@inkhk3.org for now** (the user, D8, 2026-11-24). It changes in one place later.

**Not in effect while payments are off.** Payments are deferred (`enable_payments = false`): no one can buy anything yet, so this policy applies to nothing until payments are switched on. [One-line note added 2026-11-24; remove it when payments go live.]

# Refund Policy (draft)

Plan references: §5 item 3, §3.3 (Refunds; `end_subscription`), U13, U15, ruling 2, §0.4 (Managed Payments' terms), UI R2; **revised by `docs/plan-revision-us-privacy.md` §2.6 and §4** (the 14-day waiver for every buyer; a deletion's refund counted to completion and paid then). Counsel approves before publication.

**Placeholders.** `[LLC legal name]`; `[Link customer terms URL]` and `[Link refund policy URL]` come from Link's site at M4b-2.

**Which version is published.** Exactly one of Part A or Part B is published, matching the processor mode in use (`merchant_of_record = true` for Part A, `false` for Part B). Part C applies in either mode. The two parts are kept apart on purpose; never publish both as if they applied together.

---

## Who sells it

Subscriptions are **"Sold through Link, LLC"** (Stripe's affiliate), the merchant of record. Link's customer terms: [Link customer terms URL]. Link's refund policy: [Link refund policy URL]. We name Link here and link both, as Managed Payments' terms require (§7(c)) [counsel to confirm the exact requirement and wording].

**Link's 60-day floor.** Link may refund within 60 days "regardless of" a stricter policy, and may refund without us if we don't answer within 48 hours. Where this page is stricter than Link's policy, Link's policy controls.

## Part A: Managed Payments (Link is the merchant of record)

- **Link's refund policy governs.** Currently 60 days [verify at M4b-2; the plan marks Link's figures as to be checked against its live terms].
- **We add only** (Part C): the annual "End now" refund and a minor's closure.
- **We have no 14-day or once-a-year rule of our own.** [Plan: ruling 2.]
- **How to ask.** Cancel in the app or at app.inkhk3.org, in Link's Customer Portal or on Link's site, or write to {{support_email}}. Receipts, invoices and refund notices come from Link.
- **The 14-day right of withdrawal.** Under Managed Payments the withdrawal right is Link's. We still ask every buyer, before Checkout, to tick "I want access now. I understand I lose my 14-day right of withdrawal once access starts" (Part C). **Link's 60-day refund floor is separate and is not affected by that box** [counsel: how the two are worded side by side without contradicting each other, and whether our capture is needed, allowed or duplicates Link's own: plan-revision §10 item 2; CRD and Art. 16(m), §312k BGB under Link stay on the counsel list].
- **Entitlement follows the re-read.** A full refund ends paid features; a partial refund does not. A chargeback ends paid features until the dispute is won.

## Part B: the plain-Stripe fallback (we are the seller; US residents only)

- **US cards only** while this mode is in use, a rule in our card checks (decided; plan-revision Q10).
- **A first purchase is refundable on request within 14 days, once per processor customer per year**, in addition to your statutory rights. This voluntary 14 days sits beside the waiver of Part C [counsel: wording].
- We apply the same annual "End now" refund and a minor's closure (Part C).
- How to ask: write to {{support_email}} or use the portal.
- [Counsel and the accountant to confirm tax handling on refunds under this mode.]

## Part C: what applies in either mode

### "End now" (U15)

- "End at the period's end" is the default: access to the end of the period, no refund.
- **"End now"** ends access at once.
  - **Annual plan:** the refund is the amount paid minus the whole or part months used, charged at the plan's **monthly list price**, never below zero.
  - **Monthly plan:** no refund, beyond any refund the merchant of record grants on its own.
  - [If partial refunds cannot be made (M4b-2), an annual "End now" gives no refund, and the cancel screen says so. Counsel checks the deletion case, and whether keeping access for the 14 days while refunding from completion is sound under the CRD, Art. 12(5) and the merchant of record's terms: plan-revision §10 item 5.]
- **Deleting your account** uses the same "End now" amount, counted to completion (see "When you delete your account"), so deleting never pays better than cancelling.
- Refund fees on annual deletions are ours (U15).

### The 14-day waiver at checkout (every buyer)

- Before Checkout opens, every buyer sees an **unticked box**: "I want access now. I understand I lose my 14-day right of withdrawal once access starts." With it, an acknowledgement line. Checkout stays closed until the box is ticked. No region is singled out.
- We keep the **version of that wording and the time you ticked it** in your consent record.
- The **confirmation** goes to you on a durable medium: the processor's receipt if it can carry the statement (verified at M4b-2), otherwise an email from us.
- It does not touch "End now" (above) or Link's own refund policy (Part A).

### When you delete your account

- Your account stays usable for **14 days** after you ask, so for an annual plan the months used are counted **to the day the deletion completes** (the end of the 14 days), not to the day you asked.
- The refund is **paid at completion**. The acknowledgement email and the completion email say when it arrives.
- Renewal stops when you ask. If a renewal had already been charged for a period starting after your request, that charge is refunded in full.
- If the processor has not yet paid a refund by day 28, we keep only the reference needed to finish paying it, and tell you in the privacy notice that a refund still owed is a debt we keep the processor reference for until it is paid.

### A minor's closure

If we learn that an account belongs to someone under 18, we close it and **refund the whole unused period**, then erase it.

### Chargebacks

Please contact us before disputing a charge with your bank. [Internal, not for publication: a chargeback after account deletion is absorbed as a cost (U15). Counsel decides whether the page says anything about it.]

### Examples [numbers to be added when prices are set in the pricing round, step 36]

An annual plan at [annual price], ended after [n] months: refund = [annual price] minus [n] x [monthly list price], never below zero.

### Contact

{{support_email}}. We answer Stripe and Link inquiries within 48 hours.
