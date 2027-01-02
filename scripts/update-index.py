#!/usr/bin/env python3
"""Writes and signs the list of files of a version, which the program reads to update itself (src/update.blood).

    python3 scripts/update-index.py VERSION KEY.pem OUT FILE...

KEY.pem is an Ed25519 private key that openssl 3 reads; the program only accepts the ones in its KEYS. The first line of OUT is the
signature of everything after it: a header, the version, and the name, size and SHA-256 of each file."""
import hashlib, os, re, shutil, subprocess, sys, tempfile

version, key, out, files = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:]
assert re.fullmatch(r"\d+\.\d+\.\d+", version) and files
ssl = os.environ.get("OPENSSL") or next((p for p in ("/opt/homebrew/opt/openssl/bin/openssl", "/usr/local/opt/openssl/bin/openssl") if os.path.exists(p)), None) or shutil.which("openssl")
lines = ["bloodyterm-update 1", "version " + version]
for path in sorted(files, key=os.path.basename):
    name = os.path.basename(path)
    assert re.fullmatch(r"[A-Za-z0-9._-]+", name), name
    sha = hashlib.sha256()
    with open(path, "rb") as f:
        while block := f.read(1 << 20):
            sha.update(block)
    lines.append(f"{name} {os.path.getsize(path)} {sha.hexdigest()}")
body = ("\n".join(lines) + "\n").encode()
with tempfile.TemporaryDirectory() as tmp:
    what, sig = os.path.join(tmp, "body"), os.path.join(tmp, "sig")
    with open(what, "wb") as f:
        f.write(body)
    subprocess.run([ssl, "pkeyutl", "-sign", "-rawin", "-inkey", key, "-in", what, "-out", sig], check=True)
    with open(sig, "rb") as f:
        signed = f.read()
assert len(signed) == 64
with open(out, "wb") as f:
    f.write(signed.hex().encode() + b"\n" + body)
