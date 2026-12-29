# syntax=docker/dockerfile:1
# Base images of Cosmos applications. No application code and no framework: composer.lock of each project decides that.
#   --target php   cosmos-php        runtime: FrankenPHP (PHP 8.4), extensions, composer, git, unzip
#   --target node  cosmos-php-node   the same plus Node, for CI and asset builds
# Debian, not Alpine: PHP on musl is slower, see https://frankenphp.dev/docs/performance/

ARG FRANKENPHP_IMAGE=dunglas/frankenphp:1-php8.4-trixie
ARG NODE_IMAGE=node:24-trixie-slim

FROM composer:2 AS composer
FROM ${NODE_IMAGE} AS node-dist

FROM ${FRANKENPHP_IMAGE} AS rootfs
RUN <<SH
set -eu
apt-get update
apt-get upgrade -y
# wget and curl: healthchecks of the stacks
apt-get install -y --no-install-recommends ca-certificates git unzip wget curl
install-php-extensions bcmath exif gd intl opcache pcntl pdo_pgsql zip
# runs with cap_drop ALL and no-new-privileges; the apps listen on 8080
setcap -r /usr/local/bin/frankenphp
cp "$PHP_INI_DIR/php.ini-production" "$PHP_INI_DIR/php.ini"
# compilers are not needed at runtime (install-php-extensions brings them back when a project adds an extension)
# (the metapackages alone leave the versioned compilers behind; gcc-*-base stays, the system needs it)
toolchain=$(dpkg-query -W -f '${Package}\n' | grep -E '^(gcc|g\+\+|cpp|binutils|libgcc-.*-dev|libstdc\+\+-.*-dev|libc6-dev|libc-dev|linux-libc-dev)' | grep -vE -- '-base$')
apt-get purge -y --auto-remove $PHPIZE_DEPS $toolchain
rm -f /usr/local/bin/phpdbg /usr/local/bin/php-cgi
rm -rf /var/lib/apt/lists/* /var/cache/apt/* /var/log/apt /var/log/dpkg.log /tmp/* \
    /usr/src/* /usr/share/doc/* /usr/share/man/* /usr/local/php/man
SH
COPY --from=composer /usr/bin/composer /usr/local/bin/composer
COPY php.ini /usr/local/etc/php/conf.d/zz-cosmos.ini

# one layer: files removed above do not stay in the layers of the upstream image
FROM scratch AS php
COPY --from=rootfs / /
ENV PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
    PHP_INI_DIR=/usr/local/etc/php \
    PHPIZE_DEPS="autoconf dpkg-dev file g++ gcc libc-dev make pkgconf re2c" \
    XDG_CONFIG_HOME=/tmp \
    XDG_DATA_HOME=/tmp \
    GODEBUG=cgocheck=0 \
    PHP_OPCACHE_VALIDATE_TIMESTAMPS=0 \
    PHP_OPCACHE_JIT=tracing
WORKDIR /app
EXPOSE 8080
ENTRYPOINT ["docker-php-entrypoint"]
CMD ["frankenphp", "run", "--config", "/etc/frankenphp/Caddyfile", "--adapter", "caddyfile"]

FROM php AS node
COPY --from=node-dist /usr/local/bin/node /usr/local/bin/node
COPY --from=node-dist /usr/local/lib/node_modules /usr/local/lib/node_modules
RUN ln -s ../lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm \
    && ln -s ../lib/node_modules/npm/bin/npx-cli.js /usr/local/bin/npx
