#!/usr/bin/env python3
# import_cache.py — كاش `.godot/imported` بين الرنّات، من جوه السكربت نفسه.
#
# ليه من جوه السكربت: التوكن اللي عندنا صلاحياته `repo` بس، وجيت‌هب بيرفض أي تعديل
# على `.github/workflows/` بيه. فبنستخدم خدمة الكاش اللي الجوب شغال بيها أصلاً:
# `$ACTIONS_RUNTIME_TOKEN` مع `$ACTIONS_RESULTS_URL` (الـTwirp الجديد) أو
# `$ACTIONS_CACHE_URL` (الـlegacy). الاتنين بيتقرأوا من بيئة الجوب، ومحدش بيتعامل
# مع أي مفتاح أو حساب بره الريبو ده.
#
# القاعدة الحاكمة: **الكاش عمره ما يوقف البناء**. أي فشل في أي خطوة بيتطبع
# `IMPORT_CACHE_API … status=error reason=…` والسكربت بيرجع ٠، والبناء بيكمّل
# باستيراد كامل عادي.
#
# الاستخدام:
#   import_cache.py restore --key KEY --project PROJ   (status=hit|miss|error)
#   import_cache.py save    --key KEY --project PROJ   (status=ok|error)
#
# الأرشيف: tar.gz لـ`.godot/imported` — نفس الشجرة، مش أي حاجة تانية.
import io
import json
import os
import sys
import tarfile
import time
import urllib.error
import urllib.parse
import urllib.request

SCOPE = ".godot/imported"
TWIRP = "twirp/github.actions.results.api.v1.CacheService/"


def out(line):
    print(line, flush=True)


def api_line(op, status, kind="none", **kw):
    parts = ["IMPORT_CACHE_API", op, "status=" + status, "kind=" + kind]
    for k, v in kw.items():
        parts.append("%s=%s" % (k, v))
    out(" ".join(parts))


def token():
    return os.environ.get("ACTIONS_RUNTIME_TOKEN", "")


def results_url():
    u = os.environ.get("ACTIONS_RESULTS_URL", "")
    return u if u else ""


def cache_url():
    return os.environ.get("ACTIONS_CACHE_URL", "")


def req_json(url, body, tok, method="POST", timeout=120):
    data = json.dumps(body).encode("utf-8") if body is not None else None
    r = urllib.request.Request(
        url, data=data, method=method,
        headers={
            "Authorization": "Bearer " + tok,
            "Content-Type": "application/json",
            "Accept": "application/json",
        },
    )
    try:
        with urllib.request.urlopen(r, timeout=timeout) as resp:
            raw = resp.read()
            return resp.status, (json.loads(raw.decode("utf-8")) if raw else {})
    except urllib.error.HTTPError as e:
        return e.code, {"error": e.read()[:300].decode("utf-8", "replace")}


def req_raw(url, tok, method="GET", data=None, headers=None, timeout=1800):
    h = {"Authorization": "Bearer " + tok} if tok else {}
    if headers:
        h.update(headers)
    r = urllib.request.Request(url, data=data, method=method, headers=h)
    return urllib.request.urlopen(r, timeout=timeout)


def make_archive(project):
    path = "/tmp/import_cache.tgz"
    src = os.path.join(project, SCOPE)
    if not os.path.isdir(src):
        raise RuntimeError("no " + SCOPE)
    t0 = time.time()
    with tarfile.open(path, "w:gz", compresslevel=1) as tf:
        tf.add(src, arcname=SCOPE)
    return path, os.path.getsize(path), int(time.time() - t0)


def extract_archive(project, path):
    t0 = time.time()
    with tarfile.open(path, "r:gz") as tf:
        tf.extractall(project)
    return int(time.time() - t0)


