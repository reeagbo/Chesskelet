"""Restore exact archived fixtures from the original recovery ZIP, without compilation."""
import argparse
import hashlib
import json
from pathlib import Path
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parent.parent

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("--all", action="store_true", help="Also restore optional TAP, BIN and SYM release files.")
    args = parser.parse_args()
    manifest = json.loads((ROOT / "tests/fixture-manifest.json").read_text())
    with ZipFile(args.archive) as z:
        payloads = {}
        for name, digest in manifest.items():
            if not args.all and not name.startswith("tests/"):
                continue
            matches = [p for p in z.namelist() if p == name or p.endswith("/" + name)]
            if len(matches) != 1:
                raise ValueError(f"Missing or ambiguous archive member: {name}")
            data = z.read(matches[0])
            if hashlib.sha256(data).hexdigest() != digest:
                raise ValueError(f"SHA-256 mismatch: {name}")
            target = ROOT / name
            if target.exists() and target.read_bytes() != data:
                raise FileExistsError(f"Refusing to overwrite modified file: {target}")
            payloads[target] = data
        for target, data in payloads.items():
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(data)
    print(f"Restored {len(payloads)} verified files.")

if __name__ == "__main__":
    main()
