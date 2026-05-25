#!/usr/bin/env python3

import argparse
import csv
import os
import re
import sys
import time
from datetime import datetime

import requests
from bs4 import BeautifulSoup
from requests import RequestException

BASE_URL = "https://www.boxofficemojo.com"
HEADERS = {
    "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/58.0.3029.110 Safari/537.3"
}


def fetch_with_retries(session, url, retries=3, timeout=30):
    last_error = None
    for attempt in range(1, retries + 1):
        try:
            resp = session.get(url, headers=HEADERS, timeout=timeout)
            resp.raise_for_status()
            return resp
        except RequestException as error:
            last_error = error
            if attempt == retries:
                break
            wait_seconds = min(2 * attempt, 10)
            print(f"Retrying {url} after error ({attempt}/{retries}): {error}")
            time.sleep(wait_seconds)

    raise last_error


def money_to_int(value):
    digits = (value or "$0").replace("$", "").replace(",", "").strip()
    return int(digits) if digits.isdigit() else 0


def int_to_money(value):
    return f"${value:,}"


def money_token_to_value(token):
    if not token:
        return "$0"

    token = token.strip()
    if token in {"-", "–", "—"}:
        return "$0"

    money_match = re.search(r"\$[\d,]+", token)
    if money_match:
        return int_to_money(money_to_int(money_match.group(0)))

    return "$0"


def extract_labeled_grosses(soup):
    domestic = None
    international = None
    worldwide = None

    # Most release pages include dedicated summary rows for Domestic/International/Worldwide.
    for div in soup.select("div.a-section.a-spacing-none"):
        text = " ".join(div.get_text(" ", strip=True).split())

        if text.startswith("Domestic ("):
            domestic = money_token_to_value(text)
        elif text.startswith("International ("):
            international = money_token_to_value(text)
        elif text.startswith("Worldwide"):
            worldwide = money_token_to_value(text)

    if domestic is not None and international is not None and worldwide is not None:
        return domestic, international, worldwide

    # Fallback to the compact "Grosses Domestic ... International ... Worldwide ..." summary line.
    for div in soup.select("div.a-section.a-spacing-none"):
        text = " ".join(div.get_text(" ", strip=True).split())
        if "Grosses Domestic" not in text or "Worldwide" not in text:
            continue

        domestic_match = re.search(r"Domestic\s*\([^)]+\)\s*(\$[\d,]+|[-–—])", text)
        international_match = re.search(r"International\s*\([^)]+\)\s*(\$[\d,]+|[-–—])", text)
        worldwide_match = re.search(r"Worldwide\s*(\$[\d,]+|[-–—])", text)

        if domestic_match and international_match and worldwide_match:
            return (
                money_token_to_value(domestic_match.group(1)),
                money_token_to_value(international_match.group(1)),
                money_token_to_value(worldwide_match.group(1)),
            )

    return None


def normalize_totals(domestic, international, worldwide):
    domestic_value = money_to_int(domestic)
    international_value = money_to_int(international)
    worldwide_value = money_to_int(worldwide)

    if domestic_value > 0 and international_value == 0 and worldwide_value == 0:
        worldwide_value = domestic_value

    if worldwide_value > 0 and domestic_value > 0:
        corrected_international = worldwide_value - domestic_value
        if corrected_international >= 0 and corrected_international != international_value:
            international_value = corrected_international

    return (
        int_to_money(domestic_value),
        int_to_money(international_value),
        int_to_money(worldwide_value),
    )


def get_movie_links(year, session):
    year_url = f"{BASE_URL}/year/{year}/"
    resp = fetch_with_retries(session, year_url)
    soup = BeautifulSoup(resp.text, "html.parser")
    table = soup.find("table")
    links = []
    if table:
        for row in table.find_all("tr")[1:]:
            a = row.find("a")
            if a and a.get("href", "").startswith("/release/"):
                links.append(a["href"])
    return links


