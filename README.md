[![CI](https://github.com/darshan2456/devops-intern-final-assessment/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/darshan2456/devops-intern-final-assessment/actions/workflows/ci.yml)

# NGINX delivery on Nomad

**Darshan Parekh · DevOps Intern Final Assessment · Submission date 31 December 2026**

NGINX serves a page with the author, assessment date and commit SHA. CI passes one saved image from build to test to publish. Nomad pulls the tested revision by SHA. Consul checks the dynamically assigned port. Promtail forwards the container logs to Loki for inspection in Grafana.

```mermaid
flowchart LR
  A[GitHub] --> B[Actions CI] --> C[GHCR] --> D[Nomad]
  D --> E[NGINX]
  F[Consul] -->|healthz| E
  E --> G[Promtail] --> H[Loki] --> I[Grafana]
```

## Quick Start

Target a disposable Ubuntu 24.04 x86-64 host. Reference versions are Docker Engine 27.5.1 with Compose 2.33.1, Nomad 1.11.2, Consul 1.20.4, ShellCheck 0.10.0 and Hadolint 2.12.0. Install Git, curl, jq, procps and the [Docker Engine and Compose plugin](https://docs.docker.com/engine/install/ubuntu/). The current user needs Docker access. Nomad and Consul are only needed for Task 5. For an unpublished checkout start at the second command inside the repository.

```sh
git clone https://github.com/darshan2456/devops-intern-final-assessment.git && cd devops-intern-final-assessment
SHA=$(git rev-parse HEAD)
docker build --build-arg BUILD_SHA="$SHA" -t "nginx-app:$SHA" app
docker run -d --name nginx-demo --label service=nginx-app -p 127.0.0.1:8080:8080 "nginx-app:$SHA"
curl -fsS --retry 10 --retry-connrefused http://localhost:8080/healthz
scripts/healthcheck.sh
curl -fsS http://localhost:8080/ | grep -F "$SHA"
```

## 1. Source control

The app adapts [Siddhesh Rasal’s MIT-licensed static NGINX demo](https://github.com/siddheshrasal98-ops/docker-nginx-webapp). See [LICENSE](LICENSE). The app now lives in app/ and the Nomad job replaces the upstream Kubernetes deployment and service.

```sh
git log --oneline --graph --all
git ls-files -s scripts/
git tag -l v1.0.0
```

The local history separates setup, app, scripts, CI, scheduling, monitoring and docs. Both scripts have Git mode 100755. The feature branch is feature/nginx-delivery. The release tag belongs on the reviewed main commit after merge.

## 2. Linux scripts

```sh
scripts/sysinfo.sh
shellcheck scripts/*.sh
scripts/healthcheck.sh
scripts/healthcheck.sh http://localhost:8080/healthz
scripts/healthcheck.sh http://localhost:8080/missing   # expected exit 1
```

Observed local output, shortened below. Both scripts enable strict mode and detect pipefail support because older /bin/sh implementations reject it. Neither script depends on a shell pipeline.

```text
User: agent (effective UID 1000)
Host: 9ac9f48a894e | kernel: 6.18.64
UTC: 2026-12-30T20:25:37Z
tmpfs  4.9G  0  4.9G  0% /
Mem:   9.7Gi  2.5Gi  7.4Gi  1.9Gi  1.9Gi  7.3Gi
Docker: CLI unavailable
HTTP 200 http://localhost:8080
HTTP 200 http://localhost:8080/healthz
Expected HTTP 200, got 404 from http://localhost:8080/missing
```

## 3. Container

Use the exact build and run commands in Quick Start. The image runs as nginx, uses /tmp for writable paths and serves port 8080. Check the result with:

```sh
hadolint app/Dockerfile
docker images nginx-app
docker inspect -f '{{.State.Health.Status}}' nginx-demo
docker exec nginx-demo id
curl -sS http://localhost:8080/ | grep -E 'h1>|<time|<code'
curl -i http://localhost:8080/healthz
```

Native NGINX 1.28.0 returned HTTP 200 on both paths. The test used a temporary document root and rendered the placeholder before startup. The page showed Darshan Parekh, 31 December 2026 and `1ae1295c8982a8d1dbb857bc23b78c9e04912ada`. The health body was `ok`. Docker size and runtime health remain unmeasured locally. The CI build logs the image size and fails at 60,000,000 bytes or more.

## 4. GitHub Actions

Run `gh run list --workflow ci.yml --branch main` and `gh run view RUN_ID --log` with authenticated GitHub CLI, or open the badge. Pull requests to main run lint, build and test. Pushes to main also publish the tested image with SHA and latest tags. Only publish can write packages. Check the build log for size and test log for HTTP output. ShellCheck, Hadolint and actionlint produced no diagnostics locally. Live Actions and GHCR results require a push.

After the first successful publish, set the devops-intern-final package visibility to public in GitHub Packages so the Nomad client can pull without credentials. From a clean main checkout:

```sh
SHA=$(git rev-parse HEAD)
docker pull "ghcr.io/darshan2456/devops-intern-final:$SHA"
docker rm -f nginx-demo
```

## 5. Nomad and Consul

Use [Consul](https://developer.hashicorp.com/consul/install) and [Nomad](https://developer.hashicorp.com/nomad/install) binaries on the Docker host. Start each command in its own terminal, in this order. Keep both running.

```sh
consul agent -dev -bind=127.0.0.1 -client=127.0.0.1
sudo "$(command -v nomad)" agent -dev -bind=127.0.0.1 -network-interface=lo
```

In a third terminal at the repository root, use the SHA published by the main workflow. A plan with changes normally exits 1. Read the plan before running the job.

```sh
SHA=$(git rev-parse HEAD)
JOB=nomad/nginx-app.nomad.hcl
nomad job validate -var="tag=$SHA" "$JOB"
nomad job plan -var="tag=$SHA" "$JOB"
nomad job run -var="tag=$SHA" "$JOB"
nomad job status nginx-app
curl -fsS 'http://127.0.0.1:8500/v1/health/service/nginx-app?passing=true' | jq -e 'length > 0'
PORT=$(curl -fsS 'http://127.0.0.1:8500/v1/health/service/nginx-app?passing=true' | jq -er '.[0].Service.Port')
scripts/healthcheck.sh "http://127.0.0.1:$PORT/healthz"
curl -fsS "http://127.0.0.1:$PORT/" | grep -F "$SHA"
```

Offline validation returned `Job validation successful` and warned that the Docker driver could not be checked without an agent. Live plan, run and status are pending. Check for one placed allocation, a successful deployment and a passing Consul result. The task requests 100 MHz and 64 MB. Restarts retry locally before rescheduling. Rolling updates require ten healthy seconds and revert a failed deployment when a stable version exists.

## 6. Log aggregation

Follow [the monitoring runbook](monitoring/loki_setup.md). The screenshot shows native NGINX access logs forwarded through Promtail to Loki. The Docker discovery path still needs testing on a Docker host.

![Grafana Explore displaying NGINX 404 responses](docs/screenshots/explore.png)

## 7. Evidence and cleanup

Save live CI, Docker size and Nomad results here before tagging. Reviewers can rerun the commands above. Remove the job and log stack, then stop both development agents with Ctrl+C.

```sh
nomad job stop -purge nginx-app
docker compose -f monitoring/docker-compose.yaml down -v
```

## Troubleshooting

- Nomad rejected a valid SHA during HCL validation. The string length function used in the first rule only accepted collections. The current rule rejects empty tags and latest. Use the exact published SHA.
- Docker was unavailable in the test workspace. Native NGINX and file-based Promtail allowed HTTP and log tests. Docker integration still requires the Linux host above.
- Separate sandbox sessions could not reach each other on localhost. Running NGINX, the log stack and the probes in one network namespace fixed the connection errors. Inside Compose, use http://loki:3100 for the data source.

## Known limitations

Development agents, one replica and temporary log storage are for an isolated demonstration. A single allocation can have downtime during replacement. The Docker socket grants broad host access. For production use ACLs, TLS, persistent storage, restricted log collection and multiple replicas. Promtail is included for the assessment. A future revision would move collection to Alloy.
