#!/usr/bin/env python3
"""Render build/opnsense/config.xml from opnsense/config.xml.tmpl and .env.

The root password is stored as a bcrypt hash, the format OPNsense uses.
"""
import os
import pathlib
import string
import sys

try:
    import bcrypt
except ImportError:
    sys.exit("python bcrypt module missing: pip install -r requirements.txt")

root = pathlib.Path(__file__).resolve().parent.parent
pw = os.environ.get("OPNSENSE_ROOT_PASSWORD", "")
if not pw or pw.startswith("CHANGE_ME"):
    sys.exit("OPNSENSE_ROOT_PASSWORD not set; run make init first")

tmpl = string.Template((root / "opnsense" / "config.xml.tmpl").read_text())
out = tmpl.substitute(
    # OPNsense (PHP) writes $2y$; same algorithm as $2b$, so swap the prefix for consistency.
    ROOT_PASSWORD_HASH="$2y$" + bcrypt.hashpw(pw.encode(), bcrypt.gensalt(rounds=11)).decode()[4:],
    LAB_DOMAIN="lab.local",
    LAN_IP="10.10.10.1",
    LAN_PREFIX="24",
    DHCP_START="10.10.10.100",
    DHCP_END="10.10.10.199",
    DNS_SERVER="10.10.10.10",
)
dest = root / "build" / "opnsense"
dest.mkdir(parents=True, exist_ok=True)
(dest / "config.xml").write_text(out)
os.chmod(dest / "config.xml", 0o600)
print(f"Wrote {dest / 'config.xml'}")
