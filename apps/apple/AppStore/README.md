# App Store Connect Preparation

This folder is the local source of truth for Ivrato's App Store listing and release artwork.

## Current Inventory

| Deliverable                 | Status                | Source or next action                                                                                               |
|-----------------------------|-----------------------|---------------------------------------------------------------------------------------------------------------------|
| App name and bundle ID      | Ready                 | Ivrato and io.cbnventures.ivrato are configured in project.yml.                                                     |
| Listing copy                | Drafted               | Review metadata/en-US.md after the first supported-device matrix is final.                                          |
| Support URL                 | Missing               | Create a public customer-support page outside the documentation before App Store submission.                        |
| Privacy policy URL          | Blocked by deployment | https://ivrato.cbnventures.io/privacy-policy/ builds locally. The public hostname does not currently resolve.       |
| Marketing URL               | Blocked by deployment | https://ivrato.cbnventures.io/ is configured but the public hostname does not currently resolve.                    |
| App privacy answers         | Drafted               | The current app and privacy manifest declare no collection or tracking. Recheck every dependency before submission. |
| App icon                    | Missing               | Create the final 1024 by 1024 source in Icon Composer or an AppIcon asset catalog.                                  |
| iPhone screenshots          | Missing               | Capture one to ten final screens at an accepted 6.9-inch size without transparency.                                 |
| iPad screenshots            | Missing               | Capture one to ten final screens at 2064 by 2752 or 2048 by 2732 portrait, or the landscape equivalents.            |
| Mac screenshots             | Missing               | Capture one to ten final screens at an accepted 16:10 size, such as 2880 by 1800.                                   |
| App preview videos          | Optional              | Decide after screenshots are complete.                                                                              |
| Review contact and notes    | Incomplete            | Add a phone number and final hardware testing instructions in App Store Connect.                                    |
| Age rating and availability | Incomplete            | Complete the current App Store Connect questionnaires before submission.                                            |

## Screenshot Storyboard

Use the finished UI and real output before capturing final screenshots.

1. **One workspace** — Show Create with a supported printer and its device-defined canvases.
2. **Pair hardware** — Show Devices with a real supported printer and clear connection identity.
3. **Design to size** — Show the WYSIWYG editor with a device-specific printable area.
4. **Keep completed work** — Show the Library gallery with print and scan previews.
5. **Review a scan** — Show automatic crop and simple image adjustments after Z300 support is proven on Mac.

The fifth screenshot should be omitted until the scanner path works in the sandboxed release build.

## Release Gate

Do not upload promotional screenshots that imply unsupported hardware. Final copy, screenshots, privacy answers, and review notes should match the exact adapters enabled in the submitted build.

