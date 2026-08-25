#!/bin/bash

openshell sandbox create \
--name pi-sandbox \
--from local-openshell-pi:latest \
--provider devbox-vllm

