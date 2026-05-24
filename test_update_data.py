import csv
import io
import json
import os
import tempfile
import unittest
from contextlib import redirect_stdout

import update_data


class UpdateDataTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.base = self.tmp.name

        self.orig_script_dir = update_data.SCRIPT_DIR
        self.orig_assets_dir = update_data.ASSETS_DATA_DIR
        self.orig_all_boxoffice = update_data.ALL_BOXOFFICE_CSV
        self.orig_nominee_csv = update_data.OSCAR_NOMINEE_CSV
        self.orig_data_info = update_data.DATA_INFO_JSON

        update_data.SCRIPT_DIR = self.base
        update_data.ASSETS_DATA_DIR = os.path.join(self.base, "assets", "data")
        update_data.ALL_BOXOFFICE_CSV = os.path.join(
            update_data.ASSETS_DATA_DIR, "all_boxoffice.csv"
        )
        update_data.OSCAR_NOMINEE_CSV = os.path.join(
            update_data.ASSETS_DATA_DIR, "oscar_nominee.csv"
        )
        update_data.DATA_INFO_JSON = os.path.join(
            update_data.ASSETS_DATA_DIR, "data_info.json"
        )
        os.makedirs(update_data.ASSETS_DATA_DIR, exist_ok=True)

    def tearDown(self):
        update_data.SCRIPT_DIR = self.orig_script_dir
        update_data.ASSETS_DATA_DIR = self.orig_assets_dir
        update_data.ALL_BOXOFFICE_CSV = self.orig_all_boxoffice
        update_data.OSCAR_NOMINEE_CSV = self.orig_nominee_csv
        update_data.DATA_INFO_JSON = self.orig_data_info
        self.tmp.cleanup()

    def _write_csv(self, path, fieldnames, rows):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", newline="", encoding="utf-8") as f:
            writer = csv.DictWriter(f, fieldnames=fieldnames)
            writer.writeheader()
            writer.writerows(rows)

    def test_merge_boxoffice_files_writes_sorted_merged_csv(self):
        fieldnames = ["Title", "Domestic", "International", "Worldwide", "ImdbID", "URL"]
        self._write_csv(
            os.path.join(self.base, "boxoffice_2000.csv"),
            fieldnames,
            [
                {
                    "Title": "Movie B",
                    "Domestic": "$10",
                    "International": "$20",
                    "Worldwide": "$30",
                    "ImdbID": "tt0000002",
                    "URL": "https://example.com/b",
                },
                {
                    "Title": "",
                    "Domestic": "$0",
                    "International": "$0",
                    "Worldwide": "$0",
                    "ImdbID": "tt0000000",
                    "URL": "https://example.com/empty",
                },
            ],
        )
        self._write_csv(
            os.path.join(self.base, "boxoffice_1999.csv"),
            fieldnames,
            [
                {
                    "Title": "Movie A2",
                    "Domestic": "$10",
                    "International": "$40",
                    "Worldwide": "$50",
                    "ImdbID": "tt0000003",
                    "URL": "https://example.com/a2",
                },
                {
                    "Title": "Movie A1",
                    "Domestic": "$10",
                    "International": "$10",
                    "Worldwide": "$20",
                    "ImdbID": "tt0000001",
                    "URL": "https://example.com/a1",
                },
            ],
        )

        count = update_data.merge_boxoffice_files()

        self.assertEqual(count, 3)
        self.assertTrue(os.path.exists(update_data.ALL_BOXOFFICE_CSV))

        with open(update_data.ALL_BOXOFFICE_CSV, "r", encoding="utf-8") as f:
            rows = list(csv.DictReader(f))

        self.assertEqual([r["Title"] for r in rows], ["Movie A2", "Movie A1", "Movie B"])
        self.assertEqual([r["Year"] for r in rows], ["1999", "1999", "2000"])

    def test_apply_latest_winners_clears_stale_winners_and_appends_specials_once(self):
        fields = [
            "Ceremony",
            "Year",
            "Class",
            "CanonicalCategory",
            "Category",
            "Film",
            "FilmId",
            "Name",
            "Nominees",
            "NomineeIds",
            "Winner",
            "Detail",
            "Note",
            "Citation",
        ]

        rows = [
            {
                "Ceremony": "98",
                "Year": "2025",
                "Class": "Acting",
                "CanonicalCategory": "ACTOR IN A LEADING ROLE",
                "Category": "Actor in a Leading Role",
                "Film": "Sinners",
                "FilmId": "tt31193180",
                "Name": "Michael B. Jordan",
                "Nominees": "Michael B. Jordan",
                "NomineeIds": "nm0430107",
                "Winner": "",
                "Detail": "",
                "Note": "",
                "Citation": "",
            },
            {
                "Ceremony": "98",
                "Year": "2025",
                "Class": "Acting",
                "CanonicalCategory": "ACTOR IN A LEADING ROLE",
                "Category": "Actor in a Leading Role",
                "Film": "Blue Moon",
                "FilmId": "tt32536315",
                "Name": "Ethan Hawke",
                "Nominees": "Ethan Hawke",
                "NomineeIds": "nm0000160",
                "Winner": "TRUE",
                "Detail": "",
                "Note": "",
                "Citation": "",
            },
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
                "Citation": "",
            },
        ]
        self._write_csv(update_data.OSCAR_NOMINEE_CSV, fields, rows)

        update_data.apply_latest_winners()

        with open(update_data.OSCAR_NOMINEE_CSV, "r", encoding="utf-8") as f:
            out_rows = list(csv.DictReader(f))

        winners = [
            r for r in out_rows if r["CanonicalCategory"] == "ACTOR IN A LEADING ROLE" and r["Winner"] == "TRUE"
        ]
        self.assertEqual(len(winners), 1)
        self.assertEqual(winners[0]["Film"], "Sinners")

        all_special_names = {
            r["Name"]
            for r in out_rows
            if r["Ceremony"] == "98"
            and r["CanonicalCategory"] in ["HONORARY AWARD", "JEAN HERSHOLT HUMANITARIAN AWARD"]
        }
        self.assertEqual(
            all_special_names,
            {"Debbie Allen", "Tom Cruise", "Wynn Thomas", "Dolly Parton"},
        )

    def test_stamp_data_info_preserves_existing_fields_and_sets_ceremony(self):
        existing = {"appVersion": "1.3.0", "custom": "keep-this"}
        with open(update_data.DATA_INFO_JSON, "w", encoding="utf-8") as f:
            json.dump(existing, f)

        update_data.stamp_data_info(ceremony=98)

        with open(update_data.DATA_INFO_JSON, "r", encoding="utf-8") as f:
            result = json.load(f)

        self.assertEqual(result["custom"], "keep-this")
        self.assertEqual(result["appVersion"], "1.3.0")
        self.assertEqual(result["lastCeremony"], 98)
        self.assertIn("dataUpdatedAt", result)
        self.assertIn("generatedAt", result)
        self.assertEqual(result["notes"], "Stamped automatically by update_data.py")

    def test_validate_missing_awards_prints_warning_when_none_present(self):
        fields = [
            "Ceremony",
            "Year",
            "Class",
            "CanonicalCategory",
            "Category",
            "Film",
            "FilmId",
            "Name",
            "Nominees",
            "NomineeIds",
            "Winner",
            "Detail",
            "Note",
            "Citation",
        ]
        self._write_csv(
            update_data.OSCAR_NOMINEE_CSV,
            fields,
            [
                {
                    "Ceremony": "98",
                    "Year": "2025",
                    "Class": "Title",
                    "CanonicalCategory": "BEST PICTURE",
                    "Category": "Best Picture",
                    "Film": "Sample",
                    "FilmId": "tt1",
                    "Name": "Producer",
                    "Nominees": "Producer",
                    "NomineeIds": "nm1",
                    "Winner": "TRUE",
                    "Detail": "",
                    "Note": "",
                    "Citation": "",
                }
            ],
        )

        out = io.StringIO()
        with redirect_stdout(out):
            update_data.validate_missing_awards(target_ceremony=98)
        text = out.getvalue()

        self.assertIn("No Special/Honorary/Governors awards found", text)
        self.assertIn("No Scientific & Technical awards found", text)


if __name__ == "__main__":
    unittest.main()
