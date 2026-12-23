"""Find one internal-only TestFlight build, write What to Test, and grant group access."""
import json
import os
import pathlib
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None


class AppStoreConnect:
    def __init__(self):
        self.opener = urllib.request.build_opener(NoRedirect())
        self.token = ""
        self.token_expires = 0

    def request(self, method, path, *, query=None, payload=None):
        if not path.startswith("/v1/") or path.startswith("//"):
            raise ValueError("Invalid App Store Connect API path")
        if time.monotonic() >= self.token_expires:
            self.token = subprocess.check_output([os.environ["ASC_TOKEN_TOOL"]], text=True).strip()
            self.token_expires = time.monotonic() + 240
        suffix = "?" + urllib.parse.urlencode(query) if query else ""
        data = json.dumps(payload).encode() if payload is not None else None
        request = urllib.request.Request(
            "https://api.appstoreconnect.apple.com" + path + suffix, data=data, method=method,
            headers={"Authorization": "Bearer " + self.token, "Content-Type": "application/json"},
        )
        try:
            with self.opener.open(request, timeout=40) as response:
                body = response.read()
        except urllib.error.HTTPError as error:
            raise RuntimeError(f"App Store Connect {method} {path} returned HTTP {error.code}") from None
        return json.loads(body) if body else {}


def resource(resource_type, identifier):
    return {"type": resource_type, "id": identifier}


def component(value):
    return urllib.parse.quote(value, safe="")


def assert_internal_group(client, app_id, group_id):
    path = f"/v1/betaGroups/{component(group_id)}"
    group = client.request("GET", path)["data"]
    app = client.request("GET", path + "/app")["data"]
    if (not group["attributes"].get("isInternalGroup") or app["id"] != app_id
            or app["attributes"]["bundleId"] != os.environ["ASC_BUNDLE_ID"]):
        raise ValueError("TestFlight group must be internal and belong to the expected app")


def find_build(client, app_id, platform, version, number):
    query = {
        "filter[app]": app_id,
        "filter[platform]": platform,
        "filter[version]": version,
        "filter[builds.version]": number,
        "include": "builds",
        "limit": "2",
        "limit[builds]": "50",
    }
    response = client.request("GET", "/v1/preReleaseVersions", query=query)
    results = [
        item for item in response.get("included", [])
        if item["type"] == "builds" and item["attributes"]["version"] == number
    ]
    if response["data"] and not results:
        raise ValueError("App Store Connect returned a matching prerelease without the exact build")
    if len(results) > 1:
        raise ValueError("More than one App Store Connect build matches this release")
    if not results:
        return None
    result = results[0]
    audience = result["attributes"].get("buildAudienceType")
    state = result["attributes"]["processingState"]
    if state in {"FAILED", "INVALID"}:
        raise ValueError("App Store Connect rejected this build")
    if audience != "INTERNAL_ONLY" and not (audience is None and state == "PROCESSING"):
        raise ValueError("Refusing to distribute a build without the Internal Only audience")
    return result


def localize_notes(client, build_id, locale, notes):
    query = {"filter[build]": build_id, "filter[locale]": locale}
    entries = client.request("GET", "/v1/betaBuildLocalizations", query=query)["data"]
    attributes = {"whatsNew": notes}
    if entries:
        item = entries[0]
        if item["attributes"].get("whatsNew") != notes:
            data = resource("betaBuildLocalizations", item["id"])
            data["attributes"] = attributes
            client.request("PATCH", f"/v1/betaBuildLocalizations/{component(item['id'])}",
                           payload={"data": data})
    else:
        data = {"type": "betaBuildLocalizations", "attributes": {**attributes, "locale": locale},
                "relationships": {"build": {"data": resource("builds", build_id)}}}
        client.request("POST", "/v1/betaBuildLocalizations", payload={"data": data})


def main():
    operation, notes_path = sys.argv[1:]
    notes = pathlib.Path(notes_path).read_text().strip()
    if not notes or len(notes) > 4000:
        raise ValueError("TestFlight What to Test requires 1–4000 characters")
    client = AppStoreConnect()
    app_id = os.environ["TESTFLIGHT_APP_ID"]
    group_id = os.environ["TESTFLIGHT_INTERNAL_GROUP_ID"]
    platform = os.environ["ASC_PLATFORM"]
    version = os.environ["ASC_VERSION"]
    number = os.environ["ASC_BUILD_NUMBER"]
    locale = os.environ.get("TESTFLIGHT_NOTES_LOCALE") or "en-US"
    assert_internal_group(client, app_id, group_id)
    if operation == "check":
        existing = find_build(client, app_id, platform, version, number)
        print("true" if existing else "false")
        return
    if operation != "distribute":
        raise ValueError("Unknown TestFlight operation")

    for _ in range(60):
        build = find_build(client, app_id, platform, version, number)
        if build and build["attributes"]["processingState"] == "VALID":
            break
        time.sleep(30)
    else:
        raise RuntimeError("App Store Connect has not finished processing this build")
    build_id = build["id"]
    localize_notes(client, build_id, locale, notes)
    path = f"/v1/betaGroups/{component(group_id)}/relationships/builds"
    current = client.request("GET", path, query={"limit": "200"})
    while not any(item["id"] == build_id for item in current["data"]):
        next_page = current.get("links", {}).get("next")
        if not next_page:
            client.request("POST", path, payload={"data": [resource("builds", build_id)]})
            break
        next_url = urllib.parse.urlsplit(next_page)
        if next_url.scheme != "https" or next_url.netloc != "api.appstoreconnect.apple.com" or next_url.path != path:
            raise ValueError("Unexpected TestFlight pagination URL")
        current = client.request("GET", path, query=urllib.parse.parse_qsl(next_url.query))
    print(f"Internal TestFlight distribution verified for {platform} {version} ({number}).")


if __name__ == "__main__":
    main()
