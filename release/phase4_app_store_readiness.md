# Phase 4 App Store Readiness Plan

Status: Not started
Last Updated: 2026-10-26
Owner: dmase2 (Doug Masiel)
Parent plan: [release_plan.md](../release_plan.md), Phase 4 (Apple App Store Track)

## Objective

Get the iOS build accepted by App Store Connect and approved by App Review. Every item below comes from the 2026-10-26 readiness audit. Work the sections in order: Section 1 holds decisions that later items depend on.

## Audit Baseline (2026-10-26)

Audited with `flutter build ios --release --no-codesign` on branch `release/v1.3.0` (Xcode 27.0, Flutter 3.47.8).

Already in place:

- Bundle ID `com.djmc.oscars`, team `769WDR6NZ9`, automatic signing.
- Apple Distribution certificates installed in the login keychain.
- Release build succeeds; the built app reports version 1.3.1 (4).
- Compiled icon name resolves to `AppIcon` (the `app_icon` value in the source Info.plist is overwritten at build time, so no change needed).
- Flutter, shared_preferences, url_launcher, sqflite and package_info_plus ship their own privacy manifests.
- No sign-in (so no account-deletion requirement), no ads, no analytics SDKs.

Not covered by the audit: `flutter test`, the Python test gate, and a run on a physical device. These are in Section 7.

## 1. Decisions (blocking later items)

- [ ] **1.1 New app name.** "Oscar", "Oscars", "Academy Awards" and the statuette design are trademarks of the Academy (AMPAS). App Review guideline 5.2.1 bars using them without permission. Pick a name that uses none of them (30 characters max, must be unused on the App Store) and record it in [phase1_identity_decisions.md](phase1_identity_decisions.md) §3.
- [ ] **1.2 New icon art** with no "OSCAR" text and no statuette shape. Deliver a 1024×1024 PNG with no transparency.
- [ ] **1.3 Keep or drop iPad.** The app currently targets iPhone and iPad (`TARGETED_DEVICE_FAMILY = "1,2"`). Keeping iPad means 13" iPad screenshots and iPad QA. Apple doesn't allow removing iPad support after release, so decide before the first submission.
- [ ] **1.4 Data-source risk.** Decide how to handle each source and record the decision here:
  - Box Office Mojo: its terms forbid scraping. The bundled `all_boxoffice.csv` was scraped, and the app can scrape on-device (removed from release builds by 3.3).
  - OMDb: the key is hardcoded in source and shared by every user. The free tier is non-commercial and capped at 1,000 requests/day.
  - Options per source: accept the risk, move to a paid tier, or drop the feature.
- [ ] **1.5 Hosted URLs and contact** (carried over from the Phase 1 sign-off):
  - Privacy policy URL (required by App Store Connect).
  - Support URL (required by App Store Connect).
  - Monitored support email.
  - A terms-of-service URL is optional for Apple; the standard Apple EULA applies when none is given.

## 2. Upload Blockers (App Store Connect rejects the build)

- [ ] **2.1 Remove transparency from the App Store icon.** The current `AppIcon~ios-marketing.png` has an alpha channel. The `flutter_launcher_icons` config also points at `assets/icons/app_icon.png`, which doesn't exist. Depends on 1.2.
  - Fix: in [pubspec.yaml](../pubspec.yaml) under `flutter_launcher_icons:`, set `image_path` to the new icon and add `remove_alpha_ios: true`, then run `dart run flutter_launcher_icons`.
  - Verify: `sips -g hasAlpha ios/Runner/Assets.xcassets/AppIcon.appiconset/AppIcon~ios-marketing.png` prints `hasAlpha: no`.
- [ ] **2.2 Add an app privacy manifest.** `ObjectBox.framework` calls `stat`, `fstat` and `statvfs`. These are Apple "required reason" APIs (file timestamp and disk space), and the framework ships no `PrivacyInfo.xcprivacy` to declare them. An upload with an undeclared required-reason API fails with ITMS-91053.
  - Fix: create `ios/Runner/PrivacyInfo.xcprivacy` with the content below and add it to the Runner target (Xcode → Add Files to "Runner" → Runner target checked).
  - Verify: rebuild, then confirm `build/ios/iphoneos/Runner.app/PrivacyInfo.xcprivacy` exists.

  ```xml
  <?xml version="1.0" encoding="UTF-8"?>
  <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
  <plist version="1.0">
  <dict>
  	<key>NSPrivacyTracking</key>
  	<false/>
  	<key>NSPrivacyTrackingDomains</key>
  	<array/>
  	<key>NSPrivacyCollectedDataTypes</key>
  	<array/>
  	<key>NSPrivacyAccessedAPITypes</key>
  	<array>
  		<dict>
  			<key>NSPrivacyAccessedAPIType</key>
  			<string>NSPrivacyAccessedAPICategoryFileTimestamp</string>
  			<key>NSPrivacyAccessedAPITypeReasons</key>
  			<array><string>C617.1</string></array>
  		</dict>
  		<dict>
  			<key>NSPrivacyAccessedAPIType</key>
  			<string>NSPrivacyAccessedAPICategoryDiskSpace</string>
  			<key>NSPrivacyAccessedAPITypeReasons</key>
  			<array><string>E174.1</string></array>
  		</dict>
  		<dict>
  			<key>NSPrivacyAccessedAPIType</key>
  			<string>NSPrivacyAccessedAPICategoryUserDefaults</string>
  			<key>NSPrivacyAccessedAPITypeReasons</key>
  			<array><string>CA92.1</string></array>
  		</dict>
  	</array>
  </dict>
  </plist>
  ```

  Reason codes: `C617.1` reads metadata of files inside the app container (the ObjectBox database); `E174.1` checks free space before writing files; `CA92.1` reads and writes the app's own UserDefaults (shared_preferences).

## 3. Likely App Review Rejections

- [ ] **3.1 Apply the new name.** Depends on 1.1. Update:
  - [ios/Runner/Info.plist](../ios/Runner/Info.plist): `CFBundleDisplayName`, and `CFBundleName` (currently `oscars`).
  - [project.pbxproj](../ios/Runner.xcodeproj/project.pbxproj): `INFOPLIST_KEY_CFBundleDisplayName` in all three Runner configs.
  - Android `android:label` in `AndroidManifest.xml`, so both platforms match (Phase 1 rule).
  - `description` in [pubspec.yaml](../pubspec.yaml).
  - In-app titles that use the trademark as the app's own name, such as "Oscars Home" in [oscars_app_drawer_widget.dart:21](../lib/widgets/oscars_app_drawer_widget.dart#L21). Factual references to the Academy Awards in the data can stay.
