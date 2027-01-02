#!/usr/bin/env python3
"""Create or reset a Supabase account straight in the database.

Sign-up through the app needs a verified inbox only when email confirmation is
switched on; this script is the back door for demo and test accounts, using the
same rows GoTrue writes (`auth.users` + `auth.identities`) and the password hash
function the service uses. The `handle_new_user` trigger then mirrors the
profile into `public.users`.

Usage:
    SUPABASE_DB_URL=postgresql://... python3 tool/create_supabase_user.py \\
        --email k772335513@gmail.com --password 'Temp-Pass-1' --name 'Admin' --admin

The database URL is read from the environment and never printed.
"""

from __future__ import annotations

import argparse
import os
import sys
import uuid

import psycopg2
import psycopg2.extras


def upsert_user(
    cur, email: str, password: str, name: str | None, admin: bool
) -> uuid.UUID:
    """Insert (or reset) one confirmed email/password account."""
    email = email.strip().lower()
    cur.execute(
        """
        select id from auth.users where lower(email) = %s
        """,
        (email,),
    )
    row = cur.fetchone()
    user_id = row[0] if row else uuid.uuid4()

    cur.execute(
        """
        insert into auth.users (
            instance_id, id, aud, role, email, encrypted_password,
            email_confirmed_at, confirmation_token, recovery_token,
            email_change_token_new, email_change,
            raw_app_meta_data, raw_user_meta_data,
            created_at, updated_at
        )
        values (
            '00000000-0000-0000-0000-000000000000', %s, 'authenticated',
            'authenticated', %s, crypt(%s, gen_salt('bf')),
            now(), '', '', '', '',
            '{"provider":"email","providers":["email"]}'::jsonb,
            %s::jsonb, now(), now()
        )
        on conflict (id) do update
            set encrypted_password = excluded.encrypted_password,
                email = excluded.email,
                email_confirmed_at = coalesce(
                    auth.users.email_confirmed_at, excluded.email_confirmed_at
                ),
                raw_user_meta_data = excluded.raw_user_meta_data,
                updated_at = now()
        """,
        (
            str(user_id),
            email,
            password,
            psycopg2.extras.Json({"full_name": name} if name else {}),
        ),
    )

    # GoTrue resolves the password grant through the email identity row.
    cur.execute(
        """
        insert into auth.identities (
            id, user_id, provider_id, provider, identity_data,
            created_at, updated_at, last_sign_in_at
        )
        values (
            %s, %s, %s, 'email',
            %s::jsonb, now(), now(), now()
        )
        on conflict (provider_id, provider) do update
            set user_id = excluded.user_id,
                identity_data = excluded.identity_data,
                updated_at = now()
        """,
        (
            str(uuid.uuid4()),
            str(user_id),
            str(user_id),
            psycopg2.extras.Json({"sub": str(user_id), "email": email}),
        ),
    )

    cur.execute(
        """
        insert into public.users (id, email, full_name)
        values (%s, %s, %s)
        on conflict (id) do update
            set email = excluded.email,
                full_name = coalesce(public.users.full_name, excluded.full_name),
                updated_at = now()
        """,
        (str(user_id), email, name),
    )

    if admin:
        cur.execute(
            "update public.users set role = 'admin' where id = %s",
            (str(user_id),),
        )

    return user_id


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--email", required=True)
    parser.add_argument("--password", required=True)
    parser.add_argument("--name", default=None)
    parser.add_argument("--admin", action="store_true")
    args = parser.parse_args()

    url = os.environ.get("SUPABASE_DB_URL")
    if not url:
        print("SUPABASE_DB_URL is not set", file=sys.stderr)
        return 2

    conn = psycopg2.connect(url, connect_timeout=20)
    conn.autocommit = False
    try:
        with conn.cursor() as cur:
            user_id = upsert_user(
                cur, args.email, args.password, args.name, args.admin
            )
        conn.commit()
    except Exception:
        conn.rollback()
        raise

    print(f"ok {args.email} id={user_id} admin={args.admin}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
