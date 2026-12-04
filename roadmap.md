# SwiftDrop functional audit and repair

## Current audit
- [x] Trace package, payment, access, and live-update paths.
- [x] Run initial access, signup, routing, and package tests: 28 passed.
- [ ] Repair verified payment, withdrawal, refund, role-query, and package handover defects.
- [ ] Restore assigned rider package/log access; secure support-ticket ownership and staff self-edits.
- [ ] Retest sender, agent, rider, and admin workflows; record any external configuration blockers.
- [ ] Confirm the server-authoritative delivery price source before enforcing package fees.
- [ ] Record unavailable live-payment and hardware tests without claiming certification.

Audit checkpoint: live database inspection and the completed deep scan confirmed payment, withdrawal, refund, role-disclosure, package-access, and handover gaps. Repairs and behavior tests are in progress. Existing access tests passed previously; real payments and hardware remain unverified.

## Previous security hardening

User decisions: protect private dashboards by verified sign-in and role; database-backed limiter; retain sanitized public tracking.

## Completed and checked
- [x] Fail-closed dashboard checks; sender/rider separation; server-owned user roles.
- [x] Unknown administrator levels grant no tabs.
- [x] Sender-only self-registration trigger; validated administrator role input.
- [x] Atomic request limiter; financial endpoint protection; authentication preflight cooldown handling.
- [x] Public tracking volatility, sanitized events, durable limits, secured-link attempt limits.
- [x] Assignment checks for collection/release and no-PIN payment grant revocation (earlier migrations verified).
- [x] Financial immutability preserves trusted backend writer identity; PIN setup is initialize-only.
- [x] Required callback token automatically registered by both STK initiators; unsigned requests rejected.
- [x] Recipient-scoped notification media access.
- [x] Private-page noindex/robots and referrer metadata.
- [x] Audit triggers for authenticated rate-limit blocks and role changes; anonymous blocks retained privately.
- [x] Twenty regression tests, six database checks, signed-in sender and public-tracking browser checks, real 429 verification.
- [x] Basic database scan rechecked with no findings.

## Explicitly not certified
- [ ] Full hosted authentication/OTP rate-limit policy and bypass resistance: hosted controls are not exposed by available configuration tools; preflight is supplementary.
- [ ] Hosting-level CSP frame protection/HSTS/nosniff: hosting does not support project header configuration files.
- [ ] Real STK-to-callback and wallet balance test: requires an approved test payment and dedicated role accounts; no real money moved.
- [ ] Existing privileged-account provenance: requires owner review before removing access.
- [ ] Server-derived prices for every doorstep tariff: existing packages do not persist the selected destination zone; needs a separate compatible pricing change, not certified here.
- [ ] Independent deep code scan: asynchronous scan reports separately and may identify additional work.
