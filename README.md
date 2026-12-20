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
| Checkout | Git | Pulls `main` from this repository |
| SonarQube analysis + quality gate | SonarQube | Bugs, code smells and duplication in `src/` (settings in [sonar-project.properties](sonar-project.properties)) |
| Install dependencies | Yarn | `yarn install --frozen-lockfile`, so the build uses exactly the locked versions |
| OWASP dependency check | Dependency-Check | Known CVEs in npm packages |
| Trivy filesystem scan | Trivy | Vulnerabilities, committed secrets and misconfigurations in the repo |
| Docker build and push | Docker, Docker Hub | Multi-stage build; the image is tagged with the build number and `latest` |
| Trivy image scan | Trivy | CVEs in the final nginx image |
| Deploy to container | Docker | Replaces the previous container on port 8081 |
| Deploy to Kubernetes | kubectl | Applies the manifests, rolls the deployment to the new tag and waits for it |

Jenkins archives the Trivy reports and can email them via `NOTIFY_EMAIL`. The SonarQube gate and Trivy findings are advisory. Jenkins stores the registry credentials and TMDB key outside Git. Vite embeds the TMDB key in the browser bundle, so anyone using the app can read it.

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

You need a free TMDB API key from [themoviedb.org](https://www.themoviedb.org/settings/api).

```bash
cp .env.example .env        # then put your key in VITE_APP_TMDB_V3_API_KEY
yarn install --frozen-lockfile
yarn dev                    # http://localhost:5173
```

To run in Docker, use the same `.env` file. Both scripts replace any existing container named `netflix`.

```bash
bash scripts/build-and-run-docker.sh     # http://localhost:8081
```

On Windows, `.\scripts\build-and-run-docker.ps1` does the same.

## Deploy the full pipeline

The [setup guide](docs/setup-guide.md) covers the EC2 host, Jenkins tools, credentials and deployment steps, with optional monitoring and Argo CD notes. Set `DOCKERHUB_USER` to your own registry namespace before running Jenkins.

## CI on GitHub

[GitHub Actions](.github/workflows/ci.yml) installs the locked dependencies, checks TypeScript, builds the app, starts a Docker image with a placeholder TMDB key and checks the web server. Trivy reports high and critical vulnerabilities with available fixes. The Jenkins deployment runs separately and requires a configured registry and cluster.

## Credits

The React app started as an open-source Netflix clone by pydjangodev and endo_aki (their commits are kept in this history). The pipeline design and the setup guide come from the [DevSecOps-Project](https://github.com/N4si/DevSecOps-Project) tutorial by N4si and Aj7Ay. My work on top of that:

- turned the pipeline notes into a working `Jenkinsfile` (the original had a syntax error in the email block, a hard-coded API key placeholder and another user's Docker Hub image)
- moved the TMDB key and registry login into Jenkins credentials and removed `.env` from version control
- added the nginx config so routes like `/browse` work after a page refresh in the container
- updated the build image from Node 16 (end of life) to Node 20 and pinned installs to the lockfile
- added probes, resource limits and build-number image tags to the Kubernetes deployment
- wrote the setup and run scripts, the SonarQube project file and the GitHub Actions workflow
- removed `chmod 777 /var/run/docker.sock` from the setup steps, which gave every local user root through Docker
