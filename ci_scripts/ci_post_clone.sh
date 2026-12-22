#!/bin/sh
set -euo pipefail

# Xcode Cloud post-clone script:
# Automatically generates ForecastMyRoute.xcodeproj from project.yml so you can
# build and ship to TestFlight directly from GitHub without a local Mac.

echo "Running Xcode Cloud post-clone setup for ForecastMyRoute..."

if ! command -v xcodegen >/dev/null 2>&1; then
    echo "Installing XcodeGen via Homebrew..."
    brew install xcodegen
fi

cd "$CI_PRIMARY_REPOSITORY_PATH"
xcodegen generate

echo "Generated ForecastMyRoute.xcodeproj successfully."
