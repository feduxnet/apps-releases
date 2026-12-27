# feduxnet/apps-releases

[English](README.md) · Deutsch

Die Dateien jedes Releases der Planner-Apps, des Urlaubsplaners und des Essensplaners. Sie liegen auf der Seite [Releases](https://github.com/feduxnet/apps-releases/releases), unter Tags wie `meal-planner-v1.2.3`:

| Datei | Was sie ist |
| --- | --- |
| `…-linux-amd64`, `…-linux-arm64`, `…-darwin-amd64`, `…-darwin-arm64` | Der Server für Linux und macOS |
| `…_amd64.deb`, `…_arm64.deb` | Der Server als Debian-Paket |
| `…-app-mac-arm64.zip` | Die App für einen Mac mit Apple-Chip |
| `SHA256SUMS`, `SHA256SUMS.sig` | Die Prüfsummen der Dateien, und ihre Signatur, wenn das Release signiert ist |

Jedes Release sagt kurz, was sich geändert hat. Ausführlich steht es in der Hilfe der Planer. Sie ist auch **der einzige Ort, der sagt, wie man sie installiert**. Die Hilfe verlangt eine Anmeldung bei GitHub, mit einem Konto, das die Repositories der Planer lesen darf.

| | Was sich in jedem Release geändert hat | Installieren |
| --- | --- | --- |
| Urlaubsplaner | [Releases](https://feduxnet.github.io/holiday-planner-docs/releases/) | [Hilfe](https://feduxnet.github.io/holiday-planner-docs/getting-started/install-the-server/) |
| Essensplaner | [Releases](https://feduxnet.github.io/meal-planner-docs/releases/) | [Hilfe](https://feduxnet.github.io/meal-planner-docs/getting-started/install-the-server/) |

## Container-Images

Den Server gibt es hier auch als Container-Image, für `amd64` und `arm64`. Die Images heißen `ghcr.io/feduxnet/apps-releases/holiday-planner` und `ghcr.io/feduxnet/apps-releases/meal-planner`. `latest` ist das neueste Release; ein Tag wie `v1.2.3` ist genau dieses Release und ändert sich nie. Die Pakete sind vorerst privat: Zum Holen braucht es ein GitHub-Konto, das sie lesen darf. Wie man sie benutzt, steht in der Hilfe, unter [Den Server aktualisieren](https://feduxnet.github.io/meal-planner-docs/server/update-and-logs/).

Der Workflow [`images`](.github/workflows/images.yml) baut für jedes Release ein Image, mit [`scripts/image.sh`](scripts/image.sh): aus den Linux-Binärdateien des Releases, und nur, wenn `SHA256SUMS` mit dem Schlüssel in [`cosign.pub`](cosign.pub) signiert ist und die Binärdateien dazu passen. Ein Release ohne Signatur (`v0.1.1`) bekommt kein Image. Das Image selbst trägt keine Signatur: Ein Podman, dessen Richtlinie unter diesem Namen eine verlangt, lehnt es ab.

Für ein Release, das es schon gibt, lässt er sich von Hand starten (Actions → images → Run workflow), zum Beispiel nach einem fehlgeschlagenen Lauf.

**Der Eigentümer, falls die Images für alle da sein sollen:** Mach jedes Paket öffentlich (Seite des Pakets → Package settings → Change visibility). Das bleibt für alle späteren Versionen so.

`scripts/test.sh` baut die Images der neuesten Releases, startet sie und prüft, dass veränderte Dateien abgelehnt werden. Es braucht `docker` und `gh` und veröffentlicht nichts. Der Workflow [`check`](.github/workflows/check.yml) führt es bei jedem Pull Request aus.

## Neuere Versionen

Dependabot sucht jede Woche nach neueren Versionen der Bibliotheken, Actions und Images. Der Workflow [`dependabot-merge`](.github/workflows/dependabot-merge.yml) mergt seine Pull Requests von selbst, wenn sie nur Minor- und Patch-Versionen anheben und jede Prüfung durchgegangen ist. Eine Major-Version bleibt für einen Menschen oder Agenten offen, ebenso alles, bei dem sich der Workflow nicht sicher ist; sein Lauf sagt, warum. Welche Regeln er befolgt, steht in [`scripts/dependabot-merge.sh`](scripts/dependabot-merge.sh).

## Was hier schreibt

Die Release-Workflows der Apps schreiben die Releases. `scripts/check-secrets.sh` durchsucht bei jedem Pull Request jeden Commit nach Schlüsseln, Tokens und Passwörtern. Es sieht nicht in die Dateien der Releases.

Jeder Pull Request muss die Definition of Done erfüllen, [`.claude/skills/definition-of-done/SKILL.md`](.claude/skills/definition-of-done/SKILL.md): Der Workflow `done` liest seinen Text und sucht nach persönlichen Angaben und Geheimnissen, der Workflow `issues` sieht nach, ob ein neues Issue genug sagt. Was dieses Repository verlangt, steht in [`done.json`](done.json).
