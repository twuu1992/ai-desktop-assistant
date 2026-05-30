#!/bin/bash
# One-time setup: creates a self-signed code-signing certificate in the login keychain.
# Safe to run multiple times — exits immediately if the certificate already exists.
#
# Called automatically as an Xcode pre-build phase (project.yml).
# Can also be run manually: bash scripts/setup_codesign.sh

set -euo pipefail

CERT_NAME="DesktopAssistant Dev"
KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"
CERT_PASS="da-dev-cert"

# ── Already installed? ────────────────────────────────────────────────────────
if security find-identity -v -p codesigning 2>/dev/null | grep -q "$CERT_NAME"; then
    echo "✅ '$CERT_NAME' already present — skipping certificate setup."
    exit 0
fi

echo "🔐 Creating self-signed code-signing certificate '$CERT_NAME'..."

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

# ── Generate key + self-signed certificate ────────────────────────────────────
openssl genrsa -out "$TMP/key.pem" 2048 2>/dev/null

openssl req -x509 \
    -new \
    -key    "$TMP/key.pem" \
    -out    "$TMP/cert.pem" \
    -days   3650 \
    -subj   "/CN=$CERT_NAME" \
    -addext "extendedKeyUsage=codeSigning" \
    -addext "keyUsage=digitalSignature" \
    2>/dev/null

# ── Bundle and import ─────────────────────────────────────────────────────────
openssl pkcs12 -export \
    -out     "$TMP/cert.p12" \
    -inkey   "$TMP/key.pem" \
    -in      "$TMP/cert.pem" \
    -passout "pass:$CERT_PASS" \
    2>/dev/null

# Import key + cert; grant codesign access to the private key without a prompt
security import "$TMP/cert.p12" \
    -k "$KEYCHAIN" \
    -P "$CERT_PASS" \
    -T /usr/bin/codesign \
    -T /usr/bin/security

# ── Trust for code signing ────────────────────────────────────────────────────
# Adds user-domain trust (login keychain only, not system-wide).
# macOS will prompt for your login keychain password — this happens once only.
security add-trusted-cert -d -r trustRoot \
    -k "$KEYCHAIN" \
    "$TMP/cert.pem"

echo "✅ '$CERT_NAME' created and trusted. Future builds will sign automatically."
