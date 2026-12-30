# Releasing

This file is for the maintainer. It explains how to put the code on GitHub and how a closed beta reaches
CurseForge.

## 1. The repository on GitHub (once)

1. On GitHub create a new repository named `karma-of-warcraft`. **Do not** let GitHub add a README, a licence or a
   `.gitignore`: they are already here. Visibility: *Private* is fine during the closed beta (see "Closed beta"
   below); switch to *Public* at any time in *Settings > General > Danger Zone*.
2. In this folder:
   ```
   git init -b main
   git add .
   git commit -m "Karma of Warcraft 0.20.0"
   git remote add origin https://github.com/<your-user>/karma-of-warcraft.git
   git push -u origin main
   ```
   The libraries are not committed (`Libs/` is in `.gitignore`): the packager adds them when it builds a release.
3. Check the first run of the **Check** workflow (*Actions* tab). It checks the Lua syntax, that every string is
   translated, and builds the package without uploading it. A failure in the packaging step usually means that one of
   the library addresses in `.pkgmeta` is wrong: fix the address and push again. The built package is attached to the
   run as an artifact (*KarmaOfWarcraft-build*) and can be installed for a first test.
4. Repository settings worth doing: a short description, the topics `world-of-warcraft`, `wow-addon`, `lua`,
   `wow-forever`, and *Settings > Branches* > protect `main` once other people contribute.
5. Put your name in the licence notices if you want (GPL-3.0 is already in `LICENSE`).

## 2. The project on CurseForge (once)

1. Sign in at <https://www.curseforge.com/> and open the author console (*Create a project*). Game: World of Warcraft.
   Take name, summary and description from `docs/CURSEFORGE.md`. Logo: `branding/KarmaOfWarcraft_logo_512.png`.
   License: GPL-3.0. Source code link: your GitHub repository.
2. The **project ID** (1898809) is already in `KarmaOfWarcraft.toc` (`## X-Curse-Project-ID`).
3. Create an API token (your CurseForge account, *API tokens*) and save it in GitHub as a repository secret named
   `CF_API_KEY` (*Settings > Secrets and variables > Actions > New repository secret*).
   The `GITHUB_TOKEN` of the release workflow needs no setup.

## 3. Publishing a beta

Automatic way (normal):

1. In a branch, raise the version in `KarmaOfWarcraft.toc` (`## Version:`) and write the changes in `CHANGELOG.md`.
2. Open a pull request, wait for the **Check** workflow to be green and merge it.
3. The merge changes the `.toc` on `main`, so the **Release** workflow makes the tag `<version>-beta` (for example
   `0.28.4-beta`), builds `KoW-0.28.4-beta.zip` with the libraries, creates the GitHub release and uploads the file to
   CurseForge. If that tag already exists nothing happens: raise the version for a new file.
4. The **Delete merged branch** workflow removes the branch of the pull request.

When the addon leaves beta, change `AUTO_CHANNEL: beta` to `release` at the top of `.github/workflows/release.yml`.
Tags made by the workflow do not start other workflows (a GitHub rule), so it starts the build itself as a run on the new tag
(the packager refuses to build a branch run whose commit already has a tag).

By hand (a second build of the same version): create a release in the GitHub web page, or tag the commit with a name
that starts with the version of the `.toc`; a tag containing `beta` or `alpha` is marked as such on CurseForge:
```
git tag 0.20.0-beta2
git push origin 0.20.0-beta2
```
The run log in the *Actions* tab lists what the workflow did.

### If the upload to CurseForge does not work

The packager finds the game version of the file from `## Interface: 16001` in the `.toc`. I could not check whether
CurseForge already knows this number as a WoW: Forever version. If the run says that it found no matching game
version, build the zip with the workflow (or `python3 tools/build_zip.py`, which has no libraries) and upload it by hand
from the project's *Files* page, choosing the Forever game version and the release type *Beta*.

## Closed beta

CurseForge has no private mode for add-on projects: once a project is approved and a file is uploaded, the page and
the file are public. What you control:

- **Release type.** A file marked *Beta* (or *Alpha*) is not installed by the CurseForge app unless the user chooses
  to receive those files. A normal user who finds the page installs nothing by accident, and the page can say
  "closed beta" in the first lines (see `docs/CURSEFORGE.md`).
- **Not advertising.** Tell testers the page address privately.
- **Private distribution.** If you do not want any public page yet, keep the GitHub repository *Private*, add the
  testers as collaborators (*Settings > Collaborators*) and send them the zip from the *Releases* page, or the
  `KarmaOfWarcraft-build` artifact. Testers copy the folder `KarmaOfWarcraft` into `Interface/AddOns` of the Forever
  client (see the README). The addon code is plain Lua in the zip, as the Blizzard add-on policy requires.

CurseForge's *Testers page* exists for games, not for add-ons, so it cannot be used for this.

## Blizzard's UI add-on policy

The policy asks that add-ons are free, with code that anyone can read, without advertisements or donation requests
in the game, that they follow the Terms of Use, and that they do not harm other players or the servers (the policy
names excessive chat use). The addon is free and GPL, has no advertisements, and sends few messages: one at most per
second, with receiver limits (see "How sharing works" in the README). Blizzard can disable any add-on feature.

## Announcement in Discord (optional)

After the package is published, the Release workflow can post the announcement of the version in the `release-notes`
channel of the Discord server. It uses a **webhook** of that channel: no bot and nothing running anywhere.

Set up once:
1. In Discord: channel `release-notes` > *Edit channel* > *Integrations* > *Webhooks* > *New Webhook* > *Copy Webhook URL*.
2. In GitHub: *Settings* > *Secrets and variables* > *Actions* > *New repository secret*, name `DISCORD_RELEASE_WEBHOOK`,
   value the address copied above. Never write it in a file or in a chat: whoever has it can post in that channel.

Without the secret the step is skipped. A failure of Discord does not make the release fail.

What is posted: the text of `docs/announce/<version>.md` if the file exists (a short note for testers, written in the
same pull request that raises the version), otherwise the section of that version in `CHANGELOG.md`. To see the
message without sending it: `python tools/discord_announce.py --version 0.29.4 --tag 0.29.4-beta --print`.
The announcement is posted on every run of a tag: running the workflow again for the same tag posts it again.

## The CurseForge description

CurseForge has no way to change the description of a project from the outside (the upload API only handles files),
so it is pasted by hand on the project page. The text to paste is `docs/CURSEFORGE.md`.

- The file is kept up to date with every significant change, beta or not, so nothing is lost.
- The page on CurseForge is updated only for a **release** version, not for betas.
- Before a release, compare `docs/CURSEFORGE.md` with the text last pasted on CurseForge. If it changed, paste the new
  one and say in the pull request which parts are new.