def get_box_office(url, session):
    resp = fetch_with_retries(session, url)
    soup = BeautifulSoup(resp.text, "html.parser")
    title = soup.find("h1").text.strip() if soup.find("h1") else ""
    
    domestic = "$0"
    international = "$0" 
    worldwide = "$0"
    imdb_id = ""
    
    # Extract IMDb ID
    imdb_links = soup.find_all("a", href=re.compile(r"imdb\.com/title/tt\d+"))
    if imdb_links:
        match = re.search(r"tt(\d+)", imdb_links[0].get("href", ""))
        if match:
            imdb_id = f"tt{match.group(1)}"
    
    print(f"Scraping: {url}")

    labeled_grosses = extract_labeled_grosses(soup)
    if labeled_grosses is not None:
        domestic, international, worldwide = labeled_grosses

    # Fallback parser for pages that do not expose labeled gross rows.
    summary_table = soup.find("div", class_="a-section a-spacing-none mojo-gutter mojo-summary-table")

    if labeled_grosses is None and summary_table:
        # Get all text from the summary table
        summary_text = summary_table.get_text(separator="|").lower()
        
        # Find all money values in the summary
        money_pattern = r'\$[\d,]+'
        money_matches = re.findall(money_pattern, summary_table.get_text())
        
        # Clean and convert to numbers for analysis
        money_values = []
        for match in money_matches:
            clean_value = match.replace('$', '').replace(',', '')
            if clean_value.isdigit() and len(clean_value) >= 6:  # At least $100,000
                money_values.append((int(clean_value), match))
        
        # Sort by value (descending)
        money_values.sort(reverse=True)
        
        # Strategy: Look for the three distinct largest values
        # Typically: 1st = Worldwide, 2nd = Domestic, 3rd = International
        # Or if only 2 values: 1st = Domestic, 2nd might be International or Worldwide
        
        unique_values = []
        seen_values = set()
        for value, formatted in money_values:
            if value not in seen_values:
                unique_values.append((value, formatted))
                seen_values.add(value)
        
        if len(unique_values) >= 2:
            # Look for the mathematical relationship: worldwide = domestic + international
            found_combination = False
            
            # Try different combinations
            for i in range(len(unique_values)):
                for j in range(len(unique_values)):
                    for k in range(len(unique_values)):
                        if i != j and j != k and i != k:  # All different indices
                            val_i, val_j, val_k = unique_values[i][0], unique_values[j][0], unique_values[k][0]
                            
                            # Check if val_i = val_j + val_k (worldwide = domestic + international)
                            if abs(val_i - (val_j + val_k)) < val_i * 0.05:
                                worldwide = unique_values[i][1]
                                
                                # For modern blockbusters, international can be larger than domestic
                                # We need to identify which is which based on the title or other context
                                # For now, let's look at which value appears to be more "rounded" 
                                # as domestic figures are often more precise
                                
                                # Assign based on position in the summary (domestic usually comes first)
                                # Since we're getting values in descending order, we need to be smarter
                                
                                # The most reliable approach: check the raw HTML order
                                summary_html = summary_table.get_text()
                                
                                # Find positions of both values in the HTML
                                pos_j = summary_html.find(unique_values[j][1].replace('$', '').replace(',', ''))
                                pos_k = summary_html.find(unique_values[k][1].replace('$', '').replace(',', ''))
                                
                                # The value that appears first in HTML is typically domestic
                                if pos_j < pos_k and pos_j != -1:
                                    domestic = unique_values[j][1]
                                    international = unique_values[k][1]
                                elif pos_k < pos_j and pos_k != -1:
                                    domestic = unique_values[k][1]
                                    international = unique_values[j][1]
                                else:
                                    # Fallback: assume smaller is domestic (not always true)
                                    if val_j <= val_k:
                                        domestic = unique_values[j][1]
                                        international = unique_values[k][1]
                                    else:
                                        domestic = unique_values[k][1]
                                        international = unique_values[j][1]
                                
                                found_combination = True
                                break
                    if found_combination:
                        break
                if found_combination:
                    break
            
            # Fallback: if we only have 2 values, assume one is domestic
            if not found_combination and len(unique_values) >= 2:
                # Take the two largest values
                val1, val2 = unique_values[0][0], unique_values[1][0]
                
                # If one is much larger, it might be worldwide, smaller is domestic
                if val1 > val2 * 1.8:  # First value is much larger
                    worldwide = unique_values[0][1]
                    domestic = unique_values[1][1] 
                    international_val = val1 - val2
                    if international_val > 0:
                        international = f"${international_val:,}"
                else:
                    # Two similar values - likely domestic and international
                    domestic = unique_values[0][1] 
                    international = unique_values[1][1]
                    worldwide_val = val1 + val2
                    worldwide = f"${worldwide_val:,}"
        
        elif len(unique_values) == 1:
            # Only one value - likely domestic only for older/smaller releases
            domestic = unique_values[0][1]
    
    domestic, international, worldwide = normalize_totals(domestic, international, worldwide)
    return title, domestic, international, worldwide, imdb_id


