# embodied-lab

**Web-based robot manipulation planning and digital twin visualization.**

## Overview

embodied-lab is a demo for embodied intelligence work that runs in the browser. It pairs a digital twin of a robot workspace with an interactive manipulation planner, so you can explore a scene, plan how the robot should reach and grasp, and preview the planned motion against the twin.

The repository ships the pre-built static site (`site/`) together with the scripts and nginx configuration needed to serve it. There is no build step on the target host and no backend to operate: deployment is nginx in front of static files.

## Features

- **Digital twin view**—a browser-rendered representation of the robot and its workspace, used as the shared visual reference for planning.
- **Manipulation planner**—interactive planning of grasp targets, end-effector poses, and motion paths, previewed in the twin.
- **Pre-built static site**—`site/` contains `index.html` and its assets; nothing needs to be compiled or bundled at deploy time.
- **Operational scripts**—`check.sh` verifies prerequisites and configuration, `deploy.sh` publishes the site to nginx.
- **Configuration as code**—`nginx-site.conf` is version-controlled alongside the application, so the serving setup is reproducible and reviewable.
- **Minimal footprint**—static HTML and assets only; no database, no server-side runtime, no service dependencies.

## Architecture

```mermaid
flowchart LR
    Browser["Browser<br/>(client)"]

    subgraph Server["Static host"]
        Nginx["nginx<br/>server block: nginx-site.conf"]
        Site["Static site<br/>site/index.html + assets"]
        Nginx -->|serves| Site
    end

    Browser -->|HTTP request| Nginx
    Site --> Twin["Digital twin view"]
    Site --> Planner["Manipulation planner"]
    Planner -.->|plan preview| Twin
```

The browser requests the application from nginx, which serves the pre-built static bundle. Inside the page, the digital twin view and the manipulation planner run together: the planner produces a candidate plan and the twin renders it in context.

## Quick Start

**Requirements:** `git`, `bash`, and `nginx`.

```bash
git clone https://github.com/novquell/embodied-lab.git
cd embodied-lab

# 1. Verify prerequisites and configuration
./check.sh

# 2. Publish the site and nginx configuration
./deploy.sh
```

`deploy.sh` writes into the nginx configuration and web root, so it may require elevated privileges depending on your system. Re-open the site in a browser after it completes.

### Manual setup

If you prefer to wire things up yourself:

1. Copy `nginx-site.conf` into your nginx configuration (for example `/etc/nginx/conf.d/`) and adjust the web root and server name to match your environment.
2. Point the web root at `site/`, or copy the contents of `site/` into the root referenced by the config.
3. Validate and reload:

```bash
sudo nginx -t
sudo nginx -s reload
```

## Project Structure

```text
embodied-lab/
├── check.sh           # Preflight checks: prerequisites, nginx config, site files
├── deploy.sh          # Installs nginx-site.conf and publishes site/ to the web root
├── nginx-site.conf    # nginx server block used to serve the demo
├── site/              # Pre-built static site
│   ├── index.html     # Application entry point
│   └── assets/        # Scripts, styles, models, and other static assets
└── README.md
```

## Roadmap

- [ ] Broaden the scene and robot library available in the twin
- [ ] Add trajectory replay and step-through inspection of planned motions
- [ ] Support importing and exporting scenes and plans
- [ ] Provide a container image for one-command deployment
- [ ] Add usage documentation and annotated walkthrough examples
- [ ] Run `shellcheck` and `nginx -t` validation in CI on every pull request

Roadmap items are intentions, not commitments; ordering may change as the demo evolves.

## Contributing

Contributing

Contributions are welcome. Please open an issue to discuss larger changes before submitting a pull request, and keep deployment scripts shellcheck-clean.

## License

Released under the [MIT License](https://opensource.org/licenses/MIT).
