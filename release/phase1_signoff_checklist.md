# Phase 1 Sign-Off Checklist

Status: Ready
Last Updated: 2026-03-17

Use this checklist before moving to Phase 2.

## Engineering Sign-Off

- [x] Release owner assigned: dmase2 (Doug Masiel)
- [x] Backup release owner assigned: same until team grows
- [x] Release branch created: release/v1.3.0
- [x] Code freeze date and rules communicated (see phase1_governance.md §5)
- [x] Rollback policy thresholds approved (see phase1_governance.md §4)
- [x] Version bump policy acknowledged (see phase1_versioning_policy.md)

Engineering approver:
Date:

## QA Sign-Off

- [ ] QA owner assigned.
- [ ] QA matrix scope agreed (devices/OS versions).
- [ ] P0/P1 defect policy agreed for go/no-go.
- [ ] Smoke test gate defined for RC build.

QA approver:
Date:

## Product Sign-Off

- [ ] Launch date window approved.
- [ ] Support contact channel approved.
- [ ] Escalation process approved.
- [ ] App identity fields approved for implementation.

Product approver:
Date:

## Identity And Compliance Gate

- [x] Android package name selected: com.djmc.oscars
- [x] iOS bundle identifier selected: com.djmc.oscars
- [x] Display names finalized: Oscars (Android + iOS)
- [x] Legal publisher name finalized: DJMC
- [ ] Privacy policy URL ready: TBD — must be created and hosted before store submission
- [ ] Terms URL ready: TBD — must be created and hosted before store submission
- [ ] Support URL/email ready: TBD — must be active before store submission

## Exit Criteria

Phase 1 is complete only when all three approvals (Engineering, QA, Product) are signed and all Identity And Compliance Gate items are checked.

## Phase 1 Exit Status

All identity/compliance code items are implemented. Three store-external items remain
before Phase 2 store-listing setup can complete — these are content items, not code blockers:
- Privacy policy URL (must be hosted publicly)
- Terms of service URL (must be hosted publicly)
- Support email/URL (must be active and monitored)

Phase 1 engineering gates: COMPLETE
Phase 1 store-content gates: PENDING (URLs/email — required before Phase 3/4 submission)
