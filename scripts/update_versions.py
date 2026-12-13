#!/usr/bin/env python3
"""
Automated updater for Strata CLI and GUI versions and hashes.

Fetches the latest stable release from GitHub, extracts asset information,
and updates packages/versions.json with versions and Nix SRI hashes.
"""

import base64
import hashlib
import json
import os
import re
import sys
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

# Configuration
REPO_OWNER = "Niko1221"
REPO_NAME = "Strata"
GITHUB_API_BASE = "https://api.github.com"
RELEASES_URL = f"{GITHUB_API_BASE}/repos/{REPO_OWNER}/{REPO_NAME}/releases"

# Platform mapping: Nix system -> (asset platform identifier, asset filename pattern)
CLI_PLATFORMS = {
    "x86_64-linux": ("linux-x86_64", r"strata-control-([\d.]+)-linux-x86_64\.tar\.gz"),
    "aarch64-linux": ("linux-aarch64", r"strata-control-([\d.]+)-linux-aarch64\.tar\.gz"),
    "aarch64-darwin": ("macos-arm64", r"strata-control-([\d.]+)-macos-arm64\.tar\.gz"),
}

# GUI: only x86_64-linux, asset pattern: Strata-{version}-linux-x86_64.AppImage
GUI_ASSET_PATTERN = r"Strata-([\d.]+)-linux-x86_64\.AppImage"

# Required assets that must exist for a valid update
REQUIRED_CLI_ASSETS = set(CLI_PLATFORMS.keys())
REQUIRED_GUI_ASSETS = {"x86_64-linux"}  # GUI only on x86_64-linux


class GitHubAPIError(Exception):
    """Raised when GitHub API requests fail."""
    pass


class AssetNotFoundError(Exception):
    """Raised when a required asset is missing from the release."""
    pass


def fetch_json(url: str, token: Optional[str] = None) -> Any:
    """Fetch JSON from a URL with optional GitHub token."""
    headers = {"Accept": "application/vnd.github+json"}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    
    req = urllib.request.Request(url, headers=headers)
    try:
        with urllib.request.urlopen(req, timeout=30) as response:
            return json.load(response)
    except urllib.error.HTTPError as e:
        if e.code == 403:
            raise GitHubAPIError("GitHub API rate limit exceeded or authentication failed")
        elif e.code == 404:
            raise GitHubAPIError(f"Resource not found: {url}")
        else:
            raise GitHubAPIError(f"GitHub API error {e.code}: {e.reason}")
    except urllib.error.URLError as e:
        raise GitHubAPIError(f"Network error: {e.reason}")


def get_latest_stable_release(token: Optional[str] = None) -> Dict[str, Any]:
    """Get the latest non-prerelease release from GitHub."""
    # First try the /releases/latest endpoint
    try:
        release = fetch_json(f"{RELEASES_URL}/latest", token)
        if not release.get("prerelease", False) and not release.get("draft", False):
            return release
    except GitHubAPIError:
        pass
    
    # Fallback: list releases and find the first non-prerelease
    releases = fetch_json(RELEASES_URL, token)
    for release in releases:
        if not release.get("prerelease", False) and not release.get("draft", False):
            return release
    
    raise GitHubAPIError("No stable release found")


def fetch_sha256sums(release_tag: str, token: Optional[str] = None) -> Dict[str, str]:
    """Fetch SHA256SUMS.txt from the release and parse it."""
    url = f"https://github.com/{REPO_OWNER}/{REPO_NAME}/releases/download/{release_tag}/SHA256SUMS.txt"
    headers = {}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    
    req = urllib.request.Request(url, headers=headers)
    try:
        with urllib.request.urlopen(req, timeout=30) as response:
            content = response.read().decode("utf-8")
    except urllib.error.HTTPError as e:
        if e.code == 404:
            return {}
        raise GitHubAPIError(f"Failed to fetch SHA256SUMS.txt: {e.reason}")
    except urllib.error.URLError as e:
        raise GitHubAPIError(f"Network error fetching SHA256SUMS.txt: {e.reason}")
    
    sums = {}
    for line in content.strip().split("\n"):
        parts = line.split()
        if len(parts) >= 2:
            hex_hash = parts[0]
            filename = " ".join(parts[1:])
            sums[filename] = hex_hash
    return sums


def hex_to_sri(hex_hash: str) -> str:
    """Convert hex SHA-256 to Nix SRI format (sha256-base64)."""
    binary = bytes.fromhex(hex_hash)
    b64 = base64.b64encode(binary).decode("ascii")
    return f"sha256-{b64}"


def extract_version_from_filename(filename: str, pattern: str) -> Optional[str]:
    """Extract version from asset filename using regex pattern."""
    match = re.search(pattern, filename)
    if match:
        return match.group(1)
    return None


