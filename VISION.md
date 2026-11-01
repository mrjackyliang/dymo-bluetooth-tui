# VISION.md

## Purpose

### Problem Statement

Printers and scanners often depend on separate vendor apps with inconsistent editing, discovery, and file handling. Some apps become obsolete while their hardware still works. Ivrato aims to offer one maintainable interface for the devices people already own.

### Target Audience

- **Device owners** — People who use more than one printer or scanner and want a consistent workflow.
- **Makers and archivists** — People who design labels or prints and digitize physical photos.
- **Hardware testers** — Device owners who can run an official qualification build and submit reproducible evidence for a candidate model.
- **Open-source users** — People who inspect, audit, or fork the source while CBN Ventures maintains the official device implementations.

### Value Proposition

Ivrato is a local-first, open-source iPhone, iPad, and Mac app for printing and scanning. Device adapters report capabilities to a shared interface, so the library, editor, and job flow can support additional hardware over time. A model is called supported only after its workflow is tested on real hardware.

## Product Direction

### Principles

- Model device support through declared capabilities rather than brand-specific interface
  branches.
- Keep basic printing and scanning useful without requiring a purchase.
- Make support claims evidence-based, local-first, and controlled by the maintainers of
  the official release.

### Scope

- Provide device-neutral printing, scanning, calibration, library, and job workflows.
- Support native Apple and Android clients over a portable engine and narrow binding
  boundary.
- Qualify candidate hardware through guided physical tests and reviewed diagnostics.

### Explicit Non-Goals

- The official project does not accept unverified hardware claims or unsolicited device
  implementations as proof of support.
- Platform handles and model-specific protocol bytes do not belong in shared application
  workflows.

## Product Design

### Core Capabilities

#### Capability-Driven Architecture

Ivrato defines printing, scanning, calibration, and future maintenance actions as device-neutral application use cases. A selected device's declared capabilities determine which actions the app enables. Shared workflows coordinate interface state, validation, and operation results without containing model-specific protocol commands.

The device integration stack has explicit boundaries:

1. **Interface** — SwiftUI or Compose displays application state and sends user intent. Views do not contain device names, UUIDs, USB commands, packet formats, or physical dimensions.
2. **Application workflows** — `AppModel` and use cases coordinate actions such as pair, print, scan, and calibrate through device-neutral request and result types.
3. **Device registry** — `DeviceRegistry` discovers installed adapters, routes a request to the adapter that owns the selected device, and exposes only capability protocols to the application.
4. **Device adapter** — A model or device-family adapter is the translator between Ivrato's generic API and that hardware's profile, protocol engine, and transport. It validates capabilities and orchestrates the device-specific operation.
5. **Protocol engine** — Pure code builds and interprets device commands, packets, replies, raster data, and state transitions. Portable deterministic protocol code belongs in the Rust engine when practical.
6. **Native transport** — Platform code owns Core Bluetooth, Android GATT, macOS USB, permissions, connection lifecycle, reads, writes, cancellation, and operating-system errors. It moves bytes without deciding application behavior.
7. **Hardware** — The physical printer or scanner is reached only through its transport and adapter.

A device profile is data rather than communication code. It declares the model's capabilities, supported resolutions, device-defined dimensions, media rules, calibration support, and other constraints. A device descriptor represents one discovered physical unit and its stable transport identity. The interface renders those declarations instead of branching on a brand or model name.

Each hardware adapter implements only the capabilities its device supports. For example, the app can offer a common **Calibrate this device** workflow, but it appears only for a device profile that declares calibration support. The Plustek ePhoto Z300 adapter translates that request into the Z300 protocol while its macOS USB transport performs the actual I/O.

Calibration uses an explicit two-step authorization boundary. An adapter may initialize hardware and detect required material without moving it. After stable detection, the shared app workflow shows that the device is ready and waits for a deliberate **Start Calibration** action. The adapter must then revalidate the material before its first movement command. Inserting a calibration sheet alone never authorizes transport movement.

Portable profiles, constraints, encoders, parsers, and deterministic state machines belong in the Rust engine. Platform APIs for Bluetooth, USB, permissions, storage, purchases, and interface presentation remain in the native Swift and Kotlin clients. Device adapters compose those two sides without leaking platform handles or model-specific bytes into the application layer.

#### Hardware Qualification and Project Governance

Ivrato's source is public, but CBN Ventures retains control of the implementations and support claims shipped in official releases. Ivrato does not accept unsolicited code pull requests for official device support.

Owners of candidate hardware contribute test evidence through a maintainer-directed qualification process:

