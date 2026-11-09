# Especificação Técnica: TS-T014 — Observabilidade, Telemetria e Product Analytics (PostHog & Lograge)

- **ID da Tarefa:** `TS-T014-observabilidade-telemetria-posthog-lograge`
- **Atividade Artia:** [#34017454 - Adicionar logs e telemetria para mapear a utilização](https://app.artia.com/a/6797073/f/6797078/activities/34017454)
- **Tipo:** Feature (Nova Funcionalidade / Infraestrutura de Observabilidade)
- **Status:** Concluído / Implementado
- **Data de Criação:** 2026-11-08
- **Autor/Demandante:** Engenharia Sqr Finance / Eduardo Siqueira

---

## 1. Contexto & Objetivo

### 1.1 O que será construído
Implementação da stack híbrida de **observabilidade técnica e telemetria de produto** no Sqr Finance, combinando:
1. **Logs Estruturados em JSON (Lograge):** Padronização dos logs de requisições HTTP da aplicação em formato JSON para `stdout`, enriquecidos com metadados de contexto (`request_id`, `current_user_id`, `ip_address`, latência, controller/action e status HTTP), prontos para ingestão e monitoramento.
2. **Product Analytics & Telemetria de Uso (PostHog):** Integração do SDK do PostHog via um service de domínio dedicado (`TelemetryService`), permitindo identificar usuários autenticados e rastrear os principais marcos de uso (funis de engajamento, uso de filtros e adoção de transações/recorrências).
3. **Resiliência e Fail-Open:** Mecanismo não-bloqueante e assíncrono para garantir que eventuais falhas, lentidões ou indisponibilidade no provedor de telemetria externo jamais degradem a experiência do usuário nem causem falha em requisições na aplicação.

### 1.2 Motivação / Dor do Usuário & Negócio
* **Visibilidade de Produto:** Mapear como os usuários navegam e interagem com o sistema (quais períodos temporais mais filtram no dashboard, frequência de lançamentos manuais vs. recorrências, abandono de formulários).
* **Observabilidade Técnica:** Diagnosticar anomalias, picos de latência e comportamento das requisições em produção com rastreabilidade correlacionada (`request_id` e tenant).
* **Proteção de Performance & Recursos:** Delegar o armazenamento e analytics a uma solução SaaS externa dedicada (PostHog), evitando sobrecarregar o banco de dados operacional PostgreSQL com tabelas pesadas de eventos de auditoria e telemetria.

---

## 2. Critérios de Aceite (Acceptance Criteria)

- [x] **CA-01 (Logs Estruturados):** Configurar o `lograge` para gerar logs em formato JSON em `stdout` nos ambientes de `production` e `staging`, incluindo campos customizados: `request_id`, `user_id` (quando houver `Current.user`), `params` sanitizados (sem senhas/tokens), `duration` e `status`.
- [x] **CA-02 (TelemetryService & PostHog):** Criar `app/services/telemetry_service.rb` encapsulando as operações de `identify(user)` e `capture(event_name, properties = {})` com PostHog Ruby SDK.
- [x] **CA-03 (Garantia Fail-Open & Execução Assíncrona):** Todas as chamadas ao serviço externo de telemetria devem ser não-bloqueantes e protegidas contra falhas de rede/timeout (`StandardError`), logando eventuais falhas em nível debug/warn sem interromper a execução do fluxo da aplicação.
- [x] **CA-04 (Instrumentação de Eventos-Chave de Negócio):**
  - **Sessão & Identidade:** `user_logged_in`, `user_logged_out`.
  - **Transações:** `transaction_created`, `transaction_updated`, `transaction_deleted` (registrando propriedades como `transaction_type`, `payment_method`, `category_id`, sem expor o valor monetário exato nem descrições textuais confidenciais).
  - **Recorrências:** `recurrence_created`, `recurrence_paused`, `recurrence_resumed`, `recurrence_cancelled` (registrando `frequency`, `transaction_type`).
  - **Navegação & Dashboard:** `dashboard_filtered` (registrando o filtro temporal selecionado: `current_month`, `last_month`, `custom_range`).
- [x] **CA-05 (Privacidade, Sanitização & LGPD):** Usuários devem ser identificados via `user_id` (ID/UUID interno). É expressamente proibido enviar credenciais, senhas, tokens de sessão, números de documentos pessoais (CPF) ou textos descritivos sensíveis nos payloads de eventos.
- [x] **CA-06 (Isolamento em Ambientes de Teste):** A suíte RSpec deve rodar de forma isolada sem disparar requisições HTTP reais para o PostHog (com mocks e `WebMock` ativo).

---

## 3. Regras de Negócio e Validações

* **Isolamento de Tenant:**
  * O `user_id` vinculado à telemetria deve ser estritamente derivado de `Current.user.id`.
  * Requisições ou ações não autenticadas devem ser marcadas como anônimas, preservando o anonimato antes da autenticação.
* **Política de Não-Bloqueio (Zero Request Overhead):**
  * O envio de eventos para a API externa não pode adicionar latência crítica na resposta HTTP ao usuário final.
* **Paridade de Configuração:**
  * As credenciais do PostHog (`POSTHOG_API_KEY`, `POSTHOG_HOST`) devem ser configuradas via variáveis de ambiente (`ENV` / Rails credentials), desativando o envio de eventos reais em ambiente de `development` e `test`, salvo se explicitamente habilitado.

---

## 4. Edge Cases e Escopo Negativo

### 4.1 Edge Cases (Cenários de Borda & Exceções)
* **Timeout ou Queda da API do PostHog:** O `TelemetryService` intercepta a exceção silenciosamente e permite que a ação principal do controller/service prossiga com sucesso.
* **Ações Não Autenticadas (Visitantes / Tentativas de Login):** Eventos pré-autenticação não associam `user_id` e não causam erro ao tentar acessar `Current.user`.
* **Tentativa de Acesso a Recurso Inexistente / Outro Tenant (404):** A captura de evento ou log deve respeitar a indistinguibilidade 404 (ADR-008) e não vazar se o recurso existia ou não.
* **Erros de Validação em Transações/Recorrências:** Disparar apenas eventos de ações efetivamente persistidas com sucesso (evitar telemetria de criação fantasma quando o model falhar em `save`).

### 4.2 Escopo Negativo (O que NÃO será feito nesta tarefa)
* [ ] **Não** serão criadas tabelas de eventos de auditoria ou telemetria no PostgreSQL da aplicação.
* [ ] **Não** serão construídos dashboards, funis ou relatórios customizados dentro da UI do Sqr Finance (análises serão feitas diretamente na interface do PostHog).
* [ ] **Não** será implementado rastreamento invasivo de cliques/heatmap de baixo nível no frontend (apenas ações deliberadas e funis de negócio).
* [ ] **Não** serão transmitidos valores monetários em texto claro nem descrições financeiras pessoais nos metadados dos eventos.

---

## 5. Estratégia de Testes

### 5.1 Testes Unitários (RSpec)
* **`spec/services/telemetry_service_spec.rb`:**
  - [ ] Validação de chamada a `identify` com propriedades de usuário sanitizadas.
  - [ ] Validação de disparo de `capture` com nome de evento e propriedades estruturadas.
  - [ ] Resiliência: simular erro de conexão/timeout com a API do PostHog e assegurar que o serviço não propaga a exceção (comportamento fail-open).
  - [ ] Comportamento quando o client estiver desabilitado (ex: `test` environment sem flag ativa).

### 5.2 Testes de Integração / Request (Controllers)
* **`spec/requests/sessions_spec.rb`:**
  - [ ] Verifica se o evento `user_logged_in` é disparado ao autenticar com sucesso.
* **`spec/requests/transactions_spec.rb`:**
  - [ ] Verifica disparo de `transaction_created` em criações bem-sucedidas.
  - [ ] Garante que transações inválidas não geram evento de criação.
* **`spec/requests/recurrences_spec.rb`:**
  - [ ] Verifica disparo de eventos do ciclo de vida da recorrência (`recurrence_created`, `recurrence_paused`, etc.).

### 5.3 Testes de Configuração / Lograge
* **`spec/initializers/lograge_spec.rb`:**
  - [ ] Garantir que o payload do log estruturado extrai corretamente `request_id` e `user_id` do contexto.

---

## 6. Decisões Arquiteturais & Documentação

- [x] **Requer nova ADR?** **Sim**, `ADR-012: Estratégia de Observabilidade, Telemetria e Product Analytics com PostHog e Lograge`.
- [x] **Requer atualização de diagrama C4 / Mermaid?** **Sim**, atualizar o diagrama de componentes/containers indicando a integração com o serviço externo de telemetria e o coletor de logs.
- [x] **Requer migration no PostgreSQL?** **Não**, a telemetria é 100% externa ao banco de dados relacional operacional.

---

## 7. Matriz de Skills & Orquestração de Agentes

### 7.1 Skills a Aplicar Durante a Implementação:
* `GEMINI.md` (Padrões mandatórios: multi-tenancy, pure services, controller magro)
* `sqr-plan` (Planejamento detalhado em fases atômicas orientadas por TDD)

### 7.2 Subagents a Invocar:
* Subagente de pesquisa para boas práticas de integração do PostHog Ruby SDK com Rails 8 e Sidekiq.

### 7.3 Skills & Ações Pós-Implementação (Gate de Qualidade):
* Execução da suíte de testes: `bundle exec rspec`
* Validação de estilo e convenções Rails 8: `bundle exec rubocop`
* `sqr-code-review` (Disparo dos dois subagentes em paralelo: **Arquiteto & Conformidade** e **Bug Hunter & Edge Cases**)
* Abertura do Pull Request com template `.github/pull_request_template.md`

---

## 8. Hand-off para Planejamento

- [x] Especificação validada e aprovada pelo demandante.
- [x] Planejamento (`sqr-plan`) executado e aprovado.
- [x] Implementação concluída e pronta para `sqr-code-review`.
