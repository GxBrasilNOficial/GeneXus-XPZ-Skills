# Ideias Implementadas - 2026-12

Registro de ideias que saíram de `999-ideias-pendentes.md` por terem sido implementadas ou incorporadas ao contrato metodológico vigente.

## Formalizar regra de retirada de pendências: reler estado atual + distinção 998 vs histórico [RESOLVIDO em 2026-12-03]

- **Importância** — média (sem a regra, agente propõe destino errado: entrada resolvida vai para 998 em vez do histórico mensal, ou manuscrito é construído sobre visão stale da entrada).
- **Maturidade** — **resolvida** em 2026-12-03 (regra gravada em `b1370c3`). Estado na data do registro (2026-06-23): pronta para implementar (lição extraída e validada; faltava só gravar no lugar certo).
- **Achado (2026-06-23):** agente construiu manuscrito inteiro de migração ao 998 sem reler a entrada do 999 — que já tinha uma RESOLUÇÃO e pertencia ao **histórico mensal**, não ao 998 (rejeitadas). O painel diverso (5 vozes / 3 famílias) é que pegou a contradição com o estado real da entrada. Dois gaps distintos: (1) não reler o estado atual antes de propor retirada; (2) não distinguir 998 (ideia rejeitada) de `historico/IdeiasImplementadas` (ideia resolvida/implementada).
- **Direção:** adicionar regra curta ao `AGENTS.md` (seção «Revisão pré-push») e/ou à própria «Política de retirada» no topo deste arquivo. Texto candidato: *"Antes de propor migrar ou descartar uma entrada, reler o estado ATUAL da entrada — ela pode já ter RESOLUÇÃO ou estado avançado. Entrada resolvida/implementada vai ao histórico mensal; entrada rejeitada vai ao 998."*

**Origem:** sessão de investigação do truncamento de vozes coder (2026-06-23); erro de processo do agente corrigido pelo painel de revisão por pares.

### Rastreabilidade

- `b1370c3` (`Grava regra de retirada de pendências no topo do 999 e aponta no AGENTS`) — commit material que gravou a regra de retirada no topo do 999 e no AGENTS.md. Entrada movida do 999 em 2026-12-03, quando a regra passou a valer.
