#!/usr/bin/env bash
# One-time setup for the Phishing URL Detector on Ubuntu.
# Usage (from the folder containing app.py):  bash setup_ubuntu.sh
# Safe to re-run: finished steps are skipped.
set -euo pipefail
cd "$(dirname "$0")"

step() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
fail() { printf '\n\033[1;31mERROR: %s\033[0m\n' "$*" >&2; exit 1; }

[ -f app.py ] || fail "app.py not found. Put this script in the project folder."

step "1/5 Checking Python"
command -v python3 >/dev/null || fail "Python is missing. Run: sudo apt update && sudo apt install -y python3 python3-venv python3-pip"
python3 --version
python3 -c 'import sys; sys.exit(sys.version_info < (3, 11))' \
  || fail "Python 3.11 or newer is needed (Ubuntu 24.04 already has 3.12)."

step "2/5 Creating virtual environment and installing packages"
if [ ! -x .venv/bin/pip ]; then
  rm -rf .venv
  python3 -m venv .venv || fail "Could not create the environment. Run: sudo apt install -y python3-venv   then re-run this script."
fi
PY=.venv/bin/python
"$PY" -m pip install --upgrade pip
"$PY" -m pip install -r requirements.txt

step "3/5 Getting the dataset"
if [ ! -s data/raw/urls.csv ]; then
  if ! "$PY" -m src.data_loader --download-phiusiil; then
    # A half-finished zip would break every later attempt, so remove it.
    rm -f data/raw/phiusiil.zip
    fail "Dataset download failed. Re-run this script, or download the ZIP in a browser from
https://archive.ics.uci.edu/dataset/967/phiusiil+phishing+url+dataset
save it as data/raw/phiusiil.zip, and re-run this script."
  fi
fi

step "4/5 Extracting features and training (several minutes)"
"$PY" -m src.preprocessing
if [ ! -s models/phishing_detector.joblib ]; then
  "$PY" -m src.model_training
fi
"$PY" -m src.model_evaluation

step "5/5 Running the tests"
"$PY" -m pytest -q || printf "\nWARNING: some tests failed (see above). The app may still run.\n"

printf '\n\033[1;32mSetup finished.\033[0m Start the app with:\n\n  source .venv/bin/activate\n  streamlit run app.py --server.address localhost\n\nThen open http://localhost:8501\n'
