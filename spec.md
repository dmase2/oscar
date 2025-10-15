
# Oscars Winners App Specification

## Overview
A Flutter app to browse Oscar-winning movies, with no login required. Uses ObjectBox for local storage, Riverpod for state management, and provides a rich UI with posters, box office data, and decade navigation.

## Core Features
- **No Authentication:**
  - App is open to all users, no login or registration required.

- **Data Source:**
  - Imports Oscar winners and box office data from CSV files into ObjectBox.

- **State Management:**
  - Uses Riverpod for all app state and dependency injection.

- **Movie Lookup Screen:**
  - TypeAhead search for movies with instant suggestions.
  - Each suggestion shows the movie year (prefers cached year from poster cache, falls back to OMDb if missing).
  - Selecting a movie shows:
    - Poster image (from TMDb or cached URL)
    - Year and director (from cache or OMDb)
    - Domestic, International, and Worldwide box office (all formatted)
    - Clickable URL to open the box office page in browser

- **Defensive Metadata Fetching:**
  - OMDb lookups sanitize year (4-digit extraction) and ignore 'N/A' director.
  - PosterService prefers cached poster URLs and only calls TMDb if missing.

- **UI/UX:**
  - Decade-based navigation for browsing movies
  - Responsive design for mobile and tablet
  - Modern Material UI with badges for year, director, and box office

## Technical Requirements
- **Flutter** for cross-platform mobile development
- **ObjectBox** for local database storage
- **Riverpod** for state management
- **CSV Parsing** for importing Oscar winners and box office data
- **Poster Downloading** via TMDb API and OMDb fallback, with local caching
- **TypeAhead** widget for search suggestions
- **url_launcher** for opening external links
- **Defensive error handling** for network and data issues

## Platform Details
- **Android:** INTERNET permission required; tested on emulator and device
- **iOS:** App Transport Security exception for OMDb/TMDb; tested on simulator

## Future Enhancements (Optional)
- Add advanced search and filter functionality
- Support for additional movie details or categories
- Offline support for all data and images
- Persist OMDb metadata for faster future lookups
