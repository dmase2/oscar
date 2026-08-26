# Oscar/Box Office Data Update: Review & Automation Recommendations

**Date:** 2026-07-08

## Current process

Two CSVs ship as Flutter assets and get loaded into an on-device ObjectBox database:

- [`assets/data/oscar_nominee.csv`](../assets/data/oscar_nominee.csv) — nominations/winners, keyed by `Ceremony/Category/Name/Winner`
- [`assets/data/all_boxoffice.csv`](../assets/data/all_boxoffice.csv) — box office by film/year

The update path is entirely manual and local to a developer's machine:

1. **Box office**: run `boxoffice_scraper_v2.py` against Box Office Mojo → produces `boxoffice_YYYY.csv` → [`update_data.py`](../update_data.py) merges all yearly files into `all_boxoffice.csv`.
2. **Winners**: a developer watches the ceremony (or reads coverage) and **hand-types results into a Python dict** in the script itself — `update_data.py:146-171` (`WINNERS_98`) and a hardcoded special-awards list — then runs `--apply-winners`, which fuzzy-matches those names against existing nominee rows by substring match.
3. `data_info.json` gets stamped, the app is rebuilt/released, and each user has to tap **Settings → "Reload Database from CSV"** (or wait for first-run) to actually see new data.

No CI, no scheduler, no server — updates require a new app build **and** a manual per-device reload tap. There's no code that pulls nominations/winners from any external source at all; that part is 100% manual data entry.

## Pain points, ranked

1. **Winners require a human to retype results into source code every ceremony** — highest effort, highest error risk (typos, missed categories — mitigated only by `validate_missing_awards`'s post-hoc warning).
2. **Data updates are coupled to app releases.** Even a perfect automated scrape still needs a store release plus a user tapping reload — the slowest link in the chain.
3. **Box office scraping already depends on Box Office Mojo**, which has no public API — this is scraping today, whether or not it's automated further.

## Gathering the data: API vs. scraping, by dataset

| Need | API available? | Scraping option | Recommendation |
|---|---|---|---|
| Nominations/winners | **Wikidata** — real SPARQL/REST API, structured (`P1411` nominated for, `P166` award received), community-maintained, typically updated within minutes of a ceremony | Academy's own `awardsdatabase.oscars.org` (official, authoritative, no API) or Wikipedia's "Nth Academy Awards" article | Use **Wikidata as primary automated source** (it's an API, not scraping, and free); optionally cross-check against the Academy DB scrape same night for authority |
| Box office | **TMDb API** (already integrated, has a revenue field) | Box Office Mojo (already scraped; owned by IMDb/Amazon, no API, ToS discourages scraping) | Prefer **TMDb API** where it has coverage; keep BOM scraping only as a fallback for older/incomplete titles, since it's already a ToS gray area today — automating/scheduling it increases exposure, not just convenience |
| Bulk historical backfill | Kaggle's "Academy Awards / Oscars" community dataset (matches this CSV's schema closely) — download via Kaggle API | — | Only relevant for one-time backfills, not ongoing updates |

Bottom line: **no official Oscars API exists** — the Academy's database is browse-only. Wikidata is the closest thing to a real, stable, ToS-safe API for winners, and it's usually accurate within minutes of the broadcast because editors update it live.

## Recommended automation (phased)

1. **Decouple data from app releases (biggest win, independent of source).** Have the app fetch `data_info.json` and the CSVs from a hosted URL (GitHub raw/Pages, or a small static host) on launch, compare version/timestamp, and silently refresh the local DB if newer — eliminating both "wait for app store approval" and the manual Settings reload tap.

2. **Automate box office (low risk, mechanical).** A scheduled GitHub Action runs the existing scraper(s)/TMDb pulls, regenerates `all_boxoffice.csv`, and opens a PR — no wording judgment involved, safe to fully automate merge-on-green.

3. **Semi-automate winners (keep a human in the loop).** Replace the hand-typed `WINNERS_98` dict with a script that queries Wikidata for the ceremony, generates the same dict/PR diff automatically, and flags categories where it can't find a confident match (extending the existing `validate_missing_awards` check) — a developer reviews and merges rather than typing results from scratch. Given how much accuracy matters for an Oscars app, auto-publishing winner data straight from a scrape is not recommended.
