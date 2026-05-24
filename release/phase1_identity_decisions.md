# Phase 1 App Identity Decision Record

Status: Active
Last Updated: 2026-03-17

## Objective

Finalize app identity fields required before store setup and signing.

## Current Values (Detected)

Android namespace/applicationId: com.djmc.oscars
iOS bundle identifier: com.djmc.oscars
iOS project marketing version: 1.3.0
Android app label: Oscars
iOS CFBundleDisplayName: Oscars
pubspec name: oscars
pubspec version: 1.3.0+3

## Required Production Decisions

1. Android package name (reverse DNS)
- Final: com.djmc.oscars
- Status: Implemented in android/app/build.gradle.kts

2. iOS bundle identifier
- Final: com.djmc.oscars
- Status: Implemented in ios/Runner.xcodeproj/project.pbxproj (all 3 Runner configs)

3. App display names
- Android label: Oscars (android:label in AndroidManifest.xml)
- iOS CFBundleDisplayName: Oscars (INFOPLIST_KEY_CFBundleDisplayName)
- Further branding (e.g. "Oscar Winners") to be confirmed by Product before store listing submission.

4. Publisher/legal identity
- Legal publisher name: DJMC (dmase2 GitHub org)
- Country/region of publisher: United States

5. Support and compliance URLs
- Support URL: TBD — must be reachable before store submission
- Privacy policy URL: TBD — required by both stores
- Terms of service URL: TBD — required before submission

6. Contact channels
- Store support email: TBD
- Security contact email: TBD

## Decision Validation Checklist

1. Package/bundle names are available in both stores.
2. Naming complies with trademark policy.
3. Privacy and terms URLs are publicly reachable.
4. Support email is monitored and routed.
5. Display name is consistent across platforms and marketing assets.

## Implementation Targets

Once finalized, apply values to:
- android/app/build.gradle.kts ✅ Done
- ios/Runner.xcodeproj/project.pbxproj ✅ Done  
- ios/Runner/Info.plist — verify CFBundleDisplayName at build time
- android/app/src/main/AndroidManifest.xml ✅ Done (label = Oscars)
- Store listings and metadata docs — pending Phase 2
