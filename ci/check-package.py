#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Fabian Drywa
# SPDX-License-Identifier: GPL-3.0-or-later
"""Validate the Plasma 6 widget package layout, metadata, and static guardrails.

Enforces product identity (D-002, D-003), required package layout, and the
Plasma 6 static guardrails in AGENTS.md section 2 (D-009).
"""

from __future__ import annotations

import json
import os
import re
import sys
from pathlib import Path

EXPECTED_ID = "io.github.vondor.antigravityusage"
EXPECTED_NAME = "Antigravity Usage"
EXPECTED_LICENSE = "GPL-3.0-or-later"
EXPECTED_WEBSITE = "https://github.com/Vondor/plasma-antigravity-usage"
EXPECTED_PACKAGE_STRUCTURE = "Plasma/Applet"
EXPECTED_MIN_PLASMA_API = "6.0"

# Matches serpentsoftware.de URLs or bare domain references, but NOT email
# addresses such as dev@serpentsoftware.de.
SERPENT_URL_RE = re.compile(
    r"(?i)(?:https?://[^\s\"'<>]*serpentsoftware\.de|(?:^|[^@\w.-])(?:www\.)?serpentsoftware\.de\b)"
)

XMLHTTPREQUEST_RE = re.compile(r"\bXMLHttpRequest\b")
CFG_CACHE_PROP_RE = re.compile(
    r"\bproperty\s+\w+\s+(cfg_[A-Za-z0-9_]*(?:cache|history|snapshot(?!path\b))[A-Za-z0-9_]*)\b",
    re.IGNORECASE,
)
# Detect dynamic command strings in DataSource.connectSource(...) or connectedSources: [...]
CONNECT_SOURCE_CALL_RE = re.compile(r"\bconnectSource\s*\(([^)]*)\)", re.DOTALL)
CONNECTED_SOURCES_RE = re.compile(r"\bconnectedSources\s*:\s*([^\n;}]+)")


# Guardrail #3 (D-009): QtQuick.LocalStorage only inside CacheStore.qml; never instantiate CacheStore directly.
LOCAL_STORAGE_IMPORT_RE = re.compile(r"(?:^|[.\s;])import\s+QtQuick\.LocalStorage\b")
DIRECT_CACHESTORE_RE = re.compile(r"\bCacheStore\s*\{")

# Guardrail #6 / D-012: No local-RPC (--csrf_token) or external OAuth/credential-store scraping.
FORBIDDEN_SCRAPE_PATTERNS: tuple[tuple[str, re.Pattern[str]], ...] = (
    ("local-RPC csrf_token scraping", re.compile(r"(?i)(?:--)?csrf_token\b")),
    ("undocumented Google internal endpoint", re.compile(r"(?i)cloudcode-pa\.googleapis\.com")),
    ("undocumented quota RPC method", re.compile(r"(?i)\bretrieveUserQuotaSummary\b")),
    ("undocumented internal API path", re.compile(r"(?i)\bv1internal\b")),
    ("Antigravity Desktop config/token read", re.compile(r"(?i)\.config/Antigravity\b")),
    ("VS Code config/token read", re.compile(r"(?i)\.config/Code\b")),
    ("Chrome profile/credential read", re.compile(r"(?i)\.config/google-chrome\b")),
    ("KWallet credential store scraping", re.compile(r"(?i)\bkwallet\b")),
    ("GNOME keyring file scraping", re.compile(r"(?i)login\.keyring\b")),
    ("OAuth client_secret extraction", re.compile(r"(?i)\bclient_secret\b")),
)


