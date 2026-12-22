# Offline Packaging, Signing & Storefront Templates (Windows x64)

> **Gate Notice:** External distribution remains **blocked** until [Issue #31](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/issues/31) (root `LICENSE`, `NOASSERTION` clearance, Authenticode signing), [Gate 1 / #24](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/issues/24), [A02 / #28](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/issues/28), [A14/A20 / #33](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/issues/33), and [Issue #34](https://github.com/Zero-State-LLC/Ultimate-Surveillance-Survivor/issues/34) are cleared with owner authorization.

The Windows ZIP has **8 audited offline members** (`Civic Seam.cmd`, `CivicPulse.exe`, `CivicPulse.pck`, `Tutorial.cmd`, `Operations.cmd`, `README.txt`, `Godot-notices.json`, `provenance.json`). Civic Seam uses its own local profile. The older launchers retain their previous behavior.

## 1. Private Engineering ZIP (Default Channel)

```bash
python3 -B scripts/private_desktop.py \
  --record "$RECORD" \
  --godot "$EDITOR" \
  --template "$TEMPLATE" \
  --out "$OUT_ZIP_DIR"
```

## 2. Owner-Cleared Signed Release ZIP Workflow

Never commit `.pfx`, `.p12`, `.pem`, `.key`, or certificate thumbprints to Git. Run Step A on an authorized Windows signing workstation with the operator certificate installed in the Windows certificate store:

```powershell
# Step A: Copy locked windows_release_x86_64.exe to a private staging dir as CivicPulse.exe and sign it
Copy-Item "$TEMPLATE" "$SIGN_STAGE\CivicPulse.exe"

# Optional dry-run hash check (no signing executed)
python -B scripts/sign_windows.py `
  --exe "$SIGN_STAGE\CivicPulse.exe" `
  --out-receipt "$SIGN_STAGE\signing-receipt.json" `
  --dry-run

# Live Authenticode signing + RFC 3161 timestamp + `signtool verify /pa`
$env:USS_SIGN_THUMBPRINT = "<40-HEX-CERT-THUMBPRINT>"
python -B scripts/sign_windows.py `
  --exe "$SIGN_STAGE\CivicPulse.exe" `
  --out-receipt "$SIGN_STAGE\signing-receipt.json"
```

Then package the signed `CivicPulse.exe` with `--channel release --signing-receipt` (which binds `provenance.json`'s `payload_sha256["CivicPulse.exe"]` to the verified signed binary) and audit the resulting ZIP:

```bash
# Step B: Build signed release ZIP (fails closed unless root LICENSE exists and receipt is verified)
python3 -B scripts/private_desktop.py \
  --record "$RECORD" \
  --godot "$EDITOR" \
  --template "$SIGN_STAGE/CivicPulse.exe" \
  --channel release \
  --license-id LicenseRef-ZeroState-Commercial \
  --signing-receipt "$SIGN_STAGE/signing-receipt.json" \
  --out "$OUT_RELEASE_DIR"

# Step C: Audit signed release ZIP with commercial clearance enforcement
python3 -B scripts/audit_package.py \
  --zip "$OUT_RELEASE_DIR/CivicPulse-Windows-x64.zip" \
  --repo . \
  --signing-receipt "$SIGN_STAGE/signing-receipt.json" \
  --require-commercial-clearance
```

## 3. Storefront Templates (Dry-Run Only Until #34 Clears)

- **Direct Portable ZIP:** Ship `CivicPulse-Windows-x64.zip` plus `CivicPulse-Windows-x64.zip.sha256` directly.
- **itch.io (`butler`):** Copy [`itch/.itch.toml`](itch/.itch.toml) alongside the extracted signed ZIP folder (zero online OAuth `scope`), then validate locally with `butler validate <dir>` before any authorized `butler push`.
- **Steam (`SteamPipe`):** Copy [`steam/app_build.vdf.template`](steam/app_build.vdf.template) and [`steam/depot_windows_x64.vdf.template`](steam/depot_windows_x64.vdf.template) to a private directory outside Git, fill in the placeholder IDs and local paths, and verify with `"Preview" "1"` first.
