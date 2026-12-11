#!/usr/bin/env python3
"""Unit tests for vuln-radar matching primitives."""

import importlib.util
import json
import os
import unittest

SPEC = importlib.util.spec_from_file_location(
    "vuln_radar", os.path.join(os.path.dirname(__file__), "vuln-radar.py")
)
VR = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(VR)


class VersionTests(unittest.TestCase):
    def test_dpkg_epoch(self):
        self.assertTrue(VR.version_lt("1:1.0-1", "1:1.1-1"))

    def test_dpkg_tilde(self):
        self.assertTrue(VR.version_lt("1.0~rc1-1", "1.0-1"))

    def test_dpkg_debian_revision(self):
        self.assertTrue(VR.version_lt("3.5.7-1~deb13u3", "3.5.7-1~deb13u4"))

    def test_kernel(self):
        self.assertTrue(VR.version_lt("6.12.74-2", "6.12.117-1"))

    def test_php(self):
        self.assertTrue(VR.version_lt("8.3.36", "8.3.37"))
        self.assertFalse(VR.version_lt("8.3.37", "8.3.37"))


class MatchTests(unittest.TestCase):
    def test_debian_affected_and_fixed(self):
        data = {
            "openssl": {
                "CVE-2026-1": {
                    "releases": {
                        "trixie": {
                            "fixed_version": "3.5.7-1~deb13u4",
                            "status": "resolved",
                            "urgency": "high",
                        }
                    },
                    "description": "test",
                }
            }
        }
        asset = {"os": "debian", "release": "trixie", "_name": "test"}
        res, unknown = VR.debian_match(asset, "openssl", "3.5.7-1~deb13u3", data, {})
        self.assertEqual(len(res), 1)
        self.assertEqual(unknown, 0)
        res, unknown = VR.debian_match(asset, "openssl", "3.5.7-1~deb13u4", data, {})
        self.assertEqual(res, [])

    def test_php(self):
        php = {"CVE-2026-2": {"8.3": "8.3.37"}}
        asset = {"os": "upstream", "_name": "test"}
        res, _ = VR.upstream_match(asset, "php", "8.3.36", php, {}, {}, {}, source="upstream")
        self.assertEqual([r["cve"] for r in res], ["CVE-2026-2"])

    def test_nginx_130_7_is_fixed(self):
        nginx = {
            "CVE-2026-3": {
                "fixed": "1.30.7",
                "nv_versions": ["1.30.7", "1.31.9"],
                "vuln_min": "0.9.6",
                "vuln_max": "1.31.8",
                "severity": "medium",
            }
        }
        asset = {"os": "upstream", "_name": "test"}
        res, _ = VR.upstream_match(asset, "nginx", "1.30.7", {}, nginx, {}, {})
        self.assertEqual(res, [])
        res, _ = VR.upstream_match(asset, "nginx", "1.30.6", {}, nginx, {}, {})
        self.assertEqual(len(res), 1)

    def test_apache(self):
        apache = {"CVE-2026-4": {"fixed": "2.4.68", "severity": "moderate"}}
        asset = {"os": "upstream", "_name": "test"}
        res, _ = VR.upstream_match(asset, "apache2", "2.4.67", {}, {}, apache, {})
        self.assertEqual(len(res), 1)

    def test_ubuntu_esm_flag(self):
        fixture = {
            "cves": [
                {
                    "id": "CVE-2026-5",
                    "priority": "medium",
                    "packages": [
                        {
                            "name": "nginx",
                            "statuses": [
                                {
                                    "release_codename": "jammy",
                                    "pocket": "esm-infra",
                                    "status": "released",
                                    "description": "1.18.0-6ubuntu14.24",
                                }
                            ],
                        }
                    ],
                }
            ]
        }
        old_fetch = VR.fetch
        VR.fetch = lambda *args, **kwargs: (json.dumps(fixture), None)
        try:
            asset = {"os": "ubuntu", "release": "jammy", "esm": False, "_name": "test"}
            res, unknown, errors = VR.ubuntu_match(asset, "nginx", "1.18.0-6ubuntu14.4", {})
            self.assertEqual(len(res), 1)
            self.assertTrue(res[0]["esm_required"])
            self.assertEqual(errors, [])
        finally:
            VR.fetch = old_fetch

    def test_kev_map(self):
        old_fetch = VR.fetch
        VR.fetch = lambda *args, **kwargs: (
            json.dumps({"vulnerabilities": [{"cveID": "CVE-2020-29583", "dateAdded": "2021-11-03"}]}),
            None,
        )
        try:
            kev, errors = VR.kev_map()
            self.assertIn("CVE-2020-29583", kev)
            self.assertEqual(errors, [])
        finally:
            VR.fetch = old_fetch


