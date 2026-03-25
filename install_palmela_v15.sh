#!/bin/bash


# ==============================================================================

# SCRIPT V15 - INSTALAÇÃO FINAL (COM CORREÇÃO AUTOMÁTICA DE PASTAS)

# - Inclui a lógica manual que usámos para corrigir o "Not Found".

# - Deteta se o backup criou uma sub-pasta e move tudo para o sítio certo.

# - Instalação completa (BD + Site + SSL + phpMyAdmin).

# ==============================================================================


# --- CONFIGURAÇÕES ---

DB_ROOT_PASS="Atec1234"

DB_NAME="loja_pc"

DB_USER="loja_utilizador"

DB_PASS="Atec123"

DUCK_DOMAIN="palmelastock"

DUCK_TOKEN="fc3249f7-16bc-43ec-ba15-2e29263091a7"

EMAIL_ADMIN="admin@palmelastock.duckdns.org"

FILE_BACKUP="site_backup.tar.gz"

DB_BACKUP="loja_pc.sql"


# Cores

GREEN='\033[0;32m'

RED='\033[0;31m'

NC='\033[0m'


echo -e "${GREEN}--- INSTALAÇÃO V15 (FINAL) ---${NC}"


# 0. VERIFICAÇÃO DE SEGURANÇA

if [ ! -f "$FILE_BACKUP" ]; then echo -e "${RED}ERRO: '$FILE_BACKUP' não encontrado!${NC}"; exit 1; fi

if [ ! -f "$DB_BACKUP" ]; then echo -e "${RED}ERRO: '$DB_BACKUP' não encontrado!${NC}"; exit 1; fi


# 1. REDE

read -p "Configurar IP Estático? [s/N]: " C_NET

if [[ "$C_NET" =~ ^[sS]$ ]]; then

    IP=$(hostname -I | awk '{print $1}')

    read -p "Interface (ex: ens18): " IFACE

    read -p "IP ($IP): " -e -i "$IP" STATIC_IP

    read -p "Gateway: " GW

    nmcli con mod "$IFACE" ipv4.method manual ipv4.addr "$STATIC_IP/24" ipv4.gateway "$GW" ipv4.dns "8.8.8.8"

    nmcli con up "$IFACE"

fi


# 2. PACOTES

echo "A instalar pacotes..."

dnf install -y epel-release

dnf install -y httpd mariadb-server mariadb php php-fpm php-mysqlnd php-pdo php-json php-gd php-mbstring unzip wget fail2ban policycoreutils-python-utils cronie certbot python3-certbot-apache tar phpmyadmin

systemctl enable --now httpd mariadb php-fpm fail2ban crond


# 3. DUCKDNS

mkdir -p /var/log/duckdns

echo "echo url=\"https://www.duckdns.org/update?domains=${DUCK_DOMAIN}&token=${DUCK_TOKEN}&ip=\" | curl -k -o /var/log/duckdns/duck.log -K - --silent" > /usr/local/bin/duckdns.sh

chmod +x /usr/local/bin/duckdns.sh

(crontab -l 2>/dev/null; echo "*/5 * * * * /usr/local/bin/duckdns.sh") | crontab -

/usr/local/bin/duckdns.sh


# 4. BASE DE DADOS

echo "A configurar Base de Dados..."


# Auto-Reparação da Password Root

if ! mysql -u root -p"$DB_ROOT_PASS" -e "SELECT 1;" &>/dev/null; then

    systemctl stop mariadb

    mysqld_safe --skip-grant-tables --skip-networking & PID=$!; sleep 5

    mysql -u root <<EOF

FLUSH PRIVILEGES; ALTER USER 'root'@'localhost' IDENTIFIED BY '${DB_ROOT_PASS}'; FLUSH PRIVILEGES;

EOF

    kill $PID; sleep 3; systemctl start mariadb

fi


# Recriar Utilizador e Importar SQL

mysql -u root -p"$DB_ROOT_PASS" <<EOF

DELETE FROM mysql.user WHERE User='';

DROP DATABASE IF EXISTS test;

CREATE DATABASE IF NOT EXISTS ${DB_NAME} CHARACTER SET utf8mb4;

CREATE USER IF NOT EXISTS '${DB_USER}'@'localhost' IDENTIFIED BY '${DB_PASS}';

