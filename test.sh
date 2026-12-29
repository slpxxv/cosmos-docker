#!/bin/sh
# Smoke test of a built image: ./test.sh <image> <php|node>
set -eu
image=$1
target=$2

docker run --rm --cap-drop ALL --security-opt no-new-privileges "$image" sh -eu -c '
    for extension in bcmath exif gd intl pcntl pdo_pgsql pdo_sqlite zip "Zend OPcache"; do
        php -m | grep -qx "$extension" || { echo "missing extension: $extension"; exit 1; }
    done
    test -z "$(php -r ";" 2>&1)"
    composer --version >/dev/null
    git --version >/dev/null
    unzip -v >/dev/null
    wget --version >/dev/null
    curl --version >/dev/null
    frankenphp version >/dev/null
'

if [ "$target" = node ]; then
    docker run --rm "$image" sh -eu -c 'node -v && npm -v && npx -v' >/dev/null
fi

# the server answers as an unprivileged user
id=$(docker run -d --user 1000:1000 --cap-drop ALL --security-opt no-new-privileges "$image" \
    sh -c 'mkdir /tmp/public && echo "<?php echo 42;" > /tmp/public/index.php && exec frankenphp php-server --root /tmp/public --listen :8080')
trap 'docker rm -f "$id" >/dev/null' EXIT
for _ in $(seq 30); do
    docker exec "$id" curl -fs http://127.0.0.1:8080/ 2>/dev/null | grep -qx 42 && { echo "OK $image"; exit 0; }
    sleep 1
done
docker logs "$id"
exit 1
