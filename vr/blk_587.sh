#!/bin/bash
set -euo pipefail
TAG=uat-20261204
R=/data/wfm/release/$TAG
B=/data/wfm/build
L=/root/cr-wfm-app
BE_SHA=c0922c44b069c3c559639510271d411da8957dcb
FE_SHA=39542d31503b94b920414378cb85628d40b4c701
DB_SHA=c71fbec31d5d24a695ffc68a6b3bed886f8bc2cd
cd "$R"
sha256sum -c SHA256SUMS
cid() { python3 -c 'import sys,tarfile; print(tarfile.open(sys.argv[1]).pax_headers.get("comment",""))' "$1"; }
for x in be:$BE_SHA fe:$FE_SHA db:$DB_SHA; do
  n=${x%%:*}; s=${x#*:}
  if [ "$(cid basebs-$n-ai-wfm-$s.tar.gz)" = "$s" ]; then echo "COMMIT_OK $n"; else echo "COMMIT_MISMATCH $n - STOP"; exit 1; fi
done
[ ! -e "$B" ] || { echo "BUILD_DIR_EXISTS $B - STOP"; exit 1; }
A=$(df -BG --output=avail "$(docker info --format '{{.DockerRootDir}}')" | tail -1 | tr -dc 0-9)
echo "FREE_DOCKER_ROOT ${A}G"
[ "$A" -ge 30 ] || { echo "LOW_DISK - STOP"; exit 1; }
install -d -m 700 "$B" "$B/be" "$B/fe"
tar -xzf basebs-be-ai-wfm-$BE_SHA.tar.gz -C "$B/be" --strip-components=1 --no-same-owner
tar -xzf basebs-fe-ai-wfm-$FE_SHA.tar.gz -C "$B/fe" --strip-components=1 --no-same-owner
tar -xOzf basebs-db-ai-wfm-$DB_SHA.tar.gz --wildcards '*/00_create_role_and_databases.sql' > "$R/00_create_role_and_databases.sql"
echo "SQL_CREATE_DB $(grep -c '^CREATE DATABASE' "$R/00_create_role_and_databases.sql")"
cd "$B/be"
if docker build --pull --progress=plain -t localhost/ai-wfm/basebs-be-ai-wfm:$TAG --label org.opencontainers.image.revision=$BE_SHA --label org.opencontainers.image.version=$TAG . > $L/P8-build-be.log 2>&1; then echo BE_BUILD_OK; else echo "BE_BUILD_FAIL - STOP"; exit 1; fi
cd "$B/fe"
if docker build --pull --progress=plain --build-arg RUNTIME_CONFIG=true -t localhost/ai-wfm/basebs-fe-ai-wfm:$TAG --label org.opencontainers.image.revision=$FE_SHA --label org.opencontainers.image.version=$TAG . > $L/P8-build-fe.log 2>&1; then echo FE_BUILD_OK; else echo "FE_BUILD_FAIL - STOP"; exit 1; fi
for i in basebs-be-ai-wfm basebs-fe-ai-wfm; do
  echo -n "$i "; docker image inspect --format '{{.Id}} {{.Os}}/{{.Architecture}} user={{.Config.User}} rev={{index .Config.Labels "org.opencontainers.image.revision"}} size={{.Size}}' localhost/ai-wfm/$i:$TAG
done
docker run --rm --network none --entrypoint id localhost/ai-wfm/basebs-be-ai-wfm:$TAG
docker run --rm --network none --entrypoint sh localhost/ai-wfm/basebs-fe-ai-wfm:$TAG -c 'echo "placeholder_files $(grep -rl __BASEBS_APP_ /usr/share/nginx/html | wc -l)"; ls /docker-entrypoint.d/'
grep -hoE 'FROM [^ ]+@sha256:[0-9a-f]{64}' $L/P8-build-be.log $L/P8-build-fe.log | sort -u || true
sha256sum "$R/00_create_role_and_databases.sql"
df -h /data | sed 1d
