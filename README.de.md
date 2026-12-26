# feduxnet/apps-releases

[English](README.md) · Deutsch

Die Dateien jedes Releases der Planner-Apps, des Urlaubsplaners und des Essensplaners. Sie liegen auf der Seite [Releases](https://github.com/feduxnet/apps-releases/releases), unter Tags wie `meal-planner-v1.2.3`:

| Datei | Was sie ist |
| --- | --- |
| `…-linux-amd64`, `…-linux-arm64`, `…-darwin-amd64`, `…-darwin-arm64` | Der Server für Linux und macOS |
| `…_amd64.deb`, `…_arm64.deb` | Der Server als Debian-Paket |
| `…-app-mac-arm64.zip` | Die App für einen Mac mit Apple-Chip |
| `SHA256SUMS`, `SHA256SUMS.sig` | Die Prüfsummen der Dateien, und ihre Signatur, wenn das Release signiert ist |

Wie du sie mit Homebrew oder apt installierst, steht in [`feduxnet/tap`](https://github.com/feduxnet/tap).

Die Release-Workflows der Apps schreiben die Releases. Sonst liegt hier nur `scripts/check-secrets.sh`, das bei jedem Pull Request jeden Commit nach Schlüsseln, Tokens und Passwörtern durchsucht. Es sieht nicht in die Dateien der Releases.