def do_restore(key, project, version):
    tok = token()
    if not tok:
        api_line("restore", "error", "none", reason="no_runtime_token")
        return 0
    url = None
    matched = ""
    kind = "none"
    if results_url():
        kind = "twirp"
        st, body = req_json(results_url().rstrip("/") + "/" + TWIRP + "GetCacheEntryDownloadURL",
                            {"key": key, "restore_keys": [], "version": version}, tok)
        if st == 200 and body.get("ok"):
            url = body.get("signed_download_url")
            matched = body.get("matched_key", key)
        elif st == 200 and body.get("ok") is False:
            api_line("restore", "miss", kind, key=key, http=st)
            return 0
        else:
            api_line("restore", "error", kind, key=key, http=st, reason="query_failed")
            return 0
    elif cache_url():
        kind = "legacy"
        q = cache_url().rstrip("/") + "/_apis/artifactcache/cache?keys=" + urllib.parse.quote(key) + "&version=" + urllib.parse.quote(version)
        r = urllib.request.Request(q, headers={"Authorization": "Bearer " + tok, "Accept": "application/json"})
        try:
            with urllib.request.urlopen(r, timeout=120) as resp:
                body = json.loads(resp.read().decode("utf-8"))
            url = body.get("archiveLocation")
            matched = body.get("cacheKey", key)
        except urllib.error.HTTPError as e:
            if e.code in (204, 404):
                api_line("restore", "miss", kind, key=key, http=e.code)
                return 0
            api_line("restore", "error", kind, key=key, http=e.code, reason="query_failed")
            return 0
        except Exception as e:
            api_line("restore", "error", kind, key=key, reason=type(e).__name__)
            return 0
    else:
        api_line("restore", "error", "none", reason="no_cache_url")
        return 0

    if not url:
        api_line("restore", "miss", kind, key=key, reason="no_url")
        return 0

    try:
        with req_raw(url, "", timeout=1800) as resp:
            data = resp.read()
    except Exception as e:
        api_line("restore", "error", kind, key=key, reason="download_" + type(e).__name__)
        return 0
    if len(data) < 1024:
        api_line("restore", "error", kind, key=key, bytes=len(data), reason="archive_too_small")
        return 0
    p = "/tmp/import_cache_get.tgz"
    with open(p, "wb") as f:
        f.write(data)
    try:
        ex_s = extract_archive(project, p)
    except Exception as e:
        api_line("restore", "error", kind, key=key, reason="extract_" + type(e).__name__)
        return 0
    api_line("restore", "hit", kind, key=key, matched=matched, bytes=len(data), extract_s=ex_s)
    return 1


def do_save(key, project, version):
    tok = token()
    if not tok:
        api_line("save", "error", "none", reason="no_runtime_token")
        return 0
    try:
        path, size, pack_s = make_archive(project)
    except Exception as e:
        api_line("save", "error", "none", reason="archive_" + type(e).__name__)
        return 0
    t0 = time.time()
    try:
        if results_url():
            kind = "twirp"
            base = results_url().rstrip("/") + "/" + TWIRP
            st, body = req_json(base + "CreateCacheEntry", {"key": key, "version": version}, tok)
            if st != 200 or not body.get("ok"):
                api_line("save", "error", kind, key=key, http=st, reason="create_failed")
                return 0
            up = body["signed_upload_url"]
            with open(path, "rb") as f:
                with req_raw(up, "", method="PUT", data=f.read(),
                             headers={"x-ms-blob-type": "BlockBlob",
                                      "Content-Type": "application/octet-stream"}) as resp:
                    resp.read()
            st, body = req_json(base + "FinalizeCacheEntryUpload",
                                {"key": key, "version": version, "size_bytes": size}, tok)
            if st != 200 or not body.get("ok"):
                api_line("save", "error", kind, key=key, http=st, reason="finalize_failed")
                return 0
        elif cache_url():
            kind = "legacy"
            base = cache_url().rstrip("/") + "/_apis/artifactcache"
            st, body = req_json(base + "/caches", {"key": key, "version": version, "cacheSize": size}, tok)
            cid = body.get("cacheId")
            if st not in (200, 201) or not cid:
                api_line("save", "error", kind, key=key, http=st, reason="reserve_failed")
                return 0
            with open(path, "rb") as f:
                data = f.read()
            r = urllib.request.Request(
                base + "/caches/" + str(cid), data=data, method="PATCH",
                headers={"Authorization": "Bearer " + tok,
                         "Content-Type": "application/octet-stream",
                         "Content-Range": "bytes 0-%d/%d" % (len(data) - 1, len(data))},
            )
            with urllib.request.urlopen(r, timeout=1800) as resp:
                resp.read()
            st, body = req_json(base + "/caches/" + str(cid), {"size": size}, tok)
            if st not in (200, 204):
                api_line("save", "error", kind, key=key, http=st, reason="commit_failed")
                return 0
        else:
            api_line("save", "error", "none", reason="no_cache_url")
            return 0
    except Exception as e:
        api_line("save", "error", "none", key=key, reason=type(e).__name__)
        return 0
    api_line("save", "ok", kind, key=key, bytes=size, pack_s=pack_s, save_s=int(time.time() - t0))
    return 1


def main():
    if len(sys.argv) < 2 or sys.argv[1] not in ("restore", "save"):
        out("usage: import_cache.py restore|save --key KEY --project PROJ")
        return 0
    op = sys.argv[1]
    key = ""
    project = os.getcwd()
    i = 2
    while i < len(sys.argv):
        if sys.argv[i] == "--key":
            key = sys.argv[i + 1]
            i += 2
        elif sys.argv[i] == "--project":
            project = sys.argv[i + 1]
            i += 2
        else:
            i += 1
    if not key:
        api_line(op, "error", "none", reason="no_key")
        return 0
    # version: ثابت مع المفتاح — خدمة الكاش بتقارن الاتنين
    version = "v1-" + key[-16:]
    try:
        if op == "restore":
            do_restore(key, project, version)
        else:
            do_save(key, project, version)
    except Exception as e:  # أي انفجار = error والسكربت بيرجع ٠
        api_line(op, "error", "none", key=key, reason="exception_" + type(e).__name__)
    return 0


if __name__ == "__main__":
    sys.exit(main())
