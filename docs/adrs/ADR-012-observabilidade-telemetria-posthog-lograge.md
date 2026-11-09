# ADR-012: Observabilidade, Telemetria e Product Analytics com PostHog e Lograge

- **Status:** Accepted
- **Date:** 2026-11-09
- **Module:** `[OBS]`
- **Category:** Architecture & Observability
- **Deciders:** Sqr Finances Core Architecture Team
- **Related ADRs:**
  - [ADR-005: PostgreSQL 16 as Authoritative ACID Relational Datastore](./ADR-005-postgresql-16-authoritative-acid-datastore.md)
  - [ADR-008: Logical Multi-Tenancy via Current.user Scoping and HTTP 404 Indistinguishability](./ADR-008-logical-multi-tenancy-and-404-indistinguishability.md)
  - [ADR-011: Thin Controllers with Stateless Domain Service Objects and Immutable DTOs](./ADR-011-thin-controllers-with-stateless-domain-service-objects.md)

---

## 1. Context and Problem Statement

O Sqr Finance é uma aplicação monolítica modular construída em Ruby on Rails 8 com Hotwire. Com a evolução do produto e a necessidade de compreender a jornada do usuário e monitorar a integridade técnica em tempo de execução, surgem duas demandas cruciais de engenharia:
1. **Product Analytics e Telemetria de Uso:** Mapeamento de comportamento e engajamento dos usuários (quais filtros temporais são mais utilizados no dashboard, proporção de transações manuais vs. geradas por recorrências, conversão e retenção).
2. **Observabilidade Técnica de Requisições:** Padronização e estruturação dos logs de tráfego HTTP para diagnóstico de anomalias, latência de controllers e rastreabilidade correlacionada (`request_id` e tenant).

No modelo tradicional, persistir eventos analíticos em tabelas internas do PostgreSQL operacional causa sobrecarga de I/O, infla backups relacionais e mistura responsabilidades transacionais com séries temporais. Por outro lado, enviar telemetria de forma síncrona ou acoplada pode degradar a latência percebida pelo usuário final ou causar falhas catastróficas em cascata caso o provedor analítico fique indisponível.

---

## 2. Decision Drivers

- **Zero Sobrecarga no Banco Operacional (ADR-005):** Preservar o PostgreSQL 16 estritamente para dados transacionais e regras de integridade financeira do domínio (`users`, `transactions`, `recurrences`, `recurrence_executions`).
- **Resiliência e Política Fail-Open:** Chamadas de telemetria externa jamais devem bloquear ou interromper a requisição do usuário em caso de timeout ou indisponibilidade de rede da API de terceiros.
- **Privacidade e LGPD:** Anonimização e sanitização estrita de dados sensíveis. É terminantemente proibido enviar valores monetários (`amount`), descrições financeiras pessoais (`title`), senhas, tokens ou credenciais nos metadados de eventos.
- **Logs Estruturados Prontos para Ingestão (Lograge):** Eliminar o ruído verboso padrão do Rails em produção, transformando cada requisição HTTP em um único log JSON legível por máquinas contendo `request_id`, `user_id`, `duration`, `status` e parâmetros sanitizados.
- **Isolamento de Tenant (ADR-008):** Garantir que identificadores de usuário derivem estritamente de `Current.user` e que nenhum dado cruzado entre contas seja exposto.

---

## 3. Considered Options

1. **Stack Híbrida Desacoplada: Lograge (JSON stdout) + PostHog Ruby SDK com Fail-Open (Escolhida)**
2. **Tabelas de Auditoria e Eventos Locais no PostgreSQL (ActiveRecord Events)**
3. **Logs Tradicionais do Rails com ELK / Logstash síncrono**
4. **Instrumentação Client-side com script JS invasivo de Session Replay / Heatmap**

---

## 4. Decision

Adotamos a **Stack Híbrida de Observabilidade e Product Analytics com Lograge e PostHog**:

### 4.1 Divisão de Responsabilidades

| Componente | Camada | Responsabilidade |
|:---|:---|:---|
| **Lograge** (`config/initializers/lograge.rb`) | Infraestrutura / Logs | Unifica cada requisição HTTP em um payload JSON em `stdout` enriquecido com `request_id`, `user_id`, latência e sanitização via `filter_parameters`. |
| **PostHog Ruby SDK** (`config/initializers/posthog.rb`) | Telemetria / SDK | Comunicação assíncrona com o SaaS do PostHog com envio em batch/background thread e interceptador `on_error`. |
| **TelemetryService** (`app/services/telemetry_service.rb`) | Domínio / Interface | Serviço puro e stateless com métodos `identify(user)` e `capture(event, properties)`. Aplica sanitização de propriedades sensíveis e resgate de exceções `StandardError` (política fail-open). |
| **Controllers Rails** (`SessionsController`, `TransactionsController`, `RecurrencesController`, `DashboardController`) | Camada Web | Acionamento pontual e desacoplado de eventos significativos após a persistência bem-sucedida da operação de negócio. |

### 4.2 Matriz de Eventos de Negócio

* **Sessão & Identidade:**
  * `user_logged_in`: Registrado no login com sucesso (`auth_method: "password"`).
  * `user_logged_out`: Registrado no encerramento de sessão.
* **Transações:**
  * `transaction_created`: Propriedades `transaction_type` e `payment_method`. (Sem `amount` ou `title`).
  * `transaction_updated`: Propriedades `transaction_type` e `payment_method`.
  * `transaction_deleted`: Propriedade `transaction_type`.
* **Recorrências:**
  * `recurrence_created`: Propriedades `frequency` e `transaction_type`.
  * `recurrence_paused` / `recurrence_resumed`: Propriedades `frequency` e `transaction_type`.
  * `recurrence_cancelled`: Propriedades `frequency` e `transaction_type`.
* **Dashboard & Filtros:**
  * `dashboard_filtered`: Propriedade `period` (`day`, `month`, `year`, `custom`).

### 4.3 Garantia Fail-Open & Privacidade (LGPD)

O `TelemetryService` intercepta quaisquer exceções em runtime (`rescue StandardError => e`), gerando apenas um log de advertência (`Rails.logger.warn`) sem interromper a execução do fluxo da aplicação. A identificação de usuários utiliza o ID interno (`user.id.to_s`), e a lista negra de sanitização remove imediatamente chaves como `amount`, `title`, `password`, `email`, `token` e `document`.

---

## 5. Consequences

### Positivas:
- **Zero Impacto no PostgreSQL:** O banco de dados operacional continua leve e veloz, sem tabelas de log volumosas.
- **Rastreabilidade e Correlação:** O `request_id` correlaciona logs de requisição no Lograge com o contexto de execução.
- **Segurança de Dados:** Conformidade intrínseca com princípios de minimização da LGPD.
- **Resiliência Máxima:** Falhas externas do PostHog não derrubam nem degradam requisições de usuários do Sqr Finance.

### Negativas / Trade-offs:
- **Dependência de Serviço Externo:** O produto depende de conectividade externa para consolidação de métricas no painel do PostHog (mitigado pelo fail-open e buffers assíncronos do SDK).
