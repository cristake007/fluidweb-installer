# FluidWeb backend — initial dependency manifest

This is the preparation increment, not a running Symfony installation. The manifest follows the minimal Symfony Skeleton dependency set with Symfony 8.2.1, DBAL 4.6.0 and native Symfony Flex recipes. The Dockerfile provides PHP 8.6.0 FPM, PDO PostgreSQL and Composer 2.11.4. No ORM, Twig, Forms or API Platform.

## One-time workspace initialization (development repository only)

From the repository root, using the local Docker daemon:

```bash
docker build -t fluidweb-backend-dev:8.6.0 -f docker/backend/Dockerfile .
docker run --rm --user "$(id -u):$(id -g)" \
  --env COMPOSER_HOME=/tmp/composer \
  --env HOME=/tmp \
  --mount "type=bind,source=$PWD/backend,target=/app" \
  fluidweb-backend-dev:8.6.0 composer update --no-interaction --prefer-dist
```

This generates the native Flex files, composer.lock and symfony.lock. Review generated configuration for secrets before versioning. Do not commit vendor, cache, real secrets or .env.local. Initial namespace App follows the native skeleton recipes; it can be aligned with the documented proposed namespace after recipe generation. Subsequent installs use composer install with the committed lockfile, never composer update. Production will use a prebuilt release.

Verify PHP, installed dependencies, console and lockfile before wiring the backend into the Bash installer. No migrations, application administrator or business managers are implemented here. The DB-only Compose configuration and Clean reinstall remain unchanged. The Docker build and Composer resolution have not yet been executed in the assistant environment.
