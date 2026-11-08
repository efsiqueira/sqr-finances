# Checklist Detalhado de Code Review (`sqr-code-review`)

Este documento serve como referência de inspeção detalhada para o revisor ao avaliar o código.

---

## 1. Segurança & Multi-Tenancy (Risco Crítico)

| Verificação | Violação (Reprovação Imediata) | Correto |
|---|---|---|
| **Busca de Registros** | `Transaction.find(params[:id])` | `Current.user.transactions.find(params[:id])` |
| **Criação de Registros** | `Transaction.create(user_id: params[:user_id], ...)` | `Current.user.transactions.create!(transaction_params)` |
| **Resposta Cross-Tenant** | Retornar `403 Forbidden` ou mensagem "Não autorizado" | `ActiveRecord::RecordNotFound` -> `404 Not Found` |

---

## 2. Camada Web & Services

| Verificação | Violação | Correto |
|---|---|---|
| **Controllers** | Queries SQL complexas, cálculos ou iterações de negócio no controller | Controller apenas valida params, chama o Service e renderiza Turbo Stream |
| **Services de Domínio** | Service com estado interno persistente ou mutável entre chamadas | Service puro, com métodos estáticos (`self.call`) ou instâncias descartáveis |
| **DTOs** | Retornar Hashes anônimos com chaves arbitrárias | Retornar structs imutáveis construídas com `Data.define` |

---

## 3. Banco de Dados & Integridade

| Verificação | Violação | Correto |
|---|---|---|
| **Monetário** | Float ou Integer sem precisão decimal ou valores negativos | `NUMERIC(12,2)` com constraint `CHECK (amount > 0)` |
| **Chaves Estrangeiras** | `add_reference` sem `foreign_key: { on_delete: ... }` | Ação explícita em onDelete (`restrict` para auditoria, `cascade` se dependente) |
| **Exclusão de Recorrências**| Remoção física `destroy` em regras de recorrência | Soft-delete: `update!(active: false, deleted_at: Time.current)` |

---

## 4. Testes & Qualidade

* Todo novo model ou service deve possuir spec correspondente em `spec/`.
* Testes de requests devem validar explicitamente que um usuário B não consegue ver ou alterar dados do usuário A.
* Não deve haver `puts`, `binding.pry`, `console.log` esquecidos ou código morto comentado.
