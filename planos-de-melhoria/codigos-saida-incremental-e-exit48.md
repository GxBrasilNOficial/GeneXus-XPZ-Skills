# Revisão dos códigos de saída 45–49 e separação do `exit 48` no fluxo incremental

- **Natureza:** plano de investigação (não normativo; não autoriza renumeração ou mudança de contrato nos scripts sem aprovação explícita).
- **Estado:** em planejamento inicial (mitigação documental/validação da Opção A aplicada no catálogo; renumeração e separação semântica ainda não iniciadas).
- **Última revisão:** 2026-12-30.
- **Próximo passo concreto:** mapear todos os consumidores, testes, docs e wrappers locais que leem `exit 17` e `45–49` no fluxo incremental/listagem antes de propor uma faixa dedicada e um plano de migração.

## Objetivo e fronteira

Avaliar se vale eliminar a sobrecarga semântica dos códigos `45–49` em [`scripts/Invoke-GeneXusIncrementalSync.ps1`](../scripts/Invoke-GeneXusIncrementalSync.ps1) e separar o uso de `exit 48` em [`scripts/Invoke-GeneXusKbListObjects.ps1`](../scripts/Invoke-GeneXusKbListObjects.ps1) e [`scripts/Invoke-GeneXusIncrementalSync.ps1`](../scripts/Invoke-GeneXusIncrementalSync.ps1) da definição histórica de **Categoria B** em [`scripts/msbuild-exit-codes.catalog.json`](../scripts/msbuild-exit-codes.catalog.json).

Fora do escopo desta etapa:

- Alterar códigos de saída em runtime nos scripts existentes.
- Alterar o comportamento de **Categoria B** nos wrappers clássicos (`BuildAll`, `SpecifyGenerate`, `Export`, `Import`, `Preview`).

## Situação atual (após Opção A)

A Opção A foi aplicada para fechar o Gap 5 sem quebrar compatibilidade:

- `exit 17` foi registrado em [`scripts/msbuild-exit-codes.catalog.json`](../scripts/msbuild-exit-codes.catalog.json) para `csc.exe 4.x (x86)` ausente em `Invoke-GeneXusKbListObjects.ps1`.
- `Invoke-GeneXusKbListObjects.ps1` e `Invoke-GeneXusIncrementalSync.ps1` foram adicionados a `wrappers[]`, `variants[]` (`45`, `47`, `48`, `49`) e `causes[]` (`46`) do catálogo, além de `50`.
- Ambos passaram a integrar `$wrapperScanList` em [`scripts/Test-MsBuildExitCodesCatalog.ps1`](../scripts/Test-MsBuildExitCodesCatalog.ps1), evitando novos códigos não catalogados.

O que **continua em aberto** (motivo deste plano): os números `45–49` ainda se sobrepõem semanticamente à família `BuildAll`/`SpecifyGenerate`, e `exit 48` ainda concentra três significados distintos (Categoria B, JSON bruto ausente na listagem e falha de etapa no orquestrador incremental).

## Dados coletados (estado em 2026-12-30)

### 1. Sobrecarga semântica em `Invoke-GeneXusIncrementalSync.ps1`

Leitura direta de [`scripts/Invoke-GeneXusIncrementalSync.ps1`](../scripts/Invoke-GeneXusIncrementalSync.ps1) mostra o agrupamento atual de `exitCode` por `stage`:

| `exitCode` | Significado clássico no catálogo | Estágios (`stage`) usados em `Invoke-GeneXusIncrementalSync.ps1` |
| --- | --- | --- |
| `45` | `BuildAll`: erro de compilação | `sync-state-corrupted`, `sync-state-invalid`, `bootstrap-export-all-not-implemented`, `sync-state-missing`, `bootstrap-timestamp-missing-offset`, `bootstrap-timestamp-in-future`, `kb-identity-mismatch`, `physical-kb-changed`, `timestamp-regression-detected`, `index-unavailable-for-rename-check` |
| `46` | Política / pré-condição antes do MSBuild | `log-path-collides-sync-state`, `protected-path-blocked`, `sync-busy`, `inbox-missing`, `pending-attempt-exists`, `pending-attempt-not-resumable`, `pending-attempt-sha256-mismatch`, `inbox-not-empty` |
| `47` | Cancelamento interativo do usuário | `pending-renames-lock`, `rename-detected-locked` |
| `48` | Categoria B (`error:` / tipos rejeitados com MSBuild `0`) | `window-unstable-on-recheck`, `export-exception-before-publish`, `export-or-publish-failed`, `pre-sync-xpz-missing`, `pre-sync-sha256-mismatch`, `sync-failed-without-report`, `sync-receipt-not-clean`, `index-rebuild-failed`, `index-metadata-check-failed`, `index-source-mask-unknown`, `index-source-mask-degraded`, `archive-sha256-mismatch`, `archive-dir-missing`, `archive-target-exists`, `archive-post-move-sha256-mismatch` |
| `49` | `web\bin` desatualizado após build | `unresolved-eligibility` |
| `50` | `-LogPath` é diretório existente | mesmo significado canônico (`GeneXusMsBuildLogPathSupport.ps1`) |
| `90` | Falha interna não classificada | mesmo significado canônico |

