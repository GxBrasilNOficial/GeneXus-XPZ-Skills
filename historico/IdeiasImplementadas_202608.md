# Ideias Implementadas — 2026-08

Registro de ideias que sairam de `999-ideias-pendentes.md` por terem sido implementadas ou incorporadas ao contrato metodologico vigente.

## Captura durável Codex (Invoke / Start / Watch)

Implementado em 2026-08-31 a partir do plano `Temp/plano-xpz-llm-delegate-captura-duravel-codex-20260830-v20.md`.

Torna recuperável o transporte do adapter Codex: ledger em `codex-jobs` (TempDir/KeepDays/RetentionMode), sentinelas `XPZ_CODEX_*` em stderr, rewrite de `captureOutcome`, identidade PID+hora no watcher (exits 0/21/22/99), splat `TempDir`/`RetentionMode` no ramo `codex` do dispatcher com strip do prefixo antes da classificação, self-test `Test-CodexDurableCaptureSelfTest.ps1` (inclui 2c/5l/12e/12f/12g), e item 13 fora do CI com Codex real. Paridade documental em `SKILL.md` / `14` / `09` / `CHANGELOG` / `999` (residuais operacionais permanecem no `999`). `02`/`08`/`README` deliberadamente fora do recorte.

### Rastreabilidade

- Arquivos materiais: `scripts/CodexCliSupport.ps1`, `scripts/Invoke-Codex.ps1`, `scripts/Start-CodexJob.ps1`, `scripts/Watch-CodexJob.ps1`, `scripts/Invoke-LlmDelegatePanelDispatch.ps1`, `scripts/Test-CodexDurableCaptureSelfTest.ps1`, self-tests stdin/painel, `xpz-llm-delegate/SKILL.md`, `14`/`09`/`999`/`CHANGELOG.md`.
- Commit material: `78a9237` (`Implementa captura durável Codex (Invoke/Start/Watch) com self-test e paridade documental.`).

## Detecção de limite de uso/taxa nos jobs opencode e resolvedor compartilhado

Implementado em 2026-08-30 a partir do manuscrito `Temp/manuscript-v29.md`.

Jobs opencode **com watcher** classificam limite de uso e de taxa (evidência pode estar só no log) e promovem `result.json` v2 tipado. `Invoke-OpenCode` e o watcher compartilham `Resolve-OpenCodeProviderLimitHit`. Opt-in `-WatchTimeoutSec`. Wrapper `Get-OpenCodeUsageLimitError` passa a devolver objeto. Dispatcher de painel intocado. Fatia restante (adapters irmãos) permanece no `999`.

### Rastreabilidade

- Arquivos materiais: `scripts/OpenCodeStreamSupport.ps1`, `scripts/Invoke-OpenCode.ps1`, `scripts/Start-OpenCodeJob.ps1`, `scripts/Watch-OpenCodeJob.ps1`, self-tests associados, `xpz-llm-delegate/SKILL.md`, `02`/`08`/`09`/`CHANGELOG.md`/`999`.
- Commit material: `17c2c43` (`Detecta limite de uso e de taxa do provider nos jobs opencode.`).

## Matriz git-capable vs semantic-only vs argv-limited no `14` (operador da pré-push reforçada)

Implementado em 2026-08-28 a partir do manuscrito v4 (`matriz-14-plan-v4`).

Documentação operacional no `14-revisao-pre-push-reforcada.md`: tabela única backend/rota × papel no painel × fora do painel (adapter XPZ) × transporte do dossiê, com remissões ao invariante git-capable, ao `15` e ao parágrafo de Omissão. Ponteiro ampliado no `13` sem nomear backends. Manutenção explícita (uma rota por linha; o gate de paridade não detecta ausência de linha nova). Ordem ao validar composição do painel: (1) ≥1 git-capable → (2) piso de famílias no `15` → (3) transporte/omissão. Sem alteração de motor.

Resíduos do painel v3 incorporados no v4: whitespace do `<!-- backend-parity: ignore -->` na Omissão; glosa Posição B; sandbox «no painel»; ponteiro ancorado no `13`; redação «não detecta a ausência de uma linha nova».

Limitações fora desta frente permanecem no `999`: perfil git-capable in-panel; modo dossiê compacto; compatibilidade `-MechanicalScriptPath`.

### Rastreabilidade

