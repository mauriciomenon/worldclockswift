#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0
# Simple launcher for a packaged .app.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME=${APP_NAME:-menuClock}
open "${ROOT_DIR}/${APP_NAME}.app"
