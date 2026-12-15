#!/usr/bin/env bash
# Print the URL given as $1 as a QR code in the terminal.
set -euo pipefail
[ $# -eq 1 ] || { echo "usage: qr.sh <url>" >&2; exit 2; }
uv run -q --with qrcode python -c 'import qrcode, sys; q = qrcode.QRCode(border=1); q.add_data(sys.argv[1]); q.print_ascii(invert=True)' "$1"