- Arquivos materiais: `14-revisao-pre-push-reforcada.md`, `13-revisao-pre-push.md`, `CHANGELOG.md` (pt/es/en).
- Commit material: `8260e59` (`Documenta matriz operacional capacidade × transporte no 14.`).
- Commit material: `8337d8c` (`Explicitar ordem de validacao do painel reforcado no 14.`).

## Preferidos por orquestrador (schema 3, cascata, nativo rota A)

Implementado em 2026-08-27 a partir do manuscrito v20 (`pref-orch-plan-v20-20260826`).

Breaking público da lista de revisores preferidos da `xpz-llm-delegate`:

- Cascata `preferred-reviewers.<orchestrator>.json` → `preferred-reviewers.json` (machine); `-Orchestrator`/`-Scope` obrigatórios no corpo; fail-closed se o ficheiro efetivo for ilegível ou `schemaVersion` ≠ 3 (sem migração automática de schema 1/2).
- Titulares `delegation-cli` (6 backends CLI) e `orchestrator-native-subagent` (rota A); `reasoningEffort` top-level; `invokeArgs` obrigatório; skip silencioso → throw tipado (`reason` nu).
- Diversidade: allowlist `Test-LlmDelegateFamilyKnown` + `droppedUnknownFamilies`; piso = Criador de `targetModelKey` (tese B — nativo não herda a ferramenta).
- Gate: `Resolve-OrchestratorNativeModelLocality.ps1` (nunca `local`); dispatcher com defesa de leak, índices de ledger e `panel-summary` SchemaVersion 3.
- Closeout: `-PreferredReviewersSnapshotJson` + proveniência + eco `effortApplied` (`unset` / `unsupported` nesta frente).
- Seed Cursor schema 3 gravado na máquina (`preferred-reviewers.cursor.json`).

Entradas do `999` atualizadas (não removidas por completo): esforço de raciocínio (parcial — persistência + eco; knobs nos adapters pendentes) e premissa do fallback 529 alinhada à tese B.

### Rastreabilidade

- Arquivos materiais: `scripts/Set-LlmDelegatePreferredReviewers.ps1`, `scripts/Resolve-LlmDelegatePreferredReviewers.ps1`, `scripts/Resolve-OrchestratorNativeModelLocality.ps1`, `scripts/Resolve-LlmDelegateAuthorization.ps1`, `scripts/Resolve-LlmDelegatePanelDiversity.ps1`, `scripts/LlmDelegateTargetFamilySupport.ps1`, `scripts/Invoke-LlmDelegatePanelDispatch.ps1`, `scripts/Resolve-LlmDelegatePeerReviewCloseout.ps1`, self-tests associados, `xpz-llm-delegate/SKILL.md`, `xpz-skills-setup/SKILL.md`, `15`/`14`/`08`/`09`/`AGENTS.md`/`999`/`CHANGELOG.md`.
- Commit material: `18c3ebe` (`Implementa preferidos por orquestrador (schema 3, cascata, nativo).`).
- Commit material (closeout): `15455ae` (`Neutraliza motivo de curadoria no recibo do closeout.`).
- Commit material (pós-v20): `758a901` (`Fecha gaps pós-v20: teste de leak nativo, README e recibo.`).
- Commit material (closeout path): `a4de10e` (`Faz prompt e recibo do closeout ecoarem o path resolvido da oferta.`).

## Registro de backend novo na `xpz-llm-delegate` — pontos incompletos e sem gate [RESOLVIDO em 2026-08-19 — Gap 1 e Gap 2]

- **Importância** — média (não quebrava nada; resolvida a integridade com paridade de mapas e governança).
- **Maturidade** — **resolvida** em 2026-08-19.

**Gap 1 — o dispatcher tem CINCO pontos de registro [RESOLVIDO em 2026-08-19].** O mapa `$AdapterCdCapable` foi promovido ao topo de `scripts/Invoke-LlmDelegatePanelDispatch.ps1` junto a `$AdapterScript`, `$ExeParam`, `$ContentionKeys` e `$AdapterDefaultTimeoutSec`. O self-test `scripts/Test-InvokeLlmDelegatePanelDispatchSelfTest.ps1` ganhou AST Guard estrito que valida a paridade exata de chaves dos 5 mapas contra o `ValidateSet` de `Resolve-LlmDelegateAuthorization.ps1` e `$allowedBackends` de `Set-LlmDelegatePreferredReviewers.ps1`, checa a existência física dos 12 scripts de localidade e extrai dinamicamente `$AdapterDefaultTimeoutSec` via AST (eliminando a cópia manual).

