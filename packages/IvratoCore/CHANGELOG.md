# ivrato-package-core

## 1.0.0 - 2026-11-01

### UPDATED
- Separated DYMO LetraTag protocol translation from the reusable native Bluetooth transport and added an explicit two-reply state machine with redacted timing diagnostics.
- Expanded DYMO label widths across the measured 100-through-319-column range while preserving the device-defined 30-row raster geometry.
- Centered DYMO label images in WYSIWYG previews while retaining the physical placement warning.
- Allowed saved device canvases below 10 mm to reopen as editable copies.

### ADDED
- Added capability-driven device discovery, session reconciliation, and simulated printer and scanner adapters.
- Added local design and job libraries with rename, export, deletion, and non-destructive editing.
- Added portable .ivrato Library archive export and import with conflict-aware merge behavior.
- Added scan edge detection, perspective cropping, rotation, tone adjustments, and configurable original and crop retention.
- Added reusable native Bluetooth GATT transports and session controllers for DYMO LetraTag and PrintMaker qualification.
- Added macOS USB transport, scanning, calibration, and recovery-safe sessions for Plustek ePhoto Z300 qualification.

