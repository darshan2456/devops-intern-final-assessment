# Find an NGINX 404 in Grafana

Run these commands at the repository root on the Docker host. Use the Nomad port from Task 5, or leave PORT unset for the Quick Start container.

```sh
docker compose -f monitoring/docker-compose.yaml config -q
docker compose -f monitoring/docker-compose.yaml up -d
curl -fsS --retry 30 --retry-delay 2 --retry-connrefused http://127.0.0.1:3100/ready
docker ps --filter label=service=nginx-app
curl -s -o /dev/null -w '%{http_code}\n' "http://127.0.0.1:${PORT:-8080}/assessment-missing"
```

The last command should print 404. Wait about ten seconds. Open http://127.0.0.1:3000, sign in with the local Grafana first-run defaults (admin/admin), change the password and open Explore. Select Loki, Code and the last 15 minutes. Run:

```logql
{job="nginx",service="nginx-app",stream="stdout"} |= " 404 "
```

Promtail filters Docker discovery on service=nginx-app. The stream has job=nginx, service from the Docker label, container from the Docker name and stream from stdout or stderr. Only stdout contains the configured access log. Both the Nomad job and Quick Start set the service label.

Check the same result via HTTP:

```sh
curl -fsSG http://127.0.0.1:3100/loki/api/v1/query_range \
  --data-urlencode 'query={job="nginx",service="nginx-app",stream="stdout"} |= " 404 "' \
  --data-urlencode 'since=15m' | jq -r '.data.result[].values[][1]'
```

## Observed test

The workspace lacked Docker. I ran native NGINX 1.28.0, Loki and Promtail 3.4.2, and Grafana 11.5.2 together on loopback. For that test only, I pointed the data source and client at 127.0.0.1:3100 and substituted a static file target for Docker discovery. Promtail tailed NGINX stdout captured in /tmp/demo/access.log with container=native-test. The query returned both GET /missing and GET /assessment-missing with status 404. A successful GET /healthz did not match. See the [Explore capture](../docs/screenshots/explore.png).

Separate sandbox sessions initially failed to connect over localhost. Starting all four processes in one session fixed this. The committed Compose stack uses service DNS and a provisioned data source. Its syntax passed validation. To diagnose an empty result, check the service label and run `docker compose -f monitoring/docker-compose.yaml logs --tail 50 promtail loki`.
