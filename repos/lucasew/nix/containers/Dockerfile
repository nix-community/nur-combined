# syntax=docker/dockerfile:1

# Built from the flake's nixpkgs by `nix build .#containers.dotfiles-base`.
ARG BASE_IMAGE=dotfiles-base:latest
FROM ${BASE_IMAGE}

ARG MODOT_VERSION=latest

ENV DOTFILES=/user/.dotfiles \
    HOME=/user \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    NIXCFG_ROOT_PATH=/user/.dotfiles \
    PATH=/user/.local/bin:/user/.dotfiles/bin/shim:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
    SD_ROOT=/user/.dotfiles/bin \
    SHELL=/bin/bash

USER 1000:1000
WORKDIR /user
ENTRYPOINT []

COPY --chown=1000:1000 . /user/.dotfiles

# Install modot straight from the release asset (the setup wrapper parses the
# GitHub API JSON with Python or a fragile grep fallback) and apply dotfiles.
RUN --mount=type=secret,id=github_token,required=false,uid=1000,gid=1000 \
    export GITHUB_TOKEN="${GITHUB_TOKEN:-$(cat /run/secrets/github_token 2>/dev/null || true)}" \
    && if [ "$MODOT_VERSION" = "latest" ]; then \
        modot_url="https://github.com/lewtec/modot/releases/latest/download/modot_Linux_x86_64.tar.gz"; \
    else \
        modot_url="https://github.com/lewtec/modot/releases/download/${MODOT_VERSION}/modot_Linux_x86_64.tar.gz"; \
    fi \
    && tmp="$(mktemp -d)" \
    && curl -fsSL --retry 5 --retry-all-errors -o "$tmp/modot.tar.gz" "$modot_url" \
    && tar -xzf "$tmp/modot.tar.gz" -C "$tmp" \
    && modot_bin="$(find "$tmp" -maxdepth 2 -type f -perm -111 -name modot | head -n 1)" \
    && test -n "$modot_bin" \
    && "$modot_bin" self-install -f \
    && rm -rf "$tmp" \
    && for attempt in 1 2 3; do \
        if dbus-run-session -- modot home apply; then \
            break; \
        fi; \
        if [ "$attempt" -eq 3 ]; then exit 1; fi; \
        echo "home apply attempt $attempt failed, retrying" >&2; \
        sleep 3; \
    done

# Download every lazy tool now so runtime shims are offline-ready. uv comes
# from modot's lazy_tools and provides the managed Python used by the script.
RUN --mount=type=secret,id=github_token,required=false,uid=1000,gid=1000 \
    export GITHUB_TOKEN="${GITHUB_TOKEN:-$(cat /run/secrets/github_token 2>/dev/null || true)}" \
    && for attempt in 1 2 3 4 5; do \
        if uv python install 3.13; then break; fi; \
        if [ "$attempt" -eq 5 ]; then exit 1; fi; \
        sleep 2; \
    done \
    && uv run --no-project --python 3.13 python /user/.dotfiles/nix/containers/prewarm-lazy-tools.py \
    && modot utils shell init bash >/dev/null \
    && find "$HOME/.local/share/modot" -type d -name '*.download' -prune -exec rm -rf {} + \
    && rm -rf /tmp/*

CMD ["bash", "-l"]
