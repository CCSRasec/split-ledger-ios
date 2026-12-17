#!/usr/bin/env bash
# Pipeline completa: formatação, testes do package (normal e com Thread Sanitizer),
# build do app para o simulador genérico e conferência das traduções.
# Roda igual na máquina e no GitHub Actions. Não liga simulador.
# Uso: scripts/ci.sh [--skip-build] [--skip-tsan]
set -euo pipefail
cd "$(dirname "$0")/.."

SKIP_BUILD=false
SKIP_TSAN=false
for arg in "$@"; do
  case "$arg" in
    --skip-build) SKIP_BUILD=true ;;
    --skip-tsan) SKIP_TSAN=true ;;
    *) echo "Opção desconhecida: $arg" >&2; exit 2 ;;
  esac
done

PACKAGE=Packages/LedgerKit
DERIVED_DATA=build/DerivedData
SOURCES=(SplitLedger "$PACKAGE/Sources" "$PACKAGE/Tests" "$PACKAGE/Package.swift")

echo "==> Toolchain"
swift --version
xcodebuild -version 2>/dev/null || true

echo "==> Formatação e lint (swift format)"
if swift format --version >/dev/null 2>&1; then
  swift format lint --strict --recursive "${SOURCES[@]}"
else
  echo "swift format indisponível neste toolchain; etapa pulada."
fi

if command -v swiftlint >/dev/null 2>&1 && [[ -f .swiftlint.yml ]]; then
  echo "==> SwiftLint"
  swiftlint --strict
fi

echo "==> Testes do package"
swift test --package-path "$PACKAGE" --enable-code-coverage --disable-swift-testing

echo "==> Cobertura do package (linhas em Sources/)"
PROFDATA="$(dirname "$(swift test --package-path "$PACKAGE" --show-codecov-path)")/default.profdata"
BIN_PATH=$(swift build --package-path "$PACKAGE" --show-bin-path)
OBJECTS=()
for bundle in "$BIN_PATH"/*Tests.xctest; do
  name=$(basename "$bundle" .xctest)
  OBJECTS+=(-object "$bundle/Contents/MacOS/$name")
done
xcrun llvm-cov report --show-region-summary=false --show-branch-summary=false --show-functions=false --instr-profile "$PROFDATA" "${OBJECTS[@]}" --ignore-filename-regex '(Tests|\.build)/' \
  | grep -v -- '^---' \
  | sed "s|$(pwd)/$PACKAGE/Sources/||"

if [[ "$SKIP_TSAN" == false ]]; then
  echo "==> Testes com Thread Sanitizer"
  # Build separado para não invalidar o cache do build normal.
  swift test --package-path "$PACKAGE" --sanitize=thread --disable-swift-testing --scratch-path "$PACKAGE/.build-tsan"
fi

if [[ "$SKIP_BUILD" == false ]]; then
  echo "==> Build do app (iOS Simulator genérico, warnings como erro)"
  xcodebuild build \
    -project SplitLedger.xcodeproj \
    -scheme SplitLedger \
    -configuration Debug \
    -destination 'generic/platform=iOS Simulator' \
    -derivedDataPath "$DERIVED_DATA" \
    CODE_SIGNING_ALLOWED=NO \
    | if command -v xcbeautify >/dev/null 2>&1; then xcbeautify; else grep -E "error:|warning:|BUILD" | grep -v appintentsmetadataprocessor || true; fi
  test "${PIPESTATUS[0]}" -eq 0

  echo "==> Traduções pt-BR"
  python3 scripts/check-strings.py "$DERIVED_DATA"
fi

echo "==> Tudo verde"