E a **única outra menção ao símbolo no repositório era uma cópia defasada** (resolvida em 2026-08-19): o probe de `Get-FallbackDispatcherTimeoutMs` em `scripts/Test-InvokeLlmDelegatePanelDispatchSelfTest.ps1` agora extrai os timeouts reais do dispatcher via AST e cobre todos os 6 backends canônicos.

**Gap 2 — `$ContentionKeys` copiado de um CLI para outro envelhece mal [RESOLVIDO em 2026-08-19].** Documentada nota normativa de governança em `xpz-llm-delegate/SKILL.md` estipulando que o conjunto `$ContentionKeys` de cada backend é derivado da inspeção de `--help` da versão instalada de cada CLI e do mapeamento de suas equivalências de flags (ex.: `--print`/`--prompt`, `--mode plan`/`--mode=plan`), mantendo asserção no self-test.

**Casa da mecanização do Gap 1:** a entrada «Centralizar a fonte de verdade do conjunto de backends/adapters (três níveis)» — **nível 3** — implementou o gate `Test-PrePushBackendEnumerationParity.ps1` e absorveu o invariante de integridade estrutural no self-test do dispatcher.

**Direção do Gap 2:** nota normativa no `SKILL.md` de que `$ContentionKeys` se deriva do `--help` da versão instalada.

**Origem:** achados colaterais da re-verificação empírica de 2026-08-16 que levou ao descarte do backend `mimo`. Sobreviveram ao descarte por serem independentes daquele backend — valem para qualquer motor futuro.

### Rastreabilidade

- `3e891510` — commit de resolução (nível 3 da centralização, Gap 1 e Gap 2, 2026-08-19). Texto movido do `999-ideias-pendentes.md` em 2026-12-03.

## Piso de diversidade subconta em provedor agregador — `nvidia/*` sem o tratamento que `antigravity/*` já tem [RESOLVIDO no recorte `nvidia/*` com normalização canônica; limite conhecido mantido para 2 níveis]

- **Importância** — alta (o piso de diversidade é **gate mecânico** da revisão por pares: subcontar família **reprova painel legítimo**, e pode levar o orquestrador a incluir voz desnecessária ou a concluir que não há diversidade quando há).
- **Maturidade** — **resolvido** no recorte `nvidia/*` em 2026-08-19 (implementado colapso do Criador do Modelo com tabela canônica de normalização para evitar falsos-positivos de sub-orgs da NVIDIA contra nomes canônicos); para agregadores de 2 níveis sem criador no path (`ollama-cloud/*`, `opencode-go/*`), formalizada a **Opção (b)** no `15-revisao-por-pares.md` como limite conhecido documentado para proteger os semáforos de concorrência do dispatcher (`-OllamaConcurrency`).

