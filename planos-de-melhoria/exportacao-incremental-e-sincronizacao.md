# Exportação incremental e retomada da sincronização XPZ

> **Natureza:** plano inicial de trabalho, não normativo. Revalidar premissas e evidências antes da implementação; prevalecem os documentos normativos atuais e os resultados reproduzíveis.

**Estado:** planejamento das Rodadas 2 e 3 **fechado pelo usuário em 2026-12-28**. Última revisão em 2026-12-28. Pronto para iniciar a implementação da Rodada 2 em sessão dedicada (ou nesta mesma, mediante confirmação).

**Objetivo:** permitir que o agente sincronize as alterações salvas na KB desde a última sincronização confirmada. A etapa intermediária é uma exportação incremental com data e hora informadas pelo usuário.

**Próximo passo:** implementar a entrega da Rodada 2 (fonte C# da task MSBuild, cache local por `(hash do .cs + versão/caminho do GeneXusDir)`, wrapper `Invoke-GeneXusKbListObjects.ps1` com resolução pelo catálogo, pré-requisito `csc.exe` em `xpz-skills-setup`, testes e documentação) e, na sequência, a orquestração da Rodada 3 com `sync-state.json`. Aplicam-se as regras de autorização do [AGENTS.md desta pasta](AGENTS.md).

## O que já se sabe

- A [base operacional MSBuild](../10-base-operacional-msbuild-headless.md) registra que a IDE tem seleção de objetos modificados após data e hora. Na instalação ensaiada, a propriedade `ExportAtTimestamp` existia na task `Export`, mas a chamada falhou mesmo com uma data aceita pelo MSBuild. A exportação por lista nominal produziu o recorte esperado no ensaio.
- A entrada [Seleção temporal de objetos salvos para exportação incremental](../999-ideias-pendentes.md#seleção-temporal-de-objetos-salvos-para-exportação-incremental) registra a observação de `LastUpdate` no plugin FBGxBrain via SDK Artech. Isso sustenta investigar a API. Ainda faltam a confirmação do host, da semântica do carimbo e da equivalência com a seleção da IDE no GeneXus alvo.
- Em uma exportação real no GeneXus 18, a lista de três pares `Tipo:Nome` separada por vírgula produziu um XPZ com apenas um objeto e retorno zero. A pré-validação consultou um nome concatenado. Com os pares separados por `;`, a pré-validação examinou os três e o inventário confirmou todos no XPZ. O exportador agora converte array e lista por vírgula para `;` antes da pré-validação, da task e do inventário; há self-tests, mas falta repetir a prova com a task `Export` real. A lista selecionada precisa chegar inteira à task e ser comprovada pelo inventário antes da sincronização.
- A [xpz-sync](../xpz-sync/SKILL.md) documenta a entrada de XPZ e o arquivamento após sucesso. O sync oficial inclui a atualização do acervo e do índice KbIntelligence. Falha no índice pode ocorrer depois da materialização dos XMLs e deixa o fluxo incompleto.
- Em 2026-12-27, em uma KB real, o pedido «exporte da KB os domínios» foi atendido com a lista de 51 domínios do índice, cuja base era o sync de 2026-11-03. O pacote trouxe os 51 e o sync confirmou «51 esperados, 51 voltaram». Essa conferência só compara o pacote com a lista pedida: um domínio criado na KB depois daquele sync ficaria fora sem aviso. Não se verificou se havia algum. A seleção feita na própria KB, e não no índice, é o que esta frente precisa entregar para fechar essa lacuna.

## Rodada 2 — Selecionar e exportar com corte informado

**Decisão aprovada (2026-12-28):** seguir pela **rota A** (DLL dedicada com task MSBuild somente leitura, via SDK Artech), em vez de plugin/MCP (rota B) ou SQL direto em `GX_KB_*` (rota C). A rota A alinha-se ao fluxo headless já adotado pelas skills, usa o SDK oficial e mantém portabilidade entre harnesses. Antes de tomar decisões definitivas de contrato/empacotamento, coletar dados em uma versão temporária de testes usando `C:\Dev\Prod\Gx_wsEducacaoSpTeste` como KB de ensaio autorizada.

A ferramenta recebe um corte explícito e devolve objetos salvos com nome, tipo, módulo, GUID e `LastUpdate`, quando esses dados estiverem disponíveis. A seleção pode então alimentar o exportador existente. O host, o formato da saída e a interface da DLL serão fechados após a coleta de dados da versão provisória. O [catálogo de rótulos da task Export](../10a-gx-export-task-labels.md) orienta a conversão para a lista nominal.

### Evidências medidas na versão provisória (2026-12-28)

Protótipo temporário fora do repositório (`ListChangedObjectsProbe`, herdando de `Artech.MsBuild.Common.ArtechTask`, compilado com `csc.exe` 4.x contra `GeneXus18` 18.0.15.188745 e executado via `MSBuild.exe` `v4.0.30319` com `Architecture="x86"`). Somente leitura, sem gravação na KB nem no acervo.

- **Compilação e carregamento:** compilou sem erros/avisos referenciando `Artech.Architecture.Common`, `Artech.Architecture.Interfaces`, `Artech.Common.Properties`, `Artech.MsBuild.Common`, `Artech.Udm.Framework`, `Microsoft.Build.Framework` e `Microsoft.Build.Utilities.v4.0`. Carregou com `<UsingTask ... Architecture="x86" />` junto de `Genexus.Tasks.targets`, reaproveitando `this.KB` de `OpenKnowledgeBase` e encerrando com `CloseKnowledgeBase`.
- **Desempenho na KB `wsEducacaoSpTeste`:** `1.620` objetos enumerados em `KB.DesignModel.Objects.GetAll()` em `2.846 ms` (`0` erros); tempo total do MSBuild (abrir KB + varrer + gravar JSON + fechar KB): `11,01 s`.
- **Representação temporal de `LastUpdate`:** dos `1.620` objetos, `1.613` retornaram `DateTime.Kind = Utc` e `7` retornaram `Unspecified`. Nos registros recentes observados, a precisão foi de segundos inteiros (`.0000000Z`).
- **`LastCommitedDate`:** nos 30 objetos mais recentes retornou `0001-01-01T00:00:00.0000000` (`Unspecified`), não servindo como corte alternativo fora de fluxo GXserver.
- **Corte de teste (`Since=2026-12-27T00:00:00Z`):** retornou `2` objetos (`domainTest3` em `2026-12-28T12:35:13.0000000Z` e `domainTest1` em `2026-12-28T12:34:48.0000000Z`). O máximo `LastUpdate` da KB (`12:35:13Z`) é coerente com o `updated` do `kb-source-metadata.md` (`12:36:36Z`, pacote `wsEducacaoSpTeste_TestDomains_20261228a.xpz`).
- **Observações para a próxima etapa:**
  - Fechar o contrato definitivo da DLL e sua integração com o exportador seletivo e `xpz-sync`.

### Achados resolvidos dos itens 1 a 3 (2026-12-28)

Coleta complementar com a versão provisória v0.2 (somente leitura, `10,54 s` no MSBuild, `2.745 ms` de varredura, `0` erros, `29` pares distintos `TypeName`/`TypeGuid`).

1. **Os `7` objetos com `LastUpdate.Kind = Unspecified`:** todos tinham `lastUpdate = 0001-01-01T00:00:00.0000000` (`ticks = 0`) e `userName = "GeneXus"` — são objetos embutidos/padrão do próprio GeneXus nunca salvos por usuário (`GeneXus.BarcodeType`, `GeneXus.CommonCallTarget`, `GeneXus.SD.Media.MediaMetadataKey`, `GeneXus.SD.Media.MediaStreamType`, `GeneXus.Common.RuntimeEnvironment`, `GeneXus.SD.Media.AudioRecorder` e idioma `Portuguese`). Todos os `1.613` objetos com data real retornaram `DateTime.Kind = Utc`. Decisão de encaminhamento: ignorar/sinalizar `DateTime.MinValue` (`ticks == 0`) e comparar o corte em `Utc`, mantendo a checagem de `Kind` como salvaguarda defensiva.
2. **Alinhamento ao padrão de tipos de objeto do repositório:** o padrão canônico está em [`scripts/gx-object-type-catalog.json`](../scripts/gx-object-type-catalog.json) (chave por `objectTypeGuid`, não por nome textual; `rootKind`, `folderName`, `inventoryEligible`, `queryableByKbIntelligence`, `containerType` e `exportTaskLabel`). Nos `29` pares do SDK na `wsEducacaoSpTeste`, divergências de nome batem pelo GUID (`WorkWith` → `WorkWithForWeb` com `exportTaskLabel: "WorkWith"`; `Category` → `Module`; `Module` → `PackagedModule`; `Group` → `SubTypeGroup`; `DataStoreCategory` → `DataStore`; `GeneratorCategory` → `Generator`; `Pattern Settings` → `PatternSettings`; `Attribute` → `rootKind: "Attribute"` com `objectTypeGuid: null` no catálogo). Apenas `2` tipos do SDK não existem no catálogo: `Index` (`9e750647-3679-0000-0100-2529de263960`, `34` objetos) e `MissingKBObject` (`497c0353-2904-4b7e-8711-d0ca41ac4460`, `1` objeto). Direção adotada: a DLL devolve os metadados brutos (`typeGuid`, `sdkTypeName`, etc.), e o consumo nas skills resolve tipo canônico e `exportTaskLabel` pelo catálogo efetivo (base + override local).
3. **`WebComponent` vs `WebPanel` (e `MasterPage`):** os três `TypeName` do SDK (`WebPanel`: `77`, `WebComponent`: `22`, `MasterPage`: `3`) compartilham o `TypeGuid` `c9584656-94b6-4ccd-890f-332d11fc2c25`. A base documental ([`01a`](../01a-catalogo-e-padroes-empiricos.md), [`01b`](../01b-matriz-part-types-por-tipo.md), [`02`](../02-regras-operacionais-e-runtime.md), [`10a`](../10a-gx-export-task-labels.md) e [`README-kb-intelligence.md`](../scripts/README-kb-intelligence.md)) classifica esse GUID exclusivamente como `WebPanel` (Web Component é propriedade `WEB_COMP`, não tipo separado). Portanto, os três mapeiam para `WebPanel:Nome` na task `Export`, mantendo `sdkTypeName` apenas para diagnóstico.

### Evidências medidas do item 4 (2026-12-28)

DLL provisória v0.3 (`ListChangedObjectsProbe`) atualizada com parâmetros opcionais `LastUpdateInicio` (`>=`, inclusivo) e `LastUpdateFim` (`<=`, inclusivo), usados isoladamente, em conjunto ou ambos omitidos. Objeto de teste: `Domain` GUID `9d3fa72d-af41-45af-a4b4-58297f7bfdf0` na KB `wsEducacaoSpTeste` (após pré-condição `xpz-kb-parallel-setup` aprovada).

- **4.1 — Criação via import (`domainProbeTmp4`):** pacote com `lastUpdate="2026-12-29T00:18:44.0000000Z"`, importado às `00:27:17Z`. Na KB ficou `2026-12-29T00:18:44.0000000Z` (`Utc`) — o `Import` **preserva o `lastUpdate` do pacote**, não grava o horário da importação. `totalWithRealLastUpdate`: `1613` → `1614`.
- **4.2 — Edição via import:** pacote com `lastUpdate="2026-12-29T00:30:00.0000000Z"`. Na KB avançou exatamente para `2026-12-29T00:30:00.0000000Z` (`Utc`).
- **4.3 — Rename via import e via IDE:**
  - *Via import* (mesmo GUID, `domainProbeTmp4Ren`, `lastUpdate="2026-12-29T00:35:00.0000000Z"`): atualizou o nome **sem duplicar** (`totalWithRealLastUpdate = 1614`) e preservou `00:35:00Z`. Como estava ~2 min à frente do relógio local (`21:33 -03:00`), o `OpenKnowledgeBase` emitiu aviso de dependência temporal.
  - *Via IDE* (renomeado para `domainProbeTmp4Renamed` e salvo às `21:42 -03:00`): atualizou o nome sem duplicar (`1614`) e gravou `2026-12-29T00:42:07.0000000Z` (`Utc` = `2026-12-28 21:42:07 -03:00`), ou seja, **o salvamento na IDE grava `UtcNow`**.
- **4.4 — Alteração não salva com IDE aberta:** com `domainProbeTmp4Ren` alterado na IDE sem salvar, a DLL abriu a KB sem lock (`10,01 s`, `0` erros, `0` avisos) e manteve o último valor salvo (`2026-12-29T00:35:00.0000000Z`).
- **4.5 — Bordas de `LastUpdateInicio` (`>=`) e `LastUpdateFim` (`<=`):** com `T = 2026-12-29T00:35:00Z` (6 consultas numa única abertura da KB em `17,51 s`), todas bateram exato:
  - `Inicio = T`, `Fim` vazio → `1` (`domainProbeTmp4Ren`);
  - `Inicio = T + 1s`, `Fim` vazio → `0`;
  - `Inicio` vazio, `Fim = T` → `1614` (inclui);
  - `Inicio` vazio, `Fim = T - 1s` → `1613` (exclui);
  - `[T, T]` → `1` (`domainProbeTmp4Ren`);
  - ambos vazios → `1614`.
- **4.6 — Comparação direta com a IDE (`Modified: After Date/time = 25/12/2026 00:03`):**
  - A IDE (exibindo horário local `-03:00`) e a DLL (`LastUpdateInicio = 2026-12-25T00:03:00-03:00`, convertido para `2026-12-25T03:03:00Z`) retornaram exatamente os mesmos `4` objetos: `domainProbeTmp4Renamed`, `domainTest3`, `domainTest1` e `procProbeB120_Opt1B`.
  - Na tela `Export Objects`, a IDE puxou `3` SDTs extras por referência (`sdt_API_ErrorResponse`, `sdt_API_ErrorMessage`, `sdtProbeB120Opt1B_Leaf`), enquanto a DLL devolveu só os `4` modificados no intervalo.
  - A tela `Select Objects` da IDE exibiu também a coluna `Import Date` (ex.: `domainProbeTmp4Renamed`: `28/12/2026 21:32`; `procProbeB120_Opt1B`: `25/12/2026 20:27`), separada de `Modified Date`. O pacote `Temp\wsEducacaoSpTeste_20261228a.xpz` não foi usado para sincronizar.

Primeiro, comparar a seleção do protótipo com a seleção da IDE para a mesma janela em uma KB de ensaio autorizada. Medir o que ocorre no primeiro salvamento, após edição e renomeação, em uma alteração ainda em aberto na IDE e nas bordas da janela. Confirmar fuso, precisão e `DateTime.Kind` antes de assumir UTC ou uma regra para empates no corte. A enumeração de objetos existentes deixa de fora os removidos. Se exclusões fizerem parte do objetivo, discutir com o usuário como identificá-las.

A prova desta rodada é uma lista temporal verificável que produz um XPZ real com os itens esperados. Consulta SQL direta a banco `GX_KB_*` exige pedido ou aprovação explícita do usuário na conversa, com banco, finalidade e escopo informados antes, e é somente de leitura; alterar esses bancos por SQL é proibido. O protótipo temporário descrito acima foi compilado e executado fora do repositório; nenhuma DLL definitiva foi incorporada às skills ainda.

### Medição das 4 propriedades `DateTime` de `KBObject` (2026-12-28)

Reflexão em `Artech.Architecture.Common.Objects.KBObject` revelou exatamente `4` propriedades `DateTime` (não existe propriedade `ImportDate` em `KBObject`): `LastUpdate`, `Timestamp`, `LastCommitedDate` e `VersionDate`.

Coleta com a DLL provisória v0.4 na KB `wsEducacaoSpTeste` (`1.621` objetos, `7,38 s` no MSBuild, `865 ms` de varredura):

- **Contagem de valores reais (`> 0001-01-01`):** `LastUpdate = 1.614`, `Timestamp = 1.621` (100%, todos `Utc`), `LastCommitedDate = 0`, `VersionDate = 0`.
- **Comparação nos `4` objetos da captura da IDE:**
  - `domainTest1`: `LastUpdate = 2026-12-28T12:34:48Z`, `Timestamp = 2026-12-28T12:34:48Z` (IDE: `Modified 28/12 09:34`, `Import` vazio).
  - `domainTest3`: `LastUpdate = 2026-12-28T12:35:13Z`, `Timestamp = 2026-12-28T12:35:13Z` (IDE: `Modified 28/12 09:35`, `Import` vazio).
  - `domainProbeTmp4Renamed`: `LastUpdate = 2026-12-29T00:42:07Z`, `Timestamp = 2026-12-29T00:42:07Z` (IDE: `Modified 28/12 21:42`, `Import 28/12 21:32`).
  - `procProbeB120_Opt1B`: `LastUpdate = 2026-12-25T23:26:17Z`, `Timestamp = 2026-12-25T23:27:09Z` (IDE: `Modified 25/12 20:26`, `Import 25/12 20:27`).
- **Leitura consolidada (a revalidar com testes adicionais):**
  - `LastUpdate` é a data lógica/de autoria (`Modified Date` da IDE): no save da IDE recebe `UtcNow`; no `Import`, preserva o valor do pacote.
  - `Timestamp` registra o instante da última gravação local na KB (save *ou* import) — não é um `Import Date` isolado, pois avançou junto com o save da IDE em `domainProbeTmp4Renamed`, mas capturou o horário do import em `procProbeB120_Opt1B`.
  - `LastCommitedDate` e `VersionDate` vieram zerados em toda a KB (uso provável apenas com GXserver / versionamento).
- **Comparação `Timestamp` vs `LastUpdate` em toda a KB (v0.5, 2026-12-28, `1.621` objetos antes de `domainProbeOldLu`):**
  - `Timestamp == LastUpdate`: `606` objetos.
  - `Timestamp > LastUpdate`: `993` objetos (`61,5%` dos com data real — diferenças de anos em objetos importados/K2BTools/ExternalObjects, ex.: `selectRow` `2011` vs `2023`; `K2BToolsTable_Invisible` `2014` vs `2025`; `Server` `2015` vs `2026`).
  - `Timestamp < LastUpdate`: `15` objetos (diferenças pequenas de `-5 s` a `-42 s`; `14` `Gx00*` e `ProdutoApi`).
  - `LastUpdate == 0001-01-01`: `7` objetos (todos com `Timestamp` real em `Utc`).
  - `Timestamp.Kind != Utc`: `0` (100% `Utc`).
- **Prova de `Import` com `lastUpdate` antigo (`domainProbeOldLu`, GUID `ab09d18f-e55a-458e-9c09-579c9b6cc2e5`):** pacote com `lastUpdate="2026-12-27T12:00:00Z"`, importado às `2026-12-29T01:26:35Z` (`22:26:35 -03:00`). Na KB ficou `lastUpdate = 2026-12-27T12:00:00.0000000Z` e `timestamp = 2026-12-29T01:26:36.0000000Z` (`+134.796 s`). Prova direta de que filtrar apenas por `LastUpdate` perde objetos importados com carimbo antigo, enquanto `Timestamp` os captura no segundo exato da gravação local.
- **Implicação para o contrato da DLL e Rodada 3:** devolver **ambos** (`lastUpdate` e `timestamp`) no JSON e suportar filtros opcionais para ambos (`LastUpdateInicio`/`LastUpdateFim` para espelhar `Modified Date` da IDE; `TimestampInicio`/`TimestampFim` como forte candidato a critério principal da Rodada 3).

### Contrato definitivo aprovado para a DLL (2026-12-28)

1. **Filtros de data (opcionais e inclusivos):** `LastUpdateInicio` (`>=`) / `LastUpdateFim` (`<=`) para espelhar `Modified Date` da IDE, e `TimestampInicio` (`>=`) / `TimestampFim` (`<=`) para capturar a gravação local real (inclusive `Import` com `lastUpdate` antigo; forte candidato a critério principal da Rodada 3). O JSON sempre devolve ambos (`lastUpdate` e `timestamp`).
2. **Sem filtros de data:** quando os quatro parâmetros vierem vazios, lista **todos** os objetos da KB.
3. **Filtros adicionais espelhando a IDE e classificação de tipos:** aceita filtros opcionais `Type` (`typeGuid`/`sdkTypeName`; no wrapper, também nome canônico do catálogo), `Module` (nome ou GUID) e `Pattern` (substring case-insensitive no nome). A DLL devolve os metadados brutos (`name`, `qualifiedName`, `guid`, `typeGuid`, `sdkTypeName`, `module`, `lastUpdate`, `lastUpdateKind`, `timestamp`, `timestampKind`, `userName`); o wrapper PowerShell resolve o tipo canônico e `exportTaskLabel` via [`scripts/gx-object-type-catalog.json`](../scripts/gx-object-type-catalog.json) (+ override local da pasta paralela), evitando recompilar a DLL quando um tipo novo entrar no catálogo.
4. **Distribuição e compilação:** versionar **apenas o código-fonte C#** no repositório (sem `.dll` binária no Git), com compilação por `csc.exe` em **cache local** indexado por `(hash do .cs + versão/caminho do GeneXusDir)`. O `xpz-skills-setup` verifica o pré-requisito `csc.exe` (e pode pré-compilar opcionalmente quando `GeneXusDir` for informado); o wrapper reutiliza o cache e compila só quando ausente ou defasado.
5. **Papel e integração:** script/task **separado e somente leitura** (ex.: `Invoke-GeneXusKbListObjects.ps1`) devolvendo JSON estruturado com metadados brutos e campos resolvidos pelo catálogo (`catalogTypeName`, `exportTaskLabel`, `exportObjectListItem` pronto para `-ObjectList`). A exportação continua sendo acionada separadamente via `Invoke-GeneXusXpzExport.ps1`.

## Rodada 3 — Retomar do último corte confirmado

A proposta é registrar o corte de uma janela sincronizada com sucesso. A primeira execução precisa de um ponto inicial conhecido. As seguintes partem do último corte confirmado e fixam um limite superior antes da seleção. Depois de selecionar, exportar, conferir o inventário, atualizar o acervo e reconstruir o índice, o fluxo pode gravar o novo corte. Se uma etapa falhar, mantém-se o corte anterior para que a próxima tentativa cubra o mesmo intervalo.

### Decisões aprovadas da Rodada 3 (2026-12-28)

1. **Critério temporal do corte automático:** **`Timestamp`** (`TimestampInicio` / `TimestampFim`, `Utc`), pois captura tanto salvamentos na IDE quanto importações com `lastUpdate` antigo.
2. **Local e formato do registro:** arquivo **`sync-state.json` na raiz da pasta paralela**, **sem histórico** (apenas `1` registro atual por `(kbGuid, versionGuid)`, sobrescrito atomicamente a cada fluxo incremental concluído com sucesso; ex.: `lastConfirmedTimestampUtc`, `lastPackageName`, `lastPackageSha256`, `lastObjectCount`, `updatedAtUtc`). O histórico permanece no Git e em `XpzJaSincronizados`.
3. **Empates no mesmo segundo e janela vazia:** repetir exatamente o segundo do corte anterior (`>=`) na execução seguinte (evita perder objetos salvos no mesmo segundo; re-sync de objeto igual é `unchanged` no `xpz-sync`). Em janela vazia (`0` objetos alterados), avançar o corte para `TimestampFim` sem gerar XPZ (com registro explícito no log).
4. **Exportações/sincronizações manuais:** **não avançam** o corte automático. Apenas o fluxo incremental completo (que fixa `TimestampFim`, seleciona toda a janela aberta, exporta, confere inventário, materializa XMLs e reconstrói o índice sem erro) atualiza `lastConfirmedTimestampUtc`.
5. **Falha parcial e alterações concorrentes:** em caso de falha em qualquer etapa, mantém-se o corte anterior; como `TimestampFim` é fixado antes da seleção, alterações feitas durante a execução entram na rodada seguinte.

### Skills responsáveis e alinhamento documental

Não é necessário criar uma skill nova; cada capacidade entra na skill que já é dona do estágio correspondente:

- **`xpz-msbuild-import-export`** (Rodada 2 — seleção e exportação): orienta o uso de `Invoke-GeneXusKbListObjects.ps1` (filtros de `LastUpdate`/`Timestamp`, `Type`, `Module`, `Pattern`, diferença entre `LastUpdate` e `Timestamp`) e o encadeamento de `exportObjectListItem` no `-ObjectList` de `Invoke-GeneXusXpzExport.ps1`.
- **`xpz-sync`** (Rodada 3 — retomada incremental e `sync-state.json`): orienta o ciclo completo (ler `lastConfirmedTimestampUtc`, fixar `TimestampFim`, selecionar → exportar → conferir inventário → materializar XMLs → reconstruir índice → só então atualizar `sync-state.json`), incluindo as regras de janela vazia, empate (`>=`), falha parcial e não avanço por sync manual.
- **`xpz-skills-setup`** (pré-requisito): verifica `csc.exe` e pode pré-compilar a DLL no cache local quando `GeneXusDir` for informado.
- **Base compartilhada:** alinhar ponteiros em `10-base-operacional-msbuild-headless.md`, `09-inventario-e-rastreabilidade-publica.md`, `08-guia-para-agente-gpt.md` e `README.md` (trilíngue).

## Pastas de entrada e destino de XPZ consumidos

Decidido e implementado em 2026-12-27: `XpzExportadosParaSincronizacao` é a entrada única, para IDE e MSBuild, e `XpzJaSincronizados` guarda os XPZ já consumidos. O sync arquiva o pacote depois da materialização e do índice. O contrato está na [xpz-sync](../xpz-sync/SKILL.md) (Ciclo do XPZ), a migração na [xpz-kb-parallel-setup](../xpz-kb-parallel-setup/SKILL.md) e a publicação do MSBuild na [xpz-msbuild-import-export](../xpz-msbuild-import-export/SKILL.md).

Provado em KB real em 2026-12-27:

- migração de uma pasta existente, com 10 XPZ preservados;
- export seletivo do MSBuild com `-PublishForSync`, seguido de sync, índice reconstruído e arquivamento com o mesmo SHA-256. Os 51 objetos já estavam iguais ao acervo, então criação e atualização não foram exercitadas.

Provado na mesma KB em 2026-12-28:

- export da IDE com três domínios, seguido de sync: um criado, um atualizado e um já igual ao acervo. O índice passou de 51 para 52 domínios e o pacote foi arquivado com o mesmo SHA-256.

Falta provar em KB real: a retomada após falha e o [monitor de XPZ](../xpz-daemon/SKILL.md).

A rodada 3 pode usar o registro do sync como evidência do pacote consumido, mas ele não guarda a janela temporal.