def strip_js_comments(text: str) -> str:
    """Strip // and /* ... */ comments while preserving string literals and line count."""
    out: list[str] = []
    i = 0
    n = len(text)
    in_str: str | None = None
    while i < n:
        ch = text[i]
        nxt = text[i + 1] if i + 1 < n else ""
        if in_str is not None:
            out.append(ch)
            if ch == "\\" and i + 1 < n:
                out.append(nxt)
                i += 2
                continue
            if ch == in_str:
                in_str = None
            i += 1
            continue
        if ch in ("'", '"', "`"):
            in_str = ch
            out.append(ch)
            i += 1
            continue
        if ch == "/" and nxt == "/":
            while i < n and text[i] != "\n":
                i += 1
            continue
        if ch == "/" and nxt == "*":
            i += 2
            while i + 1 < n and not (text[i] == "*" and text[i + 1] == "/"):
                if text[i] == "\n":
                    out.append("\n")
                i += 1
            i += 2
            continue
        out.append(ch)
        i += 1
    return "".join(out)


def strip_sh_comments(text: str) -> str:
    """Strip POSIX shell # comments while preserving quotes, ${#var}, and line count."""
    out: list[str] = []
    i = 0
    n = len(text)
    in_single = False
    in_double = False
    while i < n:
        ch = text[i]
        if in_single:
            out.append(ch)
            if ch == "'":
                in_single = False
            i += 1
            continue
        if in_double:
            out.append(ch)
            if ch == "\\" and i + 1 < n:
                out.append(text[i + 1])
                i += 2
                continue
            if ch == '"':
                in_double = False
            i += 1
            continue
        if ch == "\\" and i + 1 < n:
            out.append(ch)
            out.append(text[i + 1])
            i += 2
            continue
        if ch == "'":
            in_single = True
            out.append(ch)
            i += 1
            continue
        if ch == '"':
            in_double = True
            out.append(ch)
            i += 1
            continue
        if ch == "#":
            prev = text[i - 1] if i > 0 else "\n"
            if prev in ("\n", " ", "\t", ";", "&", "|", "(", ")"):
                while i < n and text[i] != "\n":
                    i += 1
                continue
        out.append(ch)
        i += 1
    return "".join(out)


def has_dynamic_interpolation(expr: str) -> bool:
    """Return True if an expression contains string concatenation or template interpolation."""
    if "+" in expr:
        return True
    if "`" in expr and "${" in expr:
        return True
    return False


