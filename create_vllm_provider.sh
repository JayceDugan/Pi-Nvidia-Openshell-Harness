#!/bin/bash

openshell provider create \
--name devbox-vllm \
--type openai \
--credential OPEN_AI_API_KE=none \ 
--config OPENAI_BASE_URL=http://devbox:8000/v1



