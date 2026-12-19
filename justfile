# Run from the checkout. Use CONTAINER_ENGINE=podman to prefer Podman.
set shell := ["bash", "-euo", "pipefail", "-c"]

export ENGINE := env_var_or_default("CONTAINER_ENGINE", `if command -v docker >/dev/null; then echo docker; else echo podman; fi`)
export DEV_LABEL := "org.freva.theme-checkout=" + justfile_directory()
export INBOX_LABEL := "org.freva.theme-inbox=" + justfile_directory()
export CADDY_LABEL := "org.freva.theme-caddy=" + justfile_directory()
pw := "uv run --isolated --python 3.12 --with playwright python"

_default:
    @{{ quote(just_executable()) }} --list

# ---- Dev -------------------------------------------------------------------

# Start Keycloak and Mailpit behind Caddy. Edit themes live or pass a JAR for a release check.
[group('dev')]
dev version="latest" jar="": _engine (_run "dev" version jar)

# Try invite, device, code, logout or smoke on the running instance.
[group('dev')]
flow $action $theme="dkrz": _engine
    #!/usr/bin/env bash
    set -euo pipefail
    [[ "$theme" =~ ^[a-zA-Z0-9_-]+$ && -d "themes/$theme/login" ]] || { echo "Unknown theme: $theme" >&2; exit 2; }
    id=$("$ENGINE" ps -q --filter "label=$DEV_LABEL")
    [[ -n "$id" ]] || { echo 'Start Keycloak with just dev first.' >&2; exit 1; }
    address=$("$ENGINE" port "$id" 8081/tcp)
    [[ "$address" =~ ^127\.0\.0\.1:[0-9]+$ ]] || exit 1
    port=${address##*:}
    export KC_URL="http://kc.localhost:$port"
    issuer="$KC_URL/realms/test-$theme"
    case "$action" in
        invite)
            kc=("$ENGINE" exec -i "$id" /opt/keycloak/bin/kcadm.sh)
            "${kc[@]}" config credentials --server http://localhost:8080 --realm master --user admin --password admin
            name="invite-$(date +%s)-$RANDOM"
            realm="test-$theme"
            user=$("${kc[@]}" create users -r "$realm" -i -s "username=$name@example.org" -s "email=$name@example.org" \
                -s enabled=true -s emailVerified=false -s firstName=Test -s lastName=User)
            [[ -n "$user" ]] || exit 1
            printf '%s\n' '["UPDATE_PROFILE","VERIFY_PROFILE","VERIFY_EMAIL","UPDATE_PASSWORD"]' | \
                "${kc[@]}" update "users/$user/execute-actions-email" -r "$realm" -n -f -
            echo "Open http://mail.localhost:$port/ and look for $name@example.org"
            ;;
        device|code)
            printf "\nLocal Keycloak login (%s)\n" "test-$theme" >&2
            printf "  Email:    test@example.org\n  Password: test\n\n" >&2
            # Keep test tokens separate from other applications and discard them on exit.
            unset OIDC_CLIENT_SECRET
            cache=$(mktemp -d)
            trap 'rm -rf -- "$cache"' EXIT
            # HTTPX can use Caddy directly even if libc cannot resolve *.localhost.
            uv run --isolated --python 3.12 --with py-oidc-auth-client==2611.0.0 \
                env -u ALL_PROXY -u all_proxy -u http_proxy -u no_proxy XDG_CACHE_HOME="$cache" \
                HTTP_PROXY="http://$address" NO_PROXY=127.0.0.1 oidc-auth \
                --discovery-url "$issuer" --client-id theme-test --app-name "theme-test-$theme" \
                --flow "$action" --ports 53100 --force --timeout 300 --scope openid profile email
            ;;
        logout) echo "$issuer/protocol/openid-connect/logout" ;;
        smoke)
            {{ pw }} -m playwright install chromium
            SCREENSHOT_DIR=test-screenshots/manual {{ pw }} scripts/test/check_flows.py "$theme"
            ;;
        *) echo "Choose invite, device, code, logout or smoke." >&2; exit 2 ;;
    esac

