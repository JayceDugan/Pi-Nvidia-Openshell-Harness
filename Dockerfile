# syntax=docker/dockerfile:1.4

# SPDX-FileCopyrightText: Copyright (c) 2025-2026 NVIDIA CORPORATION & AFFILIATES. All rights reserved.
# SPDX-License-Identifier: Apache-2.0

# Pi Coding Agent sandbox image for OpenShell
#
# Builds on the community base sandbox and adds pi.
# Build:  docker build -t openshell-pi --build-arg BASE_IMAGE=openshell-base .
# Run:    openshell sandbox create --from pi

ARG BASE_IMAGE=ghcr.io/nvidia/openshell-community/sandboxes/base:latest
FROM ${BASE_IMAGE}

USER root

# Install pi
RUN npm install -g @earendil-works/pi-coding-agent

# File-search binaries used by pi's tools. Installed at build time because the
# sandbox has no egress to the hosts pi's on-demand downloader would use
# (policy.yaml grants no registry/general downloads). pi's tool manager finds
# them via system PATH: "rg" (package ripgrep) and "fdfind" (package fd-find
# — Ubuntu's name for fd; pi checks both "fd" and "fdfind").
RUN apt-get update \
    && apt-get install -y --no-install-recommends ripgrep fd-find \
    && rm -rf /var/lib/apt/lists/*

# Copy sandbox policy
COPY policy.yaml /etc/openshell/policy.yaml

# Configure pi to use the OpenShell local inference endpoint (https://inference.local)
COPY pi-config/ /sandbox/.pi/agent/

# Pre-install pi's npm extension packages, pinned to the versions declared in
# pi-config/settings.json. pi checks <agentDir>/npm/node_modules/<pkg> at startup
# and skips install when the version matches, so the sandbox never needs
# registry.npmjs.org egress (policy.yaml grants it none).
# To update a package: bump the pin in pi-config/settings.json AND here, then rebuild.
RUN mkdir -p /sandbox/.pi/agent/npm \
    && cd /sandbox/.pi/agent/npm \
    && npm install --no-audit --no-fund \
        pi-atelier@0.8.2 \
        pi-mcp-adapter@2.27.0 \
        pi-subagents@0.56.0 \
        pi-web-access@0.24.2 \
        pi-agent-browser-native@0.5.0

# agent-browser (https://github.com/vercel-labs/agent-browser) — browser
# automation CLI the pi agent can drive (used by the pi-agent-browser-native
# extension and from raw bash), plus a browser for it to run.
# `agent-browser install` downloads Chrome for Testing, which has no Linux
# ARM64 build (the image targets arm64), so instead we download Playwright's
# Chromium (arm64 builds exist, `--with-deps` installs its apt libraries) and
# point agent-browser at it via /sandbox/.agent-browser/config.json
# ("executablePath"; loaded for the sandbox user whose HOME is /sandbox).
#
# "ignoreHttpsErrors": every sandbox egress goes through the gateway's proxy,
# which MITM-terminates TLS; Chromium must trust the gateway CA at runtime
# (/etc/openshell-tls, not baked into the image). agent-browser only gained
# private-CA import (caCert / --ca-cert / AGENT_BROWSER_CA_CERT) in the
# unreleased 0.35.0, so on the released 0.34.0 we blanket-ignore cert errors
# instead. Egress is still confined by the `browser:` host whitelist in
# policy.yaml. Revisit: when bumping agent-browser, set "caCert" to
# /etc/openshell-tls/ca-bundle.pem and drop "ignoreHttpsErrors".
# To update: bump agent-browser@ and playwright@ together, then rebuild.
RUN npm install -g agent-browser@0.34.0

RUN apt-get update \
    && PLAYWRIGHT_BROWSERS_PATH=/sandbox/.cache/ms-playwright \
       npx -y playwright@1.62.1 install --with-deps chromium \
    && rm -rf /var/lib/apt/lists/*

RUN set -eux; \
    CHROME="$(find /sandbox/.cache/ms-playwright -type f -name chrome | head -n1)"; \
    test -x "$CHROME"; \
    mkdir -p /sandbox/.agent-browser; \
    printf '{\n  "executablePath": "%s",\n  "ignoreHttpsErrors": true\n}\n' "$CHROME" > /sandbox/.agent-browser/config.json

RUN chown -R 998:998 /sandbox/.pi /sandbox/.agent-browser /sandbox/.cache

USER sandbox

ENTRYPOINT ["/bin/bash"]
