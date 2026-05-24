# Phase 1 Governance Baseline

Status: Complete
Owner: dmase2 (Doug Masiel)
Last Updated: 2026-03-17

## 1. Release Ownership

Primary release owner: Doug Masiel (dmase2)
Backup release owner: TBD (single-person team at this stage)
Engineering approver: Doug Masiel
QA approver: Doug Masiel
Product approver: Doug Masiel

## 2. Target Launch Window

Google Play production target date: TBD
Apple App Store production target date: TBD
Code freeze date: TBD
Release candidate tag date: TBD

## 3. Support Channel

Support email: TBD
Support URL: TBD
Escalation channel (Slack/Teams): TBD
Incident severity owner (SEV1/SEV2): TBD

## 4. Rollback Policy

Google Play rollback trigger thresholds:
- Crash-free sessions < 99.5% within first 24 hours
- ANR rate above Play bad behavior threshold
- Confirmed purchase/account/data corruption issue (if applicable)
- P0 bug impacting launch path for >= 5% of active sessions

Apple App Store rollback trigger thresholds:
- Crash-free sessions < 99.5% within first 24 hours
- P0 bug affecting startup/core flow
- Store rejection requiring binary correction

Rollback actions:
1. Halt staged rollout immediately (Play) or remove from sale (Apple) if severe.
2. Revert to previous known-good release candidate.
3. Publish user-visible incident note if impact is broad.
4. Open hotfix branch from last release tag and fast-track review.

## 5. Release Branch And Freeze Policy

Branch names:
- Main development branch: master
- Release branch pattern: release/v<major>.<minor>.<patch>
- Hotfix branch pattern: hotfix/v<major>.<minor>.<patch+1>

Code freeze rules:
1. No schema/data model changes after freeze unless severity is High/Critical.
2. No dependency upgrades after freeze unless needed for blocker fix.
3. Only release-approved commits can be merged to release branch.
4. Every post-freeze commit requires explicit reason in PR description.

Cut criteria (Go/No-Go):
1. All P0/P1 defects resolved or explicitly waived by product and engineering.
2. Release checklist sign-offs complete.
3. Store metadata and compliance declarations complete.
4. Signed artifacts generated and install-tested on target devices.

## 6. Current Baseline Snapshot (from repo)

Current app version: 1.3.0+3 (pubspec.yaml)
Current Android package/namespace: com.djmc.oscars
Current iOS bundle identifier: com.djmc.oscars
Current iOS release marketing version: 1.3.0
Current Android app label: Oscars
Current iOS display name: Oscars
pubspec description: Oscar Winners — browse Academy Award nominees and winners by year, category, and box office performance.

## 7. Phase 1 Exit Criteria

Phase 1 is complete when:
1. Ownership fields are filled with named individuals.
2. Launch dates and freeze date are locked.
3. Support channel and escalation path are active.
4. Rollback thresholds are approved by product and engineering.
5. Branch/freeze policy is adopted and referenced in PR template or release notes.
