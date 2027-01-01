# Changelog

All notable changes to NB Books Mobile are documented in this file. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses [Semantic Versioning](https://semver.org/).

## [1.1.2] - 2027-01-01

### Fixed

- On iPhone and iPad the app stayed on a blank screen: the reading engine was missing from the edition for iOS. Android was
  not affected.

## [1.1.1] - 2026-12-30

### Fixed

- The remote for reading on the PC reconnects on its own after the screen turns off, and carries on where the PC is. It had
  to be reconnected by hand, and went back to the point where it was first opened.
- The home-screen widgets keep up to date, and their buttons respond, when headphones start the app while it is closed.
- Chapters that share a file, as in Project Gutenberg books, open where they start instead of at the beginning of the
  file, and the title under the text is that of the chapter you are in. Page lists are no longer listed as chapters.
- Choosing a chapter from the remote for a book that is not on the phone shows the titles of its chapters, not just
  numbers, and goes to that chapter on the PC.
- Your profile, the back arrow and your photo say their name to screen readers.
- Theme names are shown in English and Portuguese, as on the PC, and quotes use the marks of each language.

## [1.1.0] - 2026-12-30

### Added

- **Design languages:** Tonal, Soft and Crisp in Settings, as on the PC and in NB Sound Mobile. They change shapes, borders
  and markers without touching the colors of the theme.
- **Home screen widgets** (Android): Continue reading, with the cover, how far along you are and one tap to go on; and
  Audiobook, with play, 15 seconds back and 30 forward, which work with the app closed. They follow the theme and language of the app.
- **App icon** (Android): the logo in 63 more colors, from Settings.
- **Backups** in Settings: save one wherever you like, and recover from it, or from the daily ones, whatever is missing
  without touching what you have.
- **Privacy** in Settings: what leaves the phone, where to and when, in plain words.
- Audiobooks, a new tab: download the audiobooks NB Books prepared on the PC and listen anywhere. The text lights up
  as it plays and tapping a sentence goes to it; there are chapters, speed, a sleep timer that fades the voice out,
  and Read here opens the book at that point. It keeps playing with the screen off, with controls on the lock screen. It continues where you left off on the PC, and the other way round.
- See your library as a bookcase: the spines of your books on wooden shelves, wider the longer the book and in the
  colors of its cover. Choose the wood and the decoration.
- On-screen narrator: a pixel-art character who reads to you while an audiobook or the phone's voice plays, sharing the
  screen with the text, filling it, or in any of the four corners with the text and pictures flowing around it, in three
  sizes and draggable. Choose who reads, the room, the seat and their look.
- Listen to each of the phone's voices before choosing it, from Settings or from the reader. The voice is remembered for
  each language, and so is the speed.
- Read aloud lights up the sentence being read, in EPUB and PDF, and turns the page, and there is always a button in sight to stop it.
- Read on PC can close the voice and the narrator on the PC, not only pause them, and has a button to turn vibration off.
- Opening a book tells you when you are further ahead on the PC, and offers to go there.
- Study opens on Today: what is due and about how long it takes, what you have learned so far, your reviews over the
  last four weeks and the cards due each day of the week.
- Review sessions take the whole screen, show the options of multiple-choice cards, and bring back at the end what
  you did not remember; only your first answer counts.
- Challenges: quick questions made from the passages you highlighted and the words you looked up. They keep no score
  and do not change your reviews.
- Write your own cards, with or without options, from Study or from a sentence selected in the reader; edit and
  remove them. They sync with NB Books on the PC. A new Cards view lists them all.
- Who's who, in EPUB and PDF: the names in the book, where each one appears, who they appear with and the passages.
  It only covers what you have read unless you ask for the whole book. You can join two names, separate them or
  remove one, and the correction syncs with the PC.
- Your year in books, from Profile: finished books, a day-by-day calendar, your day and hour, what you highlighted,
  and a picture to save in two formats, made on the phone.
- Reading music with NB Sound Mobile (optional): in Settings → NB Hub you pick one of its playlists and it plays in
  NB Sound Mobile; disabled with an explanation if it is not installed or does not share its playlists.
- Today's reading (minutes and streak, including what was read on the PC once synced) for the «Read» habit of
  NB SelfCare Mobile, in the same `lectura-v1` format as NB Books on the PC, served only through the signed suite
  provider.
- If the camera cannot be opened to scan the pairing QR (for example, permission denied), the scanner explains why
  and offers Open settings and Type the code instead of staying black.
- iOS permission texts (camera and local network) in Spanish, English and Portuguese.
- NB Hub ecosystem: the scanner recognises the single NB Mesh QR code of NB Hub, explains that it belongs to
  NB Hub Mobile and hands it over so the phone is linked without scanning again; Settings → NB Hub shows whether
  NB Hub Mobile is on the phone.
- Signature-protected suite provider for NB Hub Mobile: current book and progress for the dashboard, suite search,
  opening a book from NB Hub, and a daily automatic backup relayed to the PC by NB Hub Mobile.
- The `nb.books/reading.sync` message format shared with NB Books on the PC, ready for the NB Mesh data channel.

### Changed

- A book counts as being read from 1 % and as finished from 99 %, the same limits as NB Books on the PC, so both give
  the same numbers. Opening one out of curiosity no longer puts it under Reading.
- Download all moved to the three-dot menu of Library. The progress, with Pause and Cancel, still shows while it runs.

### Fixed

- Opening an annotation made in a PDF on the PC goes to its page, not to an earlier one with the same word.
- Adding a bookmark twice in the same place no longer leaves two, and says you already had one.
- Adding books from the phone while they are hidden says so and offers to show them, and adding one you already have
  no longer looks as if nothing happened.
- The button of a notice can be read in every theme.
- Going back and forth between Read on PC and the reader piled up screens, so Back went through all of them, and the
  volume keys stayed tied to the PC. Each one now takes the place of the other, and the keys turn pages only while the
  remote is on screen.
- Continue on the PC did nothing on a cover or any other page without text. It now opens the book on the PC anyway.
- Read on PC no longer shows the book title inside the quoted sentence at the start of a chapter.
- Turning the phone or changing the text moved the reader several paragraphs away. It now stays on what you were
  reading.
- Read on PC fits when the phone is turned sideways, with the touch area beside the controls, and says there is no
  connection instead of still connecting when the PC is not found.
- In paged mode, the last page of a chapter was shifted to the right.
- Opening a book could go back to an earlier paragraph when others began with the same words, or when the last line of
  the previous one was still showing at the top. It now opens exactly where you were.
- Read aloud is a round button in the reader's bottom bar instead of an entry in the menu.
- In PDFs and comics, the position bar reaches the last page, tells you which page you are going to, and the skip buttons
  work near the beginning and the end.
- A book counts as finished when you reach its end: short PDFs, comics and the last page of a chapter fell short.
- The same book shows the same percentage everywhere, with the same rule as on the computer.
- The progress bar of the reader is visible on light pages.
- Illustrations inside a figure use the full width of the page, with their caption centered below.
- Highlighting, underlining or noting a short word that repeats on the page now marks the one you selected. It used to
  land on the closest match to the top of the page, even inside another word.
- The table of contents of some digitised books carried an illustration caption stuck to the chapter («Piling up the
  fire. CHAPTER XI.»). The reader now shows just the chapter, as the audiobooks already did.
- Read aloud finds the phone's voice on Android 11 and later. The app did not declare that it uses the
  text-to-speech engine, so on some phones it said there were no voices.
- The system navigation bar with three buttons follows the theme instead of showing a light strip.
- On generated covers the status badge (on this phone, downloaded) no longer covers the first line of the title.
- The main tabs keep their title at the same height, with or without a button on the right.
- Buttons and other text over the accent color are readable in every theme: on amber they had white letters.
- With the phone's large text, the filters of Library, Search, Study and Themes are no longer cut off, and neither are
  the months of Your year.
- Reading a PDF aloud no longer stops at a line that begins with a name, or splits words cut by a hyphen.
- In a review with short texts, the card lines up with the rest of the screen.
- The page of a book no longer has a dark band over the top of its blurred cover.
- The greeting on Home changes at the same hours as on the computer.
- File sizes use a decimal comma in Spanish and Portuguese.
- Updating from inside the app works for those who installed the universal APK. Android rejected the update because the
  APK for each architecture had a lower version number; now they all carry the same one.
- Your year colors every day with reading, also those of less than a minute, so the calendar matches the number of days.
- Settings → NB Hub lists NB Hub Mobile and reading music as regular rows with an icon, also when they are not
  installed.

### Security

- `serde_json` 1.0.157 in the reading engine closes three advisories: RUSTSEC-2026-0649, RUSTSEC-2026-0650 and
  RUSTSEC-2026-0659. NB Books on the PC already had it.
- Each NB suite app is published with its own signing key, so a plain signature permission would never let them
  reach each other: the suite provider permission is now `signature|knownSigner` with the certificates of the
  NB mobile apps, including the upcoming NB Capital, NB Vault and NB Memory (Android 12 or later).
- The `.suite` provider checks the signature permission inside `call` and `openFile` (`SUITE_FORBIDDEN`): Android
  does not apply the manifest permission to `ContentResolver.call`.

## [1.0.0] - 2026-12-11

First release of NB Books Mobile.

### Added

- Pairing with NB Books on the PC by QR code or by address and code, with the PC certificate pinned by its
  fingerprint. Sync over the local network, with no account and no cloud.
- Two libraries: what you choose from the PC (collections, authors, series, subjects or single books) and books stored
  only on the phone. The whole PC catalogue can be browsed live without copying it.
- Resumable, fingerprint-checked downloads, and reading without downloading from a self-trimming cache.
- EPUB, PDF and comic reader with the NB Books engine: paginated or scrolling, font, spacing and margins, table of
  contents, bookmarks, highlights, underlines and notes that land on the same passage on the PC.
- Position per device with a jump to where the PC is; read aloud with the system voices and auto-advance.
- Home built from your reading: continue reading, your reading week, today's reviews, the next book in a series,
  more by the author you are reading, subjects, collections and books to start.
- Library by books, authors, series, collections and subjects, with filters, sorting and grid or list views; every
  shelf has its own page.
- Optional author photos from a free image archive, stored on the phone with their attribution and licence and
  deleted when turned off.
- Profile with photo, name and reading statistics; downloads and storage used, including the reading cache.
- Study with reviews, annotations per book with filters (swipe to remove, with undo), notes and vocabulary.
- Search by title, and full-text across the whole library with the PC connected.
- Read on your PC: the phone as the remote of the NB Books reader (pages, chapters, contents, annotations, bookmark,
  voice, background sound, mode, text size, immersion, auto-scroll and the sentence the PC is reading), volume keys
  turning pages (Android), and the book moving between devices at the exact sentence.
- The 100 suite themes, NB Books first, including paper themes for long reading; Spanish, English and Portuguese.
- One network exit, every destination requested by you, with no telemetry and no logs; the reading engine opens no
  connections.
- Signed Android APKs (`arm64-v8a`, `armeabi-v7a`, `x86_64` and universal) and in-app updates. The iOS edition is
  **untested on a real device**, has no Apple signature and does not open PDF.
