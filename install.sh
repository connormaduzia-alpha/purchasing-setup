#!/bin/bash
# Purchasing for Mac: the installer. The setup guide gives the one line that runs it.
#
# It downloads the app for this Mac's chip, checks the download against its SHA-256, and puts it in
# your own home folder (~/Applications and ~/Library). No admin rights, no password. Run it again any
# time to repair or update: your settings, spending history and Google sign-in stay as they are.
# The whole script is one function that runs on the last line, so a download that stops halfway does nothing.
set -euo pipefail

main() {
  local BASE CHANNEL ver major minor arch manifest version url sha got
  BASE="${PURCHASING_SETUP_BASE:-https://raw.githubusercontent.com/connormaduzia-alpha/purchasing-setup/main}"
  CHANNEL="${PURCHASING_CHANNEL:-stable}"
  fail() { printf '\n%s\n' "$1" >&2; exit 1; }

  [ "$(uname -s)" = "Darwin" ] || fail "This installer is for a Mac. On Windows, use the Windows steps in the setup guide."
  [ "$(id -u)" != 0 ] || fail "Run this as yourself, without sudo."
  case "$CHANNEL" in stable|beta) ;; *) fail "Unknown channel \"$CHANNEL\". Use stable or beta." ;; esac

  ver="$(sw_vers -productVersion)"
  major="${ver%%.*}"; minor="${ver#*.}"; minor="${minor%%.*}"
  case "$major$minor" in *[!0-9]*|"") fail "Couldn't tell which macOS this Mac has ($ver). Send Connor this line." ;; esac
  if [ "$major" -lt 13 ] || { [ "$major" -eq 13 ] && [ "$minor" -lt 5 ]; }; then
    fail "Purchasing needs macOS 13.5 or newer, and this Mac has $ver. Update it in System Settings → General → Software Update, then paste the install line again."
  fi
  # A Terminal running under Rosetta reports an Intel chip, so ask the Mac itself.
  if [ "$(sysctl -n hw.optional.arm64 2>/dev/null || echo 0)" = "1" ]; then arch="arm64"; else arch="x64"; fi

  # Not a local: the clean-up below runs after this function has ended.
  TMP="$(mktemp -d)"
  trap 'if [ -n "${TMP:-}" ]; then rm -r "$TMP"; fi' EXIT
  manifest="$TMP/release.json"
  curl -fsL --retry 2 -o "$manifest" "$BASE/$CHANNEL.json" \
    || fail "Couldn't reach the Purchasing download. Check this Mac's internet connection, then paste the install line again."
  version="$(plutil -extract version raw -o - "$manifest" 2>/dev/null || true)"
  url="$(plutil -extract "mac-$arch.url" raw -o - "$manifest" 2>/dev/null || true)"
  sha="$(plutil -extract "mac-$arch.sha256" raw -o - "$manifest" 2>/dev/null || true)"
  if ! [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && "$sha" =~ ^[0-9a-f]{64}$ ]]; then
    fail "The Purchasing download list couldn't be read. Try again in a few minutes; if it keeps happening, tell Connor."
  fi
  # Downloads come only from the releases of the purchasing-setup repo (or, for a test, from wherever
  # PURCHASING_SETUP_BASE points).
  case "$url" in
    https://github.com/connormaduzia-alpha/purchasing-setup/releases/download/*) ;;
    *) [ -n "${PURCHASING_SETUP_BASE:-}" ] || fail "The Purchasing download list points somewhere unexpected. Don't continue; tell Connor." ;;
  esac

  printf 'Downloading Purchasing %s…\n' "$version"
  curl -fsL --retry 2 -o "$TMP/purchasing.tar.gz" "$url" \
    || fail "The download stopped partway. Check this Mac's internet connection, then paste the install line again."
  got="$(shasum -a 256 "$TMP/purchasing.tar.gz" | cut -d' ' -f1)"
  [ "$got" = "$sha" ] || fail "The download didn't arrive whole, so nothing was installed. Paste the install line again; if it keeps happening, tell Connor."

  mkdir "$TMP/unpacked"
  tar -xzf "$TMP/purchasing.tar.gz" -C "$TMP/unpacked"
  [ -f "$TMP/unpacked/Purchasing/setup.sh" ] || fail "The download wasn't what was expected, so nothing was installed. Tell Connor."
  bash "$TMP/unpacked/Purchasing/setup.sh" </dev/null
}

main "$@"
