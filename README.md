PHP-FPM compartilhado — IFRS Sertão

Base independente para aplicações compatíveis com PHP **8.5**. Repositório
sugerido: `ifrs-sertao/php-fpm`; imagem: `ghcr.io/ifrs-sertao/php-fpm`.
Laravel 13 é consumidor da base, não uma dependência instalada nela.

## Conteúdo e contrato

- Debian trixie, PHP 8.5 CLI/FPM, Composer 2 e extensões usadas atualmente pelo SOMA.
- PostgreSQL, Redis, GD, Imagick, Intl, LDAP, SOAP, Swoole e demais extensões do Dockerfile.
- PCOV presente tanto na base usada no desenvolvimento quanto na produção.
- Sem `php8.5-dev` e sem Xdebug. Extensões são pacotes binários; não há compilação PECL.
- Processo padrão: PHP-FPM em TCP 9000, diretório `/var/www/html`.
- Somente `linux/amd64` nesta primeira versão. ARM exige ampliação e validação do workflow.

Os projetos continuam responsáveis pelo código Laravel, `vendor`, assets,
configurações PHP/FPM, entrypoint, permissões de arquivos e limites de memória.
A base não contém `.env`, credenciais, Node/npm, código de aplicação ou dados.
Horizon e scheduler usam CLI na imagem final da aplicação, com processos separados.

Os utilitários da base SOMA atual foram preservados para reduzir mudanças na
adoção. Remoção de cron, Supervisor ou outras ferramentas deve ser uma revisão
posterior, após inventário dos demais consumidores.

## Criar e publicar o repositório

1. Crie repositório `ifrs-sertao/php-fpm`, preferencialmente privado, com branch
   padrão `main`. Envie **o conteúdo desta pasta**, mantendo `.github/` na raiz
   do novo repositório. A criação remota e o push ainda não foram executados.
2. Habilite Actions e a publicação de pacotes conforme políticas da organização.
   O workflow declara `contents: read` e `packages: write`, autenticando com
   `GITHUB_TOKEN` automático. Não requer `FILE_ENV`, SSH ou PAT adicional.
3. Um push em `main` alterando Dockerfile/scripts/workflow constrói e verifica a
   base sem publicar. Não há CI para commits em outras branches nem PRs.
4. Em Actions → **Build and publish shared PHP-FPM** → **Run workflow**, selecione
   `main`, informe `version=8.5-trixie-r1` e execute.
5. O workflow verifica versão disponível, constrói uma vez, testa PHP/extensões,
   Composer e FPM, verifica novamente a versão e publica **a mesma imagem testada**.
   O resumo do job mostra referência por digest para os consumidores.

A tag de versão é imutável por política do workflow: ele recusa sobrescrever uma
já existente e serializa as publicações deste repositório. Não há alias `latest`.
Para atualizar PHP/pacotes de segurança ou qualquer componente da base, publique
`8.5-trixie-r2`, depois `r3`, etc. Mesmo com Dockerfile inalterado, uma nova revisão
faz build sem cache e consulta pacotes atuais. Não há atualização periódica automática.
Administradores ainda podem alterar tags fora do pipeline; consumidores usam digest.

O build confere checksum do instalador Composer. Revisão da imagem registra o SHA
Git em label OCI; o digest identifica o resultado efetivamente publicado.

## Liberar acesso dos consumidores

Após primeira publicação, abra organização → Packages → **php-fpm** → Package
settings → **Manage Actions access**. Adicione `soma`, `restaurante`, `intranet`
e demais repositórios consumidores com permissão **Read**. O repositório publicador
precisa manter permissão de escrita/admin conforme ligação do pacote.

Cada workflow consumidor deve declarar `packages: read` ou `packages: write`
e autenticar no GHCR com seu `GITHUB_TOKEN`. No SOMA isso já ocorre no build.
Se a política da organização bloquear o pacote, resolva o acesso do repositório;
não é necessário duplicar credenciais SSH nem compartilhar tokens pessoais.
Os hosts de deploy continuam baixando as imagens finais de cada aplicação,
que contêm as camadas da base; não constroem nem precisam baixar a base separadamente.

