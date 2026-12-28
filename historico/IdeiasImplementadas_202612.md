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

## Falha ao ler os sinais do BuildAll deixa o resultado como limpo (falso “roundtrip ok”) [RESOLVIDO em 2026-12-24]

- **Importância** — média (falso negativo de Categoria B: se a leitura dos sinais do log falhar, o wrapper só registra aviso e pode seguir sem erros contados; com MSBuild exit 0, o status pode ficar “compilou limpo” e a rota import+BuildAll pode emitir “roundtrip ok”).
- **Maturidade** — ideia (comportamento já existente no HEAD; a frente do compressor de estáticos não corrige).

**Contexto.** Registrado em 2026-10-25/26, na revisão da frente de Categoria B. Em `scripts/Invoke-GeneXusKbBuildAll.ps1`, o bloco que chama `Read-MsBuildImportSignals.ps1` captura exceção e só adiciona aviso (`Falha ao classificar sinais build-all para Categoria B`). Se `$buildErrors` permanece vazio, a dispensa do compressor nem é avaliada (só corre quando há erro contado), e o caminho feliz pode classificar como limpo.

**Retomada.** Sessão própria: decidir se falha na leitura dos sinais deve ser fail-closed (bloquear / não promover a limpo) ou degradar para status pendente explícito; cobrir com self-test. Nenhuma ação automática nesta frente.

**Resolução (2026-12-24).** Degradar, não bloquear: sem a leitura dos sinais não há erro provado, então o build não vira Categoria B, mas também não sai limpo. BuildAll e SpecifyGenerate ficam pendentes com a causa `errorSignalsUnavailable` em `pendingCauses`, e o build não serve de base do registro de eventos pós-build. Coberto pelos dois self-tests de ponta a ponta, numa cópia temporária de `scripts/` sem o leitor de sinais.

### Rastreabilidade

- `1ff04244` (`Tira do registro as linhas por arquivo do contorno do compressor`) — commit material da frente: motores, self-tests, documentação e retirada desta entrada do 999.

## Linha por arquivo do `Fix-GxNegativeDomainKeys` continua como evento não registrado [RESOLVIDO em 2026-12-24]

- **Importância** — baixa: a linha `<arquivo>.js -> <n> chave(s)` só aparece quando o contorno corrige chave negativa. Hoje deixa o status `pendente` por desenho, não por falha.
- **Maturidade** — ideia, sem decisão. A frente de 2026-11-22 (contagens variáveis) não aceita essa linha: o nome do arquivo e o número de linhas variam, e a família fechada do motor não a inclui.
- **Critério de reabertura.** Uma execução com `exit 0`, sem `staticCompressorKnownCase.recognized=true`, em que essa linha seja a única causa do `pendente`. Evidência atual (plano `Temp/revisao-por-pares/20261122-posbuild/`): nas 14 execuções com essa linha, 10 terminaram em `exit 48` e 4 no caso conhecido do compressor.

**Resolução (2026-12-24).** O critério de reabertura acima não ocorreu. A reabertura veio de outra evidência: num build com o caso do compressor, o diagnóstico mandava registrar essas linhas, que mudam a cada build, e o registro nunca se estabilizaria. Entre os builds com a linha, nenhum a tinha como única causa da pendência. A linha deixou de ser evento a registrar (`explainedByKnownCase` ou `unconfirmedCompressorLines`, com a causa `staticCompressorUnconfirmed`), sem criar família de hash, que a aceitaria sem conferir o caso. Na mesma frente, o reconhecedor do caso deixou de recusar por ruído GAM já filtrado e por aviso com código. Repetição de 67 logs reais com linhas de erro do compressor, supondo MSBuild concluído com exit 0: reconhecidos passaram de 34 para 50, e 56 com o contorno listando todos os arquivos; nenhuma regressão, e as 11 recusas restantes têm outro erro ou evidência faltando.

### Rastreabilidade

- `1ff04244` (`Tira do registro as linhas por arquivo do contorno do compressor`) — commit material da frente: motores, self-tests, documentação e retirada desta entrada do 999.