OPENSSL_HTML = """
<a href="#CVE-2026-1"><h3 id="CVE-2026-1">CVE-2026-1</h3></a>
<div class="grid grid-cols-6 gap-2">
  <div><span class="font-semibold">Severity</span></div>
  <div class="col-span-5">Low</div>
  <div><span class="font-semibold">Title</span></div>
  <div class="col-span-5">Test issue in 3.5</div>
  <div><span class="font-semibold">Affected</span></div>
  <div class="col-span-5 prose-li:m-0">
    <ul>
      <li>from 3.5.0 before 3.5.10 </li>
      <li>from 3.0.0 before 3.0.24 </li>
    </ul>
  </div>
  <li><a href="https://www.cve.org/CVERecord?id=CVE-2026-1">CVE Record</a></li>
  <li><a href="https://openssl-library.org/news/secadv/20261110.txt">OpenSSL Advisory</a></li>
</div>
<a href="#CVE-2026-2"><h3 id="CVE-2026-2">CVE-2026-2</h3></a>
<div class="grid grid-cols-6 gap-2">
  <div><span class="font-semibold">Severity</span></div>
  <div class="col-span-5">Moderate</div>
  <div><span class="font-semibold">Title</span></div>
  <div class="col-span-5">Alleen 3.6</div>
  <div><span class="font-semibold">Affected</span></div>
  <div class="col-span-5 prose-li:m-0">
    <ul>
      <li>from 3.6.0 before 3.6.2 </li>
    </ul>
  </div>
</div>
"""


class OpensslTests(unittest.TestCase):
    def setUp(self):
        self.data = VR.parse_openssl(OPENSSL_HTML)
        self.asset = {"os": "nixos", "_name": "test"}

    def test_parse(self):
        self.assertEqual(sorted(self.data), ["CVE-2026-1", "CVE-2026-2"])
        self.assertEqual(self.data["CVE-2026-1"]["severity"], "low")
        self.assertEqual(self.data["CVE-2026-1"]["title"], "Test issue in 3.5")
        self.assertIn("20261110", self.data["CVE-2026-1"]["link"])

    def test_affected_branch(self):
        res = VR.openssl_match(self.asset, "openssl", "3.5.9", self.data, {})
        self.assertEqual([r["cve"] for r in res], ["CVE-2026-1"])
        self.assertEqual(res[0]["fixed"], "3.5.10")
        self.assertEqual(res[0]["severity"], "low")

    def test_fixed_version_not_flagged(self):
        self.assertEqual(VR.openssl_match(self.asset, "openssl", "3.5.10", self.data, {}), [])

    def test_other_branch_does_not_apply(self):
        res = VR.openssl_match(self.asset, "openssl", "3.5.9", self.data, {})
        self.assertNotIn("CVE-2026-2", [r["cve"] for r in res])

    def test_missing_source_returns_none(self):
        self.assertIsNone(VR.openssl_match(self.asset, "openssl", "3.5.9", {}, {}))

    def test_openssl_wins_over_vulnix_in_match_asset(self):
        deps = {
            "debian": {}, "php": {}, "nginx": {}, "apache": {},
            "openssl": VR.parse_openssl(OPENSSL_HTML),
        }
        asset = {"os": "nixos", "release": "26.11", "_name": "test",
                 "nix": {"openssl": "3.5.9"}}
        res, unknown, _ = VR.match_asset(asset, deps, {})
        self.assertEqual([r["cve"] for r in res], ["CVE-2026-1"])
        self.assertEqual(unknown, 0)


class PhpPrecedenceTests(unittest.TestCase):
    def test_php_changelog_wins_over_vulnix(self):
        deps = {
            "debian": {}, "nginx": {}, "apache": {}, "openssl": {},
            "php": {"CVE-2026-7": {"8.5": "8.5.14"}},
        }
        asset = {"os": "nixos", "release": "26.11", "_name": "test",
                 "nix": {"php": "8.5.13"}}
        res, unknown, _ = VR.match_asset(asset, deps, {})
        self.assertEqual([r["cve"] for r in res], ["CVE-2026-7"])
        self.assertEqual(unknown, 0)

    def test_php_falls_back_to_vulnix_without_changelog(self):
        deps = {
            "debian": {}, "php": {}, "nginx": {}, "apache": {}, "openssl": {},
        }
        asset = {"os": "nixos", "release": "26.11", "_name": "test",
                 "nix": {"php": "8.5.13"}}
        old_vulnix = VR.vulnix_match
        VR.vulnix_match = lambda *args: [
            VR.make_result("test", "php", "nix", "8.5.13", "CVE-2022-4455", None, "unknown", "", "")
        ]
        try:
            res, _, _ = VR.match_asset(asset, deps, {})
            self.assertEqual([r["cve"] for r in res], ["CVE-2022-4455"])
        finally:
            VR.vulnix_match = old_vulnix