# Follow the local Keycloak log.
[group('dev')]
logs: _engine
    @id="$("$ENGINE" ps -aq --filter "label=$DEV_LABEL")"; \
        [[ -n "$id" ]] || { echo 'Run just dev first.' >&2; exit 1; }; \
        "$ENGINE" logs -f "$id"

# Remove this checkout's Caddy, Mailpit and Keycloak containers and test data.
[group('dev')]
down: _engine
    @proxy="$("$ENGINE" ps -aq --filter "label=$CADDY_LABEL")"; \
        if [[ -n "$proxy" ]]; then "$ENGINE" rm -fv "$proxy"; fi
    @mail="$("$ENGINE" ps -aq --filter "label=$INBOX_LABEL")"; \
        if [[ -n "$mail" ]]; then "$ENGINE" rm -f "$mail"; fi
    @id="$("$ENGINE" ps -aq --filter "label=$DEV_LABEL")"; \
        if [[ -n "$id" ]]; then "$ENGINE" rm -f "$id"; fi

# ---- Release / CI ----------------------------------------------------------

# Run the GitHub checks for the full Keycloak matrix or a single version.
[group('release/ci')]
ci $version="": _readme _engine
    #!/usr/bin/env bash
    set -euo pipefail
    if [[ -n "$version" ]]; then
        versions=("$version")
    else
        matrix=$(uv run --isolated --python 3.12 --with pyyaml python -c '
    import yaml
    with open(".github/workflows/test.yml", encoding="utf-8") as workflow:
        print(*yaml.safe_load(workflow)["jobs"]["keycloak"]["strategy"]["matrix"]["keycloak"])
    ')
        read -ra versions <<< "$matrix"
        (( ${#versions[@]} )) || { echo 'Empty Keycloak matrix' >&2; exit 1; }
    fi

    echo '== preview.yml: render HTML =='
    mkdir -p preview-build
    node scripts/render_ftl.js
    test -s preview-build/index.html
    echo '== test.yml: check parents and build archives =='
    sh scripts/check-parents.sh
    THEMES_REPO="$PWD" sh scripts/build-jar.sh test dist
    tar czf dist/freva-auth-themes-test.tar.gz -C themes --owner=0 --group=0 --mode='a+rX' --sort=name .
    unzip -p dist/freva-auth-themes-test.jar META-INF/keycloak-themes.json

    {{ pw }} -m playwright install chromium
    failed=()
    for tag in "${versions[@]}"; do
        echo "== test.yml: Keycloak $tag =="
        {{ quote(just_executable()) }} _run test "$tag" || failed+=("$tag")
    done
    if (( ${#failed[@]} )); then
        printf 'Failed Keycloak versions: %s\n' "${failed[*]}" >&2
        exit 1
    fi

    tag=${version:-latest}
    shots="test-screenshots/$tag/current"
    echo "== test.yml: build gallery from $tag =="
    KC_VERSION="$(< "$shots/keycloak-version.txt")" uv run --isolated --python 3.12 --with pillow \
        python scripts/test/make_gallery.py "$shots" "dist/gallery/$tag"
    echo "Open dist/gallery/$tag/index.html"

# Build the release archives and checksums from a local Git tag. Never publish.
[group('release/ci')]
release $tag:
    #!/usr/bin/env bash
    set -euo pipefail
    version=${tag#v}
    [[ "$version" =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.-]*$ ]] || { echo "Invalid version: $tag" >&2; exit 2; }
    ref="refs/tags/$tag"
    if ! git show-ref --verify --quiet "$ref"; then
        echo "Missing local Git tag '$tag'. Fetch it or tag the intended commit first." >&2
        exit 2
    fi
    src=$(mktemp -d)
    trap 'rm -rf -- "$src"' EXIT
    git archive --output="$src/source.tar" "$ref" themes
    tar xf "$src/source.tar" -C "$src"
    sh scripts/check-parents.sh "$src"

    out="dist/release-$version"
    echo "== release.yml: package $tag in $out/ =="
    THEMES_REPO="$src" sh scripts/build-jar.sh "$tag" "$out"
    cd "$out"
    name="freva-auth-themes-$version"
    tar czf "$name.tar.gz" -C "$src/themes" --owner=0 --group=0 --mode='a+rX' --sort=name .
    unzip -tq "$name.jar"
    tar tzf "$name.tar.gz" >/dev/null
    cp "$name.jar" freva-auth-themes.jar
    cp "$name.tar.gz" freva-auth-themes.tar.gz
    sha256sum "./$name.jar" ./freva-auth-themes.jar "./$name.tar.gz" ./freva-auth-themes.tar.gz > SHA256SUMS
    cat SHA256SUMS
    sha256sum -c SHA256SUMS

_readme:
    uv run --script scripts/readme.py --check

# ---- Shared container handling ---------------------------------------------

_engine:
    @command -v "$ENGINE" >/dev/null || { echo 'Install Docker or Podman, or set CONTAINER_ENGINE.' >&2; exit 1; }
    @"$ENGINE" info >/dev/null

_run $mode $tag $jar="":
    #!/usr/bin/env bash
    set -euo pipefail
    [[ "$tag" =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.-]*$ ]] || { echo "Invalid image tag: $tag" >&2; exit 2; }
    options=()
    publish="127.0.0.1::8080"  # CI talks directly to a fresh Keycloak.
    if [[ "$mode" == dev ]]; then
        port=${KC_PORT:-8080}
        [[ "$port" =~ ^[1-9][0-9]{0,4}$ && "$port" -le 65535 ]] || exit 2
        publish="127.0.0.1:$port:8081"  # Only Caddy faces the host.
        existing=$("$ENGINE" ps -aq --filter "label=$DEV_LABEL")
        [[ -z "$existing" ]] || { echo "Already running. Use just down first." >&2; exit 1; }
        options+=(--label "$DEV_LABEL" --name "freva-auth-local-$port")
    elif [[ "$mode" != test ]]; then
        exit 2
    fi
    folder="test-screenshots/$tag"
    mkdir -p "$folder"
    run=$(mktemp -d "$folder/run-XXXXXXXX")
    args=(start --http-enabled=true --hostname-strict=false --db=dev-file)
    mail=""
    proxy=""
    if [[ "$mode" == dev ]]; then
        command -v node >/dev/null || { echo 'Node.js is required for the local home profile field.' >&2; exit 1; }
        [[ -f scripts/test/Caddyfile ]] || { echo 'Missing scripts/test/Caddyfile' >&2; exit 1; }
        export KC_URL="http://kc.localhost:$port"
        args=(start --http-enabled=true --http-host=127.0.0.1 --hostname="$KC_URL"
              --proxy-headers=xforwarded --db=dev-file --cache=local)
    fi
    if [[ "$mode" == dev && -z "$jar" ]]; then
        sh scripts/check-parents.sh
        options+=(-v "$PWD/themes:/opt/keycloak/themes:ro,z")
        args+=(--spi-theme--static-max-age=-1 --spi-theme--cache-themes=false --spi-theme--cache-templates=false)
    else
        artifact="$PWD/dist/freva-auth-themes-test.jar"
        if [[ "$mode" == dev ]]; then
            [[ -f "$jar" ]] || { echo "Missing JAR: $jar" >&2; exit 2; }
            artifact="$PWD/$run/candidate.jar"
            cp -- "$jar" "$artifact"
            chmod 644 "$artifact"
            unzip -tq "$artifact"
            unzip -p "$artifact" META-INF/keycloak-themes.json
            sha256sum "$artifact"
        fi
        options+=(-v "$artifact:/opt/keycloak/providers/freva-auth-themes.jar:ro,Z")
    fi
    echo "Keycloak $tag - output in $run"
    cid=$("$ENGINE" run -d "${options[@]}" --pull="${KC_PULL:-always}" \
        -p "$publish" \
        -e KC_BOOTSTRAP_ADMIN_USERNAME=admin -e KC_BOOTSTRAP_ADMIN_PASSWORD=admin \
        "quay.io/keycloak/keycloak:$tag" "${args[@]}")

    finish() {
        local rc=$?
        trap - EXIT
        "$ENGINE" logs "$cid" > "$run/keycloak.log" 2>&1 || rc=1
        sh scripts/test/check-log.sh < "$run/keycloak.log" || rc=1
        if (( rc != 0 )); then tail -n 200 "$run/keycloak.log" >&2; fi
        if [[ "$mode" == test || "$rc" != 0 ]]; then
            if [[ -n "$proxy" ]]; then
                "$ENGINE" logs "$proxy" > "$run/caddy.log" 2>&1 || true
                "$ENGINE" rm -fv "$proxy" >/dev/null || rc=1
            fi
            if [[ -n "$mail" ]]; then "$ENGINE" rm -f "$mail" >/dev/null || rc=1; fi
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
    resolve=()
    if [[ "$mode" == dev ]]; then
        # Share the network namespace. The two upstreams and SMTP bind only to loopback.
        mail=$("$ENGINE" run -d --label "$INBOX_LABEL" --network="container:$cid" \
            -e MP_SMTP_BIND_ADDR=127.0.0.1:1025 -e MP_UI_BIND_ADDR=127.0.0.1:8025 \
            docker.io/axllent/mailpit:v1.27.4)
        proxy=$("$ENGINE" run -d --label "$CADDY_LABEL" --network="container:$cid" \
            -v "$PWD/scripts/test/Caddyfile:/etc/caddy/Caddyfile:ro,Z" docker.io/library/caddy:2.10.2-alpine)
        resolve=(--resolve "kc.localhost:$port:127.0.0.1" --resolve "mail.localhost:$port:127.0.0.1")
    else
        address=$("$ENGINE" port "$cid" 8080/tcp)
        [[ "$address" =~ ^127\.0\.0\.1:[0-9]+$ ]] || { echo "Unexpected port mapping: $address" >&2; exit 1; }
        export KC_URL="http://localhost:${address##*:}"
    fi
    for ((attempt=0; attempt<90; attempt++)); do
        if curl --noproxy '*' "${resolve[@]}" -fs --max-time 3 "$KC_URL/realms/master" >/dev/null; then break; fi
        sleep 2
    done
    curl --noproxy '*' "${resolve[@]}" -fsS --max-time 5 "$KC_URL/realms/master" >/dev/null
    "$ENGINE" exec "$cid" /opt/keycloak/bin/kc.sh --version \
        | sed -n 's/^Keycloak //p' | sed -n '1p' > "$run/keycloak-version.txt"
    test -s "$run/keycloak-version.txt"
    # kcadm runs inside this disposable container. Ignore any host-side realm settings.
    KCADM="$ENGINE exec $cid /opt/keycloak/bin/kcadm.sh" KC_SERVER=http://localhost:8080 \
        KC_ADMIN=admin KC_ADMIN_PASSWORD=admin sh scripts/test/setup-realms.sh
    if [[ -n "$mail" ]]; then
        curl --noproxy '*' "${resolve[@]}" -fsS --max-time 5 "http://mail.localhost:$port/api/v1/messages" >/dev/null
        kc=("$ENGINE" exec -i "$cid" /opt/keycloak/bin/kcadm.sh)
        for theme in themes/*/; do
            realm="test-$(basename "$theme")"
            "${kc[@]}" update "realms/$realm" -n \
                -s 'smtpServer={"host":"127.0.0.1","port":"1025","from":"no-reply@example.org","auth":"false","ssl":"false","starttls":"false"}'
            # Keep Keycloak's default fields and add a multi-value field like the real realm.
            "${kc[@]}" get users/profile -r "$realm" | node -e '
                const profile = JSON.parse(require("node:fs").readFileSync(0, "utf8"));
                if (!profile.attributes.some(a => a.name === "home")) {
                    profile.attributes.push({name:"home",displayName:"home",multivalued:true,
                        permissions:{view:["admin","user"],edit:["admin","user"]}});
                }
                console.log(JSON.stringify(profile));
            ' | "${kc[@]}" update users/profile -r "$realm" -n -f -
        done
        echo "Mailpit: http://mail.localhost:$port/   Send setup mail with just flow invite dkrz or just flow invite freva"
    fi
    if [[ "$mode" == test ]]; then
        SCREENSHOT_DIR="$run" {{ pw }} scripts/test/check_themes.py
    else
        printf 'Admin (admin/admin)  %s/admin/\n' "$KC_URL"
        for theme in themes/*/; do
            printf 'User (test@example.org/test)    %s/realms/test-%s/account/\n' "$KC_URL" "$(basename "$theme")"
        done
        echo 'Use just logs to follow the server and just down to remove it.'
    fi
