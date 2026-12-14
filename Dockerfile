FROM debian:trixie-slim

ENV DEBIAN_FRONTEND=noninteractive
ENV TZ=America/Sao_Paulo
ENV COMPOSER_ALLOW_SUPERUSER=1

RUN ln -snf /usr/share/zoneinfo/$TZ /etc/localtime && echo $TZ > /etc/timezone

RUN apt-get update && apt-get upgrade -y \
    && mkdir -p /etc/apt/trusted.gpg.d \
    && apt-get install -y cron gnupg gosu curl ca-certificates zip unzip git supervisor libcap2-bin libpng-dev librsvg2-bin dnsutils iputils-ping \
    && curl -fsSL https://packages.sury.org/php/apt.gpg | gpg --dearmor -o /etc/apt/trusted.gpg.d/sury-php.gpg \
    && echo "deb [signed-by=/etc/apt/trusted.gpg.d/sury-php.gpg] https://packages.sury.org/php/ trixie main" > /etc/apt/sources.list.d/sury-php.list \
    && apt-get update \
    && apt-get install -y php8.5-cli \
       php8.5-pgsql php8.5-gd php8.5-fpm \
       php8.5-curl \
       php8.5-imap php8.5-mbstring \
       php8.5-xml php8.5-zip php8.5-bcmath php8.5-soap \
       php8.5-intl php8.5-readline \
       php8.5-ldap \
       php8.5-msgpack php8.5-igbinary php8.5-redis php8.5-swoole \
       php8.5-memcached php8.5-pcov php8.5-imagick \
    && curl -fsSL https://getcomposer.org/installer -o /tmp/composer-setup.php \
    && curl -fsSL https://composer.github.io/installer.sig -o /tmp/composer-setup.sha384 \
    && php -r 'if (!hash_equals(trim(file_get_contents("/tmp/composer-setup.sha384")), hash_file("sha384", "/tmp/composer-setup.php"))) { fwrite(STDERR, "Composer installer checksum mismatch\n"); exit(1); }' \
    && php /tmp/composer-setup.php --2 --install-dir=/usr/bin --filename=composer \
    && apt-get -y autoremove \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*

# Consumers may override PHP limits and pool settings in their own images.
RUN mkdir -p /run/php \
    && sed -i 's|^listen = .*|listen = 9000|' /etc/php/8.5/fpm/pool.d/www.conf \
    && sed -i 's|^;*listen.allowed_clients = .*|;listen.allowed_clients = 127.0.0.1|' /etc/php/8.5/fpm/pool.d/www.conf

WORKDIR /var/www/html

EXPOSE 9000

CMD ["/usr/sbin/php-fpm8.5", "--nodaemonize"]
