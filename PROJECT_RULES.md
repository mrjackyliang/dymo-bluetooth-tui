# PROJECT_RULES.md

## Project Identity

- **Project name:** Ivrato
- **Description:** Native apps for verified printers and scanners on Apple and Android devices.
- **Primary languages:** Rust, Swift, and Kotlin
- **Frameworks and tools:** UniFFI, SwiftUI, Swift Package Manager, Jetpack Compose, Gradle, Xcode, Nova, Docusaurus
- **Repository URL:** https://github.com/cbnventures/ivrato
- **License:** MIT. Review third-party dependencies and attribution before a public release.

## Repository Structure

### Repository Layout

```text
ivrato/
├── apps/
│   ├── apple/                 Native iOS, iPadOS, and macOS app
│   ├── android/               Native Android app
│   └── docs/                  Nova-generated Docusaurus documentation workspace
├── packages/IvratoCore/      Shared device-neutral Swift package
├── packages/ivrato-engine/   Portable Rust engine and native bindings
├── assets/
│   └── docs/                Local planning and hardware feasibility notes
├── conventions/              Nova-managed coding conventions
├── .github/                  Issue templates and funding metadata
├── AGENTS.md                 Nova-managed Codex instructions
├── CLAUDE.md                 Nova-managed Claude instructions
├── VISION.md                 Product purpose and vocabulary
├── PROJECT_RULES.md          Repository-specific architecture and commands
├── nova.config.json          Nova project metadata
├── package.json              Nova and documentation workspace scripts
├── .env.sample               Nova-generated local environment template
└── README.md                 Nova-generated project overview
```

### Source Structure

```text
apps/apple/
├── project.yml               XcodeGen source of truth
├── Ivrato.xcodeproj/         Generated Xcode project, checked in for Xcode users
├── Resources/               App metadata, privacy manifest, Mac entitlements
├── Sources/App/              SwiftUI app entry point and job model
├── Sources/Views/            Devices, job actions, and Library views
├── Tests/                    Safe app-level unit tests on the host Mac or iOS simulator
└── scripts/                  Apple build and verification wrappers

packages/IvratoCore/
├── Package.swift             Swift package manifest
├── Sources/IvratoCore/       Device-neutral types, registry, demo adapters, and job library
└── Tests/IvratoCoreTests/    Architecture and simulated workflow tests

packages/ivrato-engine/
├── Cargo.toml                         Rust workspace manifest
├── crates/ivrato-engine-core/         Portable profiles, constraints, and protocol rules
├── crates/ivrato-engine-ffi/          Narrow UniFFI API for native clients
├── crates/ivrato-engine-bindgen/      Swift and Kotlin binding generator
└── scripts/rust.mjs                   Rustup-aware package command wrapper
```

### Key Files

| File                                                          | Purpose                                | When to modify                                 |
|---------------------------------------------------------------|----------------------------------------|------------------------------------------------|
| `assets/docs/PLAN.md`                                         | Roadmap and hardware feasibility gates | Changing scope or support assumptions          |
| `apps/apple/project.yml`                                      | Apple targets and build settings       | Changing platforms, resources, or dependencies |
| `apps/apple/Sources/App/IvratoApp.swift`                      | SwiftUI entry point                    | Changing app-level scenes                      |
| `packages/IvratoCore/Sources/IvratoCore/DeviceAdapter.swift`  | Adapter discovery boundary             | Changing the device integration contract       |
| `packages/IvratoCore/Sources/IvratoCore/DeviceRegistry.swift` | Adapter aggregation                    | Changing device discovery orchestration        |
| `packages/IvratoCore/Sources/IvratoCore/JobLibrary.swift`     | Local job records and original files   | Changing artifact storage or export            |
| `packages/ivrato-engine/crates/ivrato-engine-core/src/lib.rs` | Portable engine boundary               | Exporting shared device and format rules       |
| `packages/ivrato-engine/crates/ivrato-engine-ffi/src/lib.rs`  | Swift and Kotlin FFI boundary          | Changing native binding records or functions   |
| `apps/apple/Sources/App/AppModel.swift`                       | UI state and job coordination          | Changing how views start and save jobs         |
| `nova.config.json`                                            | Nova identity and generators           | Changing project metadata or generated files   |

## Build and Tooling

### Prerequisites

| Tool     | Version                      | Purpose                                         |
|----------|------------------------------|-------------------------------------------------|
| Xcode    | See `apps/apple/project.yml` | Apple SDKs and app builds                       |
| Swift    | Bundled with Xcode           | Shared package                                  |
| Rust     | Stable via rustup            | Portable profiles, validation, and algorithms   |
| UniFFI   | See Rust workspace manifest  | Generates Swift and Kotlin bindings             |
| XcodeGen | See Apple workspace tooling  | Maintains `Ivrato.xcodeproj` from `project.yml` |
| Node.js  | See root `engines`           | Nova and documentation tooling                  |
| npm      | See root `packageManager`    | JavaScript workspace dependencies               |

### Commands

