# ivrato-app-apple

## 1.0.0 (42) - 2026-11-01

### FIXED
- Prevented macOS startup crashes when CloudKit entitlements are unavailable in development builds.
- Kept paired Plustek ePhoto Z300 scanners initialized while Ivrato is open and released their USB sessions when the Mac app terminates.
- Clarified scan review retention choices so people can keep the original scan, reviewed crop, or both.
- Added a native iOS launch screen so Ivrato opens at the full device size.

### ADDED
- Added an App Store Connect asset inventory, screenshot storyboard, and draft English listing metadata.
- Added private iCloud Library sync and portable .ivrato import and export on iOS and macOS.
- Added German, Spanish, Japanese, Simplified Chinese, and Traditional Chinese interface translations.
- Added selectable alternate app icons for the Apple app.

## 0.1.0 (34) - 2026-09-16

- Add simulated print and scan devices with job previews, local artifact storage, and export from Library.
- Add a shared Create workspace with editable, locally saved text and image designs.
- Add scan review with automatic edge suggestions, crop, rotation, tone controls, and separate edited exports.
- Let Create designs render to a PNG print preview, choose a printer, and save simulated image prints to Library.
- Keep generic previews on the demo printer until physical print size, area, color, and format rules are verified.
- Give macOS a sidebar workspace, desktop browsing views, and canvas-and-inspector layouts for editing and jobs.
- Show saved prints and scans in a thumbnail gallery with All, Prints, and Scans filters on iOS and macOS.
- Smooth the macOS sidebar reveal with a stable column width and a toggle anchored in the detail toolbar.
- Center the macOS workspaces and highlight clickable cards when the pointer hovers over them.
- Preserve full image bounds in Library previews and record label, image, and canvas metadata for rendered print jobs.
- Render the live editor canvas with the same rasterizer used for demo print and Library images.
- Keep Ivrato in the macOS toolbar title while switching between the main workspaces.
- Refresh the Library gallery with artwork-focused cards and useful source text for unsized print jobs.
- Replace the Library's plain segmented filter with native button chips showing icons, counts, and selection state.
- Keep Mac Library items left aligned in a four-column grid with faint placeholders for unfilled cells.
- Redesign Mac device details with a clear device overview, capability facts, and usable demo action controls.
- Redesign Mac Library details with a full original preview, readable job facts, and prominent export and scan review actions.
- Give iOS Create a touch-friendly starting canvas and saved design browser.
- Show iOS devices as capability-aware cards with clearer simulation labels.
- Keep the iPhone Library in two artwork columns with compact, readable captions.
- Give iOS device details dedicated action cards and visible job status.
- Put the preserved original first in iOS Library details, followed by export actions and job facts.
- Allow the sandboxed Mac app to access USB scanners for future device adapters.
- Mark the Z300 unavailable for direct scanning in the iPhone and iPad device compatibility view.
- Organize Devices around Bluetooth on iPhone and iPad, Bluetooth and USB on Mac, and separate demo devices from discovered hardware.
- Replace connection cards with a pairing flow and a persistent device list on iPhone, iPad, and Mac.
- Let Library items be renamed, edited through non-destructive copies, or deleted with confirmation, and preserve editable source snapshots for new design prints.
- Set new design dimensions from printer-declared print areas, remove custom size controls, and require an explicit area choice for older designs.
- Add reliable native Bluetooth discovery and retry, exact raster preparation, status handling, and printing for the calibrated DYMO LetraTag 200B.
- Show DYMO designs on measured 12 mm tape with cut margins, material choices, black-only output, and a physical-alignment notice.
- Show the LT-200B's advertised MAC address while pairing and throughout its saved device details.
- Review every scan before saving, with an adjustable tight crop and one remembered choice to keep the original, crop, or both.
- Add native macOS scanning for the physically qualified Plustek ePhoto Z300 M21U at 300 and 600 DPI, with bounded Bluetooth startup so USB discovery cannot remain blocked.
- Keep a paired Z300 initialized and blue while Ivrato is open, reuse its USB session for scans, and return it to yellow when the Mac app quits.
