#!/usr/bin/env bash
# Batería de verificación de Portales Gym.
# Corre análisis estático + pruebas y termina con código != 0 si algo falla.
# Úsalo antes de cada commit:  bash scripts/verificar.sh
set -euo pipefail

cd "$(dirname "$0")/../portales_gym"

echo "==> flutter pub get"
flutter pub get

echo "==> flutter analyze"
flutter analyze

echo "==> flutter test"
flutter test

echo "OK: verificación en verde."
