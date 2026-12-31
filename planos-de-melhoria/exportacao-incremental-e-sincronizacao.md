# Exportação incremental e retomada da sincronização XPZ

> **Natureza:** plano de trabalho (**v4 congelada**, pós 4 rodadas de revisão por pares em 2026-12-28/29), não normativo. Revalidar premissas e evidências antes da implementação; prevalecem os documentos normativos atuais e os resultados reproduzíveis.

**Estado:** **Rodadas 2 e 3 implementadas e provadas em KB real (`2026-12-29`, commits `23b66e6a`, `04d894a6`, `5ca9899b`, sem push)**. O design v4 foi congelado em papel em 2026-12-29 (`vNextState`: `resubmissionDeclinedByHuman`) após 4 rodadas de revisão por pares (5 famílias: `google`, `openai`, `anthropic`, `opencode-go`, `xai`). As provas da IDE (`Index` vs `Table`, rename de `Domain` vs consumidores, `Build All` e `Rebuild All`) e a prova ponta a ponta de `Invoke-GeneXusIncrementalSync.ps1` foram concluídas com sucesso em `C:\KBs\wsEducacaoSpTeste`.

**Última revisão (2026-12-31):** os ensaios complementares registram retomada após falha na materialização, no índice ou no arquivamento, além da recuperação após reinício do monitor. A pré-push em `26d6076a` aprovou as verificações mecânicas e apontou ajustes documentais. A reconciliação completa por `LastUpdate` e GUID ausente no acervo continua pendente, conforme a seção de otimizações.

**Objetivo:** permitir que o agente sincronize com o acervo os **objetos criados e alterados na versão principal da KB cujo `Timestamp` avançou** desde o último corte confirmado (mais os consumidores detectados em caso de rename). Exclusões e arquivos órfãos de rename ficam fora do escopo incremental automático (reconciliação/snapshot completo periódico).

**Próximo passo:** após a revisão dos ajustes documentais, decidir se a frente será encerrada e arquivada. Tratar a reconciliação completa e as otimizações como pendências ao decidir o fechamento. A limpeza opcional dos resíduos de ensaio em `C:\KBs\wsEducacaoSpTeste` (`domainProbeTmp4Renamed`, `domainProbeOldLu`, índice de teste em `Table:Teste` e pastas `Probe*`) depende de autorização. Aplicam-se as regras do [AGENTS.md desta pasta](AGENTS.md).

## O que já se sabe