def find_cli_assets(assets: List[Dict], sha256sums: Dict[str, str]) -> Dict[str, Dict]:
    """Find CLI assets for all supported platforms."""
    found = {}
    missing = []
    
    for nix_system, (asset_platform, pattern) in CLI_PLATFORMS.items():
        matched_asset = None
        for asset in assets:
            name = asset["name"]
            version = extract_version_from_filename(name, pattern)
            if version:
                matched_asset = asset
                break
        
        if not matched_asset:
            missing.append(f"CLI asset for {nix_system} (pattern: {pattern})")
            continue
        
        # Get hash: prefer GitHub API digest, fallback to SHA256SUMS.txt
        hex_hash = None
        if "digest" in matched_asset and matched_asset["digest"]:
            # GitHub API returns digest as "sha256:<hex>"
            digest = matched_asset["digest"]
            if digest.startswith("sha256:"):
                hex_hash = digest[7:]
        
        if not hex_hash and matched_asset["name"] in sha256sums:
            hex_hash = sha256sums[matched_asset["name"]]
        
        if not hex_hash:
            missing.append(f"Hash for CLI asset {matched_asset['name']} (not in API digest or SHA256SUMS.txt)")
            continue
        
        sri_hash = hex_to_sri(hex_hash)
        version = extract_version_from_filename(matched_asset["name"], pattern)
        
        found[nix_system] = {
            "version": version,
            "platform": asset_platform,
            "hash": sri_hash,
        }
    
    if missing:
        raise AssetNotFoundError(f"Missing required CLI assets: {', '.join(missing)}")
    
    return found


def find_gui_asset(assets: List[Dict], sha256sums: Dict[str, str]) -> Dict[str, str]:
    """Find GUI AppImage asset for x86_64-linux."""
    matched_asset = None
    for asset in assets:
        name = asset["name"]
        version = extract_version_from_filename(name, GUI_ASSET_PATTERN)
        if version:
            matched_asset = asset
            break
    
    if not matched_asset:
        raise AssetNotFoundError("GUI AppImage asset not found (pattern: Strata-<version>-linux-x86_64.AppImage)")
    
    # Get hash
    hex_hash = None
    if "digest" in matched_asset and matched_asset["digest"]:
        digest = matched_asset["digest"]
        if digest.startswith("sha256:"):
            hex_hash = digest[7:]
    
    if not hex_hash and matched_asset["name"] in sha256sums:
        hex_hash = sha256sums[matched_asset["name"]]
    
    if not hex_hash:
        raise AssetNotFoundError(f"Hash for GUI asset {matched_asset['name']} not found")
    
    sri_hash = hex_to_sri(hex_hash)
    version = extract_version_from_filename(matched_asset["name"], GUI_ASSET_PATTERN)
    
    return {
        "releaseVersion": matched_asset.get("tag_name", ""),  # Will be overridden by release tag
        "version": version,
        "hash": sri_hash,
    }


def load_versions_json(path: Path) -> Dict:
    """Load existing versions.json."""
    with open(path, "r") as f:
        return json.load(f)


def save_versions_json(path: Path, data: Dict) -> None:
    """Save versions.json with consistent formatting."""
    with open(path, "w") as f:
        json.dump(data, f, indent=4)
        f.write("\n")  # Ensure trailing newline


def versions_equal(old: Dict, new: Dict) -> bool:
    """Compare two version dicts for equality (ignoring formatting)."""
    return json.dumps(old, sort_keys=True) == json.dumps(new, sort_keys=True)


def write_github_output(key: str, value: str) -> None:
    """Write output to GITHUB_OUTPUT file for GitHub Actions."""
    github_output = os.environ.get("GITHUB_OUTPUT")
    if github_output:
        with open(github_output, "a") as f:
            f.write(f"{key}={value}\n")


def main() -> int:
    # Get GitHub token from environment (optional but recommended for rate limits)
    token = os.environ.get("GITHUB_TOKEN")
    
    versions_path = Path("packages/versions.json")
    if not versions_path.exists():
        print(f"Error: {versions_path} not found", file=sys.stderr)
        return 1
    
    try:
        # Load current versions
        current_versions = load_versions_json(versions_path)
        
        # Fetch latest release
        print("Fetching latest stable release...")
        release = get_latest_stable_release(token)
        release_tag = release["tag_name"]  # e.g., "v0.2.30"
        release_version = release_tag.lstrip("v")  # e.g., "0.2.30"
        
        print(f"Latest release: {release_tag}")
        
        # Fetch SHA256SUMS.txt for hash verification
        print("Fetching SHA256SUMS.txt...")
        sha256sums = fetch_sha256sums(release_tag, token)
        
        # Find CLI assets
        print("Finding CLI assets...")
        cli_assets = find_cli_assets(release["assets"], sha256sums)
        
        # Find GUI asset
        print("Finding GUI asset...")
        gui_info = find_gui_asset(release["assets"], sha256sums)
        gui_info["releaseVersion"] = release_version  # Use release tag version
        
        # Build new versions.json
        new_versions = {
            "cli": {
                "releaseVersion": release_version,
                "assets": cli_assets,
            },
            "gui": gui_info,
        }
        
        # Check if anything actually changed (full metadata comparison)
        if versions_equal(current_versions, new_versions):
            print("Already up to date.")
            write_github_output("new_version", release_version)
            return 0
        
        # Save updated versions.json
        print("Updating versions.json...")
        save_versions_json(versions_path, new_versions)
        
        # Output for GitHub Actions
        write_github_output("new_version", release_version)
        
        print("Successfully updated versions.json")
        print(f"  CLI release version: {release_version}")
        for sys_name, asset in cli_assets.items():
            print(f"  CLI {sys_name}: version={asset['version']}, hash={asset['hash']}")
        print(f"  GUI version: {gui_info['version']}, hash={gui_info['hash']}")
        
        return 0
    
    except GitHubAPIError as e:
        print(f"GitHub API error: {e}", file=sys.stderr)
        return 1
    except AssetNotFoundError as e:
        print(f"Asset error: {e}", file=sys.stderr)
        return 1
    except json.JSONDecodeError as e:
        print(f"JSON error: {e}", file=sys.stderr)
        return 1
    except Exception as e:
        print(f"Unexpected error: {e}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())