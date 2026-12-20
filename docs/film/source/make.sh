#!/bin/bash
set -eo pipefail
cd "$(dirname "$0")"
mkdir -p ../work
${PYTHON:-../.env/bin/python} Score.py
bash render.sh
bash mix.sh
