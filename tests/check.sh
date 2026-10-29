#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
check_dir=$(mktemp -d)
trap 'rm -rf "$check_dir"' EXIT
swiftc -swift-version 6 -module-cache-path "$check_dir/cache" \
  OCRTranslator/Models/AppSettings.swift OCRTranslator/Models/TranslationResult.swift \
  OCRTranslator/Services/TranslationService.swift OCRTranslator/Services/OpenAITranslationService.swift \
  tests/TranslationCheck.swift -o "$check_dir/check"
"$check_dir/check"
