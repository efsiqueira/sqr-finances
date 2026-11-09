# Spike Report: SPIKE-S<NUMERO> — <TITULO DO ESTUDO>

- **ID do Spike:** `SPIKE-S<NUMERO>-<slug>`
- **Data:** `<YYYY-MM-DD>`
- **Autor / Investigador:** `<Nome do Engenheiro / Agente>`
- **Status:** [ ] Em Andamento | [ ] Concluído (Adotar) | [ ] Concluído (Rejeitar) | [ ] Concluído (Pivotar)
- **Timebox:** `<Ex: 4 horas / 1 dia>`
- **Branch de Prova de Conceito (se houver):** `spike/S<NUMERO>-<slug>`

---

## 1. Contexto & Motivação

<!-- Explique de forma concisa por que este spike foi necessário, qual a incerteza técnica ou risco arquitetural enfrentado. -->

---

## 2. Perguntas-Chave a Responder (Hipóteses)

| ID | Pergunta de Pesquisa / Hipótese | Critério de Validação | Resultado Obtido |
|:---:|---|---|:---:|
| **H1** | <!-- Ex: A ferramenta X funciona nativamente com Rails 8 e Propshaft? --> | <!-- Ex: PoC compila e renderiza assets sem erros --> | [ ] Validada / [ ] Refutada |
| **H2** | <!-- Ex: O overhead de latência é inferior a 50ms por requisição? --> | <!-- Ex: Benchmark com 100 requisições locais --> | [ ] Validada / [ ] Refutada |
| **H3** | <!-- Ex: É possível isolar tenants exclusivamente via Current.user? --> | <!-- Ex: Teste de integração cross-tenant --> | [ ] Validada / [ ] Refutada |

---

## 3. Alternativas Técnicas Investigadas

### Alternativa A: <!-- Nome da Opção A (Ex: Biblioteca X / Abordagem Y) -->
* **Descrição:** <!-- Breve explicação de como funciona -->
* **Prós:**
  * ...
* **Contras:**
  * ...
* **Aderência ao GEMINI.md:** [ ] Alta | [ ] Média | [ ] Incompatível

### Alternativa B: <!-- Nome da Opção B -->
* **Descrição:** ...
* **Prós:**
  * ...
* **Contras:**
  * ...
* **Aderência ao GEMINI.md:** [ ] Alta | [ ] Média | [ ] Incompatível

---

## 4. Resultados da Prova de Conceito (PoC) & Evidências

<!-- Detalhe os testes práticos realizados, trechos de código representativos, métricas e benchmarks coletados. -->

```ruby
# Exemplo de snippet ou evidência de integração
```

### Análise de Performance & Recursos:
* **Latência Média:** `... ms`
* **Impacto em Memória / CPU:** `...`
* **Comportamento em Cenários de Falha (Fail-Open / Resiliência):** `...`

---

## 5. Matriz Comparativa de Decisão

| Critério de Avaliação | Alternativa A | Alternativa B | Status Quo |
|---|:---:|:---:|:---:|
| **Compatibilidade Rails 8 / Ruby 3.3** | <!-- Ex: Total --> | <!-- Ex: Parcial --> | <!-- Ex: Total --> |
| **Isolamento de Tenant (`Current.user`)** | <!-- Ex: Sim --> | <!-- Ex: Requer ajuste --> | <!-- Ex: Sim --> |
| **Complexidade de Manutenção** | <!-- Ex: Baixa --> | <!-- Ex: Média --> | <!-- Ex: Nenhuma --> |
| **Sobrecarga no PostgreSQL** | <!-- Ex: Zero --> | <!-- Ex: Alta --> | <!-- Ex: Zero --> |
| **Curva de Aprendizado** | <!-- Ex: Baixa --> | <!-- Ex: Alta --> | <!-- Ex: Zero --> |

---

## 6. Recomendação Técnica Final & Handoff

### Veredito:
> **[ ] RECOMENDADO ADOTAR (Go)** | **[ ] REJEITADO (No-Go)** | **[ ] PIVOTAR**

### Justificativa:
<!-- Explique a razão técnica da escolha baseada nas evidências e restrições do projeto. -->

### Próximos Passos:
- [ ] Formalizar Decisão Arquitetural em nova ADR (`docs/adrs/ADR-0XX-...md`) caso aplicável.
- [ ] Transicionar para a skill `sqr-spec` para elaboração da especificação técnica de produção.
- [ ] Descartar ou arquivar a branch temporária de PoC.