| Command                                                     | Purpose                                                   |
|-------------------------------------------------------------|-----------------------------------------------------------|
| `npm install`                                               | Install Nova and docs dependencies                        |
| `npm run dev --workspace ivrato-app-apple`                  | Regenerate the Xcode project after changing `project.yml` |
| `./apps/apple/scripts/xcode-test.sh --macos --test-on-host` | Run app-level unit tests on the host Mac                  |
| `./apps/apple/scripts/xcode-test.sh`                        | Run app-level unit tests in an available iOS simulator    |
| `./apps/apple/scripts/xcode-build.sh ios`                   | Build and verify the signed iOS simulator app             |
| `./apps/apple/scripts/xcode-build.sh macos`                 | Build and verify the signed native Mac app                |
| `swift test --package-path packages/IvratoCore`             | Run shared package tests                                  |
| `npm run check --workspace ivrato-package-engine`           | Format, lint, cross-check, and test the Rust engine       |
| `npm run bindings --workspace ivrato-package-engine`        | Generate Swift and Kotlin engine bindings                 |
| `npm run check`                                             | Verify every registered workspace                         |
| `npm run build`                                             | Build every registered workspace                          |

### Environment Variables

No project-specific secret environment variable is required for the scaffold. Signing, App Store IDs, and hardware access need validation before release.

## Workspace Rules

### Workspace Inventory

| Workspace                  | Nova name               | Role    | Policy    |
|----------------------------|-------------------------|---------|-----------|
| `./`                       | `ivrato-project`        | project | freezable |
| `./apps/android`           | `ivrato-app-android`    | app     | trackable |
| `./apps/apple`             | `ivrato-app-apple`      | app     | trackable |
| `./apps/docs`              | `ivrato-docs`           | docs    | freezable |
| `./packages/IvratoCore`    | `ivrato-package-core`   | package | trackable |
| `./packages/ivrato-engine` | `ivrato-package-engine` | package | trackable |

### Do / Don't

- Put portable device profiles, size constraints, protocol encoders, state machines, and deterministic image algorithms in `ivrato-engine`.
- Keep Core Bluetooth, Android Bluetooth and USB APIs, macOS USB access, permissions, storage, purchases, and UI in their native clients.
- Keep existing documents, registries, and job orchestration in `IvratoCore` while each portable rule is deliberately migrated through the narrow UniFFI boundary.
- Represent device support as capability data. Do not hard-code brand checks into shared app navigation or the library.
- Distinguish proposed hardware support from support tested on physical devices.
- Preserve original scan files throughout review and later editing. A new scan may
  discard its original only when the user explicitly selects the documented
  Cropped retention choice before saving.
- Keep the generated Xcode project aligned with `project.yml` by running XcodeGen after target changes.
- Generate `AGENTS.md`, `CLAUDE.md`, and `conventions/*.md` through Nova rather than editing them directly.

## Architecture and Data

### Architecture

- Keep interfaces and application workflows device-neutral.
- Route physical devices through the registry, a device-family adapter, the portable
  protocol engine where practical, and a native transport owned by the platform client.

### Data Flow and Ownership

- Native clients own platform permissions, transport lifecycles, storage, purchases,
  and presentation.
- The Rust engine owns portable profiles, validation, encoders, parsers, and
  deterministic state machines.
- Preserve source scan and print assets while editing; generated derivatives must not
  replace their originals. A newly acquired scan may keep only its derivative when the
  user explicitly selects the documented Cropped retention choice before committing it.

## Project Guardrails

### Security, Privacy, and Secrets

- Hardware diagnostic export must be local and user-initiated and must omit captured
  content by default.
- Never commit signing material, store credentials, device secrets, or user documents.

### Platform and Domain Rules

- Call hardware supported only after its required workflows have been verified on a
  physical device with reviewed evidence.
- Keep Bluetooth, USB, permissions, and other platform APIs in the native clients rather
  than the portable engine.

## Testing and Verification

### Test Strategy

- Test portable rules in Rust, device-neutral application behavior in `IvratoCore`, and
  native integration behavior in the applicable client.
- Keep ordinary automated checks independent of physical hardware; qualification builds
  and evidence provide the hardware verification layer.

### Required Verification

Use the commands under Build and Tooling. Changes must pass every check applicable to
the affected workspaces and platforms.

## Documentation and Ownership

### Documentation Structure

`apps/docs` is the project's scaffolded Docusaurus documentation site. Its configured hostname remains a future deployment target; the GitHub repository exists, but no app listing or hardware support announcement should be inferred from the documentation scaffold.

### Ownership and Maintenance

- `VISION.md` owns product scope, support terminology, and qualification principles.
- `PROJECT_RULES.md` owns implementation boundaries and verification requirements.
- Nova-generated agent and convention files must be refreshed through Nova.

## Publishing and Deployment

### Release Process

Publishing follows the workflows and workspace policies declared by the repository.
Do not announce an application or hardware model until the corresponding release and
qualification requirements are satisfied.

## Additional Project Rules

No additional project rules are currently documented.