## Configurar PHP_BASE_IMAGE nos projetos

Copie o digest do resumo da publicação, no formato:

```text
ghcr.io/ifrs-sertao/php-fpm@sha256:<64 caracteres hexadecimais reais>
```

Em **cada repositório consumidor**:

1. Settings → Secrets and variables → Actions → **Variables**.
2. **New repository variable**.
3. Name: `PHP_BASE_IMAGE`.
4. Value: referência completa por digest, copiada do resumo. Não usar placeholders.

É uma **Variable de repositório**, não Secret nem Variable de Environment. O valor
é identificador da imagem e não contém credenciais. O build SOMA não referencia
Environment; por isso uma variável só em staging/production não atende esse job.

No SOMA o suporte já está preparado: com variável definida, valida digest/acesso e
pula build de `soma-fpm`. Sem variável, mantém fallback local por hash do Dockerfile.
Homologue na `develop`; produção promove as imagens finais homologadas, sem rebuild.

Para outro projeto, o Dockerfile precisa aceitar o argumento antes do primeiro FROM:

```dockerfile
ARG PHP_BASE_IMAGE
FROM ${PHP_BASE_IMAGE} AS runtime
WORKDIR /var/www/html
# Instalação Composer, cópia do código e configurações pertencem ao projeto.
```

E o workflow precisa encaminhar a variável ao build:

```yaml
permissions:
  contents: read
  packages: read
# ... checkout, buildx e docker/login-action com GITHUB_TOKEN ...
# No docker/build-push-action:
with:
  build-args: |
    PHP_BASE_IMAGE=${{ vars.PHP_BASE_IMAGE }}
```

Se esse workflow também publica a imagem final, use `packages: write`.
Apenas criar a variável não modifica Dockerfiles/workflows de outros projetos.
Confira PHP, extensões, arquitetura e caminhos `/etc/php/8.5` antes de adotar.

## Uso local no SOMA

Após autenticar no GHCR quando o pacote for privado, substitua o marcador pelo
mesmo digest homologado:

```bash
docker pull ghcr.io/ifrs-sertao/php-fpm@sha256:<DIGEST_REAL>
docker tag ghcr.io/ifrs-sertao/php-fpm@sha256:<DIGEST_REAL> soma-fpm:local
bash docker/scripts/start-dev.sh --build
```

Execute os comandos no checkout SOMA. `Dockerfile.local` continua acrescentando
somente Xdebug à base local. Não reconstrua `docker/fpm` depois de atribuir esse
alias, pois isso o substituiria. Não remova o Dockerfile legado antes de todos os
fluxos locais/CI estarem migrados.

## Atualizações e retenção

Novos builds de aplicação adotam o digest configurado; imagens existentes não mudam
quando a variável ou a base muda. Alterar Variable não dispara build automaticamente.
Execute pipeline de staging pela `develop` e homologue antes de promover.
Rollback da base exige restaurar digest anterior, reconstruir e homologar novamente.

Não aplique à base a retenção de cinco versões de aplicação. O pacote compartilhado
precisa preservar versões referenciadas por **todos** os consumidores.

Referências: [publicação com Actions](https://docs.github.com/en/actions/tutorials/publish-packages/publish-docker-images)
e [autenticação/acesso GHCR](https://docs.github.com/en/packages/working-with-a-github-packages-registry/working-with-the-container-registry).

## Validação local — 14/12/2026

Build local `php-fpm:shared-check` concluído. Smoke test confirmou PHP 8.5.13,
Composer 2.11.4, extensões incluindo PCOV, ausência de Xdebug, configuração FPM
válida e processo padrão atendendo TCP 9000. Ausência de `php8.5-dev` foi conferida
separadamente. YAML/shell do workflow foram validados; verificações isoladas do
guard de versão cobriram tag existente, nova versão, primeiro pacote, permissão
negada, falha de API e formato inválido. Nenhuma publicação remota foi executada.