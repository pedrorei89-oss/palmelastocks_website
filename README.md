# Automação de Infraestrutura LAMP - Palmela Stocks

Este repositório contém os ficheiros e o script de automação para o *deploy* completo e não assistido de um website de e-commerce (Palmela Stocks). 

O projeto foi desenvolvido em ambiente **CentOS / RHEL**, demonstrando a configuração de uma infraestrutura LAMP completa a partir do zero, incluindo configurações avançadas de rede, segurança e bases de dados.

## Tecnologias e Serviços

* **Sistema Operativo:** CentOS / Red Hat Enterprise Linux (RHEL)
* **Web Server:** Apache (httpd)
* **Base de Dados:** MariaDB
* **Linguagem:** PHP (com extensões PDO, MySQLnd, GD, etc.)
* **Segurança:** SELinux, Firewalld, Fail2ban
* **Certificados e DNS:** Let's Encrypt (Certbot) e DuckDNS (Dynamic DNS)

## Principais Funcionalidades do Script (`install_palmela_v15.sh`)

O script de instalação em Bash foi concebido para ser robusto e lidar com vários cenários automaticamente:

1. **Gestão de Rede:** Permite a configuração interativa de um IP estático utilizando o `nmcli`.
2. **Integração de DNS Dinâmico:** Configura automaticamente um *cron job* para atualizar o IP público no serviço DuckDNS.
3. **Resiliência da Base de Dados:** Inclui uma rotina de auto-reparação que contorna os privilégios do MariaDB (`skip-grant-tables`) para redefinir a password de *root* caso a autenticação inicial falhe, garantindo que o script não para.
4. **Deploy Inteligente do Website:** Extrai o backup (`site_backup.tar.gz`) e verifica autonomamente a estrutura de pastas. Se o ficheiro compactado criar subdiretórios indesejados, o script move os ficheiros para a raiz do Apache automaticamente.
5. **Segurança e SELinux:** Configura a firewall nativa do CentOS (`firewalld`) para abrir as portas HTTP/HTTPS e aplica as políticas corretas do SELinux (`chcon -R -t httpd_sys_content_t`) no diretório web.
6. **Deploy de SSL:** Instala e aprovisiona automaticamente um certificado SSL via Certbot para o domínio configurado.

## Estrutura do Repositório

* `install_palmela_v15.sh`: O script Bash principal responsável por toda a automação.
* `loja_pc.sql`: Dump da base de dados relacional com a estrutura do e-commerce (Clientes, Produtos, Categorias, Encomendas).
* `site_backup.tar.gz`: Código-fonte do website e assets, empacotados e prontos para extração.

## Como Executar

Este script deve ser executado num ambiente limpo (CentOS 10 Stream) com privilégios de `root`.
