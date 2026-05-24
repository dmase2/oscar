# Phase 1 Versioning And Release Notes Policy

Status: Active
Last Updated: 2026-03-17

## 1. Canonical Version Source

Canonical source of truth is pubspec.yaml:
- version: <major>.<minor>.<patch>+<build>

Current detected version: 1.3.0+3

## 2. Version Semantics

Use semantic versioning for app behavior changes:
- Major: breaking or significant redesign/behavior shift
- Minor: backward-compatible feature additions
- Patch: bug fixes and small improvements
- Build number: monotonically increasing integer for store uploads

## 3. Bump Rules

1. Every store submission must increase build number.
2. Every production-visible behavior change must bump semantic version.
3. Hotfixes should typically bump patch and build.
4. Never reuse a previously submitted build number.

## 4. Release Cut Process

1. Update pubspec.yaml version before creating release branch.
2. Add matching entry to CHANGELOG.md.
3. Tag release branch as v<major>.<minor>.<patch> after sign-off.
4. For rebuilds with no code change, increment build number only.

## 5. Release Notes Requirements

Each release notes entry must include:
1. Summary of user-visible changes.
2. Risk level (Low/Medium/High).
3. Migration or data refresh notes (if any).
4. Rollback notes for known high-risk areas.

## 6. Store Notes Strategy

Google Play and Apple App Store notes should be:
- Short, user-focused, and consistent with CHANGELOG.md.
- Free of internal ticket IDs unless intentionally public.

## 7. Verification

Before upload:
1. Confirm pubspec.yaml version matches intended store submission.
2. Confirm build number is greater than previous store build.
3. Confirm changelog entry exists for the same semantic version.
