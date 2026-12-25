#!/usr/bin/env python3
"""Union-merge a source Kilo Code database into a target one.

Kilo Code keeps the whole chat history in a single SQLite database
(``~/.local/share/kilo/kilo.db`` on Linux and macOS). When two machines are used
independently, each grows its own database; this tool merges one into the other
**without losing data**: rows that are missing are inserted, and rows present in
both are refreshed only when the source copy is newer (``time_updated``).

Secrets and schema bookkeeping are never merged, so the target machine keeps its
own credentials (``auth.json``, keyring, ``credential``/``account`` tables) and
its own schema version (``migration`` tables).

Usage:
    merge-kilo-db.py TARGET_DB SOURCE_DB [--dry-run]

The merge is additive and idempotent: running it twice changes nothing the
second time. It should be run while Kilo Code is closed.
"""

from __future__ import annotations

import argparse
import sqlite3
import sys
from collections.abc import Iterable

# Never merge: credentials/accounts (secrets) and schema bookkeeping.
SKIP_TABLES = frozenset(
    {
        "credential",
        "account",
        "account_state",
        "control_account",
        "migration",
        "data_migration",
    }
)

BUSY_TIMEOUT_MS = 15000


def _tables(conn: sqlite3.Connection, schema: str) -> set[str]:
    query = (
        f"SELECT name FROM {schema}.sqlite_master "
        "WHERE type='table' AND name NOT LIKE 'sqlite_%'"
    )
    return {row[0] for row in conn.execute(query)}


def _columns(conn: sqlite3.Connection, schema: str, table: str) -> list[str]:
    rows = conn.execute(f'PRAGMA {schema}.table_info("{table}")').fetchall()
    return [row[1] for row in rows]


def _primary_key(conn: sqlite3.Connection, schema: str, table: str) -> list[str]:
    rows = conn.execute(f'PRAGMA {schema}.table_info("{table}")').fetchall()
    return [row[1] for row in sorted(rows, key=lambda row: row[5]) if row[5] > 0]


def _quote_names(names: Iterable[str]) -> str:
    return ", ".join(f'"{name}"' for name in names)


def _insert_sql(table: str, columns: list[str], primary_key: list[str]) -> str:
    col_list = _quote_names(columns)
    # "WHERE true" avoids the parser reading ON CONFLICT as a join constraint.
    select = f'SELECT {col_list} FROM src."{table}" WHERE true'
    if primary_key == ["id"] and "time_updated" in columns:
        # Refresh rows that exist on both sides only when the source is newer.
        assignments = ", ".join(f'"{col}"=excluded."{col}"' for col in columns if col != "id")
        return (
            f'INSERT INTO main."{table}" ({col_list}) {select} '
            f'ON CONFLICT("id") DO UPDATE SET {assignments} '
            f'WHERE excluded."time_updated" > main."{table}"."time_updated"'
        )
    # Composite-key tables (and tables without time_updated): dedupe by key.
    return f'INSERT OR IGNORE INTO main."{table}" ({col_list}) {select}'


def merge(target_path: str, source_path: str, *, dry_run: bool = False) -> int:
    conn = sqlite3.connect(target_path)
    try:
        conn.execute(f"PRAGMA busy_timeout={BUSY_TIMEOUT_MS}")
        conn.execute("PRAGMA foreign_keys=OFF")
        conn.execute("ATTACH DATABASE ? AS src", (source_path,))
        common = _tables(conn, "main") & _tables(conn, "src")
        merged: list[tuple[str, int]] = []
        skipped: list[str] = []
        for table in sorted(common):
            if table in SKIP_TABLES:
                skipped.append(table)
                continue
            target_cols = _columns(conn, "main", table)
            source_cols = set(_columns(conn, "src", table))
            columns = [col for col in target_cols if col in source_cols]
            primary_key = [col for col in _primary_key(conn, "main", table) if col in columns]
            if not columns or not primary_key:
                skipped.append(table)
                continue
            statement = _insert_sql(table, columns, primary_key)
            if dry_run:
                merged.append((table, -1))
                continue
            conn.execute("SAVEPOINT merge_table")
            before = conn.total_changes
            try:
                conn.execute(statement)
            except sqlite3.Error as exc:  # keep going: one bad table must not stop the merge
                conn.execute("ROLLBACK TO merge_table")
                conn.execute("RELEASE merge_table")
                skipped.append(f"{table} ({exc})")
                continue
            conn.execute("RELEASE merge_table")
            merged.append((table, conn.total_changes - before))
        if dry_run:
            conn.rollback()
        else:
            conn.commit()
        conn.execute("DETACH DATABASE src")
        return _report(merged, skipped, dry_run=dry_run)
    finally:
        conn.close()


def _report(merged: list[tuple[str, int]], skipped: list[str], *, dry_run: bool) -> int:
    inserted = 0
    for table, added in merged:
        if added < 0:
            print(f"  {table}: (dry-run)")
            continue
        inserted += added
        if added:
            print(f"  {table}: +{added}")
    if skipped:
        print(f"  skipped: {', '.join(skipped)}")
    verb = "would merge" if dry_run else "merged"
    print(f"{verb}: {inserted} new rows")
    return inserted


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Union-merge Kilo Code chat databases.")
    parser.add_argument("target", help="database to merge into (modified in place)")
    parser.add_argument("source", help="database to read rows from (not modified)")
    parser.add_argument("--dry-run", action="store_true", help="report only, change nothing")
    args = parser.parse_args(argv)
    merge(args.target, args.source, dry_run=args.dry_run)
    return 0


if __name__ == "__main__":
    sys.exit(main())
