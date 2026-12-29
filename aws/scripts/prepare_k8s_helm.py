# Copyright 2026 Esri
#
# Licensed under the Apache License Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
# http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

# This script downloads and extracts the specified Helm chart version for ArcGIS Enterprise on Kubernetes.
#
# Usage:
#   python -m prepare_k8s_helm
#
# Reads a JSON object from stdin with these fields:
#   index_file  - Path to the downloads index JSON file.
#   install_dir - Directory where the Helm chart is installed.
#   version     - Helm chart version used as the installation subdirectory.
#   tarball     - Helm chart archive filename listed in the downloads index.
#
# Writes a JSON object to stdout:
#   {"directory": "<install_dir>/<version>"}

import json
import re
import subprocess
import sys
import tempfile
from pathlib import Path


def run_command(command: list[str]) -> None:
    result = subprocess.run(command, capture_output=True, text=True)
    if result.returncode:
        details = re.sub(r"https?://[^\s'\"]+", "<redacted URL>", result.stdout + result.stderr)
        raise RuntimeError(f"{command[0]} failed with exit code {result.returncode}:\n{details}")


def prepare(query):
    for key in ("version", "tarball"):
        value = query[key]
        if not value or value in (".", "..") or "/" in value or "\\" in value:
            raise ValueError(f"Chart {key} must be a single path component.")

    directory = f"{query['install_dir']}/{query['version']}"
    chart = Path(directory)
    if not chart.exists():
        install_dir = Path(query["install_dir"])
        install_dir.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(prefix=".helm-charts-", dir=install_dir) as temporary_dir:
            run_command([
                sys.executable, "-m", "download_files", "-f", query["index_file"],
                "-d", temporary_dir,
            ])
            run_command(["tar", "-xzf", str(Path(temporary_dir) / query["tarball"]), "-C", temporary_dir])
            extracted = Path(temporary_dir) / "arcgis-enterprise"
            if not (extracted / "configure.yaml").is_file() or not (extracted / "Chart.yaml").is_file():
                raise ValueError("The downloaded archive does not contain a complete Helm chart.")
            extracted.rename(chart)

    if not (chart / "configure.yaml").is_file() or not (chart / "Chart.yaml").is_file():
        raise ValueError(f"The Helm chart at {chart} is incomplete.")

    return {"directory": directory}


if __name__ == "__main__":
    try:
        print(json.dumps(prepare(json.load(sys.stdin))))
    except (KeyError, OSError, RuntimeError, ValueError) as error:
        print(f"Failed to prepare Helm charts: {error}", file=sys.stderr)
        sys.exit(1)