### 2. Problema específico do `exit 48`

No catálogo original, `exit 48` representa exclusivamente **Categoria B**: o MSBuild retornou `0`, mas o log contém `error:` ou tipos rejeitados mascarados (exceto o caso conhecido do compressor de estáticos no `BuildAll`).

Nos scripts novos, `48` passou a ser emitido também em dois contextos sem relação com inspeção de log Categoria B:

1. **Listagem** ([`scripts/Invoke-GeneXusKbListObjects.ps1`](../scripts/Invoke-GeneXusKbListObjects.ps1), linhas 568–572): quando `msBuildExitCode == 0`, mas o arquivo JSON bruto esperado (`$rawObjectsJsonPath`) não foi criado em disco. É análogo estruturalmente a `exit 32` (`update-file-missing` no import) ou `exit 42` (`export-xpz-ausente` no export).
2. **Orquestrador incremental** ([`scripts/Invoke-GeneXusIncrementalSync.ps1`](../scripts/Invoke-GeneXusIncrementalSync.ps1)): usado como guarda-chuva para falhas de exportação, materialização, rebuild/máscara do índice, janela instável na rechecagem e arquivamento.

Observação adicional já vista na mesma leitura: quando `msBuildExitCode != 0` em `Invoke-GeneXusKbListObjects.ps1`, o script devolve o código bruto do MSBuild diretamente (o que pode emitir um número não catalogado em runtime, ainda que não apareça como literal no `.ps1`).

## O que precisa ser pesquisado e planejado antes de implementar

1. **Inventário completo de referências:** buscar `exit 45`, `46`, `47`, `48`, `49` e `17` em `xpz-sync/SKILL.md`, `10-base-operacional-msbuild-headless.md`, `08-guia-para-agente-gpt.md`, `09-inventario-e-rastreabilidade-publica.md`, `CHANGELOG.md`, `scripts/Test-*.ps1` e moldes de `xpz-kb-parallel-setup/examples/`.
2. **Faixa livre e convenção:** verificar no catálogo quais faixas numéricas estão livres (ex.: `60–69` ou `80–89`) e decidir se vale reservar:
   - um código próprio para `list-objects-json-missing` (separando de `48` Categoria B);
   - uma faixa própria para o orquestrador incremental (substituindo `45–49`), mantendo `46` apenas onde for política comum ou separando tudo.
3. **Estratégia de compatibilidade:** avaliar se uma eventual troca deve ser:
   - mudança direta em versão/commit único (se o único consumidor for o ecossistema local do repositório); ou
   - período de transição documentado (considerando pastas paralelas com wrappers já auditados e eventual impacto em `AUDIT_REQUIRED`).
4. **Custo × benefício:** confirmar se o ganho real (menos ruído ao ler um `exitCode` isolado) justifica o custo de atualizar docs, testes e memória operacional já validada em duas KBs reais, versus manter `(exitCode, stage)` como contrato definitivo.
5. **Conferência de `msBuildExitCode != 0` na listagem:** decidir se `Invoke-GeneXusKbListObjects.ps1` deve continuar repassando o código bruto do MSBuild ou reclassificar para um código catalogado (como `31` ou `41` nos demais wrappers).

## Decisões em aberto

- **Renumerar `45–49` no incremental ou manter definitivamente com `variants[]` + `stage`?**
- **Separar `list-objects-json-missing` de `exit 48` (Categoria B)?**
- **Reclassificar `msBuildExitCode != 0` na listagem em vez de propagar o código bruto?**

## Referências

- [`scripts/msbuild-exit-codes.catalog.json`](../scripts/msbuild-exit-codes.catalog.json)
- [`scripts/Test-MsBuildExitCodesCatalog.ps1`](../scripts/Test-MsBuildExitCodesCatalog.ps1)
- [`scripts/Invoke-GeneXusKbListObjects.ps1`](../scripts/Invoke-GeneXusKbListObjects.ps1)
- [`scripts/Invoke-GeneXusIncrementalSync.ps1`](../scripts/Invoke-GeneXusIncrementalSync.ps1)
- [`xpz-sync/SKILL.md`](../xpz-sync/SKILL.md)
- [`10-base-operacional-msbuild-headless.md`](../10-base-operacional-msbuild-headless.md)
