# Freva authentication themes

Keycloak login and account themes for DKRZ and Freva.

[Compare themes](#theme-gallery) · [Install hooks](#contributor-setup) ·
[Start Keycloak](#start-keycloak) · [Deploy a release](#deployment)

## Theme gallery

Compare the same screen in DKRZ and Freva. These screenshots come from
Keycloak 26.8.3. The [live gallery](https://freva-org.github.io/freva-auth-template/)
shows the latest successful run on `main`.

| Screen | DKRZ | Freva |
| --- | --- | --- |
| Login | [Light](docs/gallery/dkrz-light-login.webp) · [Dark](docs/gallery/dkrz-dark-login.webp) | [Light](docs/gallery/freva-light-login.webp) · [Dark](docs/gallery/freva-dark-login.webp) |
| Sign up | [Light](docs/gallery/dkrz-light-register.webp) · [Dark](docs/gallery/dkrz-dark-register.webp) | [Light](docs/gallery/freva-light-register.webp) · [Dark](docs/gallery/freva-dark-register.webp) |
| Forgot password | [Light](docs/gallery/dkrz-light-reset.webp) · [Dark](docs/gallery/dkrz-dark-reset.webp) | [Light](docs/gallery/freva-light-reset.webp) · [Dark](docs/gallery/freva-dark-reset.webp) |
| Device code | [Light](docs/gallery/dkrz-light-device.webp) · [Dark](docs/gallery/dkrz-dark-device.webp) | [Light](docs/gallery/freva-light-device.webp) · [Dark](docs/gallery/freva-dark-device.webp) |
| Consent | [Light](docs/gallery/dkrz-light-consent.webp) · [Dark](docs/gallery/dkrz-dark-consent.webp) | [Light](docs/gallery/freva-light-consent.webp) · [Dark](docs/gallery/freva-dark-consent.webp) |
| Device denied | [Light](docs/gallery/dkrz-light-denied.webp) · [Dark](docs/gallery/dkrz-dark-denied.webp) | [Light](docs/gallery/freva-light-denied.webp) · [Dark](docs/gallery/freva-dark-denied.webp) |
| Device approved | [Light](docs/gallery/dkrz-light-approved.webp) · [Dark](docs/gallery/dkrz-dark-approved.webp) | [Light](docs/gallery/freva-light-approved.webp) · [Dark](docs/gallery/freva-dark-approved.webp) |
| Update profile | [Light](docs/gallery/dkrz-light-profile.webp) · [Dark](docs/gallery/dkrz-dark-profile.webp) | [Light](docs/gallery/freva-light-profile.webp) · [Dark](docs/gallery/freva-dark-profile.webp) |
| Update password | [Light](docs/gallery/dkrz-light-password.webp) · [Dark](docs/gallery/dkrz-dark-password.webp) | [Light](docs/gallery/freva-light-password.webp) · [Dark](docs/gallery/freva-dark-password.webp) |
| Account console | [Light](docs/gallery/dkrz-light-account.webp) · [Dark](docs/gallery/dkrz-dark-account.webp) | [Light](docs/gallery/freva-light-account.webp) · [Dark](docs/gallery/freva-dark-account.webp) |
| Logout | [Light](docs/gallery/dkrz-light-logout.webp) · [Dark](docs/gallery/dkrz-dark-logout.webp) | [Light](docs/gallery/freva-light-logout.webp) · [Dark](docs/gallery/freva-dark-logout.webp) |

## Contributor setup

**Install the pre-commit hooks once per clone.** They are required for
contributions. With `uv` installed, run the following from the repository
root. Skip the first command if you already have `pre-commit` on your PATH.

```bash
uv tool install pre-commit
pre-commit install
pre-commit run readme --all-files
```

Edit [README.md](README.md) to change the guide. The hook regenerates
[README.html](README.html) when you stage changes to the Markdown, the
renderer, its template, the Freva logo or the gallery images. If the hook
updates the HTML, it stops the commit so you can review the output.
Run `git add README.html` and retry the commit. Unrelated commits skip
this hook.

To regenerate the HTML or run the same read-only check as CI, use

```bash
uv run --script scripts/readme.py
uv run --script scripts/readme.py --check
```

The HTML includes the screenshots for offline viewing. To refresh them,
run `just ci` and copy the full-size WebP files from
`dist/gallery/latest/img/` to `docs/gallery/`. Leave out the
`-thumb.webp` files. Update the version and links in the Markdown gallery,
then regenerate the HTML. The hook needs no running Keycloak instance.

Run `just` in the repository root to list the six recipes.

| Group | Commands |
| --- | --- |
| [Dev](#dev) | `just dev` starts Keycloak and Mailpit behind Caddy. Use `just flow` to test a theme, `just logs` to follow the server and `just down` to remove the instance. |
| [Release / CI](#release--ci) | Run `just ci` to reproduce GitHub checks or `just release TAG` to build local archives from a Git tag. |

On Linux, install `just`, Bash, Git, GNU coreutils and tar, zip and unzip.
For local Keycloak and browser tests, also install Docker or Podman, curl,
Node.js and `uv`. The recipes use `uv` to run Python 3.12 and the test tools.
Chromium needs its host system libraries. Set `CONTAINER_ENGINE=podman`
to prefer Podman when both engines are installed.

## Dev

### Start Keycloak

Use the version running in production. Omitting the version selects `latest`.
Caddy runs as a container alongside Keycloak and Mailpit. Both web interfaces
share **one loopback HTTP port**. The example uses port 8180.

```bash
export KC_VERSION=26.8.3
export KC_PORT=8180
just dev "$KC_VERSION"
```

Edit templates and styles under `themes/` and refresh the browser. The
container mounts the checkout read-only and disables theme caching.
Use `just logs` in another terminal. Press Ctrl-C to stop following logs.

| Service | Example URL | Username / password |
| --- | --- | --- |
| Admin console | [Admin](http://kc.localhost:8180/admin/) | `admin` / `admin` |
| DKRZ | [test-dkrz](http://kc.localhost:8180/realms/test-dkrz/account/) | `test@example.org` / `test` |
| Freva | [test-freva](http://kc.localhost:8180/realms/test-freva/account/) | `test@example.org` / `test` |
| Captured mail | [Mailpit](http://mail.localhost:8180/) | No login |

Set `KC_PORT` once for both addresses. The default is 8080. Open the
hostnames printed by `just dev`. Caddy rejects requests to bare
`localhost` and other unrecognised hosts. The old `MAILPIT_PORT`
setting is no longer used.

[The Caddyfile](scripts/test/Caddyfile) routes `kc.localhost` to Keycloak
and `mail.localhost` to Mailpit. The three containers share a network
namespace. Only Caddy's listener is published on the host. SMTP and both
upstream HTTP listeners stay internal. Keycloak uses its external URL for
OIDC discovery, browser redirects and invitation links. The CLI's temporary
callback on localhost:53100 is separate.

Modern browsers resolve these local names automatically. The recipes also
work when the system resolver cannot resolve them. For example, to check
the issuer from a shell without adding hosts entries, run

```bash
curl --noproxy '*' --resolve "kc.localhost:${KC_PORT:-8080}:127.0.0.1" \
  "http://kc.localhost:${KC_PORT:-8080}/realms/test-dkrz/.well-known/openid-configuration"
```

This setup uses a disposable H2 database and synthetic realms. Production
LDAP, TLS termination and custom authentication flows are outside its scope.
`just ci` still connects directly to each temporary Keycloak, as GitHub does.

### Exercise a theme

Use `dkrz` (default) or `freva` as the last argument. The commands discover
the running instance's port automatically.

| Command | What to check |
| --- | --- |
| `just flow invite dkrz` | Open the new message in Mailpit and follow the account update link in a private window. |
| `just flow device dkrz` | Follow the device link, sign in, approve access and wait for the CLI to finish. |
| `just flow code freva` | Complete browser login with PKCE. Keep port 53100 free for the callback. |
| `just flow logout freva` | Open the printed URL in the same browser profile, confirm logout and revisit the account page. It should ask you to sign in again. |
| `just flow smoke freva` | Run repeatable Chromium tests in light and dark mode. Inspect `test-screenshots/manual/`. |

**Invitations.** Check that the confirmation page lists Update Profile,
Verify Profile, Verify Email and Update Password. Select **Click here to
proceed** and complete both forms. Try **Add value** on the `home` field.
Keycloak can ask for profile and password in either order and may satisfy
verification without a separate screen. Each invitation creates a fresh user.

**Realm settings.** Registration, password reset, Remember me, passkeys,
email as username, login with email and email verification are enabled.
Duplicate emails are disabled. The shared user is already verified. Use a
fresh address for sign-up and password recovery to preserve the test password.
The `frevaLocalLinks=true` realm attribute keeps those links local. Other
realms keep the URLs configured in `theme.properties`.

**Public client.** Both realms have a `theme-test` client with consent,
device authorization and authorization code with PKCE (S256). Its only
callback is `http://localhost:53100/callback`. The recipes run
`py-oidc-auth-client` via `uv run` with a temporary token cache. For manual
code entry, open [DKRZ device login](http://kc.localhost:8180/realms/test-dkrz/device)
or [Freva device login](http://kc.localhost:8180/realms/test-freva/device)
and enter the terminal code.

**Smoke tests.** Chromium opens registration and recovery forms, tries an
invalid device code, checks denial returns `access_denied`, approves a fresh
request and checks the email returned by UserInfo. It also checks login with
Remember me and confirms logout ends the browser session. These checks leave
the first-login users untouched and send no mail.

**Run `just down` to remove this checkout's containers, test users and inbox.**
Do this before switching between live edits and a packaged JAR.

## Release / CI

### Run the GitHub checks locally

```bash
just ci           # Full matrix from .github/workflows/test.yml
just ci 26.8.3    # Optional shortcut for one Keycloak image
```

| GitHub workflow | Local steps | Where to look |
| --- | --- | --- |
| [test.yml](.github/workflows/test.yml) | Check README.html against README.md and the gallery. | `uv run --script scripts/readme.py --check` |
| [preview.yml](.github/workflows/preview.yml) | Render the static HTML preview with Node.js. | `preview-build/index.html` |
| [test.yml](.github/workflows/test.yml) | Check parent themes and empty templates, build the test JAR and tarball, print the JAR descriptor. | `dist/freva-auth-themes-test.*` |
| [test.yml](.github/workflows/test.yml) | Start a fresh Keycloak per version with only the JAR. Create realms, run Playwright, check logs and remove each container. | `test-screenshots/<version>/run-*/` |
| [test.yml](.github/workflows/test.yml) | Generate a local gallery after successful tests. | `dist/gallery/latest/index.html` or `dist/gallery/<version>/index.html` |

The full run reads `latest`, `26.4`, `26.6` and `26.8` from the workflow.
It runs them sequentially and reports failures together. Each run prints
its own output directory. The `current` link points to the last successful
run for that version. Open the gallery directly in a browser.

CI runs the smoke checks for every theme and also checks branding, passkey
links, recovery after a wrong password, first-login profile and password
changes, and the account console. Only GitHub uploads artifacts and publishes
the gallery to GitHub Pages after a successful run on `main`.

### Build a tagged release

```bash
TAG=v2612.0.0
just release "$TAG"
```

Like [release.yml](.github/workflows/release.yml), this uses the current
build scripts and reads `themes/` from the specified Git tag. If the tag
is missing, fetch it with `git fetch origin tag "$TAG"` or create a local
test tag on the intended commit. Uncommitted edits are excluded. The recipe
does not create or push tags, publish releases or upload files.

Inspect `dist/release-2612.0.0/` for the versioned JAR and tarball, the
stable copies `freva-auth-themes.jar` and `freva-auth-themes.tar.gz`, and
`SHA256SUMS`. The recipe verifies the archives and checksums locally.

### Test the release JAR

Use the production Keycloak version and the tag you built. The first
command removes any previous development instance and its inbox.

```bash
just down
KC_VERSION=26.8.3
TAG=v2612.0.0
JAR="dist/release-${TAG#v}/freva-auth-themes.jar"
just dev "$KC_VERSION" "$JAR"
just flow smoke dkrz
just flow smoke freva
just flow invite dkrz
just flow invite freva
```

With a JAR argument, `just dev` copies the file, prints its SHA-256 digest
and starts Keycloak with normal theme caching. Further edits to the checkout
have no effect on the running instance. Complete both invitations in Mailpit,
then run `sha256sum "$JAR"` and `just down`.

Give the operator the tested JAR or a pinned release URL, the digest and
the Keycloak version. If the published asset has a different digest, repeat
the test with the downloaded file before deployment.

## Themes

Each theme has a `login/` directory and an `account/` directory.

| Theme   | Purpose                                         |
|---------|-------------------------------------------------|
| `dkrz`  | Shared templates, stylesheets and photos. The login theme inherits built-in forms from Keycloak’s `base` theme. |
| `freva` | Freva branding on top of `dkrz` (`parent=dkrz`). Only properties, logo, favicon and colours. |

## Deployment

Every [release](https://github.com/freva-org/freva-auth-template/releases)
comes with the themes in two formats. Both contain **all** themes, so a
child theme (e.g. `freva`) always comes with its parent (`dkrz`). Pick
one of the options below. The paths assume a standard installation in
`/opt/keycloak`.

| File | Goes into | Good for |
|------|-----------|----------|
| `freva-auth-themes.jar` | `providers/` | Production deployments with one file |
| `freva-auth-themes.tar.gz` | `themes/` | If you prefer plain folders you can look into |

Each release also has versioned copies (`freva-auth-themes-<version>.jar`,
`.tar.gz`) and a `SHA256SUMS` file.

### Option A: JAR in `providers/`

Verify the SHA-256 digest against the one recorded during the
[candidate test](#test-the-release-jar). From the directory
containing the tested JAR, install it under the same name on each update.

```bash
sha256sum freva-auth-themes.jar
install -m 0644 freva-auth-themes.jar /opt/keycloak/providers/freva-auth-themes.jar
```

Move any older `dkrz` or `freva` folders out of `/opt/keycloak/themes/` so
they cannot shadow the JAR. For an optimized installation, run
`/opt/keycloak/bin/kc.sh build` with the deployment's usual build options
before restarting Keycloak. For a container, see [Docker / Podman](#docker--podman).

### Option B: folders in `themes/`

Extract the release archive into a fresh staging directory.

```bash
staging=$(mktemp -d)
tar xzf freva-auth-themes.tar.gz -C "$staging"
```

Replace the complete `dkrz` and `freva` directories under
`/opt/keycloak/themes/` with the staged directories and restart Keycloak.
Extracting over an old installation can leave deleted templates in place
and hide forms inherited from Keycloak.

### Option C: from a git clone (theme development)

```bash
cd /opt/keycloak/themes
git clone https://github.com/freva-org/freva-auth-template
freva-auth-template/scripts/link-themes.sh
```

`link-themes.sh` links every theme from the clone into the themes
directory, so `git checkout <tag>` plus a restart updates them. Run it
again when a new theme is added to the repository.

### Docker / Podman

Mount the tested file or directory into the container. For example, in Compose use the following volume mapping.

```yaml
volumes:
  - ./freva-auth-themes.jar:/opt/keycloak/providers/freva-auth-themes.jar:ro
  # or, for option B:
  # - ./themes:/opt/keycloak/themes:ro
```

Recreate the container after replacing a bind-mounted JAR. If the JAR is
baked into an optimized image, rebuild the image with the tested JAR in
`providers/` before the Keycloak build step, then deploy that image.

### Activating the themes

After the restart, pick a theme per realm under **Realm settings → Themes**
(*Login theme* and *Account theme*). Clients can override the login theme
under **Clients → (client) → Login settings → Login theme**. If a client
still shows an old theme, check there.

## Adding a theme for another service

1. Create `themes/<name>/login/theme.properties` with `parent=dkrz` and
   override `brandName`, `brandTitle`,
   `brandLogo`, `brandFavicon`, `brandAccent`, `brandAccentHover`,
   `brandAccentSoft`, `brandAccentRing`, `heroTitle`, `heroSubtitle`,
   `supportEmail`, `termsUrl`, `passwordResetUrl`, `registerUrl`.
   Anything you leave out comes from `themes/dkrz/login/theme.properties`.
2. Put the logo and favicon in `themes/<name>/login/resources/img/`.
3. For the account console, create `themes/<name>/account/theme.properties`
   with `parent=dkrz`, `logo`, `favIcon`, `title` and
   `styles=css/account.css css/brand.css`, and a `resources/css/brand.css`
   that sets the `--brand-*` colour variables (see `themes/freva`).

Only copy a template (`*.ftl`) into a child theme if its layout really has
to differ. Keycloak uses the child's file and falls back to `dkrz` for the
rest.

## Passkeys

The login page shows a "Sign in with Passkey" button and a link to set one up
once passkeys are enabled in **Authentication → Policies → WebAuthn
Passwordless Policy** (Keycloak 26.4 or newer). Nothing changes while they
are disabled.
