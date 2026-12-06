cd /opt/wfm && docker compose down
TS=$(date +%Y%m%d-%H%M)
mv /opt/wfm /opt/wfm.rb-$TS
mv /data/wfm/pgdata /data/wfm/pgdata.rb-$TS; mv /data/wfm/redis /data/wfm/redis.rb-$TS
docker image rm localhost/ai-wfm/basebs-be-ai-wfm:uat-20261204 localhost/ai-wfm/basebs-fe-ai-wfm:uat-20261204
[ ! -e /data/wfm/build ] || mv /data/wfm/build /data/wfm/build.rb-$TS
rm -f /etc/sysctl.d/60-wfm.conf; sysctl -w vm.swappiness=60
