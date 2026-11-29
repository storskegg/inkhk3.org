**DRAFT FOR COUNSEL: not legal advice, not final, not published.**

**`{{support_email}}`** is one value, substituted at publish: **mhbnm@inkhk3.org for now** (the user, D8, 2026-11-24). It changes in one place later.

# Cookie Statement (draft)

Counsel's notes on this text, its drafting references and what is still to be completed are in `counsel-notes.md` (Cookie Statement). This file holds only the text to publish.

---

## In short

**We use only the cookies and browser storage the site needs in order to work: to keep you signed in and to get you through signing in.** We use no analytics, advertising or tracking cookies, and no third-party scripts. Nothing here is used to profile you, so there is nothing to opt out of and no banner is needed.

## What our pages set

Our account page (app.inkhk3.org), the administrators' console (admin.app.inkhk3.org) and the web version of Geomancer (which today is served from the account page's address) sign you in through our own server. **The sign-in is kept in a cookie. The page itself holds no access token.**

| Cookie | Set by | What it is | How long | Flags |
|---|---|---|---|---|
| `__Host-inkhk3_session` | our server, after you sign in | A random value (256 bits) that stands for your signed-in browser. The server keeps your session, not the cookie. **It holds no personal data.** | The account page and Geomancer web: **ends after 12 hours unused, and at most 7 days after you signed in.** The administrators' console: **1 hour unused, at most 8 hours** | `HttpOnly` (the page's scripts cannot read it), `Secure`, `SameSite=Strict`, `Path=/`, host-only (the `__Host-` prefix) |
| `__Host-inkhk3_login` | our server, when you start to sign in | The sign-in's own state: a random check value, the return address and a one-time proof, sealed (encrypted) so it cannot be read or forged | **10 minutes**, and gone once you are back | `HttpOnly`, `Secure`, `SameSite=Lax` (it must survive the return from the sign-in step), `Path=/`, host-only |

Signing out deletes the session cookie and ends the session on our server. The two cookies above never go to another site.

## What the pages keep in your browser's session storage

Cleared when you close the tab; never sent to anyone; none of it identifies you.

| Key | What | Why |
|---|---|---|
| `inkhk3.intent`, `inkhk3.passkey`, `inkhk3.undone`, `inkhk3.email_request` | What you were in the middle of (for example a step that needs you to sign in again, a passkey you just added, a deletion you just undid, or the reference of a deletion that began by email) | So the page can finish the step after the sign-in round trip and say the right thing once |
| `inkhk3.invite` | An invitation code from the link you opened, until it is used | So the code survives the sign-in round trip |
| `inkhk3.under18` | Whether you just declined the age box | To show the right message once, then it is removed |
| `inkhk3.look` | Your chosen palette and light/dark mode, from the `look` link parameter | So the page looks like the app that sent you |
| `inkhk3.admin.intent`, `inkhk3.admin.return`, `inkhk3.admin.returned` (administrators' console only) | The step-up in progress and where to return | The console asks you to sign in again before a sensitive step |

Our pages use no `document.cookie`, no `localStorage` and no service worker.

## Signing in and payments

You sign in on our own pages, with a passkey or a code we email you. We take no payments.

**The sign-in pages** (`auth.app.inkhk3.org`) are run for us by our sign-in service. They set their own **strictly necessary** cookies, to keep the sign-in steps together and to remember that you have signed in, so that our apps can sign you in without asking again. They are not used for analytics, advertising or tracking, and they end when the sign-in session ends.

## Future cookies

If we ever set another cookie, it will be strictly necessary, `__Host-` prefixed, `Secure`, `HttpOnly` and `SameSite=Strict` (or `Lax` only where a sign-in redirect needs it), and this statement will change first.

## Your choices

There is nothing to opt out of. Closing the tab clears session storage; signing out deletes the session cookie; you can also delete our cookies in your browser's settings (you will just have to sign in again).

Contact: {{support_email}}.
