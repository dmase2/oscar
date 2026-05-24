#!/usr/bin/env python3
"""
update_data.py — Master data update script for the Oscar Winners app.

This script updates the app's data assets:
  1. Optionally scrapes box office data for a new year (--scrape-year)
  2. Merges all boxoffice_YYYY.csv files into assets/data/all_boxoffice.csv
  3. Optionally replaces oscar_nominee.csv with a new source file (--oscar-csv)
  4. Stamps assets/data/data_info.json with the current date and ceremony number

Usage examples:
  # Just merge existing yearly CSVs and stamp the date:
  python update_data.py

  # Scrape 2025 box office data, then merge:
  python update_data.py --scrape-year 2025

  # Provide updated Oscar nominees CSV and merge box office:
  python update_data.py --oscar-csv /path/to/updated_oscar_nominee.csv

  # Full update: scrape 2025 + new nominees + set ceremony number:
  python update_data.py --scrape-year 2025 --oscar-csv /path/to/nominees.csv --ceremony 98
"""

import argparse
import csv
import glob
import json
import os
import re
import shutil
import sys
import time
from datetime import date, datetime, timezone
from typing import Optional

# ── Paths ────────────────────────────────────────────────────────────────────

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
ASSETS_DATA_DIR = os.path.join(SCRIPT_DIR, "assets", "data")
ALL_BOXOFFICE_CSV = os.path.join(ASSETS_DATA_DIR, "all_boxoffice.csv")
OSCAR_NOMINEE_CSV = os.path.join(ASSETS_DATA_DIR, "oscar_nominee.csv")
DATA_INFO_JSON = os.path.join(ASSETS_DATA_DIR, "data_info.json")

# ── Box Office Scraping ───────────────────────────────────────────────────────

def scrape_year(year: int) -> bool:
    """
    Scrape box office data for the given year using boxoffice_scraper_v2.py.
    Produces boxoffice_YYYY.csv in the script directory.
    Returns True on success.
    """
    scraper = os.path.join(SCRIPT_DIR, "boxoffice_scraper_v2.py")
    if not os.path.exists(scraper):
        print(f"❌ Scraper not found: {scraper}")
        return False

    output_csv = os.path.join(SCRIPT_DIR, f"boxoffice_{year}.csv")
    print(f"🌐 Scraping box office data for {year}...")
    ret = os.system(f'python3 "{scraper}" --year {year}')
    if ret != 0:
        # Some scrapers write to a default filename — check for it
        alt = os.path.join(SCRIPT_DIR, f"boxoffice_{year}.csv")
        if not os.path.exists(alt):
            print(f"❌ Scrape failed or produced no output for {year}")
            return False
    print(f"✅ Scraped {year} → {output_csv}")
    return True


# ── Merge Yearly CSVs ─────────────────────────────────────────────────────────

def get_year_from_filename(filename: str) -> int:
    match = re.search(r"boxoffice_(\d{4})\.csv", filename)
    return int(match.group(1)) if match else 0