<!-- backend-parity: ignore -->
**O defeito.** O [`15-revisao-por-pares.md`](15-revisao-por-pares.md) define família como **fundação estrutural do modelo** (Criador do Modelo, substantivo #3 da taxonomia) e `Get-LlmDelegateTargetFamily` (`scripts/LlmDelegateTargetFamilySupport.ps1`) já tratava `antigravity/*` como agregador, colapsando no Criador do modelo subjacente (`antigravity/claude-*` → `anthropic`). O provedor **`nvidia` era agregador igual e não recebia esse tratamento**. Medido em 2026-08-16:

```
nvidia/minimaxai/minimax-m3              -> nvidia (anteriormente)
nvidia/z-ai/glm-5.2                      -> nvidia (anteriormente)
nvidia/nvidia/nemotron-3-super-120b-a12b -> nvidia
```

São **três criadores distintos** (MiniMax, Z.ai/GLM, NVIDIA Nemotron). O fix implementou a extração do 2º segmento em `nvidia/<criador>/<modelo>` com normalização canônica central (`deepseek-ai` → `deepseek`, `mistralai` → `mistral`, `qwen` → `alibaba`, `meta-llama`/`facebook` → `meta`, `thudm`/`glm` → `z-ai`, `minimax`/`minimaxai` → `minimaxai`, `moonshotai` → `moonshot`), além de suporte a chaves NVIDIA de 2 níveis (`nemotron-*` → `nvidia`, `llama-*` → `meta`).

**Decisão dos outros agregadores.** Para agregadores de 2 níveis (`opencode-go/*` e `ollama-cloud/*`), adotada a **Opção (b)**: ficam mapeados pelo endpoint de destino, documentados como limite conhecido no `15-revisao-por-pares.md`, preservando a integridade dos semáforos de concorrência no `Invoke-LlmDelegatePanelDispatch.ps1`.

**Cuidado de método:** Provedor de Destino (governança de rede / gate de confidencialidade / semáforo) e Criador do Modelo (independência cognitiva no piso) são eixos formalmente separados na taxonomia dos 4 substantivos. O gate continua soberano e deriva o provedor do prefixo cru, enquanto `Get-LlmDelegateTargetFamily` alimenta o piso de diversidade.

**Origem:** achado ao conferir a lista de revisores preferidos em 2026-08-16, depois de o usuário fixar o critério «diversidade de **linhagem**, não de provedor». Precedente: o mesmo modo de falha já corrigido para `antigravity/*`.

### Rastreabilidade

- `acb26eae` — resolução do recorte `nvidia/*` (2026-08-19); `6ba88bef` — ajuste do fallback de chaves nvidia de 2 níveis. Texto movido do `999-ideias-pendentes.md` em 2026-12-03.

## Medição de durabilidade da contenção do reviewer-ro (opencode) — 2026-08-16 (movida do 999)

- **Durabilidade da contenção — medida em 2026-08-16 (garantia, não gap):** o catch-all `"*": deny` do frontmatter do `reviewer-ro` **absorve permissão que ainda não existia** quando o agente foi escrito. Evidência: entre o opencode **1.17.20** (**62** regras resolvidas) e um fork com superfície bem maior (**204** regras), surgiu a permissão `skill` — inexistente no opencode — e desapareceu `plan_enter`, e ainda assim o allow-set resolveu **idêntico**: `{glob, grep, list, read}` com `external_directory[*] = deny`, com o parser de `agent list` da época e `Resolve-OpenCodeReviewerRoAllowSet` rodando **sem alteração** (na 2.2.5 o parser foi substituído por `Get-OpenCodeReviewerRoBlockFromDebugAgents`, com o mesmo modelo interno). Consequência de desenho: **nunca** trocar o catch-all `"*": deny` por lista explícita de negações — é ele que faz a contenção sobreviver ao CLI ganhar ferramentas novas entre versões. Serve de resposta antecipada a «o `reviewer-ro` ainda contém depois do upgrade?»: contém, **desde que** o catch-all continue lá.

### Rastreabilidade

- `0a7dd4d6` — commit que gravou este texto no `999-ideias-pendentes.md` (descarte do backend mimo; os achados foram preservados por independerem dele). Movido para este arquivo em 2026-12-03. A restrição de desenho permanece no 999.

## Centralização da fonte de verdade dos backends — nível 3 (gate de paridade), 2026-08-19 (movido do 999)

**Nível 3 — gate consultivo derivando do CÓDIGO (RESOLVIDO em 2026-08-19).** Implementado via `scripts/Test-PrePushBackendEnumerationParity.ps1` (+ self-test `scripts/Test-PrePushBackendEnumerationParitySelfTest.ps1` com 9 cenários e exit 0) derivando a verdade do `$AdapterScript` de `scripts/Invoke-LlmDelegatePanelDispatch.ps1`, e integrado no orquestrador mecânico `scripts/Invoke-PrePushMechanicalChecks.ps1`. Sinaliza unidades lógicas que enumerem subconjuntos próprios dos backends sem justificação/marcador de ignore (`<!-- backend-parity: ignore -->`).

**Invariante irmão absorvido no desenho do nível 3 (Gap 1 e Gap 2 resolvidos).** O dispatcher foi saneado promovendo `$AdapterCdCapable` para o topo junto aos demais mapas (`$AdapterScript`, `$ExeParam`, `$ContentionKeys`, `$AdapterDefaultTimeoutSec`), o self-test `Test-InvokeLlmDelegatePanelDispatchSelfTest.ps1` ganhou AST Guard estrito de paridade entre os 5 mapas, `ValidateSet` de autorização e preferidos, e probe dinâmico de timeout; e a governança de `$ContentionKeys` foi documentada em `xpz-llm-delegate/SKILL.md`.

**Arquivos previstos (nível 3)** — novos: `scripts/Test-PrePushBackendEnumerationParity.ps1` + self-test próprio. Alterados: `scripts/Invoke-PrePushMechanicalChecks.ps1` (tabela de gates, execução e objeto `gates` do JSON), `13-revisao-pre-push.md` (dono da rotina: prosa + tabela de gates), `09-inventario-e-rastreabilidade-publica.md` (entrada do script) e `08-guia-para-agente-gpt.md` (bullet do gate). Mais `CHANGELOG` trilíngue.

**Ressalva de desenho do nível 3 (histórico).** O `newTokenPropagation` já emitia candidatas consultivas por rodada. O gate novo de backend enumeration parity foi desenhado com parser de unidades lógicas (parágrafos, itens de lista, blocos), exclusão de Domínio B (`Cursor`), suporte a marcadores `<!-- backend-parity: ignore -->` / `# backend-parity: ignore` e validação estrita com saldo zero de findings no baseline.

### Rastreabilidade

- `3e891510` — commit que materializou o nível 3 da centralização (gate, self-test e integração). Texto movido do `999-ideias-pendentes.md` em 2026-12-03.

## Centralização da fonte de verdade dos backends — nível 1 (eliminar contagens numéricas), 2026-08-06 (movido do 999)

**Nível 1 — eliminar contagens numéricas (FEITO em 2026-08-06).** A contagem quase nunca acrescenta informação e é a forma mais traiçoeira de defasagem. Corrigidas por **remoção**, não por atualização, **inclusive as que ainda estavam certas** — contagem correta hoje é bomba-relógio no próximo backend, e o custo de removê-la é zero:

- `xpz-llm-delegate/SKILL.md` — «Há **seis** motores de delegação» → «Os motores de delegação (backends) ativos são»; «nos **quatro** não-opencode» → «nos não-opencode listados acima». Os identificadores `#1`..`#6` **permanecem**: são identidade estável de cada backend (citada em todo o repo como «backend #6»), não contagem do conjunto.
- `scripts/Test-LlmDelegateStdinHandlingSelfTest.ps1` — cabeçalho da seção (D) e o texto sobre stdin-based/argument-based passam a referir a lista `$messagePathAdapters`, sem número.
- <!-- backend-parity: ignore --> `09-inventario-e-rastreabilidade-publica.md` — «nos **7** adapters Codex/…/Antigravity» → «nos adapters Codex/…/Antigravity» (a lista completa já está na própria frase; o número era redundante).
- `999` (entrada do `mimo`) — «os **6** backends atuais» → «os backends atuais». *(Aquela entrada foi **descartada** em 2026-08-16 e migrada para `998-ideias-descartadas-e-porque.md`; o item permanece aqui como registro do que o nível 1 corrigiu, não como ponteiro para frente viva.)*

- `999` (origem da varredura do Achado D) — «nenhum dos **cinco**» → «nenhum deles». Este sobreviveu a **duas** passadas de limpeza e foi achado por revisão externa; ver as lições de instrumento abaixo.

Regra derivada: **não introduzir contagem de backends/adapters em prosa; referir a lista.** Fora do escopo por serem registro imutável: `CHANGELOG`, `historico/` e documentos de design congelados (ex.: `opencode-reviewer-ro-least-privilege-design.md`, que fala de «4 backends» porque eram quatro quando foi escrito).

**Duas lições de INSTRUMENTO — insumo direto para o v1 do nível 3 (medidas em 2026-08-06).** A varredura por contagem falhou duas vezes seguidas na **mesma linha** (`999`, origem do Achado D), por defeitos do buscador, não por ausência de busca:

1. **Uma ocorrência por linha mascara as demais.** O script parava no primeiro padrão que casasse. A linha começa com «frente **dos 4** achados» (nome próprio de uma frente histórica); o buscador reportou esse trecho, a triagem o classificou como falso positivo e **descartou a linha inteira** — onde, mais adiante, estava a contagem real. Corolário para o gate: reportar **todas** as ocorrências por linha, nunca a primeira.
2. **Marcação markdown quebra o casamento.** O texto era `nenhum dos **cinco**`; exigir `\s+` entre a preposição e o número não casa por causa do negrito. Mesmo modo de falha já registrado para crases em regex de identificador. Corolário: o separador do gate precisa tolerar `*`, `_` e `` ` `` entre as peças.

Ambas se somam à causa já registrada (truncar a linha em N chars para triar rápido). As três são a mesma doença: **reduzir a evidência antes de triá-la**. Um gate que reincida em qualquer uma delas produz falso negativo com cara de varredura limpa — pior que não ter gate.

### Rastreabilidade

- `9c8570da` — commit que gravou o nível 1 no `999-ideias-pendentes.md`. Texto movido para este arquivo em 2026-12-03; a regra derivada permanece no 999.
