# Nox — QA Findings Log

Living log from the **simulated-user QA system** (`.maestro/journeys/` persona flows,
driven by `scripts/qa-explore.sh` on the release sim build). Each run explores the
app as different user types; findings and fix status tracked here.

**Severity:** 🔴 blocker (broken/crash/can't-ship) · 🟠 bug (wrong but usable) ·
🟡 polish (UX rough edge) · 🟢 observation (works, note for later)

**Status:** `OPEN` · `FIXED` · `WONTFIX` · `VERIFIED`

---

## Personas (the "simulated users")
| Journey | Who they are | Path exercised |
|---|---|---|
| j1-new-partygoer | Brand-new user | signup → first run → map |
| j2-core-loop | Returning user | map → venue → check-in → event details |
| j3-social-chat | Social user | chat communities → profile → social |
| j4-settings-edge | Tinkerer | settings → toggles → back-nav |
| j5-venue-manager | Venue owner | switch to Venue role → analytics |

---

## Findings

<!-- Each run appends a dated section below. Newest first. -->

### Run 2026-11-29 — first full exploration (5 personas)

**🟠 BUG · FIXED — Rate-limit response crashes sign-in with "JSON Parse error: Unexpected character: T"**
- *Found by:* j2/j3/j4 (login step) during repeated runs.
- *What:* The global rate limiter (`server.js`) returned a plain-text body
  (`"Too many requests from this IP…"`). The app's sign-in/sign-up do
  `response.json()` with no catch, so a rate-limited (or any non-JSON) response
  throws `JSON Parse error: Unexpected character: T` and shows a cryptic
  "Sign In Failed" alert instead of a friendly "slow down" message. Affects any
  real user who hits a rate limit or a gateway/5xx error page.
- *Fix:* (1) backend global limiter now returns a JSON object like the auth
  limiter; (2) added `parseAuthResponse()` in AuthContext — safely parses the
  body and maps 429→"Too many attempts", 5xx→"server busy", else generic.
  Applied to sign-in and sign-up. → Backend deploy + next build.

**🟢 Note — core loop (j2) is solid.** Before the rate limit tripped, j2 ran the
full path clean: age gate → login → map → venue list → venue sheet → details.
No app issues in that flow.

**⚙️ Test infra — not app bugs:** j1 "Sign Up" tap needed the full link text
("Don't have an account? Sign Up"); age-gate tap needed a double-tap retry
(both fixed in the journeys). Several journeys cascaded from the rate-limit
login failure — re-run needed after the 15-min window clears to validate the
fix and finish exploring j3/j4/j5.

