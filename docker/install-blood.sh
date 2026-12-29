#!/bin/sh
# Install a pinned Blood toolchain into /opt/blood for container builds.
# QEMU linux/amd64 on Apple Silicon can make GNU tar fail with ENOSYS; retry
# listing and extract with python3 tarfile when that happens.
set -eu
BLOOD_VERSION="${BLOOD_VERSION:-0.0.26}"
export HOME="${HOME:-/root}"

shim_dir="$(mktemp -d)"
trap 'rm -rf "$shim_dir"' EXIT
cat > "$shim_dir/tar" <<'EOF'
#!/bin/sh
real=/usr/bin/tar
[ -x "$real" ] || real=/bin/tar
out="$(mktemp)"
err="$(mktemp)"
if "$real" "$@" >"$out" 2>"$err"; then
  cat "$out"
  cat "$err" >&2
  rm -f "$out" "$err"
  exit 0
fi
echo "tar failed; retrying with python3" >&2
cat "$err" >&2
rm -f "$out" "$err"
command -v python3 >/dev/null
python3 - "$@" <<'PY'
import os
import sys
import tarfile

args = sys.argv[1:]
mode = None
archive = None
dest = "."
verbose = False
i = 0
while i < len(args):
    arg = args[i]
    if arg == "-C":
        i += 1
        dest = args[i]
    elif arg.startswith("-C") and arg != "-C":
        dest = arg[2:]
    elif arg in ("-f", "--file"):
        i += 1
        archive = args[i]
    elif arg.startswith("-"):
        flags = arg[1:] if not arg.startswith("--") else arg
        if "t" in flags:
            mode = "list"
        elif "x" in flags:
            mode = "extract"
        if "v" in flags:
            verbose = True
        if "f" in flags and archive is None and i + 1 < len(args) and not args[i + 1].startswith("-"):
            i += 1
            archive = args[i]
    elif archive is None:
        archive = arg
    i += 1

if mode is None or not archive:
    sys.stderr.write("unsupported tar invocation for python fallback\n")
    sys.exit(2)

with tarfile.open(archive, "r:*") as tf:
    members = tf.getmembers()
    if mode == "list":
        for m in members:
            if verbose:
                kind = "d" if m.isdir() else "-"
                sys.stdout.write(f"{kind}rw-r--r-- 0/0 {m.size} {m.name}\n")
            else:
                sys.stdout.write(f"{m.name}\n")
    else:
        os.makedirs(dest, exist_ok=True)
        kwargs = {}
        if hasattr(tarfile, "data_filter"):
            kwargs["filter"] = "data"
        tf.extractall(dest, **kwargs)
PY
EOF
chmod +x "$shim_dir/tar"
export PATH="$shim_dir:$PATH"

curl -fsSL https://blood-lang.org/install.sh | sh -s -- --version "$BLOOD_VERSION" --root /opt/blood
ln -sfn /opt/blood/bin/blood /usr/local/bin/blood
blood --version
