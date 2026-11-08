# Template: Bug Specification

- **ID da Tarefa:** `TS-T<NUMERO>-<SLUG>`
- **Tipo:** Bugfix (Correção de Defeito)
- **Status:** Especificado (Aguardando Planejamento)
- **Data de Criação:** `<YYYY-MM-DD>`
- **Severidade:** Alta | Média | Baixa

---

## 1. Descrição do Problema
### 1.1 Comportamento Atual (Com Defeito)
...

### 1.2 Comportamento Esperado (Correto)
...

### 1.3 Passos para Reproduzir
1. Autenticar com usuário X...
2. Acessar a tela/endpoint Y...
3. Submeter os parâmetros Z...
4. Observar o erro...

---

## 2. Diagnóstico & Causa Raiz Provável
* **Arquivo(s) ou componente(s) impactado(s):**
* **Hipótese de causa raiz:**

---

## 3. Critérios de Aceite para a Correção
- [ ] O erro não ocorre mais sob os mesmos passos de reprodução.
- [ ] Nenhum efeito colateral ou regressão em fluxos correlatos.
- [ ] Teste automatizado de regressão implementado e passando no RSpec.

---

## 4. Edge Cases e Dados Corrompidos
* [ ] Há dados inconsistentes no PostgreSQL causados por esse bug que exigem migration de correção de dados (*data migration*)?
* [ ] Como o sistema reage se o cenário de borda ocorrer novamente?

---

## 5. Estratégia de Testes de Regressão
* **Teste Unitário / Serviço:** Reproduzir a falha antes da correção (Red -> Green).
* **Teste de Integração / Request:** Garantir integridade da resposta HTTP e resposta do Turbo Stream.

---

## 6. Matriz de Skills & Orquestração de Agentes

### 6.1 Durante a Correção:
- `GEMINI.md`
- Subagent `research` para análise aprofundada de logs ou rastreamento de pilha

### 6.2 Pós-Correção:
- Execução de testes de regressão: `bundle exec rspec`
- Validação RuboCop: `bundle exec rubocop`
- `sqr-code-review`

---

## 7. Hand-off para Planejamento
- [ ] Especificação e causa raiz alinhadas.
- [ ] Próximo passo: Fase de **Planejamento (`plan`)**.