def validate_metadata(package_dir: Path, errors: list[str]) -> None:
    meta_path = package_dir / "metadata.json"
    if not meta_path.is_file():
        errors.append(f"Missing required metadata file: {meta_path}")
        return

    try:
        data = json.loads(meta_path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        errors.append(f"Invalid JSON in {meta_path}: {exc}")
        return

    if not isinstance(data, dict):
        errors.append(f"{meta_path}: root JSON value must be an object")
        return

    kplugin = data.get("KPlugin")
    if not isinstance(kplugin, dict):
        errors.append(f"{meta_path}: missing or invalid 'KPlugin' object")
        return

    checks = [
        ("KPlugin.Id", kplugin.get("Id"), EXPECTED_ID),
        ("KPlugin.Name", kplugin.get("Name"), EXPECTED_NAME),
        ("KPlugin.License", kplugin.get("License"), EXPECTED_LICENSE),
        ("KPlugin.Website", kplugin.get("Website"), EXPECTED_WEBSITE),
        ("KPackageStructure", data.get("KPackageStructure"), EXPECTED_PACKAGE_STRUCTURE),
        (
            "X-Plasma-API-Minimum-Version",
            data.get("X-Plasma-API-Minimum-Version"),
            EXPECTED_MIN_PLASMA_API,
        ),
    ]
    for field, actual, expected in checks:
        if actual != expected:
            errors.append(
                f"{meta_path}: {field} must be {expected!r}, got {actual!r}"
            )

    for non_empty in ("Version", "Description"):
        val = kplugin.get(non_empty)
        if not isinstance(val, str) or not val.strip():
            errors.append(f"{meta_path}: KPlugin.{non_empty} must be a non-empty string")

    # Reject serpentsoftware.de URLs anywhere in metadata.json outside Author Email.
    def check_no_serpent_url(obj: object, path_label: str) -> None:
        if isinstance(obj, dict):
            for key, value in obj.items():
                if path_label.endswith("Authors[]") and key == "Email":
                    continue
                check_no_serpent_url(value, f"{path_label}.{key}" if path_label else key)
        elif isinstance(obj, list):
            for item in obj:
                check_no_serpent_url(item, f"{path_label}[]")
        elif isinstance(obj, str):
            if SERPENT_URL_RE.search(obj):
                errors.append(
                    f"{meta_path}: forbidden serpentsoftware.de URL in {path_label} ({obj!r}); "
                    f"use {EXPECTED_WEBSITE!r} (D-002)"
                )

    check_no_serpent_url(data, "")


def validate_layout(package_dir: Path, errors: list[str]) -> None:
    main_qml = package_dir / "contents" / "ui" / "main.qml"
    if not main_qml.is_file():
        errors.append(f"Missing required QML entry point: {main_qml}")

    fetch_script = package_dir / "contents" / "scripts" / "fetch_usage.sh"
    if not fetch_script.is_file():
        errors.append(f"Missing required fetcher script: {fetch_script}")
    elif not os.access(fetch_script, os.X_OK):
        errors.append(f"Fetcher script must be executable (+x): {fetch_script}")


def validate_qml_guardrails(package_dir: Path, errors: list[str]) -> None:
    contents_dir = package_dir / "contents"
    if not contents_dir.is_dir():
        return

    qml_files = sorted(
        list(contents_dir.rglob("*.qml")) + list(contents_dir.rglob("*.js"))
    )
    for qml_file in qml_files:
        try:
            raw = qml_file.read_text(encoding="utf-8")
        except OSError as exc:
            errors.append(f"Unable to read {qml_file}: {exc}")
            continue

        stripped = strip_js_comments(raw)

        # D-002: No serpentsoftware.de URLs in QML/JS files.
        for lineno, line in enumerate(stripped.splitlines(), start=1):
            if SERPENT_URL_RE.search(line):
                errors.append(
                    f"{qml_file}:{lineno}: forbidden serpentsoftware.de URL (D-002); "
                    f"use {EXPECTED_WEBSITE}"
                )

        # Guardrail #2 (D-009): No XMLHttpRequest usage (disabled for local files in Qt 6).
        for match in XMLHTTPREQUEST_RE.finditer(stripped):
            lineno = stripped.count("\n", 0, match.start()) + 1
            errors.append(
                f"{qml_file}:{lineno}: forbidden XMLHttpRequest usage "
                "(AGENTS.md section 2 guardrail #2 / D-009)"
            )

        # Guardrail #3 (D-009): QtQuick.LocalStorage only inside CacheStore.qml,
        # and CacheStore must only be loaded lazily via a Loader.
        if qml_file.name != "CacheStore.qml":
            for match in LOCAL_STORAGE_IMPORT_RE.finditer(stripped):
                lineno = stripped.count("\n", 0, match.start()) + 1
                errors.append(
                    f"{qml_file}:{lineno}: forbidden bare QtQuick.LocalStorage import "
                    "outside CacheStore.qml; load CacheStore.qml lazily via a Loader "
                    "(AGENTS.md section 2 guardrail #3 / D-009 / D-042)"
                )

        if qml_file.suffix == ".qml":
            for match in DIRECT_CACHESTORE_RE.finditer(stripped):
                lineno = stripped.count("\n", 0, match.start()) + 1
                errors.append(
                    f"{qml_file}:{lineno}: forbidden direct CacheStore instantiation; "
                    "load CacheStore.qml lazily via a Loader "
                    "(AGENTS.md section 2 guardrail #3 / D-009 / D-042)"
                )

        # Guardrail #5 (D-009): No cfg_ bindings for internal cache keys on config pages.
        if qml_file.name.lower().startswith("config") and qml_file.suffix == ".qml":
            for match in CFG_CACHE_PROP_RE.finditer(stripped):
                lineno = stripped.count("\n", 0, match.start()) + 1
                prop_name = match.group(1)
                errors.append(
                    f"{qml_file}:{lineno}: forbidden internal cache config property "
                    f"'{prop_name}' on config page (AGENTS.md section 2 guardrail #5 / D-009)"
                )

        # Guardrail #1 (D-009): Constant DataSource executable commands only.
        for match in CONNECT_SOURCE_CALL_RE.finditer(stripped):
            expr = match.group(1).strip()
            if has_dynamic_interpolation(expr):
                lineno = stripped.count("\n", 0, match.start()) + 1
                errors.append(
                    f"{qml_file}:{lineno}: dynamic string interpolation in connectSource({expr!r}) "
                    "leaks plasmashell memory (~5.6 MB/min); use strictly constant command strings "
                    "(AGENTS.md section 2 guardrail #1 / D-009)"
                )

        for match in CONNECTED_SOURCES_RE.finditer(stripped):
            expr = match.group(1).strip()
            if has_dynamic_interpolation(expr):
                lineno = stripped.count("\n", 0, match.start()) + 1
                errors.append(
                    f"{qml_file}:{lineno}: dynamic string interpolation in connectedSources ({expr!r}) "
                    "leaks plasmashell memory (~5.6 MB/min); use strictly constant command strings "
                    "(AGENTS.md section 2 guardrail #1 / D-009)"
                )


def validate_self_bindings(package_dir: Path, errors: list[str]) -> None:
    """Reject `name: name` bindings: QML resolves the value to the property itself (a loop)."""
    for qml_file in sorted((package_dir / "contents").rglob("*.qml")):
        for line_no, line in enumerate(qml_file.read_text(encoding="utf-8").splitlines(), 1):
            match = re.fullmatch(r"\s*([A-Za-z_]\w*)\s*:\s*([A-Za-z_]\w*)\s*;?\s*(?://.*)?", line)
            if match and match.group(1) == match.group(2):
                errors.append(f"{qml_file}:{line_no}: '{match.group(1)}' is bound to itself (binding loop)")


def validate_credential_guardrails(package_dir: Path, errors: list[str]) -> None:
    """Enforce Guardrail #6 / D-012 across all QML, JS, and shell scripts in package/."""
    code_files = sorted(
        list(package_dir.rglob("*.qml"))
        + list(package_dir.rglob("*.js"))
        + list(package_dir.rglob("*.sh"))
    )
    for code_file in code_files:
        try:
            raw = code_file.read_text(encoding="utf-8")
        except OSError as exc:
            errors.append(f"Unable to read {code_file}: {exc}")
            continue

        stripped = (
            strip_sh_comments(raw) if code_file.suffix == ".sh" else strip_js_comments(raw)
        )

        for label, pattern in FORBIDDEN_SCRAPE_PATTERNS:
            for match in pattern.finditer(stripped):
                lineno = stripped.count("\n", 0, match.start()) + 1
                errors.append(
                    f"{code_file}:{lineno}: forbidden {label} pattern {match.group(0)!r} "
                    "(AGENTS.md section 2 guardrail #6 / D-012 / D-042)"
                )


def main(argv: list[str]) -> int:
    repo_root = Path(__file__).resolve().parent.parent
    if len(argv) > 2:
        print(f"Usage: {argv[0]} [package_dir]", file=sys.stderr)
        return 2

    package_dir = Path(argv[1]).resolve() if len(argv) == 2 else (repo_root / "package")
    if not package_dir.is_dir():
        print(f"ERROR: package directory not found: {package_dir}", file=sys.stderr)
        return 1

    errors: list[str] = []
    validate_metadata(package_dir, errors)
    validate_layout(package_dir, errors)
    validate_qml_guardrails(package_dir, errors)
    validate_self_bindings(package_dir, errors)
    validate_credential_guardrails(package_dir, errors)

    if errors:
        print(f"Package validation failed for {package_dir}:", file=sys.stderr)
        for err in errors:
            print(f"  - {err}", file=sys.stderr)
        return 1

    print(f"OK: package validation passed ({package_dir})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
