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

## Conversão exata de facetas XSD `totalDigits`/`fractionDigits` → `Length`/`Decimals` [RESOLVIDO em 2026-12-12]

- **Importância** — baixa (afetaria criação de `Domain` numérico novo a partir de XSD).
- **Maturidade** — **resolvida** em 2026-12-12 por incorporação ao contrato. Estado na data do registro (2026-12-12): ideia (previa calibração única do Import XSD em KB de ensaio).

**Entrada original.** A conversão de `maxLength` para `Length`/`AttMaxLen` e de `enumeration` para `IDEnumDefinedValues` foi observada, mas a regra de `totalDigits`/`fractionDigits` ficou pendente de prova. A direção registrada era medir a importação via IDE de `simpleType` com essas facetas.

**Resolução.** Pesquisa somente leitura em 2026-12-12 cruzando `.xsd`, objetos da KB externa e `.cs` gerado: nenhum dos 26 `.xsd` disponíveis (NF-e e Eventos `PL_010i_v1.02`) usa `totalDigits`, `fractionDigits` ou base numérica `xs:`; os "decimais" fiscais são `xs:string` com `pattern`, e nenhum `Domain` de documento fiscal da KB é `bas:Numeric`. A pesquisa registrou, em membros de `SDT` com `soaptype=http://www.w3.org/2001/XMLSchema.<tipo>`, o mapeamento observado como referência por tipo base sem faceta (`byte`/`unsignedByte` → N(2); `short`/`unsignedShort` → N(4); `int`/`integer`/`unsignedInt` → N(9); `long` → N(12); `decimal` → N(18,2); `double` → N(18,7); `float` → N(10,2)), com ressalvas de origem (possível WSDL, sem XSD de origem) e sujeito à prova de reprodução na classe pura ou confirmação no molde/mapa nas demais classes. O contrato passou a tratar faceta numérica como construção não coberta (perguntar) e a registrar essa tabela como evidência de referência em `xpz-builder/xsd-to-domain-sdt.md` (seção 4 e «Prova e evidência», E9). Não resta pesquisa pendente: se um XSD real com essas facetas aparecer, a regra geral «não coberto → perguntar» se aplica.

### Rastreabilidade

- `6188078` (`docs(xpz-builder): adiciona contrato XSD para Domain/SDT e alinha base`) — commit material que criou o contrato e esta entrada. A resolução está em `8eac2fd`.
- `8eac2fd` (`docs(xpz-builder): resolve facetas numéricas XSD no contrato`) — commit material da resolução: incorpora a regra ao satélite e move esta entrada do 999.
