# DevSecOps pipeline: Netflix clone on Jenkins, Docker and Kubernetes

[![CI](https://github.com/Pratikvatsh/devsecops-netflix-pipeline/actions/workflows/ci.yml/badge.svg)](https://github.com/Pratikvatsh/devsecops-netflix-pipeline/actions/workflows/ci.yml)

A Jenkins pipeline that takes a React app from a Git push to a running Kubernetes deployment, with security checks at each step: SonarQube for code quality, OWASP Dependency-Check and Trivy for vulnerable packages, and Trivy again on the finished Docker image. Prometheus and Grafana watch the Jenkins server and the cluster.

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

The Trivy reports are archived on every build and can be emailed by setting the `NOTIFY_EMAIL` parameter. The TMDB key and the registry login come from Jenkins credentials, so no secret lives in the repository.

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

Or in Docker:

```bash
./scripts/build-and-run-docker.sh <your-tmdb-key>     # http://localhost:8081
```

On Windows, `.\scripts\build-and-run-docker.ps1 -ApiKey <your-tmdb-key>` does the same.

## Deploy the full pipeline

1. Start an Ubuntu 22.04 EC2 instance (t2.large or bigger; SonarQube needs the memory) and open ports 8080, 9000 and 8081.
2. Run `scripts/setup-ec2.sh` on it.
3. In Jenkins, install the Eclipse Temurin, SonarQube Scanner, NodeJS, OWASP Dependency-Check, Docker Pipeline, Kubernetes CLI and Email Extension plugins, and add the tools and credentials listed at the top of the [Jenkinsfile](Jenkinsfile).
4. Create a Pipeline job that reads the Jenkinsfile from this repository and run it.

[docs/setup-guide.md](docs/setup-guide.md) covers each step with commands, plus Prometheus, Grafana, EKS and ArgoCD.

## CI on GitHub

[GitHub Actions](.github/workflows/ci.yml) runs on every push: a frozen-lockfile install, the TypeScript and Vite build, a Docker image build, and a Trivy scan of that image for HIGH and CRITICAL vulnerabilities (reported, not blocking), using the official Trivy container.

## Credits

The React app started as an open-source Netflix clone by pydjangodev and endo_aki (their commits are kept in this history). The pipeline design and the setup guide come from the [DevSecOps-Project](https://github.com/N4si/DevSecOps-Project) tutorial by N4si and Aj7Ay. My work on top of that:

- turned the pipeline notes into a working `Jenkinsfile` (the original had a syntax error in the email block, a hard-coded API key placeholder and another user's Docker Hub image)
- moved the TMDB key and registry login into Jenkins credentials and removed `.env` from version control
- added the nginx config so routes like `/browse` work after a page refresh in the container
- updated the build image from Node 16 (end of life) to Node 20 and pinned installs to the lockfile
- added probes, resource limits and build-number image tags to the Kubernetes deployment
- wrote the setup and run scripts, the SonarQube project file and the GitHub Actions workflow
- removed `chmod 777 /var/run/docker.sock` from the setup steps, which gave every local user root through Docker