## Teste de integração automatizado da rota import+BuildAll (`Invoke-GeneXusXpzImportThenBuild.ps1`) [RESOLVIDO em 2026-12-24]

**Contexto.** Registrado em 2026-10-25, na revisão da frente de Categoria B: a regra do roundtrip só tinha teste unitário, e faltava exercitar o integrador inteiro (importação real ou dublê de processo filho), cobrindo build limpo e build pendente.

**Resolução (2026-12-24).** `Test-GeneXusMsBuildActiveContextWrappersEndToEndSelfTest.ps1` roda o integrador e o importador reais numa cópia temporária de `scripts/`, com MSBuild falso e BuildAll dublado. Cobre build limpo, build pendente e quatro formas de os sinais de erro da importação não serem lidos (leitor ausente, com falha ou sem resultado, e log do MSBuild ausente). Esses quatro casos saíam como `roundtrip-ok`; agora ficam `roundtrip-pendente-confirmacao`, com `importSignalsConfirmed=false`. O outro eixo da entrada, o inventário de quem lê só o exit do BuildAll, continua no 999.

### Rastreabilidade

- `7ada1e09` (`Impede roundtrip-ok sem a leitura dos sinais da importação`) — commit material: motores, teste de ponta a ponta, documentação e retirada deste eixo do 999.

## `Test-PrePushSharedScriptSkillCoverage`: varredura do disco inclui cópias ignoradas pelo git (`.claude/worktrees/`) [RESOLVIDO em 2026-12-28]

- **Importância** — média (consultivo, não bloqueia; mas o gate passa a produzir avisos falsos de forma sistemática enquanto houver worktree residual na máquina, o que treina o revisor a descartá-lo em lote — e um aviso legítimo pode ser descartado junto).
- **Maturidade** — pronta para implementar (direção clara e já usada por outro gate).

**O defeito.** O gate monta a lista de `SKILL.md`/`quality-checklist.md` com `Get-ChildItem -Recurse` sobre a raiz, excluindo só `.git/` e `historico/`. Com isso lê cópias de skills em pastas ignoradas pelo git, em especial os worktrees que o Claude Code cria em `.claude/worktrees/<nome>/`. Medido na pré-push de 2026-10-04: os **6** avisos `SHARED_SCRIPT_SKILL_DOC_NOT_IN_DIFF` apontavam para `.claude/worktrees/peaceful-lumiere-300946/...` — cópias antigas das mesmas skills que estavam no diff e tinham sido atualizadas. Nenhum aviso real.

**Direção.** Enumerar os documentos-alvo por `git ls-files` (arquivos versionados), como o `Test-PrePushNewTokenPropagation.ps1` já faz para não inflar candidatas com rascunho ignorado. Self-test com fixture de cópia não versionada que não pode gerar finding. Conferir na mesma frente se outros gates consultivos do orquestrador também varrem o disco em vez do índice do git (eixo vizinho, conforme o §5 do `13`). Manter consultivo (`warn`).

**Resolução (2026-12-28).** Os documentos-alvo passaram a vir de `git ls-files --cached`, sem recorrer ao disco. No intervalo publicado naquele dia (`53b57e02..80bd071b`), os avisos caíram de 42 para 2: os 40 retirados eram cópias em `Temp/`, e os 2 reais continuaram. O self-test ganhou cópias em `Temp/`, em `.claude/worktrees/` e numa pasta não rastreada. Na conferência dos outros gates, `Test-PsScriptsParse.ps1`, `Test-PyScriptsParse.ps1`, `Test-PrePushBackendEnumerationParity.ps1` e `Test-PrePushGateEnumerationParity.ps1` também listam arquivos do disco e podem incluir os que estão fora do git; esse eixo ficou no 999.

### Rastreabilidade

- `fd8c5c6f` (`Limita aos arquivos versionados a varredura de skills da pré-push`) — commit material: gate, self-test, `CHANGELOG` e retirada desta entrada do 999.
