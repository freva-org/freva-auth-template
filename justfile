# freva-auth-template | run from the repository root with just
# Linux, Bash, GNU tar, zip/unzip, Node.js, curl, uv and Docker or Podman.
# CONTAINER_ENGINE=podman KC_PORT=8180 just up
# KC_PULL=missing just ci   # reuse cached Keycloak images if available
set shell := ["bash", "-euo", "pipefail", "-c"]

export ENGINE := env_var_or_default("CONTAINER_ENGINE", `if command -v docker >/dev/null; then echo docker; else echo podman; fi`)
export DEV_LABEL := "org.freva.theme-checkout=" + justfile_directory()
pw := "uv run --isolated --python 3.12 --with playwright python"
versions := "latest 26.4"

# List available recipes.
default:
    @{{ quote(just_executable()) }} --list

# Check parent themes using the same script as CI.
check:
    sh scripts/check-parents.sh

# Build the test JAR and tarball in dist/ and print the JAR descriptor.
build: check
    THEMES_REPO="$PWD" sh scripts/build-jar.sh test dist
    tar czf dist/freva-auth-themes-test.tar.gz -C themes --owner=0 --group=0 --mode='a+rX' --sort=name .
    unzip -p dist/freva-auth-themes-test.jar META-INF/keycloak-themes.json

# Render the approximate HTML previews without starting Keycloak.
preview:
    mkdir -p preview-build
    node scripts/render_ftl.js
    test -s preview-build/index.html
    @echo "Open preview-build/index.html"

# Serve the static previews over loopback. Stop with Ctrl-C.
serve-preview $port="8000": preview
    python3 -m http.server "$port" --bind 127.0.0.1 --directory preview-build

# Install Chromium in the Playwright cache. CI and test do this automatically.
browser:
    {{ pw }} -m playwright install chromium

# Optional Linux system libraries for Chromium. May require sudo on Debian/Ubuntu.
browser-deps:
    {{ pw }} -m playwright install-deps chromium

