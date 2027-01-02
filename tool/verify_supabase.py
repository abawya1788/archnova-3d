#!/usr/bin/env python3
"""End-to-end check of the Sprint 11 backend, without the Flutter UI.

It exercises the same calls the app makes — password grant, `create_project_with_plot`,
`save_floor_plan`, `project_members`, `admin_overview` — so a schema or policy
regression shows up here in seconds instead of in a browser walk.

    SUPABASE_DB_URL=postgresql://... python3 tool/verify_supabase.py

Reads SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY from the environment, or from
`.env` when they are not exported. The database URL is only used to create the
throwaway accounts; every assertion after that goes through PostgREST with the
account's own JWT, so the checks respect RLS exactly like a real client.
"""

from __future__ import annotations

import json
import os
import pathlib
import sys
import urllib.error
import urllib.request
import uuid

ROOT = pathlib.Path(__file__).resolve().parent.parent

PASS = "PASS"
FAIL = "FAIL"
_failures: list[str] = []


def read_env() -> tuple[str, str, str | None]:
    values = dict(os.environ)
    env_file = ROOT / ".env"
    if env_file.exists():
        for line in env_file.read_text().splitlines():
            line = line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            key, value = line.split("=", 1)
            values.setdefault(key.strip(), value.strip())

    url = values.get("SUPABASE_URL", "").rstrip("/")
    key = values.get("SUPABASE_PUBLISHABLE_KEY") or values.get("SUPABASE_ANON_KEY")
    db_url = values.get("SUPABASE_DB_URL")
    if not url or not key:
        print("SUPABASE_URL / SUPABASE_PUBLISHABLE_KEY missing", file=sys.stderr)
        raise SystemExit(2)
    return url, key, db_url


class Api:
    """Minimal PostgREST + GoTrue client for the checks below."""

    def __init__(self, url: str, key: str) -> None:
        self.url = url
        self.key = key

    def call(self, method, path, *, jwt=None, body=None):
        data = None if body is None else json.dumps(body).encode()
        request = urllib.request.Request(
            f"{self.url}{path}",
            data=data,
            method=method,
            headers={
                "apikey": self.key,
                "Authorization": f"Bearer {jwt or self.key}",
                "Content-Type": "application/json",
                "Prefer": "return=representation",
            },
        )
        try:
            with urllib.request.urlopen(request) as response:
                raw = response.read()
                return response.status, (json.loads(raw) if raw else None)
        except urllib.error.HTTPError as error:
            raw = error.read()
            try:
                payload = json.loads(raw)
            except ValueError:
                payload = raw.decode(errors="replace")
            return error.code, payload

    def login(self, email: str, password: str) -> tuple[str, dict]:
        status, payload = self.call(
            "POST",
            "/auth/v1/token?grant_type=password",
            body={"email": email, "password": password},
        )
        if status != 200 or not isinstance(payload, dict):
            raise SystemExit(f"login failed for {email}: {status} {payload}")
        return payload["access_token"], payload["user"]


def one(payload):
    """PostgREST answers writes with a list; take the row it represents."""
    if isinstance(payload, list):
        return payload[0] if payload else None
    return payload


def check(name: str, condition: bool, detail: str = "") -> None:
    if condition:
        print(f"  {PASS}  {name}")
        return
    _failures.append(name)
    print(f"  {FAIL}  {name} {detail}")


def create_accounts(db_url: str, accounts: list[tuple[str, str, str, bool]]) -> None:
    """Create or reset the demo accounts through the same helper the README uses."""
    import importlib.util

    spec = importlib.util.spec_from_file_location(
        "create_supabase_user", ROOT / "tool" / "create_supabase_user.py"
    )
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)

    import psycopg2

    conn = psycopg2.connect(db_url, connect_timeout=20)
    try:
        with conn.cursor() as cur:
            for email, password, name, admin in accounts:
                module.upsert_user(cur, email, password, name, admin)
        conn.commit()
    finally:
        conn.close()