class VulnixPerHostTests(unittest.TestCase):
    def setUp(self):
        import tempfile
        self.tmp = tempfile.TemporaryDirectory()
        self.old_dir = VR.VULNIX_DIR
        VR.VULNIX_DIR = self.tmp.name
        with open(os.path.join(self.tmp.name, "hostA.json"), "w") as fh:
            json.dump([{"name": "linux-6.18.66", "pname": "linux", "version": "6.18.66",
                        "affected_by": ["CVE-2026-11"]}], fh)

    def tearDown(self):
        VR.VULNIX_DIR = self.old_dir
        self.tmp.cleanup()

    def test_reads_own_host_file(self):
        res = VR.vulnix_match({"_name": "hostA"}, "linux", "6.18.66", {})
        self.assertEqual([r["cve"] for r in res], ["CVE-2026-11"])

    def test_other_host_has_no_data(self):
        self.assertIsNone(VR.vulnix_match({"_name": "hostB"}, "linux", "6.18.66", {}))

    def test_unsafe_name_is_rejected(self):
        self.assertIsNone(VR.vulnix_match({"_name": "../hostA"}, "linux", "6.18.66", {}))


def _state():
    def pkg(name, cves):
        return {"source": "nix", "package": name, "installed": "1.0", "status": "affected", "cves": cves}

    def cv(cve, sev, kev=False):
        return {"asset": "x", "package": "x", "source": "nix", "installed": "1.0", "cve": cve,
                "fixed": "1.1", "severity": sev, "title": "", "link": "", "kev": kev,
                "esm_required": False, "context": []}

    return {
        "results": [
            {"name": "lobos", "os": "nixos", "release": "26.11", "esm": False,
             "packages": [pkg("openssl", [cv("CVE-2026-1", "low"), cv("CVE-2026-2", "high", True)])]},
            {"name": "test-debian", "os": "debian", "release": "trixie", "esm": False,
             "packages": [pkg("linux", [cv("CVE-2026-3", "not yet assigned")])]},
        ],
        "unknown": 0,
        "errors": [],
        "last_refresh": "2026-12-10T00:00:00+00:00",
    }


class RenderTests(unittest.TestCase):
    def test_test_assets_hidden_by_default(self):
        html = VR.render_html(_state(), {})
        self.assertNotIn("test-debian", html)
        self.assertIn("lobos", html)
        self.assertIn("Test-assets verborgen", html)
        self.assertIn("<b>0</b><span>geen prioriteit</span>", html)  # tegel telt alleen zichtbare assets

    def test_test_assets_shown_with_query(self):
        html = VR.render_html(_state(), {"test": ["1"]})
        self.assertIn("test-debian", html)
        self.assertNotIn("Test-assets verborgen", html)

    def test_counts_exclude_test_assets(self):
        c = VR.counts([a for a in _state()["results"] if not VR.is_test_asset(a["name"])])
        self.assertEqual(c["total"], 2)
        self.assertEqual(c["low"], 1)
        self.assertEqual(c["high"], 1)
        self.assertEqual(c["kev"], 1)
        self.assertEqual(c["priority"], 0)
        c_all = VR.counts(_state()["results"])
        self.assertEqual(c_all["priority"], 1)

    def test_not_yet_assigned_is_geen_prioriteit(self):
        self.assertEqual(VR.severity_label("not yet assigned"), "geen prioriteit")
        html = VR.render_html(_state(), {"test": ["1"]})
        self.assertIn("geen prioriteit", html)

    def test_severity_filter_accepts_dutch_label(self):
        html = VR.render_html(_state(), {"test": ["1"], "severity": ["geen prioriteit"]})
        self.assertIn("CVE-2026-3", html)
        self.assertNotIn("CVE-2026-1", html)


class CacheTests(unittest.TestCase):
    def test_second_fetch_uses_cache(self):
        import tempfile

        tmp = tempfile.mkdtemp()
        old_db, old_dir = VR.CACHE_DB, VR.DATA_DIR
        VR.CACHE_DB = os.path.join(tmp, "cache.sqlite")
        VR.DATA_DIR = tmp
        calls = {"n": 0}

        class Resp:
            def __enter__(self):
                return self

            def __exit__(self, *args):
                return False

            def read(self):
                return b"cached-body"

        old_open = VR.urllib.request.urlopen
        def fake_open(*args, **kwargs):
            calls["n"] += 1
            return Resp()

        VR.urllib.request.urlopen = fake_open
        try:
            first, err1 = VR.fetch("https://example.invalid/test", 3600)
            second, err2 = VR.fetch("https://example.invalid/test", 3600)
            self.assertEqual(first, "cached-body")
            self.assertEqual(second, "cached-body")
            self.assertIsNone(err1)
            self.assertIsNone(err2)
            self.assertEqual(calls["n"], 1)
        finally:
            VR.urllib.request.urlopen = old_open
            VR.CACHE_DB, VR.DATA_DIR = old_db, old_dir



if __name__ == "__main__":
    unittest.main()
