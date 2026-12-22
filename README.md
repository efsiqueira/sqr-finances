# Sqr Finances

Aplicação web para controle financeiro pessoal e gestão de fluxo de caixa (MVP).

## Stack Tecnológica
- **Ruby:** 3.3.14 (ou 3.3+)
- **Rails:** 8.0
- **Frontend / Reatividade:** Hotwire (Turbo & Stimulus) + Tailwind CSS
- **Banco de Dados:** PostgreSQL 16 (Authoritative ACID Datastore)
- **Mensageria / Cache:** Redis 7
- **Testes & Linter:** RSpec, FactoryBot, Shoulda Matchers e RuboCop

## Inicialização do Ambiente Local

### Via Docker (Recomendado - sobe tudo automaticamente)

1. Subir todos os serviços (PostgreSQL, Redis e Aplicação Web):
```bash
docker compose up -d
```
2. Acessar a aplicação no navegador em [http://localhost:3000](http://localhost:3000).

Para acompanhar os logs:
```bash
docker compose logs -f web
```

Para parar os serviços:
```bash
docker compose down
```

---

### Execução Local (sem Docker para a aplicação)

1. Subir apenas os bancos via Docker:
```bash
docker compose up -d postgres redis
```

2. Configurar o banco de dados:
```bash
bin/rails db:prepare
```

3. Iniciar o servidor de desenvolvimento:
```bash
bin/dev
```
