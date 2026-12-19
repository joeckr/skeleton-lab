# skeleton-lab-service

A starter skeleton repository tailored for rapid experimentation, prototyping, and testing of services in a lab environment across local container runtimes, Kubernetes, and Proxmox VE LXC.

> **Note**: This repository intentionally **does NOT include a Dockerfile**. If a custom image build is required, use an OCI image repository (such as `skeleton-oci`). Lab repositories focus on configuring, deploying, and testing upstream or pre-built services.

---

## Features

- **Multi-Target Deployments (`deploy/`)**:
  - **Helm Chart (`deploy/helm/`)**: Kubernetes deployment with PSS `restricted` defaults (`readOnlyRootFilesystem: true`, non-root, `ALL` capabilities dropped).
  - **Podman Quadlets (`deploy/quadlets/`)**: Native, declarative systemd container/volume manifests with `ReadOnly=true`, `DropCapability=ALL`, healthchecks, and `AutoUpdate=registry`.
  - **Ansible Pull (`deploy/ansible/`)**: Pull-based playbook run inside the LXC via `ansible-pull` on a systemd timer to keep `/etc/containers/systemd/` synced with GitHub.
  - **OpenTofu (`deploy/tofu/{env}/{target}/`)**: Modular IaC configurations:
    - `deploy/tofu/proxmox/fcos/` — Fedora CoreOS VM (`bpg/proxmox` + native Ignition) bootstrapping `ansible-pull` + Quadlets with zero SSH provisioners.
    - `deploy/tofu/proxmox/lxc/` — Unprivileged Proxmox VE LXC (`bpg/proxmox`) that bootstraps `ansible-pull` + systemd timer on Day 1.
    - `deploy/tofu/proxmox/oci/` — Experimental Proxmox VE 9.1+ native OCI-to-LXC (`proxmox_oci_image`, no Ansible/Podman).
    - *Note: Proxmox LXC and OCI deployments may be untested. LXC renders `deploy/helm/` into Podman Quadlets and may require tweaking if chart changes are not Quadlet-compatible; Proxmox VE 9.1+ native OCI-to-LXC is experimental and not guaranteed to work.*
- **Local Compose (`compose.yml`)**:
  - Spin up and test the lab service locally in seconds without requiring a cluster or hypervisor.
- **Structured Documentation (`docs/`)**:
  - Dedicated documentation directory for deployment guides, security standards, and testing workflows outside of the root README.
- **Environment & Tooling (`mise` & `hk`)**:
  - `mise.toml`: Tool version management (`helm`, `opentofu`, `tflint`, `terraform-docs`, `ansible-lint`, `betterleaks`, `addlicense`, `trivy`, `actionlint`, `shellcheck`, `zizmor`, `hk`, `pkl`, `tombi`, `yamllint`) and task aliases.
  - `hk.pkl`: Git hooks and checks enforcing Conventional Commits, branch protection, secret scanning (`betterleaks`), Helm linting, OpenTofu formatting/linting/docs (`tofu fmt`, `tflint`, `terraform-docs`), Ansible linting (`ansible-lint`), IaC misconfiguration scanning (`trivy config`), workflow linting (`actionlint`), security audits (`zizmor`), YAML/TOML linting, shell checking (`shellcheck`), and license checks.
