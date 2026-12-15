# D-122 · One ci.yml, backend / frontend deploys, deploys through a PR

**Date:** 2026-12-15 · **Asked by:** Probid

## Context
Deploys were a fast-forward push of `working` onto `develop`: no pull request, no merge commit, so GitHub and the
git graph showed one line and no record of what went live when. `deploy-develop.yml` ran every test and rebuilt and
restarted everything on each push. On 14 Dec a deploy left Celery worker + beat crash-looping (missing `packaging`)
with a green run.

## Decision
1. **One file, `.github/workflows/ci.yml`** (Probid: "is file ka name ci.yml rakh do"; one file, not two).
   `deploy-develop.yml` removed.
2. **Split by part:** a `changes` job compares with the last version. Backend = `backend/`, `deploy/`,
   `docker-compose.prod.yml`; frontend = `app/`; `.github/` = both. Each part has its own check job
   (Backend tests / App analyzer) and its own deploy job (Deploy backend / Deploy frontend).
3. **Pull request into develop / main = checks only.** Push to develop = checks, then deploy only the changed
   part. Any failed check stops both deploys. Run workflow = everything.
4. **Deploys go through a PR** `working` -> `develop`, merged with a **merge commit** (not fast-forward, not squash),
   only on Probid's word. The Pull requests tab is the deploy record; the graph shows both branches.
5. Deploy backend also checks that worker + beat are running after the start.

## Consequences
- A frontend-only change no longer restarts the API / worker / beat; a backend-only change does not rebuild web.
- `develop` gets merge commits that `working` does not have; the next PR still merges cleanly.
