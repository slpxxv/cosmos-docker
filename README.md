# cosmos-docker

Base images of Cosmos applications. They hold no application code and no `cosmos-framework`.

| Image | Contents | Download / unpacked (arm64) |
|---|---|---|
| `ghcr.io/slpxxv/cosmos-php:8.4` | FrankenPHP, PHP 8.4, composer, git, unzip, wget, curl | 135 MB / 437 MB |
| `ghcr.io/slpxxv/cosmos-php-node:8.4` | the same plus Node 24 and npm | 182 MB / 574 MB |

PHP extensions: `bcmath exif gd intl opcache pcntl pdo_pgsql pdo_sqlite zip`.

## Use

Pin the dated tag (`8.4-YYYYMMDD.N`) on servers; `8.4` moves with every build.

```dockerfile
FROM ghcr.io/slpxxv/cosmos-php:8.4-YYYYMMDD.N
# only what this application needs
RUN install-php-extensions imagick
COPY php.ini /usr/local/etc/php/conf.d/zz-app.ini
```

Woodpecker:

```yaml
steps:
  - name: check
    image: ghcr.io/slpxxv/cosmos-php-node:8.4
    commands:
      - composer install --no-interaction --no-progress --no-scripts
      - cp .env.example .env && php artisan key:generate
      - composer check
```

## Defaults

- Port 8080, `WORKDIR /app`, no capability on the FrankenPHP binary, so it runs with `cap_drop: ALL`.
- The image runs as root unless the stack sets `user:`.
- No healthcheck: define it per service.
- OPcache does not check files for changes. For a mounted working copy set `PHP_OPCACHE_VALIDATE_TIMESTAMPS=1`.
- JIT is on (`tracing`, 64 MB). Switch it off with `PHP_OPCACHE_JIT=disable`.
- `memory_limit` and upload limits are PHP production defaults: set them per application.

## Build locally

```sh
docker build --target php -t cosmos-php:local . && ./test.sh cosmos-php:local php
docker build --target node -t cosmos-php-node:local . && ./test.sh cosmos-php-node:local node
```

## Publishing

GitHub Actions builds on every push to `main`, weekly, and on demand. After the first publish, set both packages to
public in the GitHub package settings.
