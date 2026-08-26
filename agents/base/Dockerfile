# syntax=docker/dockerfile:1.4

# SPDX-FileCopyrightText: Copyright (c) 2025-2026 NVIDIA CORPORATION & AFFILIATES. All rights reserved.
# SPDX-License-Identifier: Apache-2.0

# Base pi agent image for OpenShell (agents/base).
#
# Builds on the community base sandbox and adds pi, its pinned npm extension
# packages, and the sandbox egress policy. See README.md in this directory
# for how to extend this into a different agent type.
#
# Build:  ./build.sh            (from this directory, or ./build.sh at the repo root)
# Run:    openshell sandbox create --from pi-openshell-base-agent

ARG BASE_IMAGE=ghcr.io/nvidia/openshell-community/sandboxes/base:latest
FROM ${BASE_IMAGE}

USER root

# Install pi (pinned: the sandbox pi must match the host pi's extension
# format; bump this together with the pi minimum in tools.conf and rebuild).
RUN npm install -g @earendil-works/pi-coding-agent@0.84.3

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

RUN chown -R 998:998 /sandbox/.pi

USER sandbox

ENTRYPOINT ["/bin/bash"]
