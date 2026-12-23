# embodied-lab

Web-based robot manipulation planning and digital twin visualization.

## Overview

**embodied-lab** is an embodied intelligence lab demo that lets you visualize a robot digital twin and plan manipulation tasks directly in the browser. The application ships as a pre-built static site, so it requires no backend services and can be served by any static file server. This repository includes everything needed to deploy it with nginx in a couple of commands.

## Features

- **Digital twin visualization** — interactive browser-based view of the robot and its workspace
- **Manipulation planning** — plan and preview robot manipulation motions in the same environment
- **Static-first architecture** — the entire demo runs client-side from files under `site/`; no server-side runtime required
- **Deployment tooling** — prerequisite check script, one-step deploy script, and a ready-to-use nginx site configuration

## Quick Start

**Prerequisites:** a Linux host with nginx installed, Bash, and sudo privileges.

```bash
# 1. Clone the repository
git clone https://github.com/novquell/embodied-lab.git
cd embodied-lab

# 2. Verify prerequisites (nginx, permissions, etc.)
./check.sh

# 3. Deploy the static site and install the nginx configuration
sudo ./deploy.sh
```

Once deployment completes, open the server hostname or IP in your browser (for example, `http://localhost/`). Adjust `server_name` and the web root in `nginx-site.conf` if you are deploying to a custom domain or path.

<details>
<summary>Manual deployment (alternative to <code>deploy.sh</code>)</summary>

```bash
sudo cp -r site/* /var/www/embodied-lab/
sudo cp nginx-site.conf /etc/nginx/sites-available/embodied-lab
sudo ln -s /etc/nginx/sites-available/embodied-lab /etc/nginx/sites-enabled/
sudo nginx -t
sudo systemctl reload nginx
```

</details>

## Project Structure

```
embodied-lab/
├── check.sh          # Pre-deployment environment checks
├── deploy.sh         # Deploys the static site and nginx configuration
├── nginx-site.conf   # nginx server block for serving the site
└── site/             # Pre-built static site (served as-is)
    ├── index.html
    └── assets/
```

## Roadmap

- Additional manipulation planning algorithms and planner parameter controls
- Robot model (URDF) import and scene editing
- Trajectory export for use with external simulators and frameworks
- Optional backend for persistent sessions and longer-running planning jobs
- Automated tests and CI for the deployment scripts

## License

Released under the [MIT License](https://opensource.org/licenses/MIT).
