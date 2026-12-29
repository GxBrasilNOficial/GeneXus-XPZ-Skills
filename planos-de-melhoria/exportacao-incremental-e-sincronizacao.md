# Exportação incremental e retomada da sincronização XPZ

> **Natureza:** plano de trabalho (**v3**, pós-triagem das rodadas 1 e 2 da revisão por pares em 2026-12-28/29), não normativo. Revalidar premissas e evidências antes da implementação; prevalecem os documentos normativos atuais e os resultados reproduzíveis.

**Estado:** **v3 consolidada em 2026-12-29**, incorporando os ajustes reais apontados nas 2 primeiras rodadas (5/5 famílias: `google`, `openai`, `anthropic`, `opencode-go`, `xai`). **Submetida à 3ª rodada** de revisão por pares.

**Objetivo:** permitir que o agente sincronize com o acervo os **objetos criados e alterados na versão principal da KB cujo `Timestamp` avançou** desde o último corte confirmado (mais os consumidores detectados em caso de rename). Exclusões e arquivos órfãos de rename ficam fora do escopo incremental automático (reconciliação/snapshot completo periódico).

**Próximo passo:** (1) implementar e provar a Rodada 2 (fonte C#, cache local, `Invoke-GeneXusKbListObjects.ps1`, `--exact-name` apenas no preflight, conferência de GUID antes de publicar, XPZ real com `;` e `-DependencyType "None" -ReferenceType "None"`, e provas reais para encolher `unverified`); (2) testar `sync`/materialização com `lastUpdate` antigo sobre objeto **já existente** no acervo, alteração de `Index` na IDE e `Timestamp` dos consumidores após rename na IDE; (3) só então implementar a orquestração da Rodada 3 (`Invoke-GeneXusIncrementalSync.ps1` + `sync-state.json`). Aplicam-se as regras de autorização do [AGENTS.md desta pasta](AGENTS.md).

## O que já se sabe

- A [base operacional MSBuild](../10-base-operacional-msbuild-headless.md) registra que a IDE tem seleção de objetos modificados após data e hora. Na instalação ensaiada, `ExportAtTimestamp` existia na task `Export`, mas a chamada falhou mesmo com data aceita pelo MSBuild. A exportação por lista nominal produziu o recorte esperado.
- A entrada [Seleção temporal de objetos salvos para exportação incremental](../999-ideias-pendentes.md#seleção-temporal-de-objetos-salvos-para-exportação-incremental) segue como índice histórico da ideia (será alinhada quando o contrato normativo for promovido).
- Em uma exportação real no GeneXus 18, a lista de três pares `Tipo:Nome` separada por vírgula produziu um XPZ com apenas um objeto e retorno zero. O exportador agora converte array e lista por vírgula para `;` antes da pré-validação, da task e do inventário (há self-tests; falta repetir a prova com a task `Export` real).
- A [xpz-sync](../xpz-sync/SKILL.md) documenta a entrada única `XpzExportadosParaSincronizacao`, o arquivamento após sucesso (`ARCHIVE_STATUS`) e o fluxo incompleto quando o índice falha depois dos XMLs. `last_xpz_materialization_run_at` avança mesmo em materialização parcial.
- Em 2026-12-27, em uma KB real, o pedido «exporte da KB os domínios» foi atendido com 51 domínios do índice (base de 2026-11-03). Um domínio criado depois daquele sync ficaria fora sem aviso. A seleção feita na própria KB fecha essa lacuna.

## Autorização da KB de ensaio e resíduos temporários

- **Autorização explícita (2026-12-28):** o usuário autorizou nesta conversa o uso de `C:\Dev\Prod\Gx_wsEducacaoSpTeste` (KB `C:\KBs\wsEducacaoSpTeste`) para os ensaios da versão provisória. Isso não altera a regra global de que `C:\Dev\Prod\*` é tratado como produção em qualquer outra frente.
- **Resíduos criados nesta sessão (a remover no fechamento dos testes da Rodada 2/3):**
  - `Domain:domainProbeTmp4Renamed` (GUID `9d3fa72d-af41-45af-a4b4-58297f7bfdf0`, `Timestamp = 2026-12-29T00:42:07Z`)
  - `Domain:domainProbeOldLu` (GUID `ab09d18f-e55a-458e-9c09-579c9b6cc2e5`, `Timestamp = 2026-12-29T01:26:36Z`)
  - Pastas `ObjetosGeradosParaImportacaoNaKbNoGenexus\ProbeTmp4_9d3fa72d_20261228` e `ProbeOldLu_ab09d18f_20261228` (e pacotes `*.import_file.xml`).

## Rodada 2 — Selecionar e exportar com corte informado

**Decisão aprovada (2026-12-28):** seguir pela **rota A** (DLL dedicada com task MSBuild somente leitura, via SDK Artech), em vez de plugin/MCP (rota B) ou SQL direto em `GX_KB_*` (rota C).

### Evidências medidas na versão provisória (2026-12-28)

Protótipo temporário fora do repositório (`ListChangedObjectsProbe`, herdando de `Artech.MsBuild.Common.ArtechTask`, compilado com `csc.exe` 4.x contra `GeneXus18` 18.0.15.188745 e executado via `MSBuild.exe` `v4.0.30319` com `Architecture="x86"`). Somente leitura na execução da task, sem SQL direto em `GX_KB_*`.

- **Compilação e carregamento:** compilou sem erros/avisos referenciando `Artech.Architecture.Common`, `Artech.Architecture.Interfaces`, `Artech.Common.Properties`, `Artech.MsBuild.Common`, `Artech.Udm.Framework`, `Microsoft.Build.Framework` e `Microsoft.Build.Utilities.v4.0`. Carregou com `<UsingTask ... Architecture="x86" />` junto de `Genexus.Tasks.targets`, reaproveitando `this.KB` de `OpenKnowledgeBase` e encerrando com `CloseKnowledgeBase`.
- **Desempenho na KB `wsEducacaoSpTeste`:** `1.620` objetos na v0.1 (`2.846 ms` de varredura; `11,01 s` total no MSBuild); `1.621` na v0.4/v0.5 após criar o domínio de teste; `1.622` após `domainProbeOldLu`.
- **Os `7` objetos com `LastUpdate.Kind = Unspecified`:** todos tinham `lastUpdate = 0001-01-01T00:00:00.0000000` (`ticks = 0`) e `userName = "GeneXus"` (`GeneXus.BarcodeType`, `GeneXus.CommonCallTarget`, `GeneXus.SD.Media.MediaMetadataKey`, `GeneXus.SD.Media.MediaStreamType`, `GeneXus.Common.RuntimeEnvironment`, `GeneXus.SD.Media.AudioRecorder` e idioma `Portuguese`). Todos os `1.613` objetos com data real retornaram `DateTime.Kind = Utc`.
- **Tipos do SDK vs catálogo:** [`scripts/gx-object-type-catalog.json`](../scripts/gx-object-type-catalog.json) é indexado por **nome canônico**, com `objectTypeGuid` como campo (a busca reversa por GUID fica em `scripts/GeneXusObjectTypeCatalogSupport.ps1`). Nos `29` pares `(TypeName, TypeGuid)` da `wsEducacaoSpTeste`, divergências de nome batem pelo GUID (`WorkWith` → `WorkWithForWeb` com `exportTaskLabel: "WorkWith"`; `Category` → `Module`; `Module` → `PackagedModule`; `Group` → `SubTypeGroup`; `DataStoreCategory` → `DataStore`; `GeneratorCategory` → `Generator`; `Pattern Settings` → `PatternSettings`; `Attribute` → `rootKind: "Attribute"` com `objectTypeGuid: null`). Apenas `2` tipos do SDK não existem no catálogo: `Index` (`9e750647-3679-0000-0100-2529de263960`, `34` objetos) e `MissingKBObject` (`497c0353-2904-4b7e-8711-d0ca41ac4460`, `1` objeto).
- **`WebComponent` vs `WebPanel` (e `MasterPage`):** os três `TypeName` do SDK (`WebPanel`: `77`, `WebComponent`: `22`, `MasterPage`: `3`) compartilham o `TypeGuid` `c9584656-94b6-4ccd-890f-332d11fc2c25`, classificado exclusivamente como `WebPanel` na base documental (`WEB_COMP` é propriedade). A exportação real de `WebComponent`/`MasterPage` via `WebPanel:Nome` ainda será provada (permanecem `unverified`).
- **Ensaios do item 4 (`domainProbeTmp4`, GUID `9d3fa72d-af41-45af-a4b4-58297f7bfdf0`):**
  - *4.1 (criação via import):* `lastUpdate = 2026-12-29T00:18:44Z`, importado às `00:27:17Z` → ficou `00:18:44Z` (`Utc`). O `Import` **preserva o `lastUpdate` do pacote**.
  - *4.2 (edição via import):* avançou exatamente para `2026-12-29T00:30:00Z` (`Utc`).
  - *4.3 (rename via import e via IDE):* via import (`domainProbeTmp4Ren`, `00:35:00Z`) atualizou sem duplicar (com aviso de dependência temporal pois `21:35 -03:00` > `21:33 -03:00`); via IDE (`domainProbeTmp4Renamed`, salvo às `21:42 -03:00`) atualizou sem duplicar e gravou `2026-12-29T00:42:07Z` (**salvamento na IDE grava `UtcNow`**).
  - *4.4 (não salvo com IDE aberta):* abriu sem lock (`10,01 s`, `0` erros) e manteve o último valor salvo (`00:35:00Z`).
  - *4.5 (bordas de `LastUpdateInicio`/`LastUpdateFim`):* `6` cenários inclusivos (`>=`/`<=`) com `T = 2026-12-29T00:35:00Z` numa única abertura da KB (`17,51 s`), todos exatos (`b1=1`, `b2=0`, `b3=1614`, `b4=1613`, `b5=1`, `b6=1614`).
  - *4.6 (comparação com a IDE, `After Date/time = 25/12/2026 00:03`):* IDE (`-03:00`) e DLL (`2026-12-25T00:03:00-03:00` → `03:03:00Z`) retornaram os mesmos `4` objetos (`domainProbeTmp4Renamed`, `domainTest3`, `domainTest1`, `procProbeB120_Opt1B`). Na tela `Export Objects`, a IDE puxou `3` SDTs extras por referência. (Borda exata de empate da IDE não foi exercitada.)
- **Medição das 4 propriedades `DateTime` de `KBObject` (`v0.4` e `v0.5`):**
  - Reflexão encontrou `4` propriedades (`LastUpdate`, `Timestamp`, `LastCommitedDate`, `VersionDate`); não existe `ImportDate` em `KBObject`.
  - Contagem real (`> 0001-01-01`) em `1.621` objetos: `LastUpdate = 1.614`, `Timestamp = 1.621` (`100%` `Utc`), `LastCommitedDate = 0`, `VersionDate = 0`.
  - `Timestamp` vs `LastUpdate`: `==` em `606`; `>` em `993` (`61,5%`, diferenças de anos em objetos importados/K2BTools/ExternalObjects); `<` em `15` (`-5 s` a `-42 s`, `14` `Gx00*` e `ProdutoApi` — detalhe a acompanhar nos testes).
  - Prova de `Import` com `lastUpdate` antigo (`domainProbeOldLu`, `lastUpdate = 2026-12-27T12:00:00Z`, importado às `2026-12-29T01:26:35Z`): ficou `lastUpdate = 2026-12-27T12:00:00Z` e `timestamp = 2026-12-29T01:26:36Z` (`+134.796 s`).
  - **Leitura:** `LastUpdate` é a data lógica/de autoria (`Modified Date`); `Timestamp` é a última gravação local na KB (save *ou* import).

### Contrato definitivo da DLL e wrapper (v3)

1. **Filtros de data (opcionais, inclusivos, RFC 3339 com fuso explícito):**
   - `LastUpdateInicio` (`>=`) / `LastUpdateFim` (`<=`) e `TimestampInicio` (`>=`) / `TimestampFim` (`<=`).
   - Rejeitar datas sem fuso explícito, janela invertida (`Inicio > Fim`) ou **`DateTime.Kind` inesperado** (aceitos: `Utc`, ou `Unspecified` apenas com `ticks == 0` / `MinValue`).
   - Quando ambos os pares forem informados, combinar por **interseção (`AND`)**.
   - Quando os quatro estiverem vazios, listar **todos** os objetos da KB.
   - Os `7` objetos com `LastUpdate == 0001-01-01` ficam fora de filtros `LastUpdate*`, mas entram nos filtros `Timestamp*`.
   - O JSON sempre devolve ambos (`lastUpdate`, `lastUpdateKind`, `timestamp`, `timestampKind`).
2. **Filtros adicionais da IDE (opcionais):** `Type` (`typeGuid`/`sdkTypeName`; no wrapper, também nome canônico do catálogo), `Module` (nome ou GUID) e `Pattern` (substring case-insensitive no nome do objeto). *(Implementação e validação empírica pendentes na entrega da Rodada 2.)*
3. **Cabeçalho de identidade da KB no JSON:** devolver `kbName`, `kbGuid`, `versionGuid`, `activeVersion`, `activeEnvironment` (apenas diagnóstico informativo) e contagens.
4. **Classificação de elegibilidade por **lista positiva** (`exportEligibility`):**
   - A DLL devolve metadados brutos (`name`, `qualifiedName`, `guid`, `typeGuid`, `sdkTypeName`, `module`, `lastUpdate`, `lastUpdateKind`, `timestamp`, `timestampKind`, `userName`), preservando sempre `sdkTypeName` para diagnóstico.
   - `exportObjectListItem` usa **nome curto** (`Tipo:Nome`; suporte a homônimos em módulos diferentes a validar nos testes).
   - O wrapper resolve o tipo canônico e `exportTaskLabel` via [`scripts/gx-object-type-catalog.json`](../scripts/gx-object-type-catalog.json) (+ override local) e classifica por **lista positiva de evidência**:
     - `exportable`: **apenas** pares `(sdkTypeName, catalogTypeName)` com **prova positiva registrada** em [`10a-gx-export-task-labels.md`](../10a-gx-export-task-labels.md) (os `22` tipos testados limpos com `sdkTypeName` correspondente + `WorkWithForWeb` → `WorkWith` + `WorkWith` mobile → `WorkWithDevices`).
     - `non_exportable`: **apenas** `MissingKBObject` e `RootModule` (virtual) → omitidos de `-ObjectList`, **não** bloqueiam o corte.
     - `index_requires_table`: `Index` (`9e750647-...`) — **não** é ignorado silenciosamente, pois índices vêm embutidos no XML da `Table` com `guid`/`lastUpdate` próprios; mapear para a `Table` dona (até haver prova e mapeamento, `Index` na janela **segura o corte**).
     - `unverified`: todo o restante — incluindo `WebComponent` e `MasterPage` (até prova via `WebPanel:Nome`), os `7` tipos sem espécime e os `10` inconclusos/só-por-nome de `10a`, `Attribute` (`objectTypeGuid: null`), `K2B*`/`Menubar`/`SDPanelDesigner` e qualquer GUID fora do catálogo → **não** entra automaticamente em `-ObjectList`; na Rodada 3, **mantém o corte anterior** até prova real ou resolução explícita por item.
   - **Nota realista:** enquanto `Attribute` (e outros tipos frequentes) estiverem em `unverified`, qualquer alteração deles segura o corte automático da Rodada 3 — por isso, encolher `unverified` com provas reais é o primeiro passo prático da Rodada 2.
5. **Distribuição, compilação e invariantes MSBuild:**
   - Versionar **apenas o código-fonte C#** no repositório (sem `.dll` binária no Git), em pasta dedicada sob `scripts/`.
   - Cache local fora do repositório e de `C:\Program Files (x86)`: `%LOCALAPPDATA%\GeneXus-XPZ-Skills\msbuild-tasks\<hash-cs>-<hash-gx-refs>\`, compilado com `csc.exe` 4.x `/platform:x86` e escrita atômica. Chave = **hash do `.cs` + caminho/versão/timestamp das DLLs Artech referenciadas**.
   - **Escopo de `csc.exe` 4.x:** checagem **informativa** no `Test-GeneXusMsBuildSetup.ps1` compartilhado e **bloqueante apenas em `Invoke-GeneXusKbListObjects.ps1`** (não cria pré-requisito novo para Export/Import/Build existentes). Em `xpz-skills-setup`, apenas aviso informativo opcional.
   - `Invoke-GeneXusKbListObjects.ps1` reusa: `Test-GeneXusMsBuildSetup.ps1`, bloqueio de concorrência (`Test-GeneXusMsBuildKbConcurrency.ps1`, exit 46), `/nodeReuse:false`, `WorkingDirectory` e logs fora de `Program Files (x86)`, e filtro de ruído de `stderr`.
6. **Integração com `Invoke-GeneXusXpzExport.ps1`:**
   - Script `Invoke-GeneXusKbListObjects.ps1` permanece separado e somente leitura; a exportação segue via `Invoke-GeneXusXpzExport.ps1`.
   - Export incremental usa obrigatoriamente **`-DependencyType "None" -ReferenceType "None"`**.
   - **Preflight de identidade:** **não** alterar o comportamento global de substring de `search-objects` em `Query-KbIntelligenceIndex.py`; adicionar parâmetro opcional **`--exact-name` / `-ExactName`** consumido **apenas** por `GeneXusObjectListIdentityPreflight.ps1`. Quando `(tipo, nome, guid)` vier da listagem viva da KB, homonímia entre **tipos distintos** no índice defasado vira aviso (não exit 35).
   - **Conferência de GUID *antes* de publicar:** confrontar GUID e tipo dos itens selecionados (incluindo consumidores de rename) contra o inventário do XPZ **antes** da publicação na entrada; só publicar se bater 100%.
   - Validar obrigatoriamente **`syncPublication.published == true`** antes de acionar `xpz-sync`.
   - **Caixa de entrada limpa:** se já houver outro XPZ não pertencente à rodada atual em `XpzExportadosParaSincronizacao`, parar e avisar antes de publicar/sincronizar.

### Critérios de aceite da Rodada 2 (antes da Rodada 3)

1. Gerar um XPZ real pela lista temporal com `;`, `-DependencyType "None" -ReferenceType "None"` e conferência de GUID antes da publicação.
2. Medir bordas inclusivas (`>=` / `<=`) de `TimestampInicio` e `TimestampFim`.
3. Testar **`sync`/materialização** com `lastUpdate` antigo **sobre um objeto já existente no acervo** (confirmar `skipped-older-lastUpdate` e `ARCHIVE_STATUS`).
4. Medir o `Timestamp` dos consumidores após rename de `Domain` (e de um tipo `queryableByKbIntelligence = false`) na IDE, e medir criação/alteração de **`Index`** vs `Timestamp` da `Table` dona.
5. Validar `Type`, `Module` e `Pattern` e executar provas reais para encolher `unverified` (começando por `WebComponent`/`MasterPage` → `WebPanel:Nome` e `Attribute:Nome`).

## Rodada 3 — Retomar do último corte confirmado

Script orquestrador dedicado (ex.: `Invoke-GeneXusIncrementalSync.ps1`), com **trava própria** (recusando o modo automático se `xpz-daemon` estiver ativo, para evitar corrida na caixa de entrada) cobrindo: leitura do corte → seleção → export → conferência de GUID → publicação → sync → gravação do corte.

### Decisões aprovadas da Rodada 3 (v3)

1. **Critério temporal do corte automático:** **`Timestamp`** (`TimestampInicio` / `TimestampFim`, `Utc`, mantendo a mesma precisão persistida). Em **qualquer** conclusão bem-sucedida (com objetos, janela vazia ou apenas `non_exportable`), `lastConfirmedTimestampUtc` recebe `TimestampFim`. Pressupõe relógios sincronizados entre máquinas que gravem na mesma KB; a prova de concorrência deve verificar se há visibilidade tardia de gravação após o início da seleção.
2. **Somente a versão principal da KB:** validar pela propriedade **`versionGuid`** (comparada ao tronco registrado no `sync-state.json` e à mesma versão efetiva passada ao export via `-VersionName` quando necessário), nunca por heurística aproximada de nome. `activeEnvironment` não entra na chave do corte.
3. **Arquivo `sync-state.json` (versionado no Git, sem histórico):**
   - Na raiz da pasta paralela, gravado atomicamente via `XpzAtomicTextWriteSupport.ps1`, e incluído no mesmo commit do acervo pelo fluxo de `xpz-sync`.
   - Chave **`(kbGuid, versionGuid)`**, contendo apenas o estado atual (`lastConfirmedTimestampUtc`, `lastPackageName`, `lastPackageSha256`, `lastObjectCount`, `updatedAtUtc`) e um campo transitório opcional `pendingAttempt` (gravado **antes** da publicação: janela, SHA-256 e GUIDs) para recuperação determinística caso o processo caia após publicar/arquivar.
   - `XpzJaSincronizados` permanece no `.gitignore`.
   - **Bootstrap explícito:** o primeiro corte nasce apenas de corte informado pelo usuário ou de export/sync **`-ExportAll`** (sem o filtro `exportEligibility` incremental) com `TimestampFim` fixado **antes** do export. Arquivo ausente, corrompido ou de outra KB/versão **recusa** o modo automático.
4. **Avanço estrito do corte (fail-closed) e `-ExpectedItems`:**
   - Passar **`-ExpectedItems`** ao sync com os nomes canônicos de catálogo/pasta (não `WorkWith:Nome`, que diverge de `WorkWithForWeb`), incluindo consumidores de rename, para que `ExpectedMissingCount` seja efetivamente calculado.
   - Só avança `lastConfirmedTimestampUtc` quando **todas** as condições passarem:
     - `ARCHIVE_STATUS == "archived"` **por aplicação limpa** (nunca vindo de `-PendingDecision archive` sem aplicar os itens);
     - índice reconstruído sem degradação (`source_mask_degraded == false`);
     - `ExpectedMissingCount == 0`;
     - zero itens `skipped-older-lastUpdate`;
     - zero itens `unverified` ou `index_requires_table` pendentes na janela.
   - **Saída explícita para decisão humana:** prever operação auditada de resolução por item (GUID, `Timestamp`, motivo e decisão), para que o corte não fique travado permanentemente quando o humano decidir conscientemente pular ou aceitar sobrescrita de `unverified` / `skipped-older-lastUpdate`.
5. **Empates, janela vazia e janela só com `non_exportable`:** repetir o instante UTC persistido (`>=`) na execução seguinte (re-sync de objeto igual é `unchanged`). Janela sem nenhum item exportável/bloqueante (0 objetos **ou** apenas `non_exportable`) avança `lastConfirmedTimestampUtc` para `TimestampFim` sem gerar XPZ (com registro explícito no log).
6. **Sync/export manual:** **não avança** o corte automático.
7. **Detecção de rename e consumidores:** comparar `(guid, name)` da listagem da KB com o acervo/índice; ao detectar mudança de nome, consultar `who-uses` pelo **nome antigo** no índice pré-sync (quando `queryableByKbIntelligence = true`; lembrando que `who-uses` é triagem, não prova exaustiva). Se o tipo renomeado tiver `queryableByKbIntelligence = false` (exit 11), **segurar o corte e avisar** (não tratar como zero dependências). Exclusões e remoção de arquivos órfãos ficam fora do escopo automático.
8. **Falha parcial / alterações concorrentes:** falha em qualquer etapa mantém o corte anterior e preserva `pendingAttempt` para diagnóstico/retomada; alterações feitas após `TimestampFim` entram na rodada seguinte.

## Skills responsáveis e alinhamento documental

- **`xpz-msbuild-import-export`** (Rodada 2): `Invoke-GeneXusKbListObjects.ps1`, `exportEligibility` (lista positiva), `LastUpdate` vs `Timestamp`, `-DependencyType "None" -ReferenceType "None"`, conferência de GUID antes de publicar, `syncPublication.published == true` e `--exact-name` apenas no preflight.
- **`xpz-sync`** (Rodada 3): `sync-state.json` (incluído no commit do acervo), `pendingAttempt`, `-ExpectedItems` canônico, avanço estrito (sem `-PendingDecision archive` falso-positivo), resolução explícita por item, rename/consumidores pelo nome antigo, janela vazia/só `non_exportable`, empate (`>=`) e não avanço por sync manual.
- **`xpz-kb-parallel-setup`:** inclui `sync-state.json` (versionado na raiz) no contrato/auditoria da pasta paralela e mantém `XpzJaSincronizados` no `.gitignore`.
- **`xpz-skills-setup`:** apenas aviso informativo opcional sobre `csc.exe` 4.x.
- **`Test-GeneXusMsBuildSetup.ps1`:** checagem **informativa** de `csc.exe` 4.x (bloqueante só em `Invoke-GeneXusKbListObjects.ps1`).
- **Base compartilhada:** atualizar a conclusão normativa do filtro de data em `10-base-operacional-msbuild-headless.md`, `02-regras-operacionais-e-runtime.md`, `09-inventario-e-rastreabilidade-publica.md`, `08-guia-para-agente-gpt.md`, `CHANGELOG.md` e `README.md` (trilíngue).

## Pastas de entrada e destino de XPZ consumidos

Decidido e implementado em 2026-12-27: `XpzExportadosParaSincronizacao` é a entrada única, para IDE e MSBuild, e `XpzJaSincronizados` guarda os XPZ já consumidos (ignorados no Git). O sync arquiva o pacote depois da materialização e do índice. O contrato está na [xpz-sync](../xpz-sync/SKILL.md) (Ciclo do XPZ), a migração na [xpz-kb-parallel-setup](../xpz-kb-parallel-setup/SKILL.md) e a publicação do MSBuild na [xpz-msbuild-import-export](../xpz-msbuild-import-export/SKILL.md).

Provado em KB real em 2026-12-27 e 2026-12-28:

- migração de uma pasta existente, com 10 XPZ preservados;
- export seletivo do MSBuild com `-PublishForSync`, seguido de sync, índice reconstruído e arquivamento com o mesmo SHA-256 (51 objetos iguais ao acervo);
- export da IDE com três domínios, seguido de sync (1 criado, 1 atualizado, 1 igual; índice de 51 para 52 domínios; arquivado com mesmo SHA-256).

Falta provar em KB real: a retomada após falha e o [monitor de XPZ](../xpz-daemon/SKILL.md).
