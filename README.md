# Electa Applications — Download Portal

This repository hosts the public download page for the Electa desktop applications.  
It is published via **GitHub Pages** at the URL configured in the repository settings.

The site is built with [Jekyll](https://jekyllrb.com/) using the [Minimal](https://github.com/pages-themes/minimal) remote theme.

---

## Repository structure

```
├── .circleci/           # Pipeline that publishes Trustee Application releases (not part of the site)
├── _config.yml          # Jekyll site configuration (title, theme, etc.)
├── _data/
│   └── trustee_app.yml  # Trustee Application versions and download links, newest first
├── _layouts/            # Layout overrides (currently empty — using theme defaults)
├── _sass/               # Custom SCSS partials
├── assets/
│   ├── css/style.scss   # SCSS entry point (compiles to style.css)
│   └── img/             # Logo and other images
├── index.md             # Main page content (rendered by Jekyll)
├── keys-app/            # Keys Application installers
├── trustee-app/         # Trustee Application installers
├── Gemfile              # Ruby dependencies (for local preview)
└── README.md            # ← You are here
```

---

## Publishing a new app version

### Trustee Application

The page lists the versions in [`_data/trustee_app.yml`](_data/trustee_app.yml), newest first: the
first entry is the latest release, the rest are under "Older versions".

Releasing `vX.Y.Z` in [aion-dk/rustee-app](https://github.com/aion-dk/rustee-app) publishes it here
automatically: once its release workflow has attached the signed installers to the rustee-app release,
it starts this repository's CircleCI pipeline, which runs
[`.circleci/publish_trustee_app.sh`](.circleci/publish_trustee_app.sh):

1. downloads the installers from the rustee-app release, checks them against its `SHA256SUMS`, and
   checks that the Windows installer is signed with Lumi's code signing certificate;
2. creates the draft GitHub Release `trustee-app-vX.Y.Z` with them;
3. adds the version at the top of `_data/trustee_app.yml` on `er`;
4. publishes the release, with its tag on that commit.

To publish a version by hand, or add a download CI doesn't build (macOS, for now):

1. Create the GitHub Release `trustee-app-vX.Y.Z`, or edit the existing one, and upload the installers
   with these names:

   | Platform | Pattern                                         |
   |----------|-------------------------------------------------|
   | Windows  | `Trustee.Application_<version>_x64-setup.exe`   |
   | macOS    | `Trustee.Application_<version>_universal.dmg`   |

2. Add the version at the top of `_data/trustee_app.yml`, or add the platform to its entry. Leave out
   a platform without a download; the page shows it as not available.

   ```yaml
   - version: "X.Y.Z"
     windows: https://github.com/aion-dk/apps/releases/download/trustee-app-vX.Y.Z/Trustee.Application_X.Y.Z_x64-setup.exe
     macos: https://github.com/aion-dk/apps/releases/download/trustee-app-vX.Y.Z/Trustee.Application_X.Y.Z_universal.dmg
   ```

3. Commit and push to `er`:

   ```bash
   git add _data/trustee_app.yml
   git commit -m "Add Trustee Application vX.Y.Z"
   git push
   ```

#### How the pipeline is set up

- **Trigger:** the CircleCI project has a GitHub App pipeline using `.circleci/config.yml`, with a
  single trigger: a custom webhook on the `er` branch. It has no GitHub trigger, so pushes don't start
  it. rustee-app's release workflow calls the webhook with `{"trustee_app_version": "X.Y.Z"}`; the
  webhook URL, which includes its secret, is `APPS_PUBLISH_WEBHOOK_URL` in the `trustee-app-release`
  context.
- **GitHub access:** a GitHub App installed on rustee-app and this repository, with read and write
  access to contents. Its App ID and private key (base64-encoded) are `GITHUB_APP_ID` and
  `GITHUB_APP_PRIVATE_KEY` in the `trustee-app-release` context. The pipeline narrows them to a token
  that can only read rustee-app and one that can only write this repository.
- **Context restrictions:** restrict `trustee-app-release` to the rustee-app and apps projects, not to
  security groups: webhook-triggered pipelines can't use security-group-restricted contexts.

### Keys Application

Update its section in `index.md`, then commit and push to `er`.

GitHub Pages rebuilds the site on every push to `er`. It typically takes 1–2 minutes for changes to appear.

---

## Local preview

To preview the site locally before pushing:

```bash
# Install dependencies (first time only)
bundle install

# Serve locally
bundle exec jekyll serve
```

Then open [http://localhost:4000](http://localhost:4000).

> **Note:** `Gemfile.lock` is git-ignored because GitHub Pages uses its own pinned dependency versions.