def merge_boxoffice_files() -> int:
    """
    Merge all boxoffice_YYYY.csv files found in the script directory into
    assets/data/all_boxoffice.csv.  Returns the total number of rows written.
    """
    pattern = os.path.join(SCRIPT_DIR, "boxoffice_*.csv")
    csv_files = sorted(glob.glob(pattern), key=get_year_from_filename)

    if not csv_files:
        print("❌ No boxoffice_YYYY.csv files found. Nothing to merge.")
        return 0

    print(f"📂 Found {len(csv_files)} yearly CSV files to merge")

    all_rows: list = []
    for csv_file in csv_files:
        year = get_year_from_filename(csv_file)
        try:
            with open(csv_file, "r", encoding="utf-8") as f:
                reader = csv.DictReader(f)
                if reader.fieldnames is None:
                    print(f"  ⚠️ No headers in {csv_file}, skipping")
                    continue

                expected = {"Title", "Domestic", "International", "Worldwide", "ImdbID", "URL"}
                missing = expected - set(reader.fieldnames)
                if missing:
                    print(f"  ⚠️ Missing columns in {csv_file}: {missing}, skipping")
                    continue

                added = 0
                for row in reader:
                    if row["Title"].strip():
                        row["Year"] = year
                        all_rows.append(row)
                        added += 1
                print(f"  ✅ {csv_file} → {added} rows")
        except Exception as exc:
            print(f"  ❌ Error reading {csv_file}: {exc}")

    if not all_rows:
        print("❌ No rows collected — aborting merge.")
        return 0

    os.makedirs(ASSETS_DATA_DIR, exist_ok=True)

    fieldnames = ["Year", "Title", "Domestic", "International", "Worldwide", "ImdbID", "URL"]

    def sort_key(row: dict):
        raw = row.get("Worldwide", "$0").replace("$", "").replace(",", "")
        return (row["Year"], -(int(raw) if raw.isdigit() else 0))

    all_rows.sort(key=sort_key)

    with open(ALL_BOXOFFICE_CSV, "w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=fieldnames, extrasaction="ignore")
        writer.writeheader()
        writer.writerows(all_rows)

    years = sorted({r["Year"] for r in all_rows})
    print(f"\n✅ Merged {len(all_rows)} rows → {ALL_BOXOFFICE_CSV}")
    print(f"   Years: {min(years)} – {max(years)}")
    return len(all_rows)


# ── Oscar Nominees CSV ────────────────────────────────────────────────────────

# Actual winners of the 98th Academy Awards.
WINNERS_98 = {
    "ACTOR IN A LEADING ROLE": ["Michael B. Jordan"],
    "ACTOR IN A SUPPORTING ROLE": ["Sean Penn"],
    "ACTRESS IN A LEADING ROLE": ["Jessie Buckley"],
    "ACTRESS IN A SUPPORTING ROLE": ["Amy Madigan"],
    "ANIMATED FEATURE FILM": ["KPop Demon Hunters"],
    "ART DIRECTION": ["Frankenstein"],
    "BEST PICTURE": ["One Battle after Another"],
    "CASTING": ["One Battle after Another"],
    "CINEMATOGRAPHY": ["Sinners"],
    "COSTUME DESIGN": ["Frankenstein"],
    "DIRECTING": ["Paul Thomas Anderson"],
    "DOCUMENTARY (Feature)": ["Mr. Nobody against Putin"],
    "DOCUMENTARY (Short Subject)": ["All the Empty Rooms"],
    "FILM EDITING": ["One Battle after Another"],
    "INTERNATIONAL FEATURE FILM": ["Sentimental Value"],
    "MAKEUP AND HAIRSTYLING": ["Frankenstein"],
    "MUSIC (Original Score)": ["Sinners"],
    "MUSIC (Original Song)": ["KPop Demon Hunters"],
    "SHORT FILM (Animated)": ["The Girl Who Cried Pearls"],
    "SHORT FILM (Live Action)": ["The Singers", "Two People Exchanging Saliva"],
    "SOUND MIXING": ["F1"],
    "VISUAL EFFECTS": ["Avatar: Fire and Ash"],
    "WRITING (Adapted Screenplay)": ["One Battle after Another"],
    "WRITING (Original Screenplay)": ["Sinners"]
}

SPECIAL_AWARDS_98 = [
    {
        "Ceremony": "98",
        "Year": "2025",
        "Class": "Special",
        "CanonicalCategory": "HONORARY AWARD",
        "Category": "HONORARY AWARD",
        "Film": "",
        "FilmId": "",
        "Name": "Debbie Allen",
        "Nominees": "Debbie Allen",
        "NomineeIds": "nm0000739",
        "Winner": "TRUE",
        "Detail": "",
        "Note": "",
        "Citation": "A trailblazing choreographer and actor, whose work has captivated generations and crossed genres."
    },
    {
        "Ceremony": "98",
        "Year": "2025",
        "Class": "Special",
        "CanonicalCategory": "HONORARY AWARD",
        "Category": "HONORARY AWARD",
        "Film": "",
        "FilmId": "",
        "Name": "Tom Cruise",
        "Nominees": "Tom Cruise",
        "NomineeIds": "nm0000129",
        "Winner": "TRUE",
        "Detail": "",
        "Note": "",
        "Citation": "For his incredible commitment to the filmmaking community, to the theatrical experience, and to the stunts community."
    },
    {
        "Ceremony": "98",
        "Year": "2025",
        "Class": "Special",
        "CanonicalCategory": "HONORARY AWARD",
        "Category": "HONORARY AWARD",
        "Film": "",
        "FilmId": "",
        "Name": "Wynn Thomas",
        "Nominees": "Wynn Thomas",
        "NomineeIds": "nm0859661",
        "Winner": "TRUE",
        "Detail": "",
        "Note": "",
        "Citation": "Production designer who has brought some of the most enduring films to life through a visionary eye and mastery of his craft."
    },
    {
        "Ceremony": "98",
        "Year": "2025",
        "Class": "Special",
        "CanonicalCategory": "JEAN HERSHOLT HUMANITARIAN AWARD",
        "Category": "JEAN HERSHOLT HUMANITARIAN AWARD",
        "Film": "",
        "FilmId": "",
        "Name": "Dolly Parton",
        "Nominees": "Dolly Parton",
        "NomineeIds": "nm0000573",
        "Winner": "TRUE",
        "Detail": "",
        "Note": "",
        "Citation": "A beloved performer who exemplifies the spirit of the Jean Hersholt Humanitarian Award through her unwavering dedication to charitable efforts."
    }
]

def apply_latest_winners() -> None:
    """Apply the latest known winners into the oscar_nominee.csv file."""
    if not os.path.exists(OSCAR_NOMINEE_CSV):
        return

    rows: list = []
    seen_special_names = set()

    with open(OSCAR_NOMINEE_CSV, "r", encoding="utf-8") as f:
        reader = csv.DictReader(f)
        fieldnames = reader.fieldnames if reader.fieldnames else []
        for row in reader:
            if row["Ceremony"] == "98":
                if row["CanonicalCategory"] in WINNERS_98:
                    row["Winner"] = ""
                    wins = WINNERS_98[row["CanonicalCategory"]]
                    if any(w.lower() in row["Film"].lower() or w.lower() in row["Name"].lower() for w in wins):
                        row["Winner"] = "TRUE"
                elif row["CanonicalCategory"] in ["HONORARY AWARD", "JEAN HERSHOLT HUMANITARIAN AWARD"]:
                    seen_special_names.add(row["Name"].strip())
            rows.append(row)
            
    # Append special awards if not present
    for special in SPECIAL_AWARDS_98:
        if special["Name"] not in seen_special_names:
            rows.append(special)
            
    with open(OSCAR_NOMINEE_CSV, "w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=fieldnames)
        writer.writeheader()
        writer.writerows(rows)
    print("✅ Applied latest 98th Academy Award winners (including Honorary/Governors awards).")

def validate_missing_awards(target_ceremony: Optional[int] = None) -> None:
    """Check the CSV for missing special or technical awards and print warnings."""
    if not os.path.exists(OSCAR_NOMINEE_CSV):
        return

    # Find the maximum ceremony if none provided
    latest_ceremony = target_ceremony
    if not latest_ceremony:
        highest = 0
        with open(OSCAR_NOMINEE_CSV, "r", encoding="utf-8") as f:
            reader = csv.DictReader(f)
            for row in reader:
                try:
                    c = int(row["Ceremony"])
                    if c > highest:
                        highest = c
                except ValueError:
                    pass
        latest_ceremony = highest

    if not latest_ceremony:
        return

    # Check for Special/Technical categories
    has_special = False
    has_technical = False
    with open(OSCAR_NOMINEE_CSV, "r", encoding="utf-8") as f:
        reader = csv.DictReader(f)
        for row in reader:
            if str(row["Ceremony"]) == str(latest_ceremony):
                cls = row.get("Class", "").lower()
                cat = row.get("CanonicalCategory", "").upper()
                if "special" in cls or "honorary" in cat or "hersholt" in cat or "thalberg" in cat:
                    has_special = True
                if "sci" in cat or "tech" in cat:
                    has_technical = True

    print(f"\n🔍 Validating ceremony {latest_ceremony} awards data...")
    if not has_special:
        print(f"  ⚠️  WARNING: No Special/Honorary/Governors awards found for ceremony {latest_ceremony}.")
        print(f"      Don't forget to add them when updating the dataset!")
    else:
        print(f"  ✅ Special/Honorary awards are present for ceremony {latest_ceremony}.")

    if not has_technical:
        print(f"  ⚠️  WARNING: No Scientific & Technical awards found for ceremony {latest_ceremony}.")
        print(f"      (Note: These are usually announced at a separate later ceremony. Don't forget them!)")
    else:
        print(f"  ✅ Scientific & Technical awards are present for ceremony {latest_ceremony}.")


def update_oscar_nominees(source_path: str) -> bool:
    """Copy a new oscar_nominee.csv into the assets/data directory."""
    if not os.path.exists(source_path):
        print(f"❌ Oscar nominees file not found: {source_path}")
        return False

    os.makedirs(ASSETS_DATA_DIR, exist_ok=True)
    shutil.copy2(source_path, OSCAR_NOMINEE_CSV)
    size = os.path.getsize(OSCAR_NOMINEE_CSV)
    print(f"✅ Copied oscar_nominee.csv ({size:,} bytes) → {OSCAR_NOMINEE_CSV}")
    return True


# ── Stamp data_info.json ──────────────────────────────────────────────────────

def stamp_data_info(ceremony: Optional[int] = None) -> None:
    """Write today's date (and optional ceremony number) to data_info.json."""
    today = date.today().isoformat()          # e.g. "2026-03-16"
    generated_at = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

    # Read existing file to preserve any fields we're not overwriting
    existing: dict = {}
    if os.path.exists(DATA_INFO_JSON):
        try:
            with open(DATA_INFO_JSON, "r", encoding="utf-8") as f:
                existing = json.load(f)
        except Exception:
            pass

    existing["dataUpdatedAt"] = today
    existing["generatedAt"] = generated_at
    existing["notes"] = "Stamped automatically by update_data.py"
    if ceremony is not None:
        existing["lastCeremony"] = ceremony

    os.makedirs(ASSETS_DATA_DIR, exist_ok=True)
    with open(DATA_INFO_JSON, "w", encoding="utf-8") as f:
        json.dump(existing, f, indent=2)
        f.write("\n")

    print(f"📅 Stamped data_info.json: dataUpdatedAt={today}"
          + (f", lastCeremony={ceremony}" if ceremony else ""))


# ── Entry Point ───────────────────────────────────────────────────────────────

def main() -> None:
    parser = argparse.ArgumentParser(
        description="Update Oscar Winners app data assets.",
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog=__doc__,
    )
    parser.add_argument(
        "--scrape-year",
        type=int,
        metavar="YEAR",
        help="Scrape box office data for this year before merging (e.g. 2025).",
    )
    parser.add_argument(
        "--oscar-csv",
        metavar="PATH",
        help="Path to an updated oscar_nominee.csv to copy into assets/data/.",
    )
    parser.add_argument(
        "--ceremony",
        type=int,
        metavar="NUM",
        help="Academy Awards ceremony number for the data (e.g. 98).",
    )
    parser.add_argument(
        "--no-merge",
        action="store_true",
        help="Skip the box office merge step (only stamp data_info.json).",
    )
    parser.add_argument(
        "--apply-winners",
        action="store_true",
        help="Apply the latest known 98th Academy Awards winners to oscar_nominee.csv.",
    )
    args = parser.parse_args()

    print("=" * 60)
    print("  Oscar Winners — data update")
    print(f"  {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")
    print("=" * 60)

    # 1. Scrape a new year (optional)
    if args.scrape_year:
        ok = scrape_year(args.scrape_year)
        if not ok:
            print("⚠️  Scrape step failed; continuing with existing CSV files.")

    # 2. Update Oscar nominees (optional)
    if args.oscar_csv:
        ok = update_oscar_nominees(args.oscar_csv)
        if not ok:
            sys.exit(1)

    # 3. Apply latest winners if requested
    if args.apply_winners:
        apply_latest_winners()

    # 4. Merge box office CSVs into assets/data/all_boxoffice.csv
    if not args.no_merge:
        count = merge_boxoffice_files()
        if count == 0:
            print("⚠️  Merge produced no rows.")

    # 5. Stamp data_info.json
    stamp_data_info(ceremony=args.ceremony)

    # 6. Validate ensuring we aren't missing special/technical awards
    validate_missing_awards(target_ceremony=args.ceremony)

    print("\n🎉 Data update complete.")
    print("   Next steps:")
    print("   • Run 'flutter build' to bundle the updated assets.")
    print("   • Use 'Reload Database from CSV' in the app settings")
    print("     to populate the local database from the new files.")


if __name__ == "__main__":
    main()