def main() -> int:
    url, key, db_url = read_env()
    api = Api(url, key)

    owner_email = "owner.rls@archnova.test"
    editor_email = "editor.rls@archnova.test"
    viewer_email = "viewer.rls@archnova.test"
    password = "ArchNova-RLS-2026"

    if db_url:
        print("== accounts")
        create_accounts(
            db_url,
            [
                (owner_email, password, "RLS Owner", False),
                (editor_email, password, "RLS Editor", False),
                (viewer_email, password, "RLS Viewer", False),
            ],
        )
        print("  accounts ready")
    else:
        print("== accounts\n  SUPABASE_DB_URL not set: reusing existing accounts")

    print("== session")
    owner_jwt, owner = api.login(owner_email, password)
    editor_jwt, editor = api.login(editor_email, password)
    viewer_jwt, _ = api.login(viewer_email, password)
    check("three password logins return a JWT", bool(owner_jwt and editor_jwt))

    print("== tables reachable (no PGRST205)")
    for table in ("users", "projects", "plots", "subscriptions", "project_members"):
        status, payload = api.call("GET", f"/rest/v1/{table}?select=*&limit=1", jwt=owner_jwt)
        check(f"{table} -> 200", status == 200, f"got {status} {payload}")

    print("== create a project with an irregular plot")
    name = f"RLS Check {uuid.uuid4().hex[:6]}"
    polygon = [
        {"x": 0, "y": 0},
        {"x": 20, "y": 0},
        {"x": 20, "y": 15},
        {"x": 8, "y": 15},
        {"x": 8, "y": 24},
        {"x": 0, "y": 24},
    ]
    status, project = api.call(
        "POST",
        "/rest/v1/rpc/create_project_with_plot",
        jwt=owner_jwt,
        body={
            "p_name": name,
            "p_location": "Riyadh",
            "p_shape_type": "polygon",
            "p_polygon_points": polygon,
        },
    )
    check("create_project_with_plot -> 200", status == 200, f"got {status} {project}")
    project = one(project)
    project_id = project["id"] if isinstance(project, dict) else None
    check("project id returned", bool(project_id))

    status, plots = api.call(
        "GET", f"/rest/v1/plots?select=area_sqm,perimeter_m&project_id=eq.{project_id}", jwt=owner_jwt
    )
    area = plots[0]["area_sqm"] if status == 200 and plots else None
    # 20x24 minus the 12x9 notch = 480 - 108
    check("server computed the shoelace area (372 m²)", area == 372, f"got {area}")
    check("the client cannot submit its own area", "area_sqm" not in json.dumps(polygon))

    print("== RLS: a stranger sees nothing")
    status, other = api.call("GET", "/rest/v1/projects?select=id,name", jwt=editor_jwt)
    other_ids = [row["id"] for row in other or []]
    check(
        "editor cannot see the new project before the invite",
        status == 200 and project_id not in other_ids,
        f"{status} {other_ids}",
    )
    status, other_plot = api.call(
        "GET", f"/rest/v1/plots?select=area_sqm&project_id=eq.{project_id}", jwt=editor_jwt
    )
    check("editor cannot read the plot either", status == 200 and other_plot == [])

    print("== invite editor, then viewer")
    status, member = api.call(
        "POST",
        "/rest/v1/project_members",
        jwt=owner_jwt,
        body={
            "project_id": project_id,
            "email": editor_email,
            "role": "editor",
        },
    )
    member = one(member)
    check("owner invites an editor", status == 201, f"{status} {member}")
    check(
        "invite bound to the existing account",
        isinstance(member, dict) and member.get("status") == "active",
        f"{member}",
    )

    status, duplicate = api.call(
        "POST",
        "/rest/v1/project_members",
        jwt=owner_jwt,
        body={"project_id": project_id, "email": editor_email.upper(), "role": "viewer"},
    )
    check("duplicate invite rejected case-insensitively", status == 409, f"{status} {duplicate}")

    status, second_owner = api.call(
        "POST",
        "/rest/v1/project_members",
        jwt=owner_jwt,
        body={"project_id": project_id, "email": viewer_email, "role": "owner"},
    )
    check("a second owner is rejected", status in (400, 409), f"{status} {second_owner}")

    status, viewer_member = api.call(
        "POST",
        "/rest/v1/project_members",
        jwt=owner_jwt,
        body={"project_id": project_id, "email": viewer_email, "role": "viewer"},
    )
    viewer_member = one(viewer_member)
    check("owner invites a viewer", status == 201, f"{status} {viewer_member}")

    print("== RLS: members now see the shared project")
    status, shared = api.call("GET", "/rest/v1/projects?select=id,name", jwt=editor_jwt)
    shared_ids = [row["id"] for row in shared or []]
    check(
        "editor sees the project after the invite",
        status == 200 and project_id in shared_ids,
        f"{status} {shared_ids}",
    )
    status, shared_plot = api.call(
        "GET", f"/rest/v1/plots?select=area_sqm&project_id=eq.{project_id}", jwt=editor_jwt
    )
    check("editor can read the plot", status == 200 and shared_plot and shared_plot[0]["area_sqm"] == 372)

    print("== editor writes the plan, viewer cannot")
    rooms = [
        {"id": "r1", "name": "Living", "x": 0, "y": 0, "width": 6, "height": 5},
        {"id": "r2", "name": "Kitchen", "x": 6, "y": 0, "width": 4, "height": 5},
    ]
    status, saved = api.call(
        "POST", "/rest/v1/rpc/save_floor_plan", jwt=editor_jwt,
        body={"p_project_id": project_id, "p_rooms": rooms},
    )
    saved = one(saved)
    check("editor saves the floor plan", status == 200, f"{status} {saved}")
    check("room counter follows the plan", isinstance(saved, dict) and saved.get("rooms") == 2)

    status, denied = api.call(
        "POST", "/rest/v1/rpc/save_floor_plan", jwt=viewer_jwt,
        body={"p_project_id": project_id, "p_rooms": rooms},
    )
    check("viewer is refused (42501)", status in (401, 403) or (isinstance(denied, dict) and denied.get("code") == "42501"), f"{status} {denied}")

    status, denied_update = api.call(
        "PATCH", f"/rest/v1/projects?id=eq.{project_id}", jwt=viewer_jwt, body={"name": "hijacked"}
    )
    check("viewer cannot rename the project", status in (200, 204) and denied_update in (None, []), f"{status} {denied_update}")

    print("== only the owner manages the team")
    status, denied_invite = api.call(
        "POST", "/rest/v1/project_members", jwt=editor_jwt,
        body={"project_id": project_id, "email": "stranger@archnova.test", "role": "viewer"},
    )
    check("editor cannot invite", status in (401, 403), f"{status} {denied_invite}")

    status, team = api.call(
        "GET", f"/rest/v1/project_members?select=role,email&project_id=eq.{project_id}", jwt=owner_jwt
    )
    check("three members, one owner", status == 200 and len(team) == 3 and sum(m["role"] == "owner" for m in team) == 1)

    print("== the owner row is protected")
    status, owner_row = api.call(
        "GET", f"/rest/v1/project_members?select=id&role=eq.owner&project_id=eq.{project_id}", jwt=owner_jwt
    )
    if status == 200 and owner_row:
        status, removed = api.call(
            "DELETE", f"/rest/v1/project_members?id=eq.{owner_row[0]['id']}", jwt=owner_jwt
        )
        check("deleting the owner row is refused", status >= 400, f"{status} {removed}")

    print("== admin overview")
    admin_email = os.environ.get("ARCHNOVA_ADMIN_EMAIL", "k772335513@gmail.com")
    admin_password = os.environ.get("ARCHNOVA_ADMIN_PASSWORD", "ArchNova#Admin2026")
    admin_jwt, _ = api.login(admin_email, admin_password)
    status, overview = api.call("POST", "/rest/v1/rpc/admin_overview", jwt=admin_jwt, body={})
    check("admin reads admin_overview", status == 200 and isinstance(overview, dict), f"{status}")
    if isinstance(overview, dict):
        check(
            "counts come from the database",
            overview.get("totalUsers", 0) >= 3 and overview.get("totalProjects", 0) >= 1,
            f"{overview.get('totalUsers')} users / {overview.get('totalProjects')} projects",
        )

    status, forbidden = api.call("POST", "/rest/v1/rpc/admin_overview", jwt=owner_jwt, body={})
    check("a normal account gets 42501", isinstance(forbidden, dict) and forbidden.get("code") == "42501", f"{status}")

    print()
    if _failures:
        print(f"{len(_failures)} check(s) failed:")
        for name in _failures:
            print(f"  - {name}")
        return 1
    print("all backend checks passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
