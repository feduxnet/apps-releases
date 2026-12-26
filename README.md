# feduxnet/apps-releases

English · [Deutsch](README.de.md)

The files of each release of the planner apps, the holiday planner and the meal planner. They are on the page [Releases](https://github.com/feduxnet/apps-releases/releases), under tags like `meal-planner-v1.2.3`:

| File | What it is |
| --- | --- |
| `…-linux-amd64`, `…-linux-arm64`, `…-darwin-amd64`, `…-darwin-arm64` | The server for Linux and macOS |
| `…_amd64.deb`, `…_arm64.deb` | The server as a Debian package |
| `…-app-mac-arm64.zip` | The app for a Mac with Apple silicon |
| `SHA256SUMS`, `SHA256SUMS.sig` | The checksums of the files, and their signature if the release is signed |

Each release says in short what changed. In full it is in the planners' help, which is also **the only place that says how to install them**. The help asks you to sign in with GitHub, with an account that may read the planners' repositories.

| | What changed in each release | Installing |
| --- | --- | --- |
| Holiday planner | [Releases](https://feduxnet.github.io/holiday-planner-docs/en/releases/) | [Help](https://feduxnet.github.io/holiday-planner-docs/en/getting-started/install-the-server/) |
| Meal planner | [Releases](https://feduxnet.github.io/meal-planner-docs/en/releases/) | [Help](https://feduxnet.github.io/meal-planner-docs/en/getting-started/install-the-server/) |

## Container images

The server is also here as a container image, for `amd64` and `arm64`. The images are called `ghcr.io/feduxnet/apps-releases/holiday-planner` and `ghcr.io/feduxnet/apps-releases/meal-planner`. `latest` is the newest release; a tag like `v1.2.3` is that release and never changes. The packages are private for now: fetching them needs a GitHub account that may read them. How to use them is in the help, under [Update the server](https://feduxnet.github.io/meal-planner-docs/en/server/update-and-logs/).

The workflow [`images`](.github/workflows/images.yml) builds an image for each release, with [`scripts/image.sh`](scripts/image.sh): from the release's own Linux binaries, and only if `SHA256SUMS` is signed with the key in [`cosign.pub`](cosign.pub) and the binaries fit it. A release without a signature (`v0.1.1`) gets no image. The image itself carries no signature: a Podman whose policy asks for one under this name refuses it.

It can be started by hand for a release that is there already (Actions → images → Run workflow), for instance after a run that failed.

**The owner, if the images shall be there for everybody:** make each package public (the package's page → Package settings → Change visibility). It stays so for all later versions.

`scripts/test.sh` builds the images of the newest releases, starts them and checks that changed files are refused. It needs `docker` and `gh`, and publishes nothing. The workflow [`check`](.github/workflows/check.yml) runs it on every pull request.

## Newer versions

Dependabot looks for newer versions of the libraries, actions and images every week. The workflow [`dependabot-merge`](.github/workflows/dependabot-merge.yml) merges its pull requests by itself if they raise only minor and patch versions and every check went through. A major version stays open for a person or an agent, and so does everything the workflow is not sure about; its run says why. Which rules it follows is in [`scripts/dependabot-merge.sh`](scripts/dependabot-merge.sh).

## What writes here

The release workflows of the apps write the releases. `scripts/check-secrets.sh` looks through every commit for keys, tokens and passwords on each pull request. It does not look into the files of the releases.

Every pull request is held to the definition of done, [`.claude/skills/definition-of-done/SKILL.md`](.claude/skills/definition-of-done/SKILL.md): the workflow `done` reads its text and looks for personal information and secrets, the workflow `issues` looks whether a new issue says enough. What this repository asks for is in [`done.json`](done.json).
