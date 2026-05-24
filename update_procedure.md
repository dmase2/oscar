# Data Update Procedure

The master data update script for the Oscar Winners app is `update_data.py`. It automates the process of updating data assets, which includes:

1. Scraping box office data.
2. Merging the data.
3. Updating Oscar nominees.
4. Setting winners logic.
5. Stamping date and ceremony updates.

## Prerequisites for Running Python Scripts

Since the update and scraping scripts are written in Python, you need Python 3 installed. If you plan to scrape new data (which uses `requests` and `beautifulsoup4`), it is highly recommended to run the scripts from an isolated virtual environment.

### 1. Set Up a Virtual Environment

Creating a virtual environment prevents conflicts with system-wide Python packages.

**macOS/Linux:**

```bash
python3 -m venv scraper_env
source scraper_env/bin/activate
```

**Windows:**

```cmd
python -m venv scraper_env
scraper_env\Scripts\activate
```

### 2. Install Required Dependencies

Once your virtual environment is active (you will see `(scraper_env)` in your terminal prompt), install the required packages for the web scrapers:

```bash
pip install requests beautifulsoup4
```

*Note: You only need to set up the environment and install dependencies once. For future runs, you just need to activate the environment.*

## Basic Usage

If you simply want to merge existing yearly CSVs and stamp the updated date, run:

```bash
python3 update_data.py
```

## Running Specific Scenarios

**Apply the Latest 98th Academy Awards Winners**
If you need to recalculate and populate the known winners into `oscar_nominee.csv`, pass the `--apply-winners` flag:

```bash
python3 update_data.py --apply-winners
```

**Scrape a specific year & merge**
If you want to pull new box office statistics before generating the database, use:

```bash
python3 update_data.py --scrape-year 2025
```

**Provide an updated Oscar nominees CSV and merge box office**

```bash
python3 update_data.py --oscar-csv /path/to/updated_oscar_nominee.csv
```

**Full update**
To fully scrape the data via `boxofficemojo`, update the CSV, and tag the ceremony number:

```bash
python3 update_data.py --scrape-year 2025 --oscar-csv /path/to/nominees.csv --ceremony 98
```

## Available Flags

| Flag | Description |
|---|---|
| `-h, --help` | Show the help message and exit. |
| `--scrape-year YEAR` | Scrape box office data for this year before merging (e.g., 2025). |
| `--oscar-csv PATH` | Path to an updated `oscar_nominee.csv` to copy into `assets/data/`. |
| `--ceremony NUM` | Academy Awards ceremony number for the data (e.g., 98). |
| `--no-merge` | Skip the box office merge step (only stamps `data_info.json`). |
| `--apply-winners` | Apply the latest known 98th Academy Awards winners to `oscar_nominee.csv`. |

## What's Next?

Once you have run the update script and the data assets under `assets/data` have successfully updated:

1. Run `flutter build` to bundle the updated assets via the app framework.
2. In the app settings screen, use the **Reload Database from CSV** feature to populate the local ObjectBox database with the new files.
