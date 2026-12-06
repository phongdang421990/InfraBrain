swapon --show; free -g | head -2; sysctl vm.swappiness fs.file-max vm.overcommit_memory
df -h / /data | sed 1d
docker info --format '{{.DockerRootDir}} {{.Driver}} {{.ServerVersion}}'
ss -ltnp | grep -E ':(80|443|5432|6379|8080|8443) ' || echo NO_LISTEN
getent hosts uat-finesse.pcce3uat.com uat-awds.pcce3uat.com
getent hosts uat-wfm.pcce3uat.com || echo NO_DNS_UAT_WFM
curl -s -o /dev/null -w 'dockerhub %{http_code}\n' --max-time 10 https://registry-1.docker.io/v2/
getent hosts gitlab.smbbasebs.com || echo NO_DNS_GITLAB
curl -sk -o /dev/null -w 'gitlab %{http_code}\n' --max-time 10 https://gitlab.smbbasebs.com/ || echo GITLAB_FAIL
nc -vz -w 5 10.189.120.23 443 2>&1 | tail -1
for u in https://mcr.microsoft.com/v2/ https://api.nuget.org/v3/index.json https://registry.npmjs.org/ http://archive.ubuntu.com/ubuntu/dists/noble/Release http://security.ubuntu.com/ubuntu/dists/noble-security/Release http://deb.debian.org/debian/dists/trixie/Release; do
  curl -s -o /dev/null -w "%{http_code} $u\n" --max-time 10 "$u"
done
docker buildx version; python3 -V
