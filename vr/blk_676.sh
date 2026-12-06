#!/bin/bash
set -euo pipefail
[ -f /opt/wfm/ca/ca-bundle.crt ] || { echo "MISSING ca/ca-bundle.crt - STOP (chua chay P4b)"; exit 1; }
chk() {
  i=localhost/ai-wfm/$1:uat-20261204
  docker image inspect --format '{{.ID}} {{.Os}}/{{.Architecture}} user={{.Config.User}} hc={{with .Config.Healthcheck}}{{json .Test}}{{end}}' "$i"
  r=$(docker image inspect --format '{{index .Config.Labels "org.opencontainers.image.revision"}}' "$i")
  if [ "$r" = "$2" ]; then echo "REV_OK $1"; else echo "REV_MISMATCH $1 $r - STOP"; exit 1; fi
}
chk basebs-be-ai-wfm c0922c44b069c3c559639510271d411da8957dcb
chk basebs-fe-ai-wfm 39542d31503b94b920414378cb85628d40b4c701
printf 'COMPOSE_FILE=docker-compose.yml:docker-compose.app.yml\nWFM_REGISTRY=localhost\nWFM_FE_REPO=basebs-fe-ai-wfm\nWFM_TAG=uat-20261204\n' > /opt/wfm/.env
cd /opt/wfm && docker compose config -q && echo COMPOSE_OK
grep -c 'pull_policy: never' docker-compose.app.yml
