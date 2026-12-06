install -d -m 750 /opt/wfm /opt/wfm/haproxy /opt/wfm/ca /opt/wfm/redis
install -d -m 700 /opt/wfm/secrets /opt/wfm/certs /root/cr-wfm-app
install -d -m 700 /data/wfm/pgdata /data/wfm/redis /data/backup/wfm
install -d -m 750 -o 1654 -g 1654 /data/wfm/config_trains
install -d -m 750 -o baseuser -g baseuser /data/wfm/release /data/wfm/release/uat-20261204
ls -ldn /opt/wfm /opt/wfm/* /data/wfm/* /data/wfm/release/* /data/backup/wfm; id -u baseuser
