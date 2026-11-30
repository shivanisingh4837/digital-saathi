"""Digital Saathi backend."""
import sys

if sys.version_info < (3, 10):
    raise RuntimeError(
        f"Digital Saathi needs Python 3.10 or newer (this is {sys.version.split()[0]}). "
        "Install Python 3.11 (e.g. `brew install python@3.11`) and recreate the virtual "
        "environment: cd backend && rm -rf .venv && ./scripts/setup.sh"
    )