- A [base operacional MSBuild](../10-base-operacional-msbuild-headless.md) registra que a IDE tem seleção de objetos modificados após data e hora. Na instalação ensaiada, `ExportAtTimestamp` existia na task `Export`, mas a chamada falhou mesmo com data aceita pelo MSBuild. A exportação por lista nominal produziu o recorte esperado.
- A entrada [Seleção temporal de objetos salvos para exportação incremental](../999-ideias-pendentes.md#seleção-temporal-de-objetos-salvos-para-exportação-incremental) registra a entrega da listagem temporal e o estado das pendências.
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

### Contrato definitivo da DLL e wrapper (v4)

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
   - **Conferência de GUID *antes* de publicar:** rodar o export **sem** `-PublishForSync`, confrontar GUID e tipo dos itens selecionados (incluindo consumidores de rename) contra o inventário do XPZ e **só então** chamar `Publish-XpzForSync` (ou integrar o gate opcional de GUIDs esperados dentro do próprio branch `-PublishForSync`).
   - **Conciliação de `Attribute:Nome` no inventário:** em `Get-GeneXusImportPackageObjectInventory.ps1`, conciliar atributos pedidos explicitamente (por nome e GUID) contra `<Attributes>`, mantendo a recusa atual (`attributesTopLevelUnreconciled`) para atributos **não** pedidos.
   - Validar obrigatoriamente **`syncPublication.published == true`** no passo efetivo de publicação antes de acionar `xpz-sync`.
   - **Caixa de entrada limpa:** se já houver outro XPZ não pertencente à rodada atual em `XpzExportadosParaSincronizacao`, parar e avisar antes de publicar/sincronizar.

### Critérios de aceite da Rodada 2 (antes da Rodada 3)

1. Gerar um XPZ real pela lista temporal com `;`, `-DependencyType "None" -ReferenceType "None"` e conferência de GUID antes da publicação.
2. Medir bordas inclusivas (`>=` / `<=`) de `TimestampInicio` e `TimestampFim`.
3. Testar **`sync`/materialização** com `lastUpdate` antigo **sobre um objeto já existente no acervo** (confirmar `skipped-older-lastUpdate` e `ARCHIVE_STATUS`).
4. Medir o `Timestamp` dos consumidores após rename de `Domain` (e de um tipo `queryableByKbIntelligence = false`) na IDE, e medir criação/alteração de **`Index`** vs `Timestamp` da `Table` dona.
5. Validar `Type`, `Module` e `Pattern` e executar provas reais para encolher `unverified` (começando por `WebComponent`/`MasterPage` → `WebPanel:Nome` e `Attribute:Nome` **até `syncPublication.published == true` e materialização**, não apenas geração do XPZ).

### Status da implementação e provas (2026-12-29, commit `23b66e6a`)

**Entregas implementadas (sem `.dll` no Git):**

- [`scripts/msbuild-tasks/ListChangedObjects/ListChangedObjectsTask.cs`](../scripts/msbuild-tasks/ListChangedObjects/ListChangedObjectsTask.cs): task MSBuild somente leitura com filtros inclusivos `LastUpdate*`/`Timestamp*` (RFC 3339 com fuso explícito, interseção `AND`, rejeição de janela invertida e `DateTime.Kind` inesperado), `Type`, `Module`, `Pattern`, cabeçalho de identidade da KB (`kbName`, `kbGuid`, `versionGuid`, `activeVersion`, `activeEnvironment`) e escrita atômica UTF-8 sem BOM preservando `.fffffffZ` (`0001-01-01T00:00:00.0000000` sem `Z` para `MinValue`).
- [`scripts/Invoke-GeneXusKbListObjects.ps1`](../scripts/Invoke-GeneXusKbListObjects.ps1): compilação com `csc.exe` 4.x `/platform:x86` em `%LOCALAPPDATA%\GeneXus-XPZ-Skills\msbuild-tasks\<hash-cs>-<hash-gx-refs>\` com escrita atômica; reúso de `Test-GeneXusMsBuildSetup.ps1` (checagem **informativa** de `csc.exe` 4.x; bloqueante apenas no wrapper novo), `Invoke-GeneXusMsBuildKbConcurrencyCheck` (exit 46), `/nodeReuse:false`, caminhos fora de `Program Files (x86)` e filtro de ruído de `stderr`; `Format-IsoTimestampExact` contra coerção de datas do `ConvertFrom-Json`.
- [`scripts/Query-KbIntelligenceIndex.py`](../scripts/Query-KbIntelligenceIndex.py) / [`.ps1`](../scripts/Query-KbIntelligenceIndex.ps1) e [`scripts/GeneXusObjectListIdentityPreflight.ps1`](../scripts/GeneXusObjectListIdentityPreflight.ps1): `--exact-name` / `-ExactName` usado apenas no preflight (sem alterar o padrão substring de `search-objects`) e `-LiveKbObjects` para rebaixar homonímia entre tipos distintos no índice defasado para aviso (`ambiguous_live_kb_warning`).
- [`scripts/Get-GeneXusImportPackageObjectInventory.ps1`](../scripts/Get-GeneXusImportPackageObjectInventory.ps1): conciliação de `Attribute:Nome` pedido explicitamente contra `<Attributes>`, mantendo `attributesTopLevelUnreconciled` para atributos não pedidos.
- [`scripts/Invoke-GeneXusXpzExport.ps1`](../scripts/Invoke-GeneXusXpzExport.ps1): parâmetro opcional `-ExpectedObjectsJsonPath`, repassando identidades vivas ao preflight e conferindo GUID/tipo contra `package-inventory.json` (`.items`) **antes** de `Publish-XpzForSync`.

**Provas concluídas na pausa:**

- *Setup e sintaxe:* 6 `.ps1` sem erros de parse, `py_compile` OK, `git diff --check` limpo; `Test-GeneXusMsBuildSetup.ps1` retornou `exit=0` com `C# compiler (csc.exe 4.x, informative) = ok`.
- *Listagem e cache:* `1.622` objetos varridos em `3.921 ms` (`14.846 ms` MSBuild), cache `3eef1c12e2b633a7-a038b7ce72755de8` (`cacheHit=True` nas execuções seguintes).
- *Bordas de `Timestamp` (`T = 2026-12-29T01:26:36Z`) e filtros:* `ts-eq=1`, `ts-tm1=0`, `ts-tp1=0`, `ts-range=1`, `and-match=1`, `and-miss=0`; `-Type 'Domain' -Pattern 'domainProbe' -Module 'Root Module'` retornou `2` objetos; `ts-eq.json` bruto preservou `2026-12-27T12:00:00.0000000Z` e `2026-12-29T01:26:36.0000000Z`.
- *`--exact-name` vs substring:* `Escola` retornou `65` itens no modo padrão substring e `2` com `-ExactName` (`Table:Escola, Transaction:Escola`).
- *Export seletivo com `;` e `None`/`None`:* `Domain:domainProbeTmp4Renamed;Domain:domainProbeOldLu;Procedure:procProbeB120_Opt1B` → `exit=0`, `msBuildExitCode=0`, `totalObjects=3`, `missing=0`, `extras=0`.
- *Recusa por GUID divergente antes da publicação:* `-PublishForSync` com GUID falso em `-ExpectedObjectsJsonPath` → `published=False`, `guidCheckOk=False` e `0` arquivos extras na caixa de entrada.
- *Redução de `unverified` (export + GUID + materialização isolada em `Temp\round2-sync-probe`):* `WebComponent:EscolaGeneral` (`WebPanel:EscolaGeneral`, `d8737fa4-88ca-4758-8264-2cabaa572dd4`), `MasterPage:MasterPrompt` (`WebPanel:MasterPrompt`, `a35a2173-b6d6-42e5-8723-c5f4d5aead23`) e `Attribute:ArquivoNomeOriginal` (`36479911-3b69-4688-a119-7bfd162bf7d4`, `attrUnreconciled=False`, `missing=0`, `extras=0`, `AttributesBlockCount=1`), todos com `exit=0`, `Created=1`, `MissingAfterVerification=0`, `MismatchesAfterVerification=0`. Os 3 tipos foram promovidos para `exportable` em `Invoke-GeneXusKbListObjects.ps1` (`unverified` em `wsEducacaoSpTeste`: `231 → 51`; `exportable`: `1.356 → 1.536`, `94,7%`). *(Nota: a materialização foi provada em acervo isolado; se exigido no fechamento, confirmar também `syncPublication.published == true` + sync em pasta paralela de ensaio.)*
- *`sync` com `lastUpdate` antigo sobre objeto já existente:* `wc-EscolaGeneral.xpz` sobre XML isolado com `lastUpdate="2099-01-01T00:00:00.0000000Z"` → `exit=0`, `SkippedOlderLastUpdate=1`, `SkippedOlderLastUpdateNames=["WebPanel:EscolaGeneral"]` (confirma por que a Rodada 3 não pode confiar apenas em `exit=0` ou `ARCHIVE_STATUS: archived`).
- *Prova na IDE — `Index` vs `Table` (`Table:Teste`, `2026-12-29`):* ao salvar alteração de índice na IDE, `Table:Teste` (`9ff66047-b6c9-4fc2-99b8-f33a54b15262`) e seus índices `Index:ITestePK` (`3a023825-c2cb-4a34-abf2-e97ecb6bc435`) e `Index:UTesteDesc` (`628da4a7-e5e9-4bad-b2e0-210c6ba01c4c`) avançaram juntos para o mesmo instante exato (`lastUpdate = timestamp = 2026-12-29T12:24:06.0000000Z`).
- *Prova na IDE — rename de `Domain` vs consumidores (`2026-12-29`):* ao renomear `Domain:EducacaoSP_codigoBarra` → `EducacaoSP_codigoBarra_TMP` (`9a418072-278f-4b52-9fed-433bf142310a`) e salvar na IDE, **apenas** o `Domain` avançou (`lastUpdate = timestamp = 2026-12-29T12:29:24.0000000Z`). Os 2 consumidores conhecidos no índice **não** avançaram `LastUpdate` nem `Timestamp`: `Procedure:procEducacaoSP_ConsultarGuiasPed` (`655b0abe-fe6b-468a-a71b-709fb5546e4a`, `2023-08-03T14:40:05.0000000Z`) e `WebPanel:wpEducacaoSP_ConsultarGuiasPed_Teste` (`9a8de1c8-bb6c-40cf-941b-2cb385c045a4`, `2026-05-11T00:18:44.0000000Z`). *(O `Domain` foi revertido para `EducacaoSP_codigoBarra` às `2026-12-29T12:31:48.0000000Z`; reverter a edição de índice em `Table:Teste` no fechamento dos ensaios.)*
- *Prova na IDE — `Build All` e `Rebuild All` (`2026-12-29`):* após executar `Build All` em um dos environments e depois `Rebuild All`, `TimestampInicio = 2026-12-29T12:25:00Z` continuou retornando apenas `matched=1` (`Domain:EducacaoSP_codigoBarra`, `2026-12-29T12:31:48.0000000Z`), e ambos os consumidores permaneceram congelados em `2023-08-03T14:40:05.0000000Z` e `2026-05-11T00:18:44.0000000Z`. Isso confirma que nem `Build All` nem `Rebuild All` poluem `Timestamp`/`LastUpdate` nem fazem consumidores de rename aparecerem na janela temporal.
- *Correções de pré-push (commit `04d894a6`):* removido BOM UTF-8 dos 6 `.ps1` da Rodada 2; alinhados `09-inventario-e-rastreabilidade-publica.md`, `CHANGELOG.md`, `10a-gx-export-task-labels.md`, `xpz-msbuild-import-export/SKILL.md` e `xpz-msbuild-build/SKILL.md`.

**Pendente apenas para o fechamento da frente (não bloqueia iniciar Rodada 3):**

- Alinhar `02-regras-operacionais-e-runtime.md`, `08-guia-para-agente-gpt.md`, `10-base-operacional-msbuild-headless.md` e `README.md` (trilíngue) no fechamento conjunto das Rodadas 2/3.
- Artefatos efêmeros permanecem locais e fora do Git em `Temp\round2-list-probe\` e `Temp\round2-sync-probe\`.

## Rodada 3 — Retomar do último corte confirmado

Script orquestrador dedicado (ex.: `Invoke-GeneXusIncrementalSync.ps1`), com **trava própria** (recusando execução — automática ou manual — se `xpz-daemon` estiver ativo, para evitar corrida na caixa de entrada) cobrindo: leitura do corte → seleção → export → conferência de GUID → publicação → sync → re-verificação de janela estável → gravação do corte.

### Decisões aprovadas da Rodada 3 (v4)

1. **Critério temporal do corte automático e janela estável:** **`Timestamp`** (`TimestampInicio` / `TimestampFim`, `Utc`, mantendo a mesma precisão persistida). **`TimestampFim` é sempre o relógio UTC capturado *antes* da seleção** (nunca `max(seleção)`), tanto no bootstrap quanto nas rodadas normais. Antes de gravar o novo corte, **relistar a janela fechada**; se surgir objeto ou `Timestamp` ausente na primeira listagem (visibilidade tardia), **não** avançar o corte. Em conclusão estável e bem-sucedida (com objetos, janela vazia ou apenas `non_exportable`), `lastConfirmedTimestampUtc` recebe `TimestampFim`. Pressupõe relógios sincronizados entre máquinas que gravem na mesma KB; antes de habilitar o modo automático em produção, provar sob concorrência se há visibilidade tardia antes do commit (ou exigir gravações suspensas durante o corte).
2. **Somente a versão principal da KB e detecção de KB física restaurada/copiada:** validar pela propriedade **`versionGuid`** (comparada ao tronco registrado no `sync-state.json` e à mesma versão efetiva passada ao export via `-VersionName` quando necessário). `activeEnvironment` não entra na chave do corte. Gravar também `physicalKbId` (máquina/caminho ou servidor/banco) e `maxTimestampSeenUtc`; recusar o modo automático e exigir novo bootstrap/confirmação se a KB física mudar ou se o maior `Timestamp` atual regredir abaixo de `maxTimestampSeenUtc`. Adicionalmente, na comparação **completa** `(guid, name)` da KB contra o acervo, incluir **`lastUpdate`** (normalizando precisão): se o acervo tiver `lastUpdate` maior que o da KB para o mesmo GUID — ou se um GUID exportável da KB faltar no acervo fora da janela (fora de `resolutions`) — não avançar o corte (detecta backup restaurado no mesmo local mesmo após novo salvamento).
3. **Arquivo `sync-state.json` (versionado no Git, sem histórico):**
   - Na raiz da pasta paralela, gravado atomicamente via `XpzAtomicTextWriteSupport.ps1`, e incluído no mesmo commit do acervo pelo fluxo de `xpz-sync`.
   - Chave **`(kbGuid, versionGuid)`**, contendo apenas o estado atual (`lastConfirmedTimestampUtc`, `maxTimestampSeenUtc`, `physicalKbId`, `lastFullReconciliationAtUtc`, `lastPackageName`, `lastPackageSha256`, `lastObjectCount`, `updatedAtUtc`), o mapa durável **`resolutions`** (chaveado por `(guid, timestamp)` com `reason` e `decision`: `skip` ou `allow-older-overwrite`), o array persistente **`pendingRenames[]`** (trava geral de rename aceitando **`N` objetos** simultâneos — gravada imediatamente ao detectar qualquer rename, com `guid`, `type`, `oldName`, `newName`, `detectedAtUtc`, `queryableByKbIntelligence`, `candidateConsumers[]` e `status`) e o campo transitório opcional **`pendingAttempt`** (gravado **antes** da publicação: janela, SHA-256 e GUIDs).
   - `XpzJaSincronizados` permanece no `.gitignore`.
   - **Bootstrap explícito:** o primeiro corte nasce apenas de corte informado pelo usuário ou de export/sync **`-ExportAll`** (sem o filtro `exportEligibility` incremental) com `TimestampFim` fixado **antes** do export. Arquivo ausente, corrompido ou de outra KB/versão **recusa** o modo automático.
4. **Avanço estrito do corte (fail-closed), recibo limpo e `-ExpectedItems`:**
   - Passar **`-ExpectedItems`** ao sync com os nomes canônicos de catálogo/pasta (não `WorkWith:Nome`, que diverge de `WorkWithForWeb`), incluindo consumidores de rename, para que `ExpectedMissingCount` seja efetivamente calculado.
   - **Colisão de destino por nome reutilizado após rename (check opcional acionado pelo orquestrador, preservando sync manual):** usando a listagem viva da KB:
     - se `oldGuid` **não existe mais** na KB (objeto excluído e recriado com o mesmo nome): permitir substituição restrita ao par `(oldGuid, newGuid)` registrada no recibo (mesmo com `lastUpdate` mais antigo);
     - se `oldGuid` **existe com outro nome** (rename com reuso do nome): permitir somente se o objeto renomeado estiver no mesmo pacote e for materializado no novo destino;
     - se dois GUIDs do pacote disputam o mesmo destino (ou o caso for ambíguo): **bloquear** e encaminhar para reconciliação antes de avançar o corte.
   - **Comparação ordinal sensível à caixa (`-ceq`) no caminho incremental:** em `Sync-GeneXusXpzToXml.ps1`, evitar `-eq` case-insensitive no caminho incremental (para que mudança só de caixa em literal de `Source` não vire `unchanged` e seja descartada no avanço do corte); incluir teste de mudança só de caixa.
   - **Recibo estruturado de aplicação limpa:** o orquestrador **nunca** confia em `ARCHIVE_STATUS: archived` sozinho no registro local (pois `-PendingDecision archive` ou retomada `"já estava no destino"` também produzem `archived`). Só avança `lastConfirmedTimestampUtc` quando **a própria chamada desta rodada** executou o motor e gravou recibo estruturado vinculado ao SHA-256 e aos critérios abaixo. Sem recibo válido, **preservar `pendingAttempt`** até concluir a recuperação e prever **reprocessamento explícito** do pacote vinculado à tentativa (com novo recibo e nova verificação da janela).
   - Critérios para avanço:
     - aplicação limpa executada nesta chamada (recibo válido);
     - índice reconstruído sem degradação (`source_mask_degraded == false`);
     - `ExpectedMissingCount == 0`;
     - zero colisões de destino por GUID;
     - zero itens `skipped-older-lastUpdate` não resolvidos;
     - zero itens `unverified` ou `index_requires_table` pendentes sem entrada em `resolutions`;
     - janela fechada re-verificada como estável.
   - **Saída explícita para decisão humana (`resolutions`):** o corte só avança quando **zero** bloqueantes da janela estiverem sem resolução (nunca pula bloqueante não resolvido). Para `skipped-older-lastUpdate`, prever parâmetro explícito no `Sync-GeneXusXpzToXml.ps1` de **sobrescrita restrita a GUID e `lastUpdate` aprovados** (`allow-older-overwrite`), confirmando a gravação antes de avançar o corte.
5. **Empates, janela vazia e janela só com `non_exportable`:** repetir o instante UTC persistido (`>=`) na execução seguinte (re-sync de objeto igual é `unchanged`). Janela sem nenhum item exportável/bloqueante (0 objetos **ou** apenas `non_exportable`) avança `lastConfirmedTimestampUtc` para `TimestampFim` sem gerar XPZ (após re-verificação de janela estável, com registro explícito no log).
6. **Sync/export manual:** **não avança** o corte automático.
7. **Trava geral persistente de rename (`pendingRenames[]`), remoção do órfão de GUID duplicado, consumidores e reconciliação periódica:** *(decisão reforçada em 2026-12-29 após a prova real na IDE mostrar que os consumidores **não** avançam `Timestamp` nem `LastUpdate` após rename de `Domain`.)* Comparar `(guid, name)` da listagem da KB com o acervo/índice; ao detectar **1 ou `N` mudanças de nome**:
   - **gravar imediatamente todas em `pendingRenames[]` no `sync-state.json` (com escrita atômica) e TRAVAR na hora** — se o processo for interrompido ou encerrado por qualquer motivo, **toda próxima tentativa esbarra imediatamente na trava `pendingRenames[]`**, recusando o modo incremental automático até que **todos** os `N` objetos renomeados tenham seus consumidores exportados/reconciliados;
   - **não avançar** `lastConfirmedTimestampUtc` enquanto `pendingRenames[]` não estiver vazio **nem** enquanto qualquer arquivo antigo do mesmo GUID existir no acervo (evita GUID duplicado que trava `Copy-GeneXusAcervoToFront.ps1` e 9-FD); reconciliar antes via `Resolve-GuidAwareRenames` / `-FullSnapshot`;
   - consultar `who-uses` pelo **nome antigo** no índice pré-sync (quando `queryableByKbIntelligence = true`). Como a prova real da Rodada 2 confirmou que o `Timestamp` dos consumidores **não** avança após rename de `Domain`, a lista de consumidores deve ser **obrigatoriamente** exportada junto com o objeto renomeado (e, quando o tipo renomeado tiver `queryableByKbIntelligence = false` — exit 11 —, exigir export completo + diff ou `-FullSnapshot` antes de liberar o item da trava e avançar o corte);
   - cada item só sai de `pendingRenames[]` após confirmação verificada (consumidores exportados/sincronizados **ou** reconciliação completa, e zero órfãos de GUID duplicado no acervo).
   - Para exclusões e reconciliação geral, manter **`lastFullReconciliationAtUtc`** no `sync-state.json` com gatilho declarado de reconciliação completa periódica.
8. **Falha parcial / alterações concorrentes:** falha em qualquer etapa mantém o corte anterior e preserva `pendingAttempt` para diagnóstico/retomada; alterações feitas após `TimestampFim` entram na rodada seguinte.

### Status da implementação da Rodada 3 (`2026-12-29`, commit `5ca9899b`)

- **Implementado:** `scripts/Invoke-GeneXusIncrementalSync.ps1`, extensões opt-in `-CaseSensitiveContentCompare` (`-ceq`) e `-ApprovedOlderOverwritePath` em `scripts/Sync-GeneXusXpzToXml.ps1` (BOM UTF-8 removido), e self-test `scripts/Test-GeneXusIncrementalSyncSelfTest.ps1` (`GENEXUS_INCREMENTAL_SYNC_SELFTEST_OK`).
- **Prova ponta a ponta em pasta paralela isolada (`Temp\round3-e2e-probe`, KB `wsEducacaoSpTeste`, índice copiado):**
  - *E2E 1 (`-DryRun`, `2026-12-29T12:00:00Z`):* `exit=49`, `stage=unresolved-eligibility`, `unresolved=2` (`Index:ITestePK`, `Index:UTesteDesc`).
  - *E2E 2 (bootstrap real `2026-12-29T12:31:48Z`, `Domain:EducacaoSP_codigoBarra`):* `exit=0`, `status=ok`, `stage=completed`, `exported=1`, `missing=0`, `skippedOlder=0`, `stable=True`, `Created=1`, `ExpectedReturnedCount=1`, `ExpectedMissingCount=0`, `AdditionalOfficialCount=0`, `CrossFlowCollisions={}`, `sync-state.json` atualizado atomicamente.
  - *E2E 3 (reexecução com XPZ ainda na caixa de entrada):* `exit=46`, `stage=inbox-not-empty`.
- **Correções capturadas pela prova E2E:** `.Contains()` em `OrderedDictionary` (no lugar de `.ContainsKey()`), `Parse-UtcDateTimeOffset`/`Format-UtcIso` contra coerção de data do `ConvertFrom-Json` em `sync-state.json`, `[void]` em `Write-XpzTextFileAtomic`, e leitura segura de `syncPublication` quando o export bloqueia antes de publicar.

## Skills responsáveis e alinhamento documental

- **`xpz-msbuild-import-export`** (Rodada 2): `Invoke-GeneXusKbListObjects.ps1`, `exportEligibility` (lista positiva), `LastUpdate` vs `Timestamp`, `-DependencyType "None" -ReferenceType "None"`, conferência de GUID antes de publicar, `syncPublication.published == true` e `--exact-name` apenas no preflight.
- **`xpz-sync`** (Rodada 3): `sync-state.json` (incluído no commit do acervo), `pendingAttempt`, `-ExpectedItems` canônico, avanço estrito (sem `-PendingDecision archive` falso-positivo), resolução explícita por item, rename/consumidores pelo nome antigo, janela vazia/só `non_exportable`, empate (`>=`) e não avanço por sync manual.
- **`xpz-kb-parallel-setup`:** `sync-state.json` (versionado na raiz) documentado no contrato da pasta paralela, mantendo `XpzJaSincronizados` no `.gitignore`. *(Ao atualizar a skill, pastas paralelas auditadas reportam `AUDIT_REQUIRED` até a próxima auditoria.)*
- **`xpz-skills-setup`:** apenas aviso informativo opcional sobre `csc.exe` 4.x.
- **`Test-GeneXusMsBuildSetup.ps1`:** checagem **informativa** de `csc.exe` 4.x (bloqueante só em `Invoke-GeneXusKbListObjects.ps1`).
- **Base compartilhada:** `10-base-operacional-msbuild-headless.md`, `10a-gx-export-task-labels.md`, `02-regras-operacionais-e-runtime.md`, `09-inventario-e-rastreabilidade-publica.md`, `08-guia-para-agente-gpt.md`, `CHANGELOG.md` e `README.md` (trilíngue) alinhados.

## Pastas de entrada e destino de XPZ consumidos

Decidido e implementado em 2026-12-27: `XpzExportadosParaSincronizacao` é a entrada única, para IDE e MSBuild, e `XpzJaSincronizados` guarda os XPZ já consumidos (ignorados no Git). O sync arquiva o pacote depois da materialização e do índice. O contrato está na [xpz-sync](../xpz-sync/SKILL.md) (Ciclo do XPZ), a migração na [xpz-kb-parallel-setup](../xpz-kb-parallel-setup/SKILL.md) e a publicação do MSBuild na [xpz-msbuild-import-export](../xpz-msbuild-import-export/SKILL.md).

Provado em KB real em 2026-12-27 e 2026-12-28:

- migração de uma pasta existente, com 10 XPZ preservados;
- export seletivo do MSBuild com `-PublishForSync`, seguido de sync, índice reconstruído e arquivamento com o mesmo SHA-256 (51 objetos iguais ao acervo);
- export da IDE com três domínios, seguido de sync (1 criado, 1 atualizado, 1 igual; índice de 51 para 52 domínios; arquivado com mesmo SHA-256).

### Ensaios de retomada e monitor em KB real — 2026-12-30

- **Retomada após falha de arquivamento.** Na `wsEducacaoSpTeste`, um segundo leitor impediu o movimento do XPZ após a conclusão do sync e do índice. A primeira chamada registrou `archive-pending`. Liberado o leitor, a chamada seguinte registrou `archived`, com uma única tentativa de sync, sem nova materialização ou rebuild do índice. O SHA-256 conferiu na origem, na entrada pendente e no arquivo. Evidência na pasta paralela em `Temp/ensaio-retomada-xpz-20261230/06-resumo.json`.
- **Monitor automático de XPZ.** Na mesma KB, a publicação de um XPZ disparou uma chamada ao wrapper com `-Automatic`. O índice foi reconstruído, o pacote foi arquivado com o mesmo SHA-256 e as cinco verificações seguintes da entrada não geraram nova chamada. A tarefa temporária ficou desabilitada, sem instância ou processo ativo. Evidências na pasta paralela em `Temp/wsEducacaoSpTeste_EnsaioMonitor_20261230T234330/07-resumo.json` e `05-encerramento-confirmado.json`.

### Ensaios complementares em KB real — 2026-12-31

As evidências abaixo estão na pasta paralela `C:\Dev\Prod\Gx_wsEducacaoSpTeste`.

- **Falhas de materialização e de índice.** O ensaio de extração falhou antes de alterar o acervo. No outro ensaio, a materialização terminou e a falha no rebuild preservou o índice anterior. Nos dois casos, o XPZ ficou na entrada com estado `failed`. A nova tentativa explícita arquivou o XPZ com o mesmo SHA-256 e o índice retornou `GATE_OK`. Resumos em `Temp/ensaios-xpz-20261231/materializacao/06-resumo.json` e `Temp/ensaios-xpz-20261231/indice/06-resumo.json`.
- **Retomada incremental.** Com o SQLite bloqueado, a falha de índice preservou o `pendingAttempt` e o corte anterior no estado experimental isolado em `Temp`. `-ResumePendingAttempt` revalidou a janela, reconstruiu o índice e arquivou o mesmo XPZ. O corte avançou e a tentativa pendente foi limpa após o sucesso. Resumos em `Temp/ensaios-xpz-20261231/paralela-incremental/Temp/02-falha-index/resumo-falha.json` e `Temp/ensaios-xpz-20261231/paralela-incremental/Temp/03-retomada/resumo-retomada.json`.
- **Reinício do monitor e republicação.** Ao voltar, o monitor consumiu o XPZ que chegou durante a parada. Reiniciado com a fila vazia, fez zero chamadas ao wrapper. A republicação dos mesmos bytes retornou `awaiting-decision` (código `13`) no monitor e na chamada manual, preservou a primeira cópia arquivada e manteve uma única tentativa de sync no registro, com índice e metadados intactos. Resumo em `Temp/wsEducacaoSpTeste_EnsaioMonitor_20261231T000305/08-resumo.json`.
- **Encerramento do ensaio do monitor.** Com autorização do usuário, a sessão da pasta paralela moveu o duplicado para o `Temp` do ensaio, confirmou o SHA-256 nas duas cópias e deixou a entrada sem XPZ. A tarefa temporária `XpzDaemon_wsEducacaoSpTeste`, já desabilitada e sem instância ou processo de monitor ativo, foi removida do Agendador. Evidências em `Temp/wsEducacaoSpTeste_EnsaioMonitor_20261231T000305/10-movimentacao-duplicata.json` e `Temp/wsEducacaoSpTeste_EnsaioMonitor_20261231T000305/11-remocao-tarefa.json`.

## Otimizações futuras de aberturas do MSBuild (anotadas em 2026-12-30)

Já implementado em 2026-12-30:

- **Listagem de rotina filtrada por janela (`10f2c312`):** a varredura completa da KB ficou obrigatória apenas no bootstrap inicial (sem `sync-state.json`) ou sob `-FullScan` explícito. **Escopo atual de `-FullScan`:** cobre detecção global de rename e regressão de `maxTimestampSeenUtc`/exclusão; ainda **não** executa a reconciliação completa por `LastUpdate`/GUID ausente no acervo (por isso não atualiza `lastFullReconciliationAtUtc`, evitando falsos bloqueios por objetos antigos fora do acervo como `ThemeClass`). Em medição real (~17,7 mil objetos, 2 alterados), isso trocou `inc-full-list.json` (`13,4 MB`) por `inc-window-list.json` (`3,3 KB`) e derrubou listagem + seleção de `~56s` para `~20s` (`-64%`).
- **`GetKeys(fromTimestamp)` + `Get(key)` (`c4107aa5`):** `ListChangedObjectsTask.cs` passou a usar a API nativa filtrada de `IKBModelObjects` quando `TimestampInicio` está informado (benchmark e contrato em [10b-sdk-genexus-achados-empiricos.md](../10b-sdk-genexus-achados-empiricos.md)).

Ideias adiadas para outro dia (hoje o sync incremental abre o MSBuild `3` vezes em janela com objetos — listagem, export, recheck — ou `2` vezes em janela vazia):

- **Reduzir de `3` para `2` aberturas (baixo risco):** mover a re-checagem de janela estável para o final do próprio `.msbuild` de export (antes de `<CloseKnowledgeBase />`). Trade-off: deixa de cobrir edição concorrente na KB durante o rebuild do índice.
- **Reduzir de `3` para `1` abertura:** usar um único `.msbuild` (`<OpenKnowledgeBase />` → lista com `GetKeys` → exporta para `Temp\` → re-checa a janela → `<CloseKnowledgeBase />`). Depois, fora do MSBuild, o PowerShell executa todos os gates (identidade, rename, elegibilidade, inventário, GUID/tipo/nome) e só publica o `.xpz` na entrada se tudo passar.

**Prioridade medida:** essas reduções economizam cerca de `~13s–30s` por rodada; o gargalo dominante continua sendo o rebuild completo do índice `KbIntelligence` (`~137s`, ~70% do total), registrado para estudo em [999-ideias-pendentes.md](../999-ideias-pendentes.md) («Paralelismo no rebuild do índice SQLite», adendo de 2026-12-30).
