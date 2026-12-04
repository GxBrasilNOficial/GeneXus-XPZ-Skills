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

## Carona para a mesma rodada — linha do wrapper no molde de `AGENTS.md` [RESOLVIDO em 2026-12-04]

- **Importância** — baixa (a chamada sem o hash já era bloqueada e não gravava; o efeito era de orientação).
- **Maturidade** — **resolvida** em 2026-12-04.

**Resolução.** O molde `xpz-kb-parallel-setup/examples/AGENTS.md.example` passa a exigir `-ExpectedSignatureHash` (hash emitido pela auditoria) na linha do `Set-<NomeKb>KbSetupAuditTimestamp.ps1`. Pastas que copiaram o molde antes mantêm a linha antiga. Achado em campo na FabricaBrasil, em 2026-11-30, e registrado no lote 2 da skill de setup. A mudança do molde entra na assinatura do contrato, então pastas paralelas que tenham essa assinatura precisam reauditar; o usuário aceitou esse custo para resolver agora.

### Rastreabilidade

- `467d52b` — commit que alterou o molde e o CHANGELOG. Entrada movida do 999 (lote 2 da skill de setup) em 2026-12-04.

## Find-GitExecutable compartilhado — registro de descarte e restauração (2026-12-03, movido do 999)

**Revisão em 2026-12-03:** a entrada foi descartada no 998 e depois restaurada como pendência, sem decisão registrada no momento da movimentação. Constatação técnica: hoje só resta uma cópia de `Find-GitExecutable`, em `scripts/Initialize-XpzSkillsRepoGit.ps1`. Faltam mais estudos antes de confirmar a necessidade de extrair o helper. A pendência segue no 999.

### Rastreabilidade

- Sem commit material: movimentação editorial entre 999 e 998 em 2026-12-03 (`fac5667` levou a entrada ao 998; `96f4812` a restaurou no 999 com a mensagem "descartada sem decisão registrada"). A pendência segue no `999-ideias-pendentes.md`.
