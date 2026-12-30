#!/usr/bin/env python3
"""Adapt the SUSFS android12-5.10 patch for the 5.10.276 error branch.

Linux 5.10.276 backported `if (error) goto out_path;` right after
vfs_getattr() in fs/stat.c:vfs_statx(). The SUSFS patch hunk was written
against the older shape and its context no longer matches. Add the two
upstream lines as context (the patch must not add them again) and adjust
the hunk line counts. Idempotent.
"""
import sys


def main():
    path = sys.argv[1]
    s = open(path, encoding="utf-8").read()

    anchor = " \terror = vfs_getattr(&path, stat, request_mask, flags);\n"
    added = " \tif (error)\n \t\tgoto out_path;\n+#ifdef CONFIG_KSU_SUSFS_SUS_KSTAT"
    if anchor + added in s:
        print("SUSFS 5.10.276 fs/stat.c compat already applied")
        return

    old = anchor + (
        "+#ifdef CONFIG_KSU_SUSFS_SUS_KSTAT\n"
        "+\tif (stat->result_mask & (STATX_SUS_KSTAT_FUSE | STATX_SUS_KSTAT)) {\n"
    )
    new = anchor + (
        " \tif (error)\n"
        " \t\tgoto out_path;\n"
        "+#ifdef CONFIG_KSU_SUSFS_SUS_KSTAT\n"
        "+\tif (stat->result_mask & (STATX_SUS_KSTAT_FUSE | STATX_SUS_KSTAT)) {\n"
    )
    if s.count(old) != 1:
        raise SystemExit(
            "expected exactly one fs/stat.c vfs_statx anchor, found %d" % s.count(old)
        )
    s = s.replace(old, new, 1)

    header = "@@ -190,12 +254,37 @@ static int vfs_statx"
    if s.count(header) != 1:
        raise SystemExit(
            "expected exactly one vfs_statx hunk header, found %d" % s.count(header)
        )
    s = s.replace(header, "@@ -190,14 +254,39 @@ static int vfs_statx", 1)
    open(path, "w", encoding="utf-8").write(s)
    print("Adapted SUSFS fs/stat.c hunk for the 5.10.276 error branch")


if __name__ == "__main__":
    main()
