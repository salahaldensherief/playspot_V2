#!/usr/bin/env python3
"""Build the baseline schema from two read-only dumps.

Usage: python build_baseline.py public_dump.sql private_dump.sql OUT.sql

public_dump.sql  = supabase db dump --linked -f schema.sql
private_dump.sql = supabase db dump --linked --schema private -f private.sql

The two dumps depend on each other (public triggers call private functions,
private tables point at public tables), so they cannot just be concatenated.
This merges them in dependency order. It reads files only; it never touches a database.
"""
import re, sys

HEADER = """-- PlaySpot baseline schema (public + private schemas), rebuilt from live Supabase
-- schema-only pg_dump files taken 2026-12-04 (PostgreSQL 17.6). Contains no data.
--
-- NOT a normal migration: it describes the schema AS IS today, which already
-- includes everything in supabase/migrations. Do NOT run it on the live database.
-- Use it only to build a fresh database (local, CI, staging). See
-- supabase/baseline/README.md.
--
-- Assumes a Supabase-style database: auth, storage, realtime, vault, net and
-- extensions schemas already exist. GRANT/REVOKE statements were not in the dump.

CREATE EXTENSION IF NOT EXISTS postgis WITH SCHEMA public;
CREATE EXTENSION IF NOT EXISTS btree_gist WITH SCHEMA public;

SET statement_timeout = 0;
SET lock_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;

CREATE SCHEMA IF NOT EXISTS private;

"""
ORDER = ['SCHEMA', 'TYPE', 'DOMAIN', 'TABLE', 'SEQUENCE', 'VIEW', 'FUNCTION', 'DEFAULT',
         'SEQUENCE OWNED BY', 'CONSTRAINT', 'INDEX', 'FK CONSTRAINT', 'TRIGGER',
         'POLICY', 'ROW SECURITY', 'COMMENT']

def blocks(path):
    s = open(path, encoding='utf-8').read().replace('\r', '')
    parts = re.split(r'(?m)^--\n(?=-- (?:TOC entry|Name:))', s)
    out = []
    for p in parts[1:]:
        m = re.search(r'-- Name: .*?; Type: ([A-Z ]+?);', p)
        out.append((m.group(1) if m else 'OTHER', p))
    return out

def main(pub, pri, out):
    allb = blocks(pub) + blocks(pri)
    key = lambda t: ORDER.index(t) if t in ORDER else len(ORDER)
    seq = sorted(enumerate(allb), key=lambda x: (key(x[1][0]), x[0]))
    body = []
    for _, (t, p) in seq:
        # public already exists on Supabase; schemas are created in the header
        if t == 'SCHEMA' or re.search(r'-- Name: SCHEMA public; Type: COMMENT', p):
            continue
        p = re.sub(r'(?m)^CREATE SCHEMA (public|private);\n', '', p)
        body.append('--\n' + p)
    open(out, 'w', encoding='utf-8', newline='\n').write(HEADER + ''.join(body))

if __name__ == '__main__':
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    main(*sys.argv[1:])
