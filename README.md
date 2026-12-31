<img src="docs/icon.png" width="80" alt="Site Hours app icon">

# Site Hours

Set a weekly schedule for websites on your Mac. Block news during work, your inbox after hours or any site all week. Quit the editor and macOS handles the switch.

[Try the interactive demo](https://podluck.github.io/site-hours/) · [Download the Mac preview](https://github.com/podluck/site-hours/releases/download/v1.0.0/Site-Hours-1.0.0-macOS.zip) · [Release notes and checksum](https://github.com/podluck/site-hours/releases/tag/v1.0.0)

**[Sponsor Site Hours](https://podluck.github.io/site-hours/#sponsor)** · Our $99 goal covers one year in the Apple Developer Program so we can sign the app and submit it to Apple for notarization. Site Hours stays free and open source.

## Get started

This preview targets macOS 14 or later and includes Apple silicon and Intel executables. The app is ad-hoc signed. It has **no Developer ID signature or Apple notarization**. macOS may block a downloaded copy. Read [Apple’s guidance](https://support.apple.com/en-us/102445) before deciding whether to run it. You can also build from source.

1. Download the ZIP and SHA256SUMS.txt from the same release. From the download directory, run `shasum -a 256 -c SHA256SUMS.txt` to check the archive for corruption.
2. Extract **Site Hours.app**, move it to Applications and open it. All three lists start empty.
3. Choose your workdays and local hours. If the end time is earlier than the start, the shift continues into the next day.
4. Choose a list, enter a domain or URL and press Return. Use the three dots to move a website. Select **Enable schedule** and approve the macOS administrator prompt. Use **Save changes** or ⌘S for subsequent edits.

| List | When the site is blocked |
| --- | --- |
| Work hours | During the selected shift on workdays |
| Off hours | Outside that shift, including days off |
| Always | All week |

## Before enabling

**Rules affect all users on the Mac.** Each entry covers the entered hostname and its www form. Add other subdomains separately. Pasting a URL blocks the host, including other pages on it. Some apps, network proxies, cached pages or existing connections may be unaffected. Use Site Hours for managing distractions. It cannot guarantee that a website is inaccessible.

The editor has no accounts, analytics or cloud sync. It writes the schedule to a system-readable launchd plist on your Mac. Other local users can read those settings. The website preview uses sample domains and keeps edits only in memory. It does not change your computer.

## Background service and removal

macOS requests admin approval on save. The installer places the script and an initial hosts backup in the root-only folder `/Library/Application Support/Site Hours` and registers `/Library/LaunchDaemons/app.sitehours.scheduler.plist`. The service runs at startup, at the selected times and every minute for missed changes. It updates a marked section of `/etc/hosts` and refreshes the system DNS cache when rules change. No app needs to stay open.

To stop blocking, choose **Site Hours → Remove Schedule…**, confirm and approve the prompt. This removes the marked rules, service, lists and private service directory. You can then delete the app. If you already deleted it, download the app again to access that menu.

## Build from source

Use a Mac with recent Xcode Command Line Tools, the macOS SDK, Swift and system Perl. The build uses no third-party packages.

```sh
git clone https://github.com/podluck/site-hours.git
cd site-hours
./Test.command
./Build.command
open ".build/Site Hours.app"
```

Tests check parsing, weekly and overnight timing, and applying and removing rules on a temporary file. They don't install the service or edit your hosts file. The build produces a locally signed Universal app. Review the [Swift editor](App), [installer and scheduling code](Engine) and [static demo](docs).

[MIT license](LICENSE)
