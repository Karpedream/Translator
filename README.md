<div align="center">

<img src="docs/images/hero.png" alt="Translator open from the macOS menu bar, translating Spanish to English" width="800">

<br><br>

<a href="../../releases/latest/download/Translator.dmg"><img src="https://img.shields.io/badge/Download_for_macOS-5B4BE0?style=for-the-badge&logo=apple&logoColor=white" alt="Download for macOS" height="44"></a>

macOS 14 or later · Apple silicon and Intel · English and Spanish · Free and open source

</div>

## Features

- **Always at hand:** click the globe in the menu bar, or press <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>T</kbd> in any app.
- **Closes when you're done:** click anywhere outside to hide it, or keep it open while you copy and paste between apps.
- **Out of the way:** no Dock icon and no extra window.
- **Always current:** new versions install by themselves, or turn that off and check when you like.
- **Private by design:** no analytics or tracking, and only the Google pages it needs load inside the app.

Right-click the globe for more options, including **Close When Clicking Outside** (on by default), **Launch at Login**, **Check for Updates** and **Sign Out and Clear Data**.

## Install

1. [Download **Translator.dmg**](../../releases/latest/download/Translator.dmg) and open it.
2. Drag **Translator** into **Applications**, then open it.
3. The first time, macOS says it can't verify the app, because it isn't notarized by Apple yet.
   Click **Done**, go to **System Settings > Privacy & Security**, and click **Open Anyway**.

Look for the globe in your menu bar. You can see every version on the [releases page](../../releases).

## Build from source

You need Xcode 26 or later.

1. Open `translator.xcodeproj` and choose your team in **Signing & Capabilities**.
2. Press <kbd>⌘</kbd> <kbd>R</kbd> to run or <kbd>⌘</kbd> <kbd>U</kbd> to test. The UI tests control the mouse and
   keyboard, so macOS asks for permission the first time.

To build the installer yourself, run `scripts/make-dmg.sh`.

## Releasing

Push a tag such as `v1.1.0`. GitHub Actions builds the installer, signs the update and publishes both; installed
copies pick it up within a day.

Updates are signed with a Sparkle key kept in the maintainer's keychain (account `com.generickle.translator`) and in
the `SPARKLE_PRIVATE_KEY` repository secret. Back it up: without it, installed copies can't be updated.

## Contributing

Issues and pull requests are welcome. Please open pull requests against `develop`.

## Privacy and license

The app collects nothing; what you translate goes directly to Google. See the [privacy policy](docs/PRIVACY.md).

Released under the [MIT License](LICENSE). Not affiliated with or endorsed by Google.
