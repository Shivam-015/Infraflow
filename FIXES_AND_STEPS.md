# InfraFlow (Nextron): what was fixed and how to run it

Run everything in Ubuntu/WSL from the repo root. Replace `kind` if your cluster has another name (`kind get clusters`).

## What was wrong -> what changed
| Problem | Fix |
| --- | --- |
| Jenkins never started on push | `pollSCM('H/2 * * * *')` added |
| Test stage had no `.env`, wrong DB creds, fragile network name | `cp .env.example .env`, `docker compose up --wait db`, `docker compose run web_app manage.py test` |
| Compose could not build (`Dockerfile` not in root) | `build.context: ./app`; `name: infraflow` |
| Only `:latest` was pushed, Argo CD never saw a change | Images tagged with git SHA; Jenkins edits `helm/infraflow-stack/values.yaml` and pushes `ci(release): ... [skip ci]` |
| Nginx image was never built; Dockerfile broken | `nginx/Dockerfile` fixed; Jenkins builds and pushes it |
| `nginx-config` ConfigMap missing | Now in the Helm chart (`nginx-configmap.yaml`) |
| Secret `DB_USER=root` overrode ConfigMap, MySQL user missing | `MYSQL_USER/PASSWORD` set; one `infraflow-secret` made from `.env` |
| Static files only worked with Nginx volume | WhiteNoise added to `settings.py` |
| CSRF 403 behind a port-forward | Nginx uses `Host $http_host` |
| Old data not importable | `data.json` was UTF-16 and contained sessions/log entries. Clean UTF-8 file: `data/nextron_data.json` (134 rows) + `scripts/import-data.sh` |
| Secrets in Git (`kubernetes-legacy/configmap-secret.yml`) | Old manifests moved to `kubernetes-legacy/` (not deployed). **Rotate those passwords.** |

## One-time setup
1. `cp .env.example .env` and set real values (SECRET_KEY, DB_PASSWORD, MYSQL_ROOT_PASSWORD).
2. In Jenkins create credentials: `dockerhubcred` (Docker Hub user + access token) and `github-token` (secret text, PAT with repo write).
3. Create a Pipeline job from SCM (this repo, `main`, script path `Jenkinsfile`).
4. `make secret KIND_CLUSTER=kind`
5. `make deploy KIND_CLUSTER=kind`  (Argo CD must already be installed)
6. `kubectl get pods -n infraflow -w`  until everything is Running.
7. `bash scripts/import-data.sh kind-kind`  (imports users/products/orders and the images)
8. `make app KIND_CLUSTER=kind`  then open http://localhost:8081

## Daily flow
`git push origin main` -> Jenkins (poll) -> test, build, push -> Jenkins commits new tag -> Argo CD syncs -> rolling update.
Always `git pull --rebase origin main` before your next push (Jenkins pushes release commits).
