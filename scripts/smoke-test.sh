#!/usr/bin/env bash
set -euo pipefail
image="${1:?Usage: smoke-test.sh IMAGE}"

docker run --rm --entrypoint php "$image" -r '
if (PHP_MAJOR_VERSION !== 8 || PHP_MINOR_VERSION !== 5) {
    fwrite(STDERR, "PHP 8.5 required\n"); exit(1);
}
$required = ["bcmath", "curl", "dom", "fileinfo", "gd", "igbinary", "imagick", "imap", "intl", "ldap", "mbstring", "memcached", "msgpack", "openssl", "pcov", "pdo_pgsql", "pgsql", "redis", "soap", "swoole", "xml", "zip"];
$missing = array_filter($required, fn ($extension) => !extension_loaded($extension));
if ($missing !== []) {
    fwrite(STDERR, "Missing extensions: ".implode(", ", $missing)."\n"); exit(1);
}
if (extension_loaded("xdebug")) {
    fwrite(STDERR, "Xdebug belongs in local development images\n"); exit(1);
}
echo "PHP 8.5 and required extensions OK\n";
'
docker run --rm --entrypoint sh "$image" -c '
if dpkg-query -W php8.5-dev >/dev/null 2>&1; then
    echo "php8.5-dev must not be installed" >&2; exit 1
fi
'
docker run --rm --entrypoint composer "$image" --version --no-ansi
docker run --rm --entrypoint /usr/sbin/php-fpm8.5 "$image" --test

# Check the actual default process listens on the declared FPM port.
container_id=$(docker run -d "$image")
trap 'docker rm -f "$container_id" >/dev/null' EXIT
for attempt in {1..15}; do
    if docker exec "$container_id" php -r '$socket = @fsockopen("127.0.0.1", 9000, $code, $message, 1); if (!$socket) exit(1); fclose($socket);'; then
        echo 'Default PHP-FPM process listens on port 9000'
        exit 0
    fi
    sleep 1
done
echo 'PHP-FPM failed to listen on port 9000' >&2
exit 1
