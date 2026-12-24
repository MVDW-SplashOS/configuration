#!/usr/bin/env python3
"""make_index.py OUT: the recipes and index.json of drivers/ in the folder OUT.

With the environment variable DRIVERS_KEY (an ed25519 key, PEM) it is signed.
"""
import gzip, hashlib, io, json, os, pathlib, subprocess, sys, tarfile, tempfile, time

import yaml

HERE = pathlib.Path(__file__).resolve().parent
URL = "https://syspkg.splashos.com/drivers"


def recipe(d: pathlib.Path) -> bytes:
    """Always the same bytes for the same files."""
    raw = io.BytesIO()
    with tarfile.open(fileobj=raw, mode="w", format=tarfile.USTAR_FORMAT, dereference=True) as t:
        for f in sorted(d.iterdir()):
            if f.name not in ("driver.yml", "devices.txt"):
                info = t.gettarinfo(f, f.name)
                info.uid = info.gid = info.mtime = 0
                info.uname = info.gname = ""
                info.mode = 0o644
                with open(f, "rb") as data:
                    t.addfile(info, data)
    return gzip.compress(raw.getvalue(), mtime=0)


def driver(d: pathlib.Path, out: pathlib.Path) -> dict:
    v = yaml.safe_load((d / "driver.yml").read_text())
    data = recipe(d)
    total = hashlib.sha256(data).hexdigest()
    # a name that is new when the recipe is: caches can keep it for ever
    path = f"{d.name}/{d.name}-{v['version']}-{total[:12]}.tar.gz"
    (out / path).parent.mkdir(parents=True, exist_ok=True)
    (out / path).write_bytes(data)
    for f in v["fits"]:
        if name := f.pop("devices_file", None):
            f["devices"] = (d / name).read_text().split()
    v["recipe"] = {"url": f"{URL}/{path}", "name": "recipe.tar.gz", "sha256": total, "size": len(data)}
    for x in [v["recipe"], *v["downloads"]]:
        assert x["url"].startswith("https://") and len(x["sha256"]) == 64 and x["size"] > 0, x
    return {"name": d.name, **v}


def main() -> None:
    out = pathlib.Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    drivers = [driver(f.parent, out) for f in sorted(HERE.glob("*/driver.yml"))]
    index = out / "index.json"
    index.write_text(json.dumps({"format": 1, "made": int(time.time()), "drivers": drivers}, indent=1))
    if key := os.environ.get("DRIVERS_KEY"):
        with tempfile.NamedTemporaryFile("w", suffix=".pem") as k:  # only for this user
            k.write(key.strip() + "\n")
            k.flush()
            subprocess.run(["openssl", "pkeyutl", "-sign", "-inkey", k.name, "-rawin", "-in", index, "-out", out / "index.json.sig"], check=True)
    print(f"{len(drivers)} drivers:", ", ".join(f"{d['name']} {d['version']}" for d in drivers))


main()