# Run both CI versions even if one fails. Build a local gallery on success.
ci: preview build _engine browser
    #!/usr/bin/env bash
    set -euo pipefail
    failed=()
    for tag in {{ versions }}; do
        {{ quote(just_executable()) }} _run test "$tag" || failed+=("$tag")
    done
    if (( ${#failed[@]} )); then
        printf 'Failed Keycloak versions: %s\n' "${failed[*]}" >&2
        exit 1
    fi
    {{ quote(just_executable()) }} gallery latest

# Test the packaged JAR in a fresh container, e.g. just test 26.4
test tag="latest": build _engine browser (_run "test" tag)

# Keep a local instance for manual testing. KC_PORT defaults to 8080.
up tag="latest": build _engine (_run "up" tag)

# Follow the manual instance's logs.
logs: _engine
    @id="$("$ENGINE" ps -aq --filter "label=$DEV_LABEL")"; \
        [[ -n "$id" ]] || { echo 'Run just up first.' >&2; exit 1; }; \
        "$ENGINE" logs -f "$id"

# Remove only this checkout's manual instance and its disposable test data.
down: _engine
    @id="$("$ENGINE" ps -aq --filter "label=$DEV_LABEL")"; \
        if [[ -n "$id" ]]; then "$ENGINE" rm -f "$id"; fi

# Rebuild and recreate the local instance with fresh test realms.
restart tag="latest": down (up tag)

# Turn a successful run's screenshots into a local gallery.
gallery $tag="latest":
    #!/usr/bin/env bash
    set -euo pipefail
    [[ "$tag" =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.-]*$ ]] || exit 2
    shots="test-screenshots/$tag/current"
    [[ -s "$shots/keycloak-version.txt" ]] || { echo "Run just test $tag first." >&2; exit 1; }
    export KC_VERSION="$(< "$shots/keycloak-version.txt")"
    uv run --isolated --python 3.12 --with pillow python scripts/test/make_gallery.py "$shots" "dist/gallery/$tag"
    echo "Open dist/gallery/$tag/index.html"

# Serve the latest gallery over loopback. Stop with Ctrl-C.
serve $port="8000": (gallery "latest")
    python3 -m http.server "$port" --bind 127.0.0.1 --directory dist/gallery/latest

# Package themes/ exactly as it is on disk, including uncommitted changes.
package version="dev": (_package "local" version)

# Reproduce release.yml with the theme files from an existing local tag.
release tag: (_package "release" tag)

_package $kind $tag:
    #!/usr/bin/env bash
    set -euo pipefail
    version=${tag#v}
    [[ "$version" =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.-]*$ ]] || { echo "Invalid version: $tag" >&2; exit 2; }
    src="$PWD"
    if [[ "$kind" == release ]]; then
        ref="refs/tags/$tag"
        if ! git show-ref --verify --quiet "$ref"; then
            echo "Missing local Git tag '$tag'. To package the current checkout, run: just package $tag" >&2
            exit 2
        fi
        src=$(mktemp -d)
        trap 'rm -rf -- "$src"' EXIT
        git archive --output="$src/source.tar" "$ref" themes
        tar xf "$src/source.tar" -C "$src"
    elif [[ "$kind" != local ]]; then
        exit 2
    fi
    sh scripts/check-parents.sh "$src"
    out="dist/$kind-$version"
    echo "Packaging $kind themes into $out/"
    THEMES_REPO="$src" sh scripts/build-jar.sh "$tag" "$out"
    cd "$out"
    name="freva-auth-themes-$version"
    tar czf "$name.tar.gz" -C "$src/themes" --owner=0 --group=0 --mode='a+rX' --sort=name .
    unzip -tq "$name.jar"
    tar tzf "$name.tar.gz" >/dev/null
    cp "$name.jar" freva-auth-themes.jar
    cp "$name.tar.gz" freva-auth-themes.tar.gz
    sha256sum "$name.jar" "$name.tar.gz" freva-auth-themes.jar freva-auth-themes.tar.gz > SHA256SUMS
    sha256sum -c SHA256SUMS

_engine:
    @command -v "$ENGINE" >/dev/null || { echo 'Install Docker or Podman, or set CONTAINER_ENGINE.' >&2; exit 1; }
    @"$ENGINE" info >/dev/null

# Always create a new container. setup-realms.sh deletes and recreates its test realms.
_run $mode $tag:
    #!/usr/bin/env bash
    set -euo pipefail
    [[ "$tag" =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.-]*$ ]] || { echo "Invalid image tag" >&2; exit 2; }
    options=()
    case "$mode" in
        up)
            port=${KC_PORT:-8080}
            [[ "$port" =~ ^[1-9][0-9]{0,4}$ && "$port" -le 65535 ]] || exit 2
            existing=$("$ENGINE" ps -aq --filter "label=$DEV_LABEL")
            [[ -z "$existing" ]] || { echo "Already created. Use just restart $tag or just down." >&2; exit 1; }
            options+=(--label "$DEV_LABEL" --name "freva-auth-local-$port")
            ;;
        test) port="" ;;  # Let the engine allocate an unused host port.
        *) exit 2 ;;
    esac
    folder="test-screenshots/$tag"
    mkdir -p "$folder"
    run=$(mktemp -d "$folder/run-XXXXXXXX")
    echo "Keycloak $tag — output in $run"
    cid=$("$ENGINE" run -d "${options[@]}" --pull="${KC_PULL:-always}" \
        -p "127.0.0.1:$port:8080" \
        -e KC_BOOTSTRAP_ADMIN_USERNAME=admin -e KC_BOOTSTRAP_ADMIN_PASSWORD=admin \
        -v "$PWD/dist/freva-auth-themes-test.jar:/opt/keycloak/providers/freva-auth-themes.jar:ro,Z" \
        "quay.io/keycloak/keycloak:$tag" start --http-enabled=true --hostname-strict=false --db=dev-file)

    finish() {
        local rc=$?
        trap - EXIT
        "$ENGINE" logs "$cid" > "$run/keycloak.log" 2>&1 || rc=1
        sh scripts/test/check-log.sh < "$run/keycloak.log" || rc=1
        if (( rc != 0 )); then tail -n 200 "$run/keycloak.log" >&2; fi
        if [[ "$mode" == test || "$rc" != 0 ]]; then
            "$ENGINE" rm -f "$cid" >/dev/null || rc=1
        fi
        if [[ "$mode" == test && "$rc" == 0 ]]; then
            ln -sfnT "${run##*/}" "$folder/current" || rc=1
        fi
        exit "$rc"
    }
    trap finish EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
    address=$("$ENGINE" port "$cid" 8080/tcp)
    [[ "$address" =~ ^127\.0\.0\.1:[0-9]+$ ]] || { echo "Unexpected port mapping: $address" >&2; exit 1; }
    export KC_URL="http://localhost:${address##*:}"
    for ((attempt=0; attempt<90; attempt++)); do
        if curl --noproxy '*' -fs --max-time 3 "$KC_URL/realms/master" >/dev/null; then break; fi
        sleep 2
    done
    curl --noproxy '*' -fsS --max-time 5 "$KC_URL/realms/master" >/dev/null
    "$ENGINE" exec "$cid" /opt/keycloak/bin/kc.sh --version \
        | sed -n 's/^Keycloak //p' | sed -n '1p' > "$run/keycloak-version.txt"
    test -s "$run/keycloak-version.txt"
    # kcadm runs inside this disposable container. Ignore any host-side realm settings.
    KCADM="$ENGINE exec $cid /opt/keycloak/bin/kcadm.sh" KC_SERVER=http://localhost:8080 \
        KC_ADMIN=admin KC_ADMIN_PASSWORD=admin sh scripts/test/setup-realms.sh
    if [[ "$mode" == test ]]; then
        SCREENSHOT_DIR="$run" {{ pw }} scripts/test/check_themes.py
    else
        printf 'Admin (admin/admin)  %s/admin/\n' "$KC_URL"
        for theme in themes/*/; do
            printf 'User (test/test)    %s/realms/test-%s/account/\n' "$KC_URL" "$(basename "$theme")"
        done
        echo 'Use just logs to follow the server and just down to remove it.'
    fi