- **GitHub Actions CI (`.github/workflows/`)**:
  - Reusable workflows powered by [`joeckr/ci-templates`](https://github.com/joeckr/ci-templates) (`v1.26.0`):
    - `lint.yml`: Lints GitHub Actions workflows (`actionlint`), Ansible playbooks (`ansible-lint`), Conventional Commits (`commitlint`), OpenTofu (`tofu fmt`, `tofu validate`, `tflint`, `terraform-docs`), and shell scripts (`shellcheck`).
    - `security.yml`: Scans commits and PRs for secret leaks (`betterleaks`), IaC misconfigurations (`trivy-config` across `deploy/`), and workflow security audits (`zizmor`).
    - `release.yml`: Automated Semantic Versioning, git tagging, release notes, `deploy/helm/Chart.yaml` version syncing, and publishing the Helm chart to GHCR as an OCI artifact.
    - `test_release.yml`: PR dry-run preview for Semantic Versioning and Helm chart packaging.

---

## Documentation

Extended guides live under [`docs/`](docs/README.md):

- [Deployment Methods](docs/deployment.md) — Local Compose, Helm on Kubernetes, OpenTofu + Ansible (Helm → Quadlet `.kube`) on Proxmox LXC, and adding new deployment targets.
- [GitOps (Flux CD & External Secrets)](docs/gitops.md) — Reconciling Helm and Proxmox LXC (`tofu-controller` + `ansible-pull`) with Flux CD and ESO secret injection.
- [Secrets, Private Registries & Alerting](docs/secrets.md) — SOPS + `age` Git secrets, `dhi.io`/`ghcr.io` auth, private GitHub deploy keys, and Uptime Kuma push heartbeats.
- [Security & Hardened Architecture](docs/security.md) — Kubernetes PSS `restricted` compliance matrix, Proxmox LXC defaults, and hardened Podman setup.
- [Testing & Validation](docs/testing.md) — 3-tier container/Kubernetes validation workflow and OpenTofu validation.

---

## Directory Structure

```text
.
├── .github/
│   ├── renovate.json                # Renovate dependency update configuration
│   └── workflows/
│       ├── lint.yml                 # Lints workflows, commits, and shell scripts
│       ├── security.yml             # Scans for secrets and audits workflow security
│       ├── release.yml              # Semantic release and Helm chart publishing to GHCR
│       └── test_release.yml         # PR dry-run test for releases and chart packaging
├── deploy/
│   ├── ansible/                     # Pull-based playbook run via ansible-pull inside the LXC
│   ├── helm/
│   │   ├── Chart.yaml               # Helm chart definition
│   │   ├── values.yaml              # Default configuration values
│   │   ├── .helmignore              # Ignore rules for chart packaging
│   │   └── templates/               # Kubernetes manifests (Deployment, Service, Ingress, Secret)
│   ├── quadlets/                    # Native Podman Quadlet manifests (.container, .volume)
│   └── tofu/
│       └── proxmox/
│           ├── fcos/                # Fedora CoreOS VM (Ignition + ansible-pull + Quadlets)
│           ├── lxc/                 # Proxmox LXC (bootstraps ansible-pull + Quadlets)
│           └── oci/                 # Experimental Proxmox VE 9.1+ native OCI-to-LXC
├── docs/
│   ├── README.md                    # Documentation index
│   ├── deployment.md                # Multi-target deployment guides
│   ├── gitops.md                    # Flux CD, tofu-controller, and External Secrets guide
│   ├── security.md                  # Hardened container, Podman, and LXC security
│   └── testing.md                   # Validation and testing tiers
├── scripts/
│   └── template.sh                  # Helper script placeholder
├── compose.yml                      # Local lab service definition
├── hk.pkl                           # hk git hooks and checks configuration
├── mise.toml                        # Mise tools and tasks
└── README.md
```

---

## Quick Start & Tasks

### Setup

```bash
# Install tools and git hooks
mise run install
```

### Available Tasks

Run tasks with `mise run <task>`:

| Task | Description | Command |
|---|---|---|
| `install` | Install tools, set up git hooks, and apply GitHub repo settings | `hk install --mise` (depends on `repo-settings`) |
| `repo-settings` | Enable delete-branch-on-merge, security alerts, and branch ruleset via `gh` | `gh repo edit ...` |
| `hk` (or `check`) | Run all linters and hook checks | `hk check --all` |
| `compose` | Start local container stack with Podman Compose | `podman compose up -d` |
| `down` | Stop local Podman Compose stack | `podman compose down` |
| `logs` | View Podman Compose logs | `podman compose logs -f` |
| `play` | Test Helm chart manifests locally with Podman Play Kube | `podman play kube rendered.yaml --publish-all` |
| `play-d` | Stop and remove Podman Play Kube pods | `podman play kube rendered.yaml --down` |
| `helm-d` | Build Helm chart dependencies | `helm dependency build deploy/helm/` |
| `helm-l` | Lint Helm chart | `helm lint deploy/helm/` |
| `helm-t` | Render Helm chart templates to `rendered.yaml` | `helm template test deploy/helm/ > rendered.yaml` |
| `helm-i` | Install Helm chart to current Kubernetes cluster | `helm install test deploy/helm/` |
| `helm-u` | Uninstall Helm chart release from cluster | `helm uninstall test` |
| `tofu-init [target]` | Initialize OpenTofu for a target (default: `proxmox/lxc`) | `tofu -chdir=deploy/tofu/<target> init` |
| `tofu-fmt` | Format all OpenTofu files under `deploy/tofu/` | `tofu fmt -recursive deploy/tofu` |
| `tofu-validate [target]` | Validate OpenTofu config (target or all targets) | `tofu -chdir=deploy/tofu/<target> validate` |
| `tofu-plan [target]` | Plan OpenTofu changes (default: `proxmox/lxc`) | `tofu -chdir=deploy/tofu/<target> plan` |
| `tofu-apply [target]` | Apply OpenTofu config (default: `proxmox/lxc`) | `tofu -chdir=deploy/tofu/<target> apply` |
| `tofu-destroy [target]` | Destroy OpenTofu resources (default: `proxmox/lxc`) | `tofu -chdir=deploy/tofu/<target> destroy` |
| `tofu-test [target]` | One-command test deploy using `terraform.tfvars` & `~/.ssh/proxmox_lab` | `tofu init && tofu apply` (default: `proxmox/lxc`) |
| `tofu-test-d [target]` | Destroy test deployment for a target | `tofu destroy` (default: `proxmox/lxc`) |
| `tofu-docs [target]` | Regenerate OpenTofu README docs (target or all targets) | `terraform-docs markdown table ...` |
| `ansible-check` | Dry-run the `ansible-pull` playbook locally | `ansible-playbook --check --diff -i localhost, -c local deploy/ansible/playbook.yml` |
| `ansible-lint` | Lint the `ansible-pull` playbook | `ansible-lint deploy/ansible/playbook.yml` |
| `trivy-config` | Scan `deploy/` for IaC misconfigurations | `trivy config --severity CRITICAL,HIGH --exit-code 1 deploy` |
| `trivy-fs` | Scan repository filesystem for security vulnerabilities | `trivy fs .` |

---

## Conventional Commits & Releases

Commits must follow the [Conventional Commits](https://www.conventionalcommits.org/) specification:
- `feat: add new feature` -> Triggers a **minor** release (e.g., `v0.1.0` -> `v0.2.0`).
- `fix: resolve issue` -> Triggers a **patch** release (e.g., `v0.1.0` -> `v0.1.1`).
- `feat!: breaking change` -> Triggers a **major** release.
- `chore:`, `docs:`, `ci:`, `test:`, `refactor:` -> Maintenance changes (no release bump).

Upon merging to `main`, the `release.yml` workflow automatically computes the next version, updates `version` and `appVersion` in `deploy/helm/Chart.yaml`, creates a Git tag, publishes a GitHub Release, and packages and pushes the Helm chart to GHCR.

## Support

If you find this project useful, consider supporting my work on [Ko-fi](https://ko-fi.com/joeckr):

[![ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/joeckr)

## License

Please refer to the `LICENSE` file for details.
