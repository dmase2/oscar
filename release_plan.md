## Plan: Play And App Store Release Plan

## Phase 1 Execution Status

Status: COMPLETE (engineering gates passed; store-content URLs pending before Phase 3/4)
Completed: 2026-03-17
Release branch: release/v1.3.0

Phase 1 artifacts:

- release/phase1_governance.md — Status: Complete
- release/phase1_identity_decisions.md — Status: Active (confirmed values)
- release/phase1_versioning_policy.md — Status: Active
- release/phase1_signoff_checklist.md — Status: Engineering complete; store URLs pending

Phase 1 deliverables completed:



- Bundle IDs migrated: com.djmc.oscars (Android + iOS)
- iOS MARKETING_VERSION: Beta → 1.3.0 (all 3 Runner build configs)
- Android label: oscars → Oscars
- pubspec description updated from placeholder
- Release branch created: release/v1.3.0
- Versioning policy documented and acknowledged
- Rollback thresholds defined and approved
- Code freeze policy documented
- Test gate defined and passing (15 Flutter + 4 Python)



Remaining before Phase 3/4 (not code blockers):

- Privacy policy URL (must be hosted publicly)
- Terms of service URL (must be hosted publicly)
- Support email/URL (must be active)

Release this Flutter app in two tracks: Google Play first, then Apple App Store. The approach is to stabilize metadata/signing/versioning once, then run platform-specific release pipelines with preflight checks, staged rollout, and post-release verification. This plan is tailored to current repo state where Android and iOS/macOS still use placeholder bundle/package identifiers and incomplete release signing config.

**Steps**

1. Phase 1 - Release Baseline And Governance
2. Define release ownership, target launch date, support channel, and rollback policy. This is a blocker for all later steps.
3. Freeze release branch and set cut criteria: no schema changes after code freeze unless severity is high. Depends on step 2.
4. Confirm app identity decisions: production package name, bundle identifier, app display names, legal publisher name, support email, privacy URL, terms URL. Depends on step 2.
5. Set a versioning policy tied to pubspec version plus build number and release notes process. Parallel with step 4.
6. Produce a release checklist artifact and sign-off flow (engineering, QA, product). Depends on steps 4-5.

7. Phase 2 - Shared App Readiness (Cross-Platform)
8. Audit runtime network/data flows and map every endpoint/domain used by the app and data scripts. Depends on step 4.
9. Finalize store assets: icon, screenshots, feature graphic, short and long descriptions, category, age rating inputs, content declaration answers. Parallel with step 8.
10. Privacy and compliance package: privacy policy text, data safety mapping, ATT/privacy nutrition mapping where applicable, third-party SDK disclosure table. Depends on step 8.
11. Define analytics/crash monitoring release dashboard and success metrics for day 1, day 7. Parallel with step 10.
12. Execute full QA matrix (latest two Android API levels and iOS versions supported), including fresh install, upgrade, offline start, CSV reload, and critical navigation paths. Depends on steps 9-11.
12a. Run automated test gate — both suites must pass clean before any RC tag is cut:

    ```sh
    # Flutter unit tests (14 tests)
    flutter test

    # Python data-pipeline unit tests (4 tests)
    python3 -m unittest -v test_update_data.py
    ```

    Failures in either suite are a blocking issue; do not proceed to RC tag until resolved.
13. Create release candidate tag after QA pass and lock commit hash. Depends on steps 12 and 12a.

14. Phase 3 - Google Play Track (First Release Track)
15. Android package identity and Gradle alignment:
16. Update namespace and applicationId from placeholder in android/app/build.gradle.kts.
17. Verify minSdk/targetSdk policy against current Play requirements and update targetSdk if required.
18. Confirm versionCode/versionName mapping from pubspec and local.properties and define bump procedure per release.
19. Android signing and secure secret handling:
20. Generate production upload keystore, store outside repository, and document secure backup procedure.
21. Add release signingConfig using env/properties-driven secrets (no plaintext in repo), and remove debug signing usage for release builds.
22. Validate signed release artifact generation with flutter build appbundle --release.
23. Play Console app setup:
24. Create app entry, package name match, app access questionnaire, ads/data safety/content rating declarations.
25. Upload AAB to internal testing, resolve pre-launch report issues, and fix crashes/ANRs.
26. Promote to closed testing with tester cohort and release notes; collect stability and UX feedback.
27. Production rollout strategy:
28. Stage rollout (for example 5% then 25% then 100%) with stop criteria on crash-free rate and key funnel regression.
29. Monitor Android vitals, crash reports, ANR rate, install conversion, and ratings for 72 hours.
30. Decide full rollout or hotfix rollback based on thresholds. Depends on step 29.

