# feduxnet/apps-releases

The files of each release of the planner apps, the holiday planner and the meal planner. They are on the page [Releases](https://github.com/feduxnet/apps-releases/releases), under tags like `meal-planner-v1.2.3`:

| File | What it is |
| --- | --- |
| `…-linux-amd64`, `…-linux-arm64`, `…-darwin-amd64`, `…-darwin-arm64` | The server for Linux and macOS |
| `…_amd64.deb`, `…_arm64.deb` | The server as a Debian package |
| `…-app-mac-arm64.zip` | The app for a Mac with Apple silicon |
| `SHA256SUMS`, `SHA256SUMS.sig` | The checksums of the files, and their signature if the release is signed |

To install them with Homebrew or apt, see [`feduxnet/tap`](https://github.com/feduxnet/tap).

The release workflows of the apps write the releases. Nothing else is kept here but `scripts/check-secrets.sh`, which looks through every commit for keys, tokens and passwords on each pull request. What agents keep to is in `AGENTS.md`. It does not look into the files of the releases.
