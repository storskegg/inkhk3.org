**DRAFT FOR COUNSEL: not legal advice, not final, not published.**

**`{{support_email}}`** is one value, substituted at publish: **mhbnm@inkhk3.org for now** (the user, D8, 2026-11-24). It changes in one place later.

# Cookie Statement (draft)

Plan references: §5 item 4 ("Cookie statement: strictly necessary only"), §3.8 (the content security policy), §1.4 T1 and T14; **rewritten 2026-11-24 against the web pages as built (the BFF sessions)**. Counsel approves before publication.

## In short

**We use only the cookies and browser storage the site needs in order to work: to keep you signed in and to get you through signing in.** We use no analytics, advertising or tracking cookies, and no third-party scripts. Nothing here is used to profile you, so there is nothing to opt out of and no banner is needed. [Counsel to confirm that the "strictly necessary" exemption covers each item below, region by region: the plan's position is that it does.]

## What our pages set (checked against `crates/api/src/web.rs`, `crates/domain/src/web.rs` and `web/src`)

Our account page (app.inkhk3.org), the administrators' console (admin.app.inkhk3.org) and the web version of Geomancer (which today is served from the account page's address) sign you in through our own server. **The sign-in is kept in a cookie. The page itself holds no access token.**

| Cookie | Set by | What it is | How long | Flags |
|---|---|---|---|---|
| `__Host-inkhk3_session` | our server, after you sign in | A random value (256 bits) that stands for your signed-in browser. The server keeps your session, not the cookie. **It holds no personal data.** | The account page and Geomancer web: **ends after 12 hours unused, and at most 7 days after you signed in.** The administrators' console: **1 hour unused, at most 8 hours** | `HttpOnly` (the page's scripts cannot read it), `Secure`, `SameSite=Strict`, `Path=/`, host-only (the `__Host-` prefix) |
| `__Host-inkhk3_login` | our server, when you start to sign in | The sign-in's own state: a random check value, the return address and a one-time proof, sealed (encrypted) so it cannot be read or forged | **10 minutes**, and gone once you are back | `HttpOnly`, `Secure`, `SameSite=Lax` (it must come back from the sign-in provider), `Path=/`, host-only |

Signing out deletes the session cookie and ends the session on our server. The two cookies never go to another site.

**Development builds only:** a local development stack uses cookies without the `__Host-` prefix and without `Secure`, because it runs on plain loopback. They are never in a published build.

## What the pages keep in your browser's session storage

Cleared when you close the tab; never sent to anyone; none of it identifies you.

| Key | What | Why |
|---|---|---|
| `inkhk3.intent`, `inkhk3.passkey`, `inkhk3.undone`, `inkhk3.email_request` | What you were in the middle of (for example a step that needs you to sign in again, a passkey you just added, a deletion you just undid, or the reference of a deletion that began by email) | So the page can finish the step after the sign-in round trip and say the right thing once |
| `inkhk3.invite` | An invitation code from the link you opened, until it is used | So the code survives the sign-in round trip |
| `inkhk3.under18` | Whether you just declined the age box | To show the right message once, then it is removed |
| `inkhk3.look` | Your chosen palette and light/dark mode, from the `look` link parameter | So the page looks like the app that sent you |
| `inkhk3.admin.intent`, `inkhk3.admin.return`, `inkhk3.admin.returned` (administrators' console only) | The step-up in progress and where to return | The console asks you to sign in again before a sensitive step |

The pages built in this repository use no `document.cookie`, no `localStorage` and no service worker. [To be completed by the Geomancer web team: whether Geomancer web keeps anything else in your browser (for example saved charts), what and where, and how to clear it. Its own storage is outside this repository.]

## The sign-in provider's cookies

When you sign in you visit our sign-in provider's hosted pages at `auth.app.inkhk3.org`. The provider sets a **session cookie** there so that you stay signed in and so that a sensitive step can ask you to sign in again. It is the provider's, first-party to our login domain (the custom domain keeps it first-party), and strictly necessary for signing in. [Its name and lifetime are to be completed from the provider's documentation.]

## Link, Stripe and Google

If you ever pay, Link and Stripe's Checkout pages (and Google's sign-in pages, if you choose "Sign in with Google") are run by them and have their own cookie and privacy statements. We do not control them. Payments are off for now.

## Future cookies

If we ever set another cookie, it will be strictly necessary, `__Host-` prefixed, `Secure`, `HttpOnly` and `SameSite=Strict` (or `Lax` only where a sign-in redirect needs it), and this statement will change first.

## Your choices

There is nothing to opt out of. Closing the tab clears session storage; signing out deletes the session cookie; you can also delete our cookies in your browser's settings (you will just have to sign in again).

Contact: {{support_email}}.
