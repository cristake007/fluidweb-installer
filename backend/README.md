# FluidWeb backend

> **Transition — 2026-12-16.** The accepted backend is Java / Open Liberty / Apache Felix / jOOQ. See [technology baseline](../docs/technology-baseline.md), [runtime and distribution](../docs/runtime-distribution.md), and [PoC evidence](../docs/java-feasibility.md). The Java workspace is not initialized yet. The PHP files and installer behavior described below are retained temporarily as implementation history; they are not the target architecture. The next installer task replaces them; do not start a new Symfony workspace.

## Previous PHP provisioning (superseded target, current code)

The Development installer builds the PHP-FPM image, initializes the Symfony Skeleton workspace through its native Flex recipes, installs Composer dependencies, starts the backend and checks PHP-FPM, Symfony and the DBAL connection to PostgreSQL.

Run only `bash install.sh` from the repository root. Select Development / Install or use Clean reinstall on an existing verified Development instance. No separate Docker or Composer commands are required. On the first Development installation only, if the repository has no composer.lock, the installer resolves dependencies and generates the native skeleton and lockfiles in backend/. Review and version the generated non-secret files; subsequent runs use composer install with the lockfile. Runtime vendor and var are mounted from the instance directory, outside Git. Production never runs Composer or builds sources.

The backend listens on a dedicated local Unix socket. Nginx access and HTTP end-to-end verification belong to the subsequent Nginx stage. The database is not initialized with application tables or users. Actual image availability, Composer resolution and PHP-FPM startup must be verified on a real Docker host.

Clean reinstall is the application-level Development action, implemented incrementally. Its earlier DB-only behavior was a test increment; it now attempts to recreate the database and backend, preserving the repository and instance configuration. Frontend and remaining application resources will be included as those stages are implemented.
