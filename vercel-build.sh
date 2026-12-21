#!/usr/bin/env bash

set -euo pipefail

echo "===================================="
echo "Starting RDX Admin Flutter Web Build"
echo "===================================="

# Use the same Flutter version as your local development environment.
FLUTTER_VERSION="3.35.3"

# Install Flutter SDK if it is not already available.
if [ ! -x ".flutter-sdk/bin/flutter" ]; then
  echo "Installing Flutter SDK..."

  git clone \
    --depth 1 \
    --branch "$FLUTTER_VERSION" \
    https://github.com/flutter/flutter.git \
    .flutter-sdk
fi

FLUTTER="./.flutter-sdk/bin/flutter"

# Enable Flutter Web
"$FLUTTER" config --enable-web

# Check Flutter installation
"$FLUTTER" doctor

# Resolve dependencies
"$FLUTTER" pub get

# Build optimized production web application
"$FLUTTER" build web --release

echo "===================================="
echo "RDX Admin Web Build Completed"
echo "===================================="

# Verify output
test -f build/web/index.html

echo "Flutter Web output is ready: build/web"