def load_existing_rows(filename):
    if not os.path.exists(filename):
        return []

    with open(filename, newline="", encoding="utf-8") as existing_file:
        reader = csv.DictReader(existing_file)
        if reader.fieldnames is None:
            return []

        rows = []
        for row in reader:
            title = (row.get("Title") or "").strip()
            url = (row.get("URL") or "").strip()
            if title and url:
                rows.append(row)
        return rows


def write_rows(filename, rows):
    with open(filename, "w", newline="", encoding="utf-8") as output_file:
        writer = csv.writer(output_file)
        writer.writerow(["Title", "Domestic", "International", "Worldwide", "ImdbID", "URL"])
        for row in rows:
            writer.writerow([
                row["Title"],
                row["Domestic"],
                row["International"],
                row["Worldwide"],
                row["ImdbID"],
                row["URL"],
            ])
        output_file.flush()

def main():
    parser = argparse.ArgumentParser(description="Scrape box office data from Box Office Mojo")
    parser.add_argument("--year", "-y", type=int, default=2024, 
                       help="Year to scrape box office data for (default: 2024)")
    parser.add_argument("--years", type=str,
                       help="Multiple years or year ranges (e.g., '2020,2021,2022' or '2020-2022' or '2018,2020-2022')")
    parser.add_argument("--limit", "-l", type=int, default=50,
                       help="Maximum number of movies to scrape per year (default: 50)")
    parser.add_argument("--delay", type=float, default=0.1,
                       help="Delay between movie requests in seconds (default: 0.1)")
    parser.add_argument("--retries", type=int, default=3,
                       help="Request retries before failing a movie fetch (default: 3)")
    parser.add_argument("--resume", dest="resume", action="store_true",
                       help="Resume partially written yearly CSV files when present")
    parser.add_argument("--no-resume", dest="resume", action="store_false",
                       help="Overwrite yearly CSV files instead of resuming")
    parser.set_defaults(resume=True)
    
    args = parser.parse_args()
    
    # Determine which years to scrape
    years_to_scrape = []
    
    if args.years:
        # Parse multiple years or ranges
        years_to_scrape = parse_years_input(args.years)
    else:
        # Single year
        years_to_scrape = [args.year]
    
    # Validate years
    max_year = datetime.now().year
    for year in years_to_scrape:
        if year < 1977 or year > max_year:
            print(f"Error: Year must be between 1977 and {max_year}. Got: {year}")
            sys.exit(1)
    
    # Validate limit
    if args.limit < 1 or args.limit > 200:
        print(f"Error: Limit must be between 1 and 200. Got: {args.limit}")
        sys.exit(1)

    if args.delay < 0:
        print(f"Error: Delay must be >= 0. Got: {args.delay}")
        sys.exit(1)

    if args.retries < 1:
        print(f"Error: Retries must be >= 1. Got: {args.retries}")
        sys.exit(1)
    
    if len(years_to_scrape) == 1:
        print(f"Scraping box office data for {years_to_scrape[0]} (top {args.limit} movies)")
    else:
        print(f"Scraping box office data for {len(years_to_scrape)} years: {', '.join(map(str, years_to_scrape))} (top {args.limit} movies each)")
    
    total_movies_scraped = 0
    session = requests.Session()
    
    for year in years_to_scrape:
        print(f"\n{'='*50}")
        print(f"Scraping {year}...")
        print(f"{'='*50}")
        
        movie_links = get_movie_links(year, session)
        available_movies = len(movie_links)
        print(f"Found {available_movies} movies for {year}.")
        
        if available_movies == 0:
            print(f"No movies found for {year}. Skipping...")
            continue
        
        # Show data availability warning for early years
        if year < 1985 and available_movies < 50:
            print(f"⚠️  Note: {year} has limited data ({available_movies} movies available)")
        
        # Limit to specified number of movies
        movies_to_scrape = min(args.limit, available_movies)
        movie_links = movie_links[:movies_to_scrape]
        
        # Generate filename based on year
        filename = f"boxoffice_{year}.csv"

        original_existing_rows = load_existing_rows(filename) if args.resume else []
        target_urls = [f"{BASE_URL}{link}" for link in movie_links]
        existing_by_url = {row["URL"]: row for row in original_existing_rows}
        existing_rows = [existing_by_url[url] for url in target_urls if url in existing_by_url]
        rewrite_existing_file = existing_rows != original_existing_rows
        rows_by_url = {row["URL"]: row for row in existing_rows}

        remaining_links = [link for link in movie_links if f"{BASE_URL}{link}" not in existing_by_url]

        if existing_rows:
            print(f"Resuming {filename} with {len(existing_rows)} existing rows; {len(remaining_links)} remaining.")

        if len(existing_rows) >= movies_to_scrape:
            if rewrite_existing_file:
                write_rows(filename, existing_rows[:movies_to_scrape])
            print(f"✅ {year} already has {len(existing_rows)} rows. Skipping scrape.")
            total_movies_scraped += movies_to_scrape
            continue

        write_rows(filename, existing_rows)

        completed = len(existing_rows)
        for link in remaining_links:
            absolute_url = f"{BASE_URL}{link}"
            current_index = completed + 1

            print(f"Scraping: {absolute_url}")
            try:
                title, domestic, international, worldwide, imdb_id = get_box_office(
                    absolute_url,
                    session,
                )
            except RequestException as error:
                print(f"❌ Failed [{current_index}/{movies_to_scrape}] {absolute_url}: {error}")
                sys.exit(1)

            print(f"[{current_index}/{movies_to_scrape}] {title}: Domestic={domestic}, International={international}, Worldwide={worldwide}, IMDb={imdb_id}")
            rows_by_url[absolute_url] = {
                "Title": title,
                "Domestic": domestic,
                "International": international,
                "Worldwide": worldwide,
                "ImdbID": imdb_id,
                "URL": absolute_url,
            }
            completed += 1
            write_rows(filename, [rows_by_url[url] for url in target_urls if url in rows_by_url])

            if args.delay > 0:
                time.sleep(args.delay)
        
        print(f"✅ {year} completed! Data saved to: {filename}")
        print(f"   Movies scraped: {movies_to_scrape}")
        total_movies_scraped += movies_to_scrape
    
    print(f"\n{'='*50}")
    print(f"🎉 All scraping completed!")
    print(f"Total years scraped: {len(years_to_scrape)}")
    print(f"Total movies scraped: {total_movies_scraped}")
    print(f"{'='*50}")

def parse_years_input(years_input):
    """
    Parse years input string into a list of years.
    Supports formats like:
    - '2020,2021,2022'
    - '2020-2022'  
    - '2018,2020-2022,2024'
    """
    years = []
    parts = years_input.split(',')
    
    for part in parts:
        part = part.strip()
        if '-' in part:
            # Handle range (e.g., '2020-2022')
            start, end = part.split('-')
            start_year = int(start.strip())
            end_year = int(end.strip())
            if start_year > end_year:
                raise ValueError(f"Invalid range: {part}. Start year must be <= end year")
            years.extend(range(start_year, end_year + 1))
        else:
            # Handle single year
            years.append(int(part))
    
    # Remove duplicates and sort
    return sorted(list(set(years)))

if __name__ == "__main__":
    main()