GRANT ALL PRIVILEGES ON ${DB_NAME}.* TO '${DB_USER}'@'localhost';

FLUSH PRIVILEGES;

EOF


echo "A importar dados de $DB_BACKUP..."

mysql -u root -p"$DB_ROOT_PASS" "$DB_NAME" < "$DB_BACKUP"


# 5. RESTAURO DO SITE (COM A CORREÇÃO AUTOMÁTICA)

APP_DIR="/var/www/html/palmelastock"

rm -rf $APP_DIR; mkdir -p $APP_DIR


echo "A extrair backup..."

tar -xzvf "$FILE_BACKUP" -C "$APP_DIR" > /dev/null


# --- CORREÇÃO DE ESTRUTURA (A PARTE INTELIGENTE) ---

echo "A verificar estrutura de pastas..."

# Verifica se existe uma pasta 'palmela-stock' ou 'palmelastock' dentro da pasta principal e move o conteúdo para cima

if [ -d "$APP_DIR/palmela-stock" ]; then

    echo "Sub-pasta detetada. A mover ficheiros para a raiz..."

    mv "$APP_DIR/palmela-stock/"* "$APP_DIR/"

    mv "$APP_DIR/palmela-stock/".* "$APP_DIR/" 2>/dev/null

    rmdir "$APP_DIR/palmela-stock"

elif [ -d "$APP_DIR/palmelastock" ]; then

    echo "Sub-pasta detetada. A mover ficheiros para a raiz..."

    mv "$APP_DIR/palmelastock/"* "$APP_DIR/"

    mv "$APP_DIR/palmelastock/".* "$APP_DIR/" 2>/dev/null

    rmdir "$APP_DIR/palmelastock"

fi

# ---------------------------------------------------


# Atualizar db_connect.php com as credenciais locais

cat > $APP_DIR/db_connect.php <<EOF

<?php

\$host = "localhost";

\$dbname = "${DB_NAME}";

\$username = "${DB_USER}";

\$password = "${DB_PASS}";

try {

    \$pdo = new PDO("mysql:host=\$host;dbname=\$dbname;charset=utf8", \$username, \$password);

    \$pdo->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION);

} catch (PDOException \$e) { die("Erro de Ligação à BD: " . \$e->getMessage()); }

?>

EOF


# Criar redirect na raiz do projeto

cat > $APP_DIR/index.php <<EOF

<?php header("Location: home/index.php"); exit(); ?>

EOF


# 6. CONFIGURAÇÃO APACHE

rm -f /etc/httpd/conf.d/welcome.conf


# phpMyAdmin

cat > /etc/httpd/conf.d/phpMyAdmin.conf <<EOF

Alias /phpMyAdmin /usr/share/phpMyAdmin

Alias /phpmyadmin /usr/share/phpMyAdmin

<Directory /usr/share/phpMyAdmin/>

   AddDefaultCharset UTF-8

   Require all granted

</Directory>

<Directory /usr/share/phpMyAdmin/setup/>

   Require all granted

</Directory>

EOF


# VirtualHost

cat > /etc/httpd/conf.d/palmelastock.conf <<EOF

<VirtualHost *:80>

    DocumentRoot $APP_DIR

    DirectoryIndex index.php index.html

    <Directory $APP_DIR>

        AllowOverride All

        Require all granted

    </Directory>

</VirtualHost>

EOF


chown -R apache:apache /var/www/html

chmod -R 755 /var/www/html

if command -v chcon &> /dev/null; then chcon -R -t httpd_sys_content_t /var/www/html; fi


firewall-cmd --permanent --add-service={http,https}

firewall-cmd --reload

systemctl restart httpd


# 7. SSL (Opcional, se falhar continua em HTTP)

echo ""

read -p "Tentar ativar HTTPS? [y/N]: " SSL

if [[ "$SSL" =~ ^[yY]$ ]]; then

    certbot --apache -d "${DUCK_DOMAIN}.duckdns.org" --email "${EMAIL_ADMIN}" --agree-tos --non-interactive --redirect || echo "AVISO: Certbot falhou. Site em HTTP."

fi


IP=$(hostname -I | awk '{print $1}')

echo -e "${GREEN}CONCLUÍDO!${NC}"

echo "Site:       http://$IP/"

echo "phpMyAdmin: http://$IP/phpmyadmin (User: loja_utilizador | Pass: Atec123)"