1. CBN Ventures prepares a signed build containing the candidate device profile.
2. The tester runs guided startup, operation, calibration when applicable, cleanup, reconnect, and power-cycle checks.
3. Ivrato exports a diagnostic bundle with hardware identifiers, firmware and endpoint facts, command outcomes, timing, dimensions, hashes, and lifecycle events.
4. The tester submits the bundle through a device-testing report rather than a code change.
5. A trusted maintainer reviews the evidence, implements any required changes, and decides whether the model can ship as supported.

Diagnostic export is local and user initiated. It excludes scan pixels, personal files, raw calibration tables, and other captured content by default; a tester can separately provide a disposable image-quality sample with explicit consent.

Candidate devices move through four support states:

| State         | Meaning                                                                                         |
|---------------|-------------------------------------------------------------------------------------------------|
| Recognized    | Ivrato knows the hardware identity but does not enable production operations.                   |
| Qualification | An official test build enables controlled checks and diagnostic export for the candidate model. |
| Verified      | The required workflows have completed successfully on physical hardware with reviewed evidence. |
| Supported     | The verified model is enabled in a production release and listed in the support documentation.  |

A shared adapter can serve multiple hardware revisions, but each distinct module remains in qualification until its physical workflow is verified. This lets testers help without transferring implementation or release control outside CBN Ventures.

### User Experience

Users select a device and see only actions declared by its verified capability profile.
The interface keeps original files, reports operation results clearly, and separates
ordinary workflows from maintainer-directed qualification.

## Positioning

### Differentiators

| Ivrato direction                        | Typical vendor app boundary                |
|-----------------------------------------|--------------------------------------------|
| One workspace for printing and scanning | One brand or device family per app         |
| Capability-driven interface             | Fixed controls designed for one model      |
| Open adapter code and support evidence  | Device behavior is usually opaque to users |
| Free image printing and scanning        | Basic hardware use can require a paid plan |
| Subscription for reusable authoring     | Hardware access and editing are often tied |

## Risks and Future

No additional risks, open questions, roadmap commitments, or success criteria are currently documented.

## Marketing Copy

### Tagline

Print and scan across your devices, all in one place.

### Elevator Pitch

Ivrato brings printers and scanners into one native Apple app. The project starts with a handheld PrintMaker, a Bluetooth DYMO label maker, and a Plustek ePhoto scanner as research targets. Its adapter design is meant to grow beyond those devices while keeping designs, scans, and job history in a consistent local workspace.

### Key Features

These are planned capabilities, not current hardware claims:

- **Discover devices** — Show printers and scanners with the actions each device offers.
- **Create and print** — Prepare designs in a shared editor, then adapt output to a selected printer.
- **Acquire and review scans** — Capture originals, crop or rotate copies, and export files.
- **Extend support** — Add a device profile or adapter without brand-specific branches in the shared library and job flow.

#### Product Access

Ivrato keeps the basic hardware workflows useful without a purchase:

- Import an image, fit it to a device-defined print area, preview it, and print it for free.
- Scan, detect edges, crop, rotate, adjust tone, keep the original scan, the reviewed crop, or both, and export the result for free.
- Pair supported devices, manage the Library, use private iCloud sync, and move portable archives for free.

An optional in-app purchase subscription unlocks label creation and the full design editor for reusable print layouts. The controls required to fit and preview a freely imported image are not treated as paid design tools. StoreKit product details, purchase restoration, and expired-subscription behavior must be settled and tested before release.

## Glossary

| Term              | Definition                                                                                |
|-------------------|-------------------------------------------------------------------------------------------|
| Device adapter    | Translator between Ivrato's device-neutral API and one model or compatible device family. |
| Capability        | An action, such as printing, scanning, or calibration, reported for a device.             |
| Device profile    | Static model data such as capabilities, dimensions, resolutions, media, and constraints.  |
| Device descriptor | A discovered physical unit, including its adapter owner and transport identity.           |
| Device registry   | Device-neutral router and collection point for independently implemented adapters.        |
| Protocol engine   | Pure command, packet, raster, reply, and state-machine logic for a device family.         |
| Transport         | Native Bluetooth, USB, or operating-system I/O that connects and moves bytes.             |
| Recognized device | Hardware whose identity is known but whose production operations are not enabled.         |
| Qualification     | Maintainer-directed physical testing performed with an official candidate build.          |
| Verified support  | A model and workflow that completed physical qualification with reviewed evidence.        |
| Supported device  | A verified model enabled in production and listed in the release support documentation.   |

## Additional Vision Notes

No additional vision notes are currently documented.
