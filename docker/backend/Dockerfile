FROM php:8.6.0-fpm-trixie

RUN apt-get update \
    && apt-get install -y --no-install-recommends git libpq-dev unzip \
    && docker-php-ext-install -j"$(nproc)" pdo_pgsql \
    && rm -rf /var/lib/apt/lists/*

COPY --from=composer:2.11.4 /usr/bin/composer /usr/local/bin/composer

WORKDIR /app

COPY pool.conf /usr/local/etc/php-fpm.d/zz-fluidweb.conf
