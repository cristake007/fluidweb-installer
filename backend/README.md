# FluidWeb backend

Minimal Java/Open Liberty Development foundation. The installer provisions a Maven/JDK container, a native Maven WAR workspace and HTTP readiness against PostgreSQL. The application does not create database tables or users. No host Java, Maven or Node is required.

Run `bash install.sh` as root or as the source owner. Standard users can authorize Docker sudo when required. For host UID 0 the application runtime uses UID/GID 10001; other operators use their own numeric UID/GID. Container-only bootstrap prepares dedicated build/cache mounts and a private copy of the database secret, then drops privileges before Maven/Java. Source bind mount is read-only, with separate writable target mount. No recursive source ownership or permission changes.

The backend chooses a free loopback port starting at 9080, excluding the configured frontend port; its selection is recorded in backend.env. Actual HTTP endpoints: /api/health/live and /api/health/ready. Readiness authenticates the real fluidweb database role over the Compose network. Nginx routing and frontend are separate stages.

Development runs Liberty dev mode in Docker. The initial POM uses tested Java/Liberty/JDBC versions; Felix, jOOQ, metadata and manager implementation are intentionally not initialized in this foundation increment. Production release and full hot reload behavior still need verification.

Clean reinstall can reset a verified existing Development instance, preserving its configuration, source and secret files, but deletes its database data. The old PHP template is retained solely for recognizing previous instances, not as the active backend. Actual Docker installation and reload must be verified for root and a standard user.
