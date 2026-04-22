"""
RetailPulse — Download Olist Dataset from Kaggle

Downloads the Brazilian E-Commerce dataset from Kaggle using the Kaggle API.
Requires KAGGLE_USERNAME and KAGGLE_KEY environment variables (from ~/.kaggle/kaggle.json
or .env file).

Usage:
    python ingestion/batch/download_olist.py

Dataset: https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce
"""

import os
import zipfile
import logging
from pathlib import Path

from config import DATA_DIR, KAGGLE_DATASET, OLIST_FILES

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
)
log = logging.getLogger(__name__)


def download_dataset() -> None:
    """Download and extract the Olist dataset using the Kaggle API."""
    try:
        import kaggle  # noqa: F401 — triggers Kaggle API auth check
    except ImportError:
        raise ImportError("Install kaggle: pip install kaggle")

    DATA_DIR.mkdir(parents=True, exist_ok=True)
    zip_path = DATA_DIR / "brazilian-ecommerce.zip"

    log.info(f"Downloading dataset '{KAGGLE_DATASET}' → {DATA_DIR}")
    os.system(
        f"kaggle datasets download -d {KAGGLE_DATASET} -p {DATA_DIR} --force"
    )

    if not zip_path.exists():
        raise FileNotFoundError(
            f"Download failed. Expected zip at {zip_path}. "
            "Check your KAGGLE_USERNAME and KAGGLE_KEY."
        )

    log.info("Extracting zip...")
    with zipfile.ZipFile(zip_path, "r") as zf:
        zf.extractall(DATA_DIR)

    zip_path.unlink()  # remove zip to save disk space
    log.info(f"Extracted {len(list(DATA_DIR.glob('*.csv')))} CSV files to {DATA_DIR}")


def validate_files() -> None:
    """Verify all expected Olist files are present after download."""
    missing = []
    for filename in OLIST_FILES:
        if not (DATA_DIR / filename).exists():
            missing.append(filename)

    if missing:
        raise FileNotFoundError(
            f"Missing expected files after download: {missing}\n"
            f"Found: {list(DATA_DIR.glob('*.csv'))}"
        )

    log.info("All expected Olist CSV files are present:")
    for filename in OLIST_FILES:
        size_mb = (DATA_DIR / filename).stat().st_size / (1024 * 1024)
        log.info(f"  {filename} ({size_mb:.1f} MB)")


if __name__ == "__main__":
    download_dataset()
    validate_files()
    log.info("Download complete. Run upload_to_stage.py next.")