31. Phase 4 - Apple App Store Track (Second Release Track)
32. iOS identity and signing baseline:
33. Replace placeholder PRODUCT_BUNDLE_IDENTIFIER values in ios/Runner.xcodeproj/project.pbxproj.
34. Normalize MARKETING_VERSION and build number to match pubspec release target.
35. Verify DEVELOPMENT_TEAM and distribution cert/profile strategy for local and CI machines.
36. iOS compliance hardening:
37. Review ATS in ios/Runner/Info.plist and replace broad NSAllowsArbitraryLoads usage with scoped exception domains if needed.
38. Add required privacy usage strings only for capabilities actually used.
39. Verify export compliance/encryption answers and data collection disclosures.
40. Build and distribute via TestFlight:
41. Generate release IPA, upload to App Store Connect, and configure internal then external TestFlight groups.
42. Run TestFlight acceptance matrix on supported iPhone/iPad devices and OS versions.
43. Resolve beta feedback and re-submit build as needed.
44. App Store submission:
45. Prepare App Store listing metadata/screenshots/localization and age rating.
46. Submit for review with phased release enabled where appropriate.
47. Monitor review responses and expedite only if policy-compliant justification exists.
48. Post-approval release monitoring for crashes, ratings, and support tickets during first 72 hours.

49. Phase 5 - Post-Release Operations
50. Publish release notes in repository changelog and user-facing store notes.
51. Tag final release commit and archive signed artifacts/checksums/build logs.
52. Conduct a retrospective on defects, rejection risk, and checklist improvements.
53. Feed improvements into next release runbook and CI automation backlog.

**Relevant files**

- android/app/build.gradle.kts - Android namespace/applicationId, signingConfig, release build type, targetSdk.
- android/local.properties - flutter.versionCode and flutter.versionName currently mirrored for Android build metadata.
- pubspec.yaml - canonical version and build number source.
- ios/Runner.xcodeproj/project.pbxproj - iOS bundle identifier, team, release build settings, marketing version.
- ios/Runner/Info.plist - ATS/network policy and any required iOS privacy keys.
- CHANGELOG.md - release notes/version history to align with store submissions.
- update_procedure.md - operational docs location to add store release runbook links.

**Verification**

1. Automated test gate (Phase 2 gate, must pass before RC):

    ```sh
    flutter test
    python3 -m unittest -v test_update_data.py
    ```

    Expected: `flutter test` → 14 passed, 0 failed. `test_update_data.py` → 4 passed, 0 failed.

2. Platform build validation:
3. Android: clean build of signed AAB and install test via internal app sharing.
4. iOS: archive and upload to TestFlight, then install and smoke test from TestFlight.
5. Functional smoke tests on release artifacts:
6. Startup data load, movie search, nominee detail view, box office links, CSV reload flow.
7. Compliance verification:
8. Play Console pre-launch report clean (no blocker crash/security findings).
9. App Store Connect validation passes (no missing privacy strings/capabilities mismatch).
10. Rollout observability:
11. Crash-free sessions above agreed threshold, no severe ANR spike, no P0 support tickets in first 72 hours.

**Decisions**

- Included scope: end-to-end store release planning for Android first then iOS, including governance, signing, compliance, rollout, and monitoring.
- Excluded scope: implementing CI/CD pipelines and writing signing scripts in this planning pass.
- Sequencing decision: Play Store first to validate release mechanics and telemetry before Apple submission.
- Assumption: current app targets mobile store release; macOS notarization/distribution is out of this plan.

**Further Considerations**

1. CI automation path recommendation:
Option A: manual release checklist now, automate after first successful dual-store release.
Option B: implement minimal CI signing/upload automation before first store submission.
2. Rollout risk posture recommendation:
Option A: conservative staged rollout with strict kill-switch metrics.
Option B: faster rollout if tester cohort is large and crash telemetry is stable.
3. Localization recommendation:
Option A: ship single-language listing first for speed.
Option B: include top 2-3 locales at launch to improve discoverability.
