# Exportação incremental e retomada da sincronização XPZ

> **Natureza:** plano de trabalho (v2, pós-triagem da revisão por pares de 2026-12-28/29), não normativo. Revalidar premissas e evidências antes da implementação; prevalecem os documentos normativos atuais e os resultados reproduzíveis.

**Estado:** **v2 consolidada em 2026-12-29** após triagem ponto a ponto da revisão por pares (5/5 famílias: `google`, `openai`, `anthropic`, `opencode-go`, `xai`). **Pendente de decisão humana:** re-submeter a v2 ao painel ou congelar o design em papel e migrar para implementação/testes.

**Objetivo:** permitir que o agente sincronize com o acervo os **objetos criados e alterados na versão principal da KB cujo `Timestamp` avançou** desde o último corte confirmado (mais os consumidores detectados em caso de rename). Exclusões e arquivos órfãos de rename continuam fora do escopo incremental automático, exigindo reconciliação/snapshot completo periódico.

**Próximo passo:** (1) executar a prova ponta a ponta da Rodada 2 (fonte C#, cache local, `Invoke-GeneXusKbListObjects.ps1`, correção de `LIKE %nome%` em `Query-KbIntelligenceIndex.py`, geração de XPZ real com `;` e `-DependencyType "None" -ReferenceType "None"`, e testes para encolher a lista de `unverified`); (2) testar import com `lastUpdate` antigo sobre objeto **já existente** no acervo e medir `Timestamp` dos consumidores após rename na IDE; (3) só então implementar a orquestração da Rodada 3 (`Invoke-GeneXusIncrementalSync.ps1` + `sync-state.json`). Aplicam-se as regras de autorização do [AGENTS.md desta pasta](AGENTS.md).

## O que já se sabe

- A [base operacional MSBuild](../10-base-operacional-msbuild-headless.md) registra que a IDE tem seleção de objetos modificados após data e hora. Na instalação ensaiada, a propriedade `ExportAtTimestamp` existia na task `Export`, mas a chamada falhou mesmo com uma data aceita pelo MSBuild. A exportação por lista nominal produziu o recorte esperado no ensaio.
- A entrada [Seleção temporal de objetos salvos para exportação incremental](../999-ideias-pendentes.md#seleção-temporal-de-objetos-salvos-para-exportação-incremental) registra a observação de `LastUpdate` no plugin FBGxBrain via SDK Artech. (O texto do `999` permanece como índice da ideia e será alinhado quando o contrato normativo for promovido.)
- Em uma exportação real no GeneXus 18, a lista de três pares `Tipo:Nome` separada por vírgula produziu um XPZ com apenas um objeto e retorno zero. O exportador agora converte array e lista por vírgula para `;` antes da pré-validação, da task e do inventário (há self-tests; falta repetir a prova com a task `Export` real).
- A [xpz-sync](../xpz-sync/SKILL.md) documenta a entrada de XPZ e o arquivamento após sucesso (`ARCHIVE_STATUS`). O sync oficial inclui a atualização do acervo e do índice KbIntelligence. Falha no índice pode ocorrer depois da materialização dos XMLs e deixa o fluxo incompleto.
- Em 2026-12-27, em uma KB real, o pedido «exporte da KB os domínios» foi atendido com a lista de 51 domínios do índice (base de 2026-11-03). Um domínio criado depois daquele sync ficaria fora sem aviso. A seleção feita na própria KB fecha essa lacuna.

## Autorização da KB de ensaio e resíduos temporários

- **Autorização explícita (2026-12-28):** o usuário autorizou explicitamente nesta conversa o uso da pasta paralela `C:\Dev\Prod\Gx_wsEducacaoSpTeste` (KB `C:\KBs\wsEducacaoSpTeste`) para os ensaios da versão provisória. Isso não altera a regra global de que `C:\Dev\Prod\*` é tratado como produção em qualquer outra frente.
- **Resíduos criados nesta sessão (a remover no fechamento dos testes da Rodada 2/3):**
  - `Domain:domainProbeTmp4Renamed` (GUID `9d3fa72d-af41-45af-a4b4-58297f7bfdf0`, `Timestamp = 2026-12-29T00:42:07Z`)
  - `Domain:domainProbeOldLu` (GUID `ab09d18f-e55a-458e-9c09-579c9b6cc2e5`, `Timestamp = 2026-12-29T01:26:36Z`)
  - Pastas de frente `ObjetosGeradosParaImportacaoNaKbNoGenexus\ProbeTmp4_9d3fa72d_20261228` e `ProbeOldLu_ab09d18f_20261228` (e respectivos pacotes `*.import_file.xml`).

## Rodada 2 — Selecionar e exportar com corte informado

**Decisão aprovada (2026-12-28):** seguir pela **rota A** (DLL dedicada com task MSBuild somente leitura, via SDK Artech), em vez de plugin/MCP (rota B) ou SQL direto em `GX_KB_*` (rota C). A rota A alinha-se ao fluxo headless já adotado pelas skills, usa o SDK oficial e mantém portabilidade entre harnesses.

### Evidências medidas na versão provisória (2026-12-28)

Protótipo temporário fora do repositório (`ListChangedObjectsProbe`, herdando de `Artech.MsBuild.Common.ArtechTask`, compilado com `csc.exe` 4.x contra `GeneXus18` 18.0.15.188745 e executado via `MSBuild.exe` `v4.0.30319` com `Architecture="x86"`). Somente leitura na execução da task, sem SQL direto em `GX_KB_*`.

- **Compilação e carregamento:** compilou sem erros/avisos referenciando `Artech.Architecture.Common`, `Artech.Architecture.Interfaces`, `Artech.Common.Properties`, `Artech.MsBuild.Common`, `Artech.Udm.Framework`, `Microsoft.Build.Framework` e `Microsoft.Build.Utilities.v4.0`. Carregou com `<UsingTask ... Architecture="x86" />` junto de `Genexus.Tasks.targets`, reaproveitando `this.KB` de `OpenKnowledgeBase` e encerrando com `CloseKnowledgeBase`.
- **Desempenho na KB `wsEducacaoSpTeste`:** `1.620` objetos na v0.1 (`2.846 ms` de varredura; `11,01 s` total no MSBuild); `1.621` na v0.4/v0.5 após criação do domínio de teste; `1.622` após `domainProbeOldLu`.
- **Os `7` objetos com `LastUpdate.Kind = Unspecified`:** todos tinham `lastUpdate = 0001-01-01T00:00:00.0000000` (`ticks = 0`) e `userName = "GeneXus"` (objetos embutidos/padrão nunca salvos por usuário: `GeneXus.BarcodeType`, `GeneXus.CommonCallTarget`, `GeneXus.SD.Media.MediaMetadataKey`, `GeneXus.SD.Media.MediaStreamType`, `GeneXus.Common.RuntimeEnvironment`, `GeneXus.SD.Media.AudioRecorder` e idioma `Portuguese`). Todos os `1.613` objetos com data real retornaram `DateTime.Kind = Utc`.
- **Tipos do SDK vs catálogo:** o JSON [`scripts/gx-object-type-catalog.json`](../scripts/gx-object-type-catalog.json) é **indexado por nome canônico**, com `objectTypeGuid` como campo (a busca reversa por GUID é feita por `scripts/GeneXusObjectTypeCatalogSupport.ps1`). Nos `29` pares `(TypeName, TypeGuid)` da `wsEducacaoSpTeste`, divergências de nome batem pelo GUID (`WorkWith` → `WorkWithForWeb` com `exportTaskLabel: "WorkWith"`; `Category` → `Module`; `Module` → `PackagedModule`; `Group` → `SubTypeGroup`; `DataStoreCategory` → `DataStore`; `GeneratorCategory` → `Generator`; `Pattern Settings` → `PatternSettings`; `Attribute` → `rootKind: "Attribute"` com `objectTypeGuid: null`). Apenas `2` tipos do SDK não existem no catálogo: `Index` (`9e750647-3679-0000-0100-2529de263960`, `34` objetos) e `MissingKBObject` (`497c0353-2904-4b7e-8711-d0ca41ac4460`, `1` objeto).
- **`WebComponent` vs `WebPanel` (e `MasterPage`):** os três `TypeName` do SDK (`WebPanel`: `77`, `WebComponent`: `22`, `MasterPage`: `3`) compartilham o `TypeGuid` `c9584656-94b6-4ccd-890f-332d11fc2c25`. A base documental classifica esse GUID exclusivamente como `WebPanel` (`WEB_COMP` é propriedade, não tipo separado). A exportação real de `WebComponent`/`MasterPage` via `WebPanel:Nome` ainda precisa ser provada (ver lista `unverified`).
- **Ensaios do item 4 (`domainProbeTmp4`, GUID `9d3fa72d-af41-45af-a4b4-58297f7bfdf0`):**
  - *4.1 (criação via import):* pacote com `lastUpdate = 2026-12-29T00:18:44Z`, importado às `00:27:17Z` → na KB ficou `00:18:44Z` (`Utc`). O `Import` **preserva o `lastUpdate` do pacote**.
  - *4.2 (edição via import):* avançou exatamente para `2026-12-29T00:30:00Z` (`Utc`).
  - *4.3 (rename via import e via IDE):* via import (mesmo GUID, `domainProbeTmp4Ren`, `00:35:00Z`) atualizou sem duplicar (com aviso de dependência temporal pois `21:35 -03:00` > `21:33 -03:00`); via IDE (`domainProbeTmp4Renamed`, salvo às `21:42 -03:00`) atualizou sem duplicar e gravou `2026-12-29T00:42:07Z` (**salvamento na IDE grava `UtcNow`**).
  - *4.4 (não salvo com IDE aberta):* abriu a KB sem lock (`10,01 s`, `0` erros, `0` avisos) e manteve o último valor salvo (`00:35:00Z`).
  - *4.5 (bordas de `LastUpdateInicio`/`LastUpdateFim`):* `6` cenários inclusivos (`>=`/`<=`) com `T = 2026-12-29T00:35:00Z` numa única abertura da KB (`17,51 s`), todos exatos (`b1=1`, `b2=0`, `b3=1614`, `b4=1613`, `b5=1`, `b6=1614`).
  - *4.6 (comparação com a IDE, `After Date/time = 25/12/2026 00:03`):* IDE (horário local `-03:00`) e DLL (`LastUpdateInicio = 2026-12-25T00:03:00-03:00` → `03:03:00Z`) retornaram os mesmos `4` objetos (`domainProbeTmp4Renamed`, `domainTest3`, `domainTest1`, `procProbeB120_Opt1B`). Na tela `Export Objects`, a IDE puxou `3` SDTs extras por referência. (Borda exata de empate da IDE não foi exercitada.)
- **Medição das 4 propriedades `DateTime` de `KBObject` (`v0.4` e `v0.5`):**
  - Reflexão encontrou `4` propriedades (`LastUpdate`, `Timestamp`, `LastCommitedDate`, `VersionDate`); não existe `ImportDate` em `KBObject`.
  - Contagem real (`> 0001-01-01`) na `wsEducacaoSpTeste` (`1.621` objetos antes de `domainProbeOldLu`): `LastUpdate = 1.614`, `Timestamp = 1.621` (`100%` `Utc`), `LastCommitedDate = 0`, `VersionDate = 0`.
  - `Timestamp` vs `LastUpdate`: `Timestamp == LastUpdate` em `606`; `Timestamp > LastUpdate` em `993` (`61,5%`, diferenças de anos em objetos importados/K2BTools/ExternalObjects); `Timestamp < LastUpdate` em `15` (`-5 s` a `-42 s`, `14` `Gx00*` e `ProdutoApi` — detalhe a acompanhar).
  - Prova de `Import` com `lastUpdate` antigo (`domainProbeOldLu`, `lastUpdate = 2026-12-27T12:00:00Z`, importado às `2026-12-29T01:26:35Z`): ficou `lastUpdate = 2026-12-27T12:00:00Z` e `timestamp = 2026-12-29T01:26:36Z` (`+134.796 s`).
  - **Leitura:** `LastUpdate` é a data lógica/de autoria (`Modified Date`); `Timestamp` é a última gravação local na KB (save *ou* import).

### Contrato definitivo da DLL e wrapper (v2 — aprovado)

1. **Filtros de data (opcionais, inclusivos, RFC 3339 com fuso explícito):**
   - `LastUpdateInicio` (`>=`) / `LastUpdateFim` (`<=`) e `TimestampInicio` (`>=`) / `TimestampFim` (`<=`).
   - Rejeitar datas sem fuso explícito ou janela invertida (`Inicio > Fim`).
   - Quando ambos os pares forem informados, combinar por **interseção (`AND`)**.
   - Quando os quatro estiverem vazios, listar **todos** os objetos da KB.
   - Os `7` objetos com `LastUpdate == 0001-01-01` ficam fora de filtros `LastUpdate*`, mas entram normalmente nos filtros `Timestamp*`.
   - O JSON sempre devolve ambos (`lastUpdate`, `lastUpdateKind`, `timestamp`, `timestampKind`).
2. **Filtros adicionais da IDE (opcionais):** `Type` (`typeGuid`/`sdkTypeName`; no wrapper, também nome canônico do catálogo), `Module` (nome ou GUID) e `Pattern` (substring case-insensitive no nome do objeto). *(Implementação e validação empírica pendentes na entrega da Rodada 2.)*
3. **Cabeçalho de identidade da KB no JSON:** devolver `kbName`, `kbGuid`, `versionGuid`, `activeVersion`, `activeEnvironment` (apenas diagnóstico informativo) e contagens.
4. **Classificação de elegibilidade por item no wrapper (Ponto 2 — Opção A):**
   - A DLL devolve metadados brutos (`name`, `qualifiedName`, `guid`, `typeGuid`, `sdkTypeName`, `module`, `lastUpdate`, `lastUpdateKind`, `timestamp`, `timestampKind`, `userName`).
   - O wrapper resolve o tipo canônico e `exportTaskLabel` via [`scripts/gx-object-type-catalog.json`](../scripts/gx-object-type-catalog.json) (+ override local da pasta paralela) e atribui **`exportEligibility`**:
     - `exportable`: tipo no catálogo com `rootKind = Object` e fora das listas inconclusivas/só-por-nome de [`10a`](../10a-gx-export-task-labels.md) → preenche `exportObjectListItem`.
     - `non_exportable`: `Index`, `MissingKBObject` e `RootModule` (virtual) → omitido de `-ObjectList`, **não** bloqueia o corte.
     - `unverified`: tipos inconclusos (`DataStore`, `PatternSettings`), só-por-nome (`CategoryDiagram`, `Dashboard`, `DeploymentUnit`, `Generator`, `Module`, `PackagedModule`, `Panel`, `SubTypeGroup`), `Attribute` (`objectTypeGuid: null`) ou GUID novo fora do catálogo → **não** entra automaticamente em `-ObjectList`; na Rodada 3, **mantém o corte anterior** até decisão humana ou prova real.
   - **Prioridade de testes:** rodar provas reais para encolher a lista de `unverified` (começando por `WebComponent`/`MasterPage` → `WebPanel:Nome`, `Attribute:Nome` e os `sdkTypeName` divergentes).
5. **Distribuição, compilação e invariantes MSBuild:**
   - Versionar **apenas o código-fonte C#** no repositório (sem `.dll` binária no Git), em pasta dedicada sob `scripts/` (nome final a confirmar na implementação).
   - Cache local fora do repositório e de `C:\Program Files (x86)`: `%LOCALAPPDATA%\GeneXus-XPZ-Skills\msbuild-tasks\<hash-cs>-<versao-gx>\`.
   - Compilação com `csc.exe` do .NET Framework 4.x e `/platform:x86`, com escrita atômica. Chave do cache = **hash do `.cs` + caminho/versão/timestamp das DLLs Artech referenciadas**.
   - Verificação obrigatória do `csc.exe` 4.x em **`Test-GeneXusMsBuildSetup.ps1`** (não obrigatória em `xpz-skills-setup`, que só emite aviso informativo opcional).
   - O wrapper `Invoke-GeneXusKbListObjects.ps1` **reusa as invariantes da trilha MSBuild**: `Test-GeneXusMsBuildSetup.ps1`, bloqueio de concorrência (`Test-GeneXusMsBuildKbConcurrency.ps1`, exit 46), `/nodeReuse:false`, `WorkingDirectory` e logs fora de `Program Files (x86)`, e filtro de ruído de `stderr`.
6. **Integração com `Invoke-GeneXusXpzExport.ps1` (Ponto 3 — Opção A):**
   - Script `Invoke-GeneXusKbListObjects.ps1` permanece separado e somente leitura; a exportação segue via `Invoke-GeneXusXpzExport.ps1`.
   - Export incremental usa obrigatoriamente **`-DependencyType "None" -ReferenceType "None"`**.
   - Antes de acionar `xpz-sync`, validar obrigatoriamente **`syncPublication.published == true`** (pois `-PublishForSync` recusado mantém `exitCode=0`).
   - **Corrigir `Query-KbIntelligenceIndex.py`** para trocar a busca de preflight `LIKE %nome%` por **nome exato** (evitando falso bloqueio de objeto novo legítimo por substring, exit 35). O inventário pós-export (por GUID e tipo) segue como autoridade final.
   - **Caixa de entrada limpa:** se já houver outro XPZ em `XpzExportadosParaSincronizacao`, a rodada automática para e avisa antes de publicar/sincronizar.

### Critérios de aceite da Rodada 2 (antes da Rodada 3)

1. Gerar um XPZ real pela lista temporal com `;` e `-DependencyType "None" -ReferenceType "None"`, com inventário conferido.
2. Medir bordas inclusivas (`>=` / `<=`) de `TimestampInicio` e `TimestampFim`.
3. Testar `Import` com `lastUpdate` antigo **sobre um objeto já existente no acervo** (confirmar `skipped-older-lastUpdate` e comportamento de `ARCHIVE_STATUS`).
4. Medir o `Timestamp` dos consumidores após rename de `Domain` na IDE.
5. Validar os filtros opcionais `Type`, `Module` e `Pattern` e começar a encolher a lista de `unverified`.

## Rodada 3 — Retomar do último corte confirmado

Script orquestrador dedicado (ex.: `Invoke-GeneXusIncrementalSync.ps1`), com **trava única** cobrindo leitura do corte → seleção → export → publicação → sync → gravação do corte.

### Decisões aprovadas da Rodada 3 (v2)

1. **Critério temporal do corte automático:** **`Timestamp`** (`TimestampInicio` / `TimestampFim`, `Utc`), pressupondo relógios sincronizados entre máquinas que gravem na mesma KB.
2. **Somente a versão principal da KB:** aceitar apenas a versão principal/tronco de trabalho (em geral com o mesmo nome da KB). `activeEnvironment` não entra na chave do corte (objetos de design são comuns a todos os environments).
3. **Arquivo `sync-state.json` (versionado no Git, sem histórico):**
   - Localizado na raiz da pasta paralela, gravado atomicamente via `XpzAtomicTextWriteSupport.ps1`.
   - Chave **`(kbGuid, versionGuid)`**, contendo apenas o estado atual (`lastConfirmedTimestampUtc`, `lastPackageName`, `lastPackageSha256`, `lastObjectCount`, `updatedAtUtc`).
   - `XpzJaSincronizados` permanece no `.gitignore` (evita inflar o repositório Git com binários ZIP).
   - **Bootstrap explícito:** o primeiro corte nasce apenas de corte informado pelo usuário ou de export/sync **full** com `TimestampFim` fixado **antes** do export. Arquivo ausente, corrompido ou de outra KB/versão **recusa** o modo automático (nunca usa `last_xpz_materialization_run_at`, que avança em sync parcial).
4. **Avanço estrito do corte (fail-closed — Ponto 1, Opção A):** só avança `lastConfirmedTimestampUtc` quando **todas** as condições passarem:
   - `ARCHIVE_STATUS == "archived"`;
   - índice reconstruído sem degradação (`source_mask_degraded == false`);
   - **zero** itens esperados ausentes;
   - **zero** itens `skipped-older-lastUpdate`;
   - **zero** itens `unverified` pendentes na janela.
   Qualquer exceção (inclusive `awaiting-decision`) **mantém o corte anterior** e pede decisão humana.
5. **Empates e janela vazia:** repetir exatamente o segundo do corte anterior (`>=`) na execução seguinte (re-sync de objeto igual é `unchanged`). Em janela vazia (`0` objetos), avançar o corte para `TimestampFim` sem gerar XPZ (com registro explícito no log).
6. **Sync/export manual:** **não avança** o corte automático.
7. **Detecção de rename e consumidores (Ponto 4 — Opção A + extensão):** comparar `(guid, name)` da listagem da KB com o acervo/índice; ao detectar mudança de nome, solicitar também a exportação dos consumidores do objeto renomeado (via `who-uses` quando `queryableByKbIntelligence = true`). Exclusões e remoção de arquivos órfãos ficam fora do escopo automático (reconciliação/snapshot completo futuro).
8. **Falha parcial / alterações concorrentes:** falha em qualquer etapa mantém o corte anterior; como `TimestampFim` é fixado antes da seleção, alterações feitas durante a execução entram na rodada seguinte.

## Skills responsáveis e alinhamento documental

Não é necessário criar uma skill nova:

- **`xpz-msbuild-import-export`** (Rodada 2): orienta `Invoke-GeneXusKbListObjects.ps1`, `exportEligibility`, `LastUpdate` vs `Timestamp`, `-DependencyType "None" -ReferenceType "None"`, `syncPublication.published == true` e encadeamento com `Invoke-GeneXusXpzExport.ps1`.
- **`xpz-sync`** (Rodada 3): orienta o ciclo completo de retomada incremental, `sync-state.json`, avanço estrito (`ARCHIVE_STATUS == "archived"`, zero `skipped-older-lastUpdate`), detecção de rename/consumidores, janela vazia, empate (`>=`) e não avanço por sync manual.
- **`xpz-kb-parallel-setup`:** inclui `sync-state.json` (versionado na raiz) no contrato/auditoria da pasta paralela e mantém `XpzJaSincronizados` no `.gitignore`.
- **`xpz-skills-setup`:** apenas aviso informativo opcional sobre `csc.exe` 4.x (sem assumir `GeneXusDir` nem compilar).
- **`Test-GeneXusMsBuildSetup.ps1`:** verificação obrigatória de `csc.exe` 4.x para a trilha MSBuild.
- **Base compartilhada:** atualizar a conclusão normativa do filtro de data em `10-base-operacional-msbuild-headless.md`, `02-regras-operacionais-e-runtime.md`, `09-inventario-e-rastreabilidade-publica.md`, `08-guia-para-agente-gpt.md`, `CHANGELOG.md` e `README.md` (trilíngue).

## Pastas de entrada e destino de XPZ consumidos

Decidido e implementado em 2026-12-27: `XpzExportadosParaSincronizacao` é a entrada única, para IDE e MSBuild, e `XpzJaSincronizados` guarda os XPZ já consumidos (ignorados no Git). O sync arquiva o pacote depois da materialização e do índice. O contrato está na [xpz-sync](../xpz-sync/SKILL.md) (Ciclo do XPZ), a migração na [xpz-kb-parallel-setup](../xpz-kb-parallel-setup/SKILL.md) e a publicação do MSBuild na [xpz-msbuild-import-export](../xpz-msbuild-import-export/SKILL.md).

Provado em KB real em 2026-12-27:

- migração de uma pasta existente, com 10 XPZ preservados;
- export seletivo do MSBuild com `-PublishForSync`, seguido de sync, índice reconstruído e arquivamento com o mesmo SHA-256. Os 51 objetos já estavam iguais ao acervo, então criação e atualização não foram exercitadas.

Provado na mesma KB em 2026-12-28:

- export da IDE com três domínios, seguido de sync: um criado, um atualizado e um já igual ao acervo. O índice passou de 51 para 52 domínios e o pacote foi arquivado com o mesmo SHA-256.

Falta provar em KB real: a retomada após falha e o [monitor de XPZ](../xpz-daemon/SKILL.md).