- [ ] **3.2 Replace the statuette image.** [honorary_oscar.png](../assets/images/honorary_oscar.png) is a picture of the statuette, shown for honorary and special awards in [poster_image_widget.dart:111](../lib/widgets/poster_image_widget.dart#L111). Replace it with a neutral placeholder and update the `assets:` list in pubspec.yaml.
- [ ] **3.3 Hide developer controls in Settings.** [settings_screen.dart:806-869](../lib/screens/settings_screen.dart#L806-L869) shows these to end users. Reviewers reject debug tools and exit buttons; on iOS this exit button only shows a snackbar.
  - Clear ObjectBox Database
  - Reload Database from CSV
  - Update BoxOffice Mojo Data
  - Show BoxOffice Mojo Audit Log
  - Print ObjectBox Database
  - Print BoxOffice Entries
  - Exit Application

  - Fix: wrap these in `if (kDebugMode) ...[ ]`, or remove them. This also removes on-device Box Office Mojo scraping from release builds, because this Settings button is its only trigger.
  - Verify: Settings in a release build shows only user-facing options.
- [ ] **3.4 Remove the blanket ATS exception.** [Info.plist](../ios/Runner/Info.plist) sets `NSAllowsArbitraryLoads = true`. The only plain-HTTP traffic is OMDb, at [omdb_service.dart:24](../lib/services/omdb_service.dart#L24) and [omdb_service_extra.dart:109](../lib/services/omdb_service_extra.dart#L109).
  - Fix: change both to `https://www.omdbapi.com/`, then delete the `NSAppTransportSecurity` block.
  - Verify on a device with a release build: posters and OMDb details still load. IMDb and Wikipedia links open in Safari, so ATS doesn't affect them.

## 4. Third-Party Terms

- [ ] **4.1 TMDB attribution.** TMDB's API terms require the TMDB logo and the notice "This product uses the TMDB API but is not endorsed or certified by TMDB." The app shows neither. Add both to the About section of Settings.
- [ ] **4.2 OMDb.** Apply decision 1.4. If keeping OMDb, move to a tier that allows commercial use and expected traffic.
- [ ] **4.3 Box Office Mojo.** Apply decision 1.4. After 3.3, only the bundled CSV remains.

## 5. Build Configuration

- [ ] **5.1 Export compliance key.** Add `ITSAppUsesNonExemptEncryption` = `false` to Info.plist. The app only uses HTTPS, and this stops App Store Connect asking the encryption question on every build.
- [ ] **5.2 Version bump.** The rename is a production-visible change, so bump the semantic version per [phase1_versioning_policy.md](phase1_versioning_policy.md) §3 (for example `1.4.0`). The build number must be above `4`. Add a matching [CHANGELOG.md](../CHANGELOG.md) entry.

## 6. App Store Connect Setup

- [ ] **6.1 Create the app record:** iOS platform, name (1.1), primary language, bundle ID `com.djmc.oscars`, SKU.
- [ ] **6.2 Enter the privacy policy URL and support URL** (1.5).
- [ ] **6.3 Answer App Privacy.** Likely "Data Not Collected": there are no accounts, analytics or ads, and requests to TMDB and OMDb carry movie titles, not user data. Confirm after 1.4 before submitting.
- [ ] **6.4 Complete the age rating questionnaire.**
- [ ] **6.5 Set category, copyright, pricing and availability.** Category: Entertainment (or Reference). Copyright: "2026 DJMC".
- [ ] **6.6 Write the listing copy:** description, subtitle, keywords, promotional text. Keep "Oscar" and "Academy Awards" out of the name, subtitle and keywords (guidelines 2.3.7 and 5.2.1). Factual mentions in the description are lower risk.
- [ ] **6.7 Capture screenshots.**
  - iPhone 6.9" at 1320×2868.
  - iPad 13" at 2064×2752, only if 1.3 keeps iPad.
- [ ] **6.8 Write App Review notes:** no sign-in is required, data ships bundled and works offline, and posters and details come from TMDB and OMDb.

## 7. Test, Upload, Submit

- [ ] **7.1 Run the test gate** from [release_plan.md](../release_plan.md) step 12a: `flutter test` and `python3 -m unittest -v test_update_data.py`. Both must pass.
- [ ] **7.2 Run `flutter analyze`** and confirm no new findings from this phase's changes.
- [ ] **7.3 Build and upload.** Run `flutter build ipa --release`, then upload `build/ios/archive/Runner.xcarchive` from Xcode Organizer (or the `.ipa` in `build/ios/ipa/` with Transporter). Confirm the build finishes processing with no ITMS warning email.
- [ ] **7.4 TestFlight internal smoke test** on iPhone (and iPad if kept):
  - Fresh install
  - Offline start
  - Search
  - Nominee detail
  - Box office list
  - Statistics
  - Posters
  - Links out to IMDb and Wikipedia
- [ ] **7.5 External TestFlight group** (optional; requires beta app review).
- [ ] **7.6 Submit for review** with phased release enabled.
- [ ] **7.7 Monitor the first 72 hours after release** per release_plan.md Phase 4 step 48 and the rollback thresholds in [phase1_governance.md](phase1_governance.md) §4.

## Exit Criteria

Ready to submit when all of these hold:

- Sections 1–6 are fully checked.
- The App Store Connect build processed with no ITMS warnings.
- The TestFlight build passed the 7.4 smoke test.
