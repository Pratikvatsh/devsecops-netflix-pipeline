# DevSecOps pipeline: Netflix clone on Jenkins, Docker and Kubernetes

[![CI](https://github.com/Pratikvatsh/devsecops-netflix-pipeline/actions/workflows/ci.yml/badge.svg)](https://github.com/Pratikvatsh/devsecops-netflix-pipeline/actions/workflows/ci.yml)

I adapted an existing React movie browser to practise building, scanning and deploying a container. My changes include a [Jenkins pipeline](Jenkinsfile), an [nginx configuration](nginx/default.conf) for page refreshes on nested routes, and [Kubernetes probes](Kubernetes/deployment.yml) for readiness and liveness checks. [Project origins and contributions](#credits)

The app being shipped is a Netflix-style movie browser (React 18, TypeScript, MUI, Redux Toolkit, Vite) that pulls its catalogue from the TMDB API.

<p align="center">
  <img src="public/assets/DevSecOps.png" alt="Pipeline architecture: GitHub to Jenkins, SonarQube, OWASP, Trivy, Docker Hub, Kubernetes, with Prometheus and Grafana monitoring" width="100%">
</p>

<p align="center">
  <img src="public/assets/home-page.png" alt="Home page of the app with a hero banner and rows of movie posters" width="49%">
  <img src="public/assets/detail-modal.png" alt="Movie detail modal" width="49%">
</p>

## Pipeline stages

The [Jenkinsfile](Jenkinsfile) runs these in order:

| Stage | Tool | What it checks or does |
| --- | --- | --- |
| Checkout | Git | Checks out the revision selected by the Jenkins SCM job |
| SonarQube analysis + quality gate | SonarQube | Bugs, code smells and duplication in `src/` (settings in [sonar-project.properties](sonar-project.properties)) |
| Install dependencies | Yarn | `yarn install --frozen-lockfile`, so the build uses exactly the locked versions |
| OWASP dependency check | Dependency-Check | Known CVEs in npm packages |
| Trivy filesystem scan | Trivy | Reports dependency and configuration findings. Stops on detected secrets. |
| Build candidate | Docker | Builds without credentials and checks the catalogue proxy against a mock upstream |
| Trivy image gate | Trivy | Blocks fixable high and critical vulnerabilities in the runtime image |
| Publish checked image | Docker Hub | Pushes the build-number tag and updates `latest` after both gates |
| Deploy to container | Docker | Replaces the previous container on port 8081 |
| Deploy to Kubernetes | kubectl | Applies the manifests, rolls the deployment to the new tag and waits for it |

[Jenkins](Jenkinsfile) requires a passing SonarQube quality gate within ten minutes. It runs the image check **before pushing**. Failed scans stop the pipeline. Dependency-Check and Trivy filesystem vulnerability and configuration reports remain advisory, so a passing gate covers only the configured checks. Jenkins archives the report files and can email them via `NOTIFY_EMAIL`.

### How the catalogue gets its credentials

The browser requests `/tmdb/...` on the same origin. [nginx](nginx/default.conf) accepts GET requests to the catalogue routes, limits requests by IP and adds the [TMDB bearer token](https://developer.themoviedb.org/docs/authentication-application) at runtime. Vite proxies the same paths in local development. A static upload of `dist/` alone needs an equivalent server-side route.

Replace the old `VITE_APP_TMDB_V3_API_KEY` with a **TMDB API Read Access Token**. Rotate any key previously shipped to browsers. An older build may still contain it. Keep runtime access restricted because container administrators can read the environment and generated configuration. The proxy still consumes your TMDB quota.

## Repository layout

```
Jenkinsfile                 the pipeline above
Dockerfile                  node:20 build stage, nginx:stable-alpine runtime stage
nginx/default.conf          serves the single-page app (deep links fall back to index.html)
Kubernetes/                 Deployment (2 replicas, probes, resource limits) and NodePort Service
scripts/setup-ec2.sh        installs Docker, Jenkins, Trivy and SonarQube on Ubuntu
scripts/build-and-run-*     build and run the image locally (bash and PowerShell)
scripts/deploy-k8s.*        apply the manifests to the current kubectl context
docs/setup-guide.md         full AWS walkthrough: Jenkins plugins, monitoring, EKS, ArgoCD
src/                        the React app
```

## Run it locally

Get an API Read Access Token from [themoviedb.org](https://www.themoviedb.org/settings/api).

```bash
cp .env.example .env        # then put your read token in TMDB_READ_TOKEN (without quotes)
yarn install --frozen-lockfile
yarn dev                    # http://localhost:5173
```

To run in Docker, use a dedicated `.env` containing only `TMDB_READ_TOKEN`. Both scripts replace any existing container named `netflix`.

```bash
bash scripts/build-and-run-docker.sh     # http://localhost:8081
```

On Windows, `.\scripts\build-and-run-docker.ps1` does the same.

## Deploy the full pipeline

The [setup guide](docs/setup-guide.md) covers the EC2 host, Jenkins tools, credentials and deployment steps, with optional monitoring and Argo CD notes. Set `DOCKERHUB_USER` to your own registry namespace before running Jenkins.

## CI on GitHub

[GitHub Actions](.github/workflows/ci.yml) checks TypeScript, builds the app and image, runs the [container tests](scripts/test-container.sh) with a fake runtime token and enforces the same Trivy image threshold. The tests exercise the SPA fallback, allowed catalogue paths, credential forwarding to a mock, rejection of unsupported paths and POST, and absence of the fake token in static assets. Jenkins, SonarQube, Docker Hub, live TMDB and Kubernetes need separate infrastructure.

## Credits

The React app started as an open-source Netflix clone by pydjangodev and endo_aki (their commits are kept in this history). The pipeline design and the setup guide come from the [DevSecOps-Project](https://github.com/N4si/DevSecOps-Project) tutorial by N4si and Aj7Ay. My work on top of that:

- turned the pipeline notes into a working `Jenkinsfile` (the original had a syntax error in the email block, a hard-coded API key placeholder and another user's Docker Hub image)
- moved catalogue authentication to a runtime proxy and kept registry credentials in Jenkins
- added the nginx config so routes like `/browse` work after a page refresh in the container
- updated the build image from Node 16 (end of life) to Node 20 and pinned installs to the lockfile
- added probes, resource limits and build-number image tags to the Kubernetes deployment
- wrote the setup and run scripts, the SonarQube project file and the GitHub Actions workflow
- removed `chmod 777 /var/run/docker.sock` from the setup steps, which gave every local user root through Docker
