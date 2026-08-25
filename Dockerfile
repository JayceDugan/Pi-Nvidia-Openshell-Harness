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
