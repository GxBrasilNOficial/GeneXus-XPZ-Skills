# KB Intelligence Scripts

## Papel do documento
guia operacional

## Escopo atual

Estes scripts implementam o índice técnico KB Intelligence com suporte a inventario, relacoes semanticas e triagem funcional assistida por agentes.

O comando `impact-basic` resume dependentes e dependencias diretas do objeto. O comando `functional-trace-basic` monta trilha funcional inicial para perguntas curtas, mas não produz conclusao funcional automática.

Catalogo técnico canonico de tipos:

- `scripts/gx-object-type-catalog.json`
- `Regra operacional`: catalogo **efetivo** = base compartilhada + `scripts/gx-object-type-catalog.override.json` na pasta paralela quando existir, com classificacao de entradas (`pending`/`redundant`/`divergent`) e merge campo-a-campo. Override equivalente preserva campos operacionais ausentes vindos da base, como `exportTaskLabel`; razoes inseguras bloqueiam a resolucao. `Build-KbIntelligenceIndex.py` e `Query-KbIntelligenceIndex.py` mesclam via `scripts/GeneXusObjectTypeCatalogCore.py`, com `--parallel-kb-root` / `--catalog-override-path` (build: deteccao automática quando `--source-root` termina em `ObjetosDaKbEmXml`; query: deteccao quando o SQLite está em `KbIntelligence/`)
- `Regra operacional`: esse JSON e a fonte técnica canonica para `Object/@type`, `rootKind`, pasta esperada e elegibilidade de inventario; os `.md` seguem como explicacao editorial e histórica
- `Regra operacional`: esse catalogo cobre só tipos modernos por GUID. Elementos de export **legado GeneXus 9** (`<GXObject><Elemento>` por nome, sem GUID de tipo) ficam no registro proprio `scripts/gx-legacy-export-element-registry.json` (doc-dono `01k-registro-elementos-legados.md`), não neste catalogo nem como objeto indexado/consultavel no KbIntelligence. O **motor/parser de export legado já existe** (`scripts/GeneXusLegacyExportFileSupport.ps1`) e está integrado ao sync/inventário (`Sync-GeneXusXpzToXml.ps1` materializa o ramo legado; `Get-GeneXusImportPackageObjectInventory.ps1` inventaria itens `known-legacy`; pacote misto fail-closed). O `Build-KbIntelligenceIndex.py` é, por sua vez, **registry-aware** quanto ao acervo materializado: carrega o registro e reconhece pastas órfãs **registradas** (`Report` hoje) cujo conteúdo casa o `typeToken` esperado, pulando-as no build **sem** `raise SystemExit` nem `status=BLOCK` e auditando o skip no campo `legacy_orphan_directories_skipped` do `inventory_semantics` (órfão pulado não é indexado para query — consequência conhecida). Token `gxlegacy/*` **fora** do registro (ex.: acervo antigo com `type="gxlegacy/Menubar"` após `Menubar` ter virado `equivalent`) **não** é pulado — o rebuild falha até re-sync/limpeza; ver `01k` e `xpz-sync`
- `Regra operacional`: `Attribute` só deve ser classificado como tipo canonico do arquivo quando a raiz real for `<Attribute ...>`; ocorrências inline de `<Attribute>` dentro de `Transaction`, `Table` ou outros XMLs não redefinem o tipo do objeto

### Flags `inventoryEligible` e `queryableByKbIntelligence`

- `inventoryEligible=true`: o tipo entra no inventario do índice (objeto listavel em `object-info`, `search-objects`, `list-by-type`) quando houver XML em subpasta de `ObjetosDaKbEmXml`.
- `queryableByKbIntelligence=true`: consultas semânticas do índice (`who-uses`, `what-uses`, `impact-basic`, `functional-trace-basic`) são **aptas** para o tipo com o extrator atual — o grafo tende a refletir dependencias tecnicas reais no acervo.
- `queryableByKbIntelligence=false`: o objeto pode estar no inventario, mas **não** usar as consultas semânticas acima como prova de impacto ou dependencia; o motor atual não extrai relacoes desse tipo (respostas vazias parecem “sem impacto”). Preferir `object-info`, `search-objects` ou leitura pontual do XML. Lista canônica: cada entrada em `scripts/gx-object-type-catalog.json` (amostra multi-KB: `scripts/Invoke-ParallelKbEnvelopeScan.ps1`; grafo zero: consulta a `kb-intelligence.sqlite`).
- `Query-KbIntelligenceIndex.py` recusa `who-uses`, `what-uses`, `impact-basic` e `functional-trace-basic` quando o tipo tem `queryableByKbIntelligence=false` no **catalogo efetivo** (base + override): JSON com `blocked=true`, `reason=QUERY_NOT_SEMANTIC_FOR_TYPE`, exit `11`; se o override bloquear a resolução do catálogo efetivo, JSON com `status=INVALID_OVERRIDE_SHAPE`/`OVERRIDE_RESOLUTION_BLOCKED` e exit `2`. Wrappers devem repassar `-ParallelKbRoot` / `-CatalogOverridePath` como no build.
- No build e nas consultas semânticas tipadas, um `--catalog-override-path` explícito que não aponta para arquivo gera o diagnóstico `override-path-unavailable` e exit `2`. Valor vazio ou só com espaços equivale à omissão. Consultas que só leem SQLite, como `index-metadata`, dispensam a resolução de catálogo.
- `transaction-attributes` e `transaction-writable-attributes` devolvem `BLOCKED` (texto) ou resultado JSON bloqueado e exit `12` quando a pré-checagem de contrato, cobertura ou identidade do índice de gravabilidade falha; isso não equivale a uma consulta válida sem atributos graváveis.

### Tipos com grafo assimétrico (`queryableByKbIntelligence=true`)

Estes tipos **permanecem** aptos a consultas semânticas; o grafo pode ser só de saída, só de entrada ou esparso — **não** reclassificar como `false` só porque `incoming_relations=0` ou `outgoing_relations=0` em um lado.

| Tipo | Comportamento típico no índice atual | Uso de `impact-basic` |
| --- | --- | --- |
| `API` | Quase sempre **origem** (chamadas em `Source`); raramente destino | Informa o que o API dispara |
| `DataSelector` | Idem `API`, volume menor | Idem |
| `WorkWith` / `WorkWithForWeb` | Forte **origem** (actions, links, transação); quase nunca destino | Informa dependências que o WW mobile ou web referencia |
| `ExternalObject` | Pode receber entrada via `ATTCUSTOMTYPE` resolvido e por chamada de método em variável `exo:<ExternalObject>` no `Source` efetivo; esparsa por KB | `who-uses` pode achar referencias declarativas e usos efetivos; grafo vazio em KB pequena não prova ausencia global |

Nos itens de cobertura abaixo, as referências a `WorkWithForWeb` abrangem também `WorkWith`: os dois tipos percorrem os mesmos extratores, mas preservam seus GUIDs e nomes canônicos distintos. A deduplicação inclui `source_type`, de modo que objetos mobile e web homônimos não colapsem numa única relação.

Não confundir com tipos `false` (ex.: `Image`, `Theme`, `SubTypeGroup`), em que o extrator **nunca** cria arestas para esse `target_type`.

Escopo de inventario atual:

- todos os tipos marcados como `inventoryEligible=true` no catalogo técnico e presentes com XML em subpastas imediatas de `ObjetosDaKbEmXml`

Escopo de extracao de relacoes atual:

- origens por `Source` efetivo: `Procedure`, `WebPanel`, `DataProvider`, `Transaction`, `API` e `DataSelector`
- destinos por `Source` efetivo: `Procedure`, `WebPanel` e `DataProvider`
- a varredura de `Source` serializado em XML estruturado (ex: `<Property><Name>ControlWhere</Name><Value>Objeto(...) ou udp(Objeto, ...)</Value></Property>` em layouts de WebPanel) continua na varredura de linha atual e tem cobertura **parcial**: em KB-A, 30 referências capturadas, 21 perdidas e 15 comentadas; a extração dedicada de `ControlWhere` permanece fora do escopo atual
- criacao de WebComponent em `Source` efetivo: `Procedure`, `WebPanel`, `DataProvider`, `Transaction`, `API` e `DataSelector` para `WebPanel` a partir de `<WebPanel>.Create(...)`, quando o alvo existir no inventario local de `WebPanel`
- chamada de WebPanel por popup em `Source` efetivo: `Procedure`, `WebPanel`, `DataProvider`, `Transaction`, `API` e `DataSelector` para `WebPanel` a partir de `<WebPanel>.Popup(...)`, quando o alvo existir no inventario local de `WebPanel`; receiver com `&`, receiver fora do inventario e linha comentada ficam fora
- origem por action: `WorkWithForWeb`
- destino por action: `Procedure` ou `WebPanel`
- action escopada por aba gerada: a aba (`wcname`) tambem vira origem para o alvo da action, com evidencia no XML da WorkWith (linha da action); o XML da aba continua em `objects.file_path`
- vinculacao explicita: `WorkWithForWeb` para `Transaction`
- link explicito: `WorkWithForWeb` para `WebPanel`
- prompt explicito: `WorkWithForWeb` para `WebPanel`
- condição explicita: `WorkWithForWeb` para `Procedure`, incluindo chamada estatica omitida por nome real do inventario, `Nome.Call(...)`, `Call(Nome, ...)`, `udp(Nome, ...)` e `Nome.Udp(...)`
- atributo de condição: `WorkWithForWeb` para `Procedure`, com as mesmas formas resolviveis por inventario da condição explicita
- alvo literal por propriedade: `CustomType:<valor>` a partir de `ATTCUSTOMTYPE`
- alvo resolvido por propriedade: `SDT`, `Domain` ou `ExternalObject` a partir de `ATTCUSTOMTYPE`, quando o objeto existir no inventario e a regra aprovada resolver o prefixo com seguranca
- origem atual de `ATTCUSTOMTYPE` indexado: `Procedure`, `WebPanel`, `DataProvider`, `API`, `DataSelector`, `Domain`, `SDT`, `WorkWithForWeb` e `Transaction`
- chamada efetiva de método em ExternalObject: `Procedure`, `WebPanel`, `DataProvider`, `Transaction`, `API` e `DataSelector` para `ExternalObject` a partir de `&Variavel.Metodo(...)` em `Source` efetivo, quando a variável tiver `ATTCUSTOMTYPE` `exo:<ExternalObject>` resolvido no inventario local
- dominio base via `idBasedOn`: objetos no escopo `IDBASEDON_DOMAIN_SOURCE_TYPES` (`relation_scope` + `Attribute`; fora: `Panel`, `Stencil` e `PackagedModule` como origem de aresta) para `Domain` a partir de `<Property><Name>idBasedOn</Name>…>`, quando o dominio existir no inventario local; mascara CDATA/comentario em **passagem unica** (estado exclusivo por delimitador); sufixo `Domain:Nome, Modulo` resolve por FQFN exato em Domains autorais ou empacotados. Domains diretos de `PackagedModule` são alvos-only, armazenados pelo FQFN e sem arestas de saída; `who-uses(Domain)` conta linhas `based_on_domain`; valor `Attribute:…` nao gera `based_on_domain`
- chamada em atributo calculado: `Attribute` para `Procedure`, `WebPanel` ou `DataProvider` a partir de `Property Formula`, quando o alvo existir no inventario local e a forma for resolvivel estaticamente (`Nome(...)`, `Nome.Call(...)`, `Call(Nome, ...)`, `udp(Nome, ...)`, `Nome.Udp(...)`, `Nome.Link(...)`, `Nome.Create(...)`, chamada direta a `DataProvider`)
- atributo estrutural de transacao: `Transaction` para `Attribute` a partir de `<Level>/<Attribute>`, quando o atributo existir no inventario local
- tabela estrutural de transacao: `Transaction` para `Table` a partir de `Type` em `<Level>`, quando a tabela existir no inventario local
- atributo chave de tabela: `Table` para `Attribute` a partir de `<Key>/<Item>`, quando o atributo existir no inventario local
- atributo membro de índice de tabela: `Table` para `Attribute` a partir de `<Index>/<Part>/<Members>/<Member>`, quando o atributo existir no inventario local
- tipo de item de SDT: `SDT` para `SDT` a partir de `ATTCUSTOMTYPE` em `<Item>`, quando o valor tiver prefixo `sdt:` e o SDT existir no inventario local
- tabela navegada explicitamente: `Procedure` e `WebPanel` para `Table` a partir de `for each <Nome>` em `Source` efetivo, quando a tabela existir no inventario local
- prefixo de tabela em navegacao qualificada: `Procedure` e `WebPanel` para `Table` a partir de `for each <Nome>.<Membro>` em `Source` efetivo, quando `<Nome>` existir como tabela no inventario local
- essas duas relações de `For each` indicam navegação, não gravação, e não há relação para `New`
- carga de Business Component: `Procedure`, `WebPanel` e `DataProvider` para `Transaction` a partir de `&Variavel.Load(...)` em `Source` efetivo, quando a variável tiver `ATTCUSTOMTYPE` `bc:<Transaction>` resolvido no inventario local
- persistencia de Business Component: `Procedure`, `WebPanel` e `DataProvider` para `Transaction` a partir de `&Variavel.Save()` em `Source` efetivo, quando a variável tiver `ATTCUSTOMTYPE` `bc:<Transaction>` resolvido no inventario local
- exclusao de Business Component: `Procedure`, `WebPanel` e `DataProvider` para `Transaction` a partir de `&Variavel.Delete()` em `Source` efetivo, quando a variável tiver `ATTCUSTOMTYPE` `bc:<Transaction>` resolvido no inventario local
- validação de Business Component: `Procedure`, `WebPanel` e `DataProvider` para `Transaction` a partir de `&Variavel.Check()` em `Source` efetivo, quando a variável tiver `ATTCUSTOMTYPE` `bc:<Transaction>` resolvido no inventario local
- insercao/atualizacao de Business Component simples: `Procedure`, `WebPanel` e `DataProvider` para `Transaction` a partir de `&Variavel.Insert()` ou `&Variavel.Update()` em `Source` efetivo, quando a variável tiver `ATTCUSTOMTYPE` `bc:<Transaction>` resolvido no inventario local e não tiver `AttCollection=True`
- relacoes: chamadas diretas em `Source efetivo`, `Procedure.Link(...)` em `Source efetivo`, criacao de WebComponent por `<WebPanel>.Create(...)`, chamada de WebPanel por `<WebPanel>.Popup(...)`, actions `gxobject` resolvidas (incluindo action escopada por aba gerada), parametros de action `WorkWithForWeb` com `Procedure.Link(...)`, vinculacoes explicitas de `Transaction`, links e prompts explicitos de `WebPanel` em `WorkWithForWeb`, condições por tag e atributo de `WorkWithForWeb` chamando `Procedure`, propriedades `ATTCUSTOMTYPE`, chamadas de método em variável `exo:<ExternalObject>`, `idBasedOn`→`Domain` (`based_on_domain`, regras `attribute_idbasedon_domain` / `object_idbasedon_domain`) e `Formula` de `Attribute`, atributos e tabelas estruturais de `Transaction`, atributos chave e membros de índice de `Table`, tipos internos resolvidos de `SDT`, tabelas declaradas em `for each` explicito, prefixos de tabela em `for each` qualificado e chamadas `.Load(...)`/`.Save()`/`.Delete()`/`.Check()`/`.Insert()`/`.Update()` de BC resolvidas para `Transaction`
- artefato principal: SQLite derivado

A extracao básica cobre `DataProvider` como origem e como destino de chamada direta, `Procedure.Link(...)`, `<WebPanel>.Create(...)` e `<WebPanel>.Popup(...)` em `Source` efetivo, actions de `WorkWithForWeb` com `gxobject` resolvido para `Procedure` ou `WebPanel` (incluindo a aba gerada como origem adicional), parametros de action `WorkWithForWeb` com `Procedure.Link(...)`, vinculacao explicita de `WorkWithForWeb` para `Transaction`, links e prompts explicitos de `WorkWithForWeb` para `WebPanel`, condições por tag e atributo de `WorkWithForWeb` chamando `Procedure`, e `ATTCUSTOMTYPE` como `CustomType` literal. Ela não cobre semantica completa de `Transaction`, semantica de `WorkWithForWeb` além dos recortes já cobertos. A extracao semantica ampliou `for each`, `.Load(...)`, resolucao de `CustomType` para `SDT`, `Domain` e `ExternalObject`, e chamada efetiva de método em variável `exo:<ExternalObject>`.

As formas de chamada de `Procedure` são resolvidas pelo inventario real, sem depender de prefixos de nomenclatura locais. Chamadas dinamicas como `Call(&Nome)`, `Call(ATT:Att)` ou nome de programa entre aspas permanecem fora do grafo nominal. No casador de chamada direta, quando todos os nomes são identificadores ASCII (`[A-Za-z_][A-Za-z0-9_]*`), a devolução à alternância é pelo texto passado a `finditer`.

Eles não substituem o acervo XML em `ObjetosDaKbEmXml` e não provam comportamento runtime.

## Mascara de Source (incremento 17a)

`scripts/GeneXusSourceLexer.py` e o dono unico do scanner de codigo-fonte GeneXus. Cada `Source` e classificado em `code`, `events`, `layout` ou `serialized` antes da extracao:

- `code` e `events` recebem `mask_gx_source`, que substitui caractere de string/comentario por espaco preservando `len`, `\r`, `\n` e `\r\n`; `lex_source` e `mask_gx_source` derivam do mesmo scanner.
- `layout` e `serialized` nao sao mascarados. Bloco que contem `<GxMultiForm` sem comecar por ele e `mixed_layout` e tambem nao e mascarado (varredura atual preservada).
- Bloco `code`/`events` com linha nativa `csharp`/`java` e `native-skip`: nao e mascarado e a varredura atual e mantida; a contagem aparece na metadata.
- `Source` cobre tambem `Formula` de `Attribute` e condicoes de `WorkWith`/`WorkWithForWeb` (via `masked_condition_expression`). Essas expressoes isoladas usam o mesmo scanner e a mesma politica fail-closed dos blocos. CSS/SCSS continua com `strip_scss_comments`; `idBasedOn`, XML de layout e gravabilidade nao usam esta mascara.
- `line`/`column` fisicos nao mudam. O `snippet` mantem a linha limpa atual para matches existentes; quando o match novo so existe porque a mascara atravessou um `//` dentro de string, usa a linha original truncada em 220 caracteres.

Falha de mascara em bloco `code`/`events` nao nativo ou em expressao isolada (`Formula` de `Attribute`, condicoes de `WorkWith`/`WorkWithForWeb`) e fail-closed: o build retorna exit `9` com `SOURCE_MASK_BLOCKED: <arquivo>:<linha>:<motivo>` antes de gravar o SQLite, e um arquivo pre-existente permanece intacto (escrita atomica por temporario + `os.replace`). `-AllowMaskDegraded`/`--allow-mask-degraded` gera indice degradado, registra a unidade em `source_mask_degraded_blocks` e segue varrendo o texto original — cobertura parcial consentida.

Chaves novas em `metadata` (lidas por `index-metadata`): `source_mask_blocks_scanned` (`code`/`events` unicos), `source_mask_blocks_masked`, `source_mask_native_skips`, `source_mask_mixed_layout_skips`, `source_mask_degraded` (`true|false`), `source_mask_degraded_blocks` (JSON com arquivo, linha e motivo; cada item e uma unidade de mascaramento — bloco de `Source` ou expressao isolada) e `source_block_kind_counts` (JSON com `code`/`events`/`layout`/`serialized`). Em indice nao degradado, `scanned - masked - native_skips` e a quantidade de blocos `code`/`events` pulados por `mixed_layout`; `source_mask_mixed_layout_skips` tambem conta blocos `serialized` que contenham `<GxMultiForm>`, que ficam fora de `scanned`. `source_mask_degraded=true` pode ocorrer com `source_mask_blocks_scanned=0` quando a falha veio de `Formula`/condicao.

O gate `Test-*KbIndexGate.ps1` le `source_mask_degraded` e exige a linha completa com valor `true` ou `false`; sufixo, valor ausente ou campo ausente bloqueia (`BLOCK:`), porque a assinatura vigente sempre o grava. No sucesso, expoe `source_mask_degraded: true|false` no texto e `sourceMaskDegraded`/`sourceMaskDegradedWarning` sob `-AsJson`. Degradacao nao bloqueia o gate: `GATE_OK` continua valido tecnicamente, mas a triagem deve tratar as relacoes como cobertura parcial e consultar `source_mask_degraded_blocks` para arquivo, linha e motivo. O K9 do orquestrador de pre-push exige `sourceMaskDegraded` booleano e bloqueia campo ausente, tipo invalido, `true` sem aviso ou `false` com aviso; o setup audit marca `indice/mascara=unknown` e `indice/gate=PENDENTE` no mesmo cenario. O inventario sinaliza `source_mask_contract_missing` para wrapper de gate com implementacao local que nao emite o campo com evidencia de saida capturavel (comentario, variavel morta, `Write-Host`/`Write-Verbose`/`Write-Information`/`Out-Host` e redirecionamento para null/arquivo nao contam) e `source_mask_consumer_contract_missing` para consumidor direto de setup audit que le so a cobertura.

## Pre-requisito Python

- rebuild do índice exige **Python 3.x utilizavel** no `PATH` (resolucao em `scripts/GeneXusPythonPrerequisite.ps1`, chamado por `Build-KbIntelligenceIndex.ps1`)
- stub `WindowsApps` da Microsoft Store não conta; ausencia retorna exit `8` com mensagem `PREREQUISITO AUSENTE`
- ao chegar à etapa de assinatura, o gate `Test-*KbIndexGate.ps1` também exige Python 3 para executar `GeneXusKbIntelligenceExtractorSignature.py` via `GeneXusKbIntelligenceExtractorContract.ps1`; sem Python, bloqueia (`BLOCK:`; com `-AsJson`, `status=BLOCK` e exit `1`), mesmo que o índice exista. Exit `8` pertence ao rebuild
- as fachadas 9-TXW (`Test-GeneXusTransactionWritability.ps1`) e 9-PNW (`Test-GeneXusNewWritableTargets.ps1`) também exigem Python 3.x utilizável no `PATH`: `GeneXusTransactionWritabilitySupport.ps1` resolve o executável antes de chamar `GeneXusWritabilityOperational.py`; sem Python, a operação termina com `PREREQUISITO AUSENTE`, mesmo que o índice exista. A resolução rejeita o stub `WindowsApps` da Microsoft Store
- falha do motor Python em `Build-KbIntelligenceIndex.ps1` repassa a saída capturada e preserva o exit code do `.py` (incluindo exit `2` para override de catálogo inválido/bloqueado)
- falha de mascara de `Source` (lexer) em bloco `code`/`events` nao nativo ou em expressao isolada (`Formula`, condicoes de `WorkWith`/`WorkWithForWeb`) retorna exit `9` com `SOURCE_MASK_BLOCKED: <arquivo>:<linha>:<motivo>` **antes** de gravar o SQLite; `-AllowMaskDegraded`/`--allow-mask-degraded` gera indice degradado com `source_mask_degraded=true` e `source_mask_degraded_blocks` na metadata
- **rigor**: sync XPZ/XML oficial **não** termina sem índice regenerado — a materialização em `ObjetosDaKbEmXml` pode já ter concluido; declarar **fluxo incompleto**, não sync OK nem falha do pacote exportado; não autorizar triagem ampla sem índice; ver `README.md`, `08-guia-para-agente-gpt.md` e `xpz-sync`

## Gerar índice

```powershell
.\scripts\Build-KbIntelligenceIndex.ps1 `
  -SourceRoot "<PastaParalelaDaKb>\ObjetosDaKbEmXml" `
  -OutputPath "<PastaParalelaDaKb>\KbIntelligence\kb-intelligence.sqlite" `
  -ValidationReportPath "<PastaParalelaDaKb>\KbIntelligence\kb-intelligence-validation.json" `
  -ValidationCasesPath ".\scripts\kb-intelligence-kbexemplo.validation-extraction-basic.json" `
  -FailOnValidationFailure
```

Substitua `<PastaParalelaDaKb>` pela pasta paralela real (ex.: `C:\Dev\Prod\Gx_FabricaBrasil`). Troque `-ValidationCasesPath` pela bateria cujo inventário casa com essa KB.

As baterias `scripts/kb-intelligence-kbexemplo.*.json` são **histórico de laboratório** (nomes de objeto da KB de ensaio das fases 1–6). Só fazem sentido se essa pasta ainda existir com esse inventário; caso contrário use self-tests locais (`Test-KbIntelligence*SelfTest.ps1`) ou baterias `kb-intelligence-fabricabrasil.*` / `kb-intelligence-wseducacaospteste.*`.

Para validar extracao estendida com a bateria histórica `kbexemplo`, use:

```powershell
.\scripts\Build-KbIntelligenceIndex.ps1 `
  -SourceRoot "<PastaParalelaDaKb>\ObjetosDaKbEmXml" `
  -OutputPath "<PastaParalelaDaKb>\KbIntelligence\kb-intelligence.sqlite" `
  -ValidationReportPath "<PastaParalelaDaKb>\KbIntelligence\kb-intelligence-validation.json" `
  -ValidationCasesPath ".\scripts\kb-intelligence-kbexemplo.validation-extraction-extended.json" `
  -FailOnValidationFailure
```

O local operacional padrão dentro da pasta paralela da KB e `KbIntelligence\kb-intelligence.sqlite`. Este banco e derivado e regeneravel; a fonte normativa continua sendo `ObjetosDaKbEmXml`.

## Frescor operacional do índice

O índice só deve ser usado para triagem ampla quando estiver em dia com a última materialização XPZ/XML do acervo oficial.

- `last_xpz_materialization_run_at` fica no `kb-source-metadata.md` da raiz da pasta paralela da KB
- `last_index_build_run_at` fica na tabela `metadata` de `KbIntelligence\kb-intelligence.sqlite`
- `last_index_build_run_at` também e espelhado em `KbIntelligence\kb-intelligence-validation.json` quando o relatório de validação e gerado
- `inventory_validation_status` fica na tabela `metadata` do SQLite e deve estar `OK`
- `generated_at` não faz mais parte do contrato operacional do índice; se aparecer em artefato antigo, trate esse índice como legado/incompativel e regenere
- todo processamento bem-sucedido de `XPZ` exportado da KB pela IDE ou pelo MSBuild que materialize ou atualize XMLs em `ObjetosDaKbEmXml` deve chamar a regeneracao/validacao do índice logo depois
- se `last_index_build_run_at >= last_xpz_materialization_run_at`, `inventory_validation_status=OK` e `extractor_signature_version`/`extractor_signature_hash`/`extractor_signature_format` na metadata coincidirem com a assinatura atual calculada por `scripts/GeneXusKbIntelligenceExtractorSignature.py` via `scripts/GeneXusKbIntelligenceExtractorContract.ps1`, o índice está apto para triagem inicial
- ausencia de qualquer um dos três campos de assinatura na metadata, ou divergencia em relacao à assinatura atual, significa índice gerado por contrato antigo/incompatível mesmo quando os timestamps parecem frescos — `Test-*KbIndexGate.ps1` bloqueia com `BLOCK:` e a resposta correta e rebuild do índice
- se o índice estiver ausente, sem metadado, mais antigo que a última materialização ou se `kb-source-metadata.md` não expuser literalmente `last_xpz_materialization_run_at`, o agente não deve consultar o acervo oficial de objetos para responder pergunta de negocio, nem por varredura ampla nem por caminho pontual deduzido, e também não deve gerar objetos para importação na KB pela IDE
- se `inventory_validation_status` estiver ausente, `BLOCK` ou diferente de `OK`, tratar o índice como semanticamente incompativel com o snapshot oficial e oferecer rebuild/atualizacao antes da triagem ampla
- nesse estado defasado, o agente deve tratar a situacao como exceção operacional, oferecer regeneracao/validacao do índice ao usuário e não seguir para varredura ampla, triagem substantiva, caminho pontual deduzido, leitura de XML oficial de objeto ou geração
- leitura pontual com gate bloqueado só deve ocorrer para diagnostico mínimo da incompatibilidade em documentação local, estrutura, wrappers e metadados operacionais; não montar, testar existência, listar ou abrir caminho de XML oficial de objeto como fallback para responder pergunta de negocio
- o gate deve ser sequencial e atômico; não testar caminho filho antes da camada pai, por exemplo `KbIntelligence\kb-intelligence.sqlite` antes de `KbIntelligence`
- se o wrapper local documentado de consulta do índice estiver ausente, não listar `scripts` nem procurar wrappers alternativos, backups ou nomes parecidos; tratar como defasagem da pasta paralela e oferecer atualizacao via setup
- não substituir `last_xpz_materialization_run_at` por data do arquivo, `updated`, `generated_at`, `source_xpz`, data de relatório ou outro metadado aproximado

Para ler os metadados do índice pelo wrapper:

```powershell
.\scripts\Query-KbIntelligenceIndex.ps1 `
  -IndexPath "<PastaParalelaDaKb>\KbIntelligence\kb-intelligence.sqlite" `
  -Query index-metadata `
  -Format text
```

Se `index-metadata` falhar, retornar vazio ou não expor `last_index_build_run_at` ou `inventory_validation_status`, trate o índice como legado/incompativel ou sem metadado valido. Não siga para triagem substantiva, pesquisa ampla, caminho pontual deduzido em `ObjetosDaKbEmXml`, leitura de XML oficial de objeto ou geração de objetos; ofereca regeneracao/validacao do índice ao usuário.

Quando a validação do índice for parte relevante da resposta ou handoff, registre a decisão de forma curta. Em caso apto, informe `last_index_build_run_at >= last_xpz_materialization_run_at`, `inventory_validation_status=OK` e assinatura do extrator alinhada; em caso bloqueado, informe o campo/capacidade ausente, qual timestamp ficou defasado, assinatura do extrator ausente/defasada ou qual incompatibilidade semantica de inventario foi detectada.

## Assinatura do extrator (`extractor_signature_*`)

O motor `Build-KbIntelligenceIndex.py` grava na tabela `metadata`:

- `extractor_signature_version` — incrementada quando a cobertura ou regras do indexador mudam de forma material
- `extractor_signature_hash` — SHA-256 dos dados canônicos do manifesto `kb-intelligence-extractor-files.json` e dos conteúdos dos arquivos listados, normalizados para LF (`manifest-lf-v1`); não é o hash isolado de `Build-KbIntelligenceIndex.py`
- `extractor_signature_format` — formato de canonicalização usado para calcular o hash; o valor atual é `manifest-lf-v1`

`scripts/GeneXusKbIntelligenceExtractorSignature.py` define a versão e o formato, lê o manifesto e calcula a assinatura. `Build-KbIntelligenceIndex.py` importa esses valores e grava os três campos. O hash cobre o conjunto versionado do manifesto, não apenas o arquivo principal do extrator. A versão permanece quando a evidência continua a da versão já publicada. O hash muda com o conteúdo dos arquivos do manifesto, e o gate pede rebuild mesmo sem incremento de versão.

Contrato compartilhado: `scripts/GeneXusKbIntelligenceExtractorContract.ps1`; ele executa o calculador Python e exige Python 3 utilizável no `PATH`. Verificacao: `scripts/Test-GeneXusKbIntelligenceExtractorSignatureSelfTest.ps1` (sentinela `KB_INTELLIGENCE_EXTRACTOR_SIGNATURE_SELFTEST_OK`).

O gate `Test-*KbIndexGate.ps1` (molde em `xpz-kb-parallel-setup/examples/Test-KbIndexGate.example.ps1`) compara os três campos da metadata com a assinatura atual. Índices antigos sem qualquer desses campos passam no teste de timestamp mas falham neste passo — comportamento esperado após evolucoes como ampliacao de `INDEXED_SOURCE_TYPES`. Se Python estiver ausente quando o gate chegar à etapa da assinatura, ele bloqueia: `BLOCK:` no modo texto e `status=BLOCK` + exit `1` sob `-AsJson`; exit `8` é reservado ao rebuild.

## Schema e versionamento

O índice armazena `schema_version` na tabela `metadata`. O valor atual e `"5"` (inclui a tabela `transaction_attribute_writability` com `writability_rule_version`, a tabela `css_class` do catalogo de classes CSS, os marcadores de Pattern e `origin TEXT NOT NULL` na tabela `objects`). A assinatura atual usa `EXTRACTOR_SIGNATURE_VERSION="19"` e `EXTRACTOR_SIGNATURE_FORMAT="manifest-lf-v1"`.

O design e deliberado: o índice e artefato derivado e sempre regeneravel. Por isso não existe caminho de migracao de schema — qualquer mudanca estrutural no motor exige rebuild completo.

Consequencias operacionais:

- todo índice gerado antes da introducao de `schema_version` e tratado automaticamente como incompativel e bloqueia qualquer consulta com mensagem explicita de rebuild
- a cada evolucao de schema (`"1"` → `"2"` → `"3"` → `"4"` → `"5"`), todo índice em versão anterior bloqueia da mesma forma — comportamento esperado, não bug
- o erro de schema version e detectado pelo próprio `Query-KbIntelligenceIndex.py` antes de qualquer query, incluindo `index-metadata`; portanto o gate `Test-*KbIndexGate.ps1` também falha com `BLOCK:` em índices incompativeis
- a resposta correta a qualquer bloqueio por schema e rebuild via `Build-KbIntelligenceIndex.ps1`, nunca contorno por leitura direta do SQLite ou dos XMLs

## Domains em `PackagedModule` e origem dos objetos

O extrator lê somente os filhos `<Object>` diretos de `ExportFile/Objects` no Part `ed1b7b1c-2aaf-46eb-9ec5-db348f6fa3fc` de um `PackagedModule`, filtrando o GUID de `Domain`. Não há recursão nem FQFN sintetizado: sem atributo `fullyQualifiedName` qualificado, o filho é ignorado e registrado em `packaged_domain_skips`.

- Domain empacotado usa `name=fullyQualifiedName`, `origin=packaged-module`, GUID e `lastUpdate` do filho quando existem e caminho/hash do XML contêiner; Pattern fica `0/null`.
- Só Domains autorais e empacotados vencedores são inseridos. FQFN autoral tem prioridade; colisões posteriores de FQFN são ignoradas em ordem determinística (`PackagedModule` por `rel_path`, filhos por ordem XML). A consulta `idBasedOn` com módulo resolve apenas o FQFN exato; sem módulo, o mapa curto continua autoral.
- Relações podem apontar a um Domain empacotado, mas não partem dele. Em `object-info`, `impact-basic` e `functional-trace-basic`, `notice` esclarece que ele é alvo-only e que `file_path` é o XML contêiner.
- `metadata.packaged_domain_skips` é um JSON array no SQLite e no `validation_report`; `index-metadata` devolve a chave já parseada e o texto resume quantidade e até três amostras. O relatório mantém `objects_read_by_type` como contagem do inventário em arquivos e informa `packaged_domains_written`; `objects_written` soma as linhas autorais e os Domains empacotados vencedores gravados. Não há sidecar adicional.
- Em `object-info`, `who-uses`, `impact-basic` e `functional-trace-basic`, um Domain ausente cujo nome não contém `.` pode receber até cinco sugestões importadas por sufixo literal, case-insensitive, em ordem de nome. `_` e `%` são caracteres literais nessa sugestão. Em `who-uses`, `found=true` quando o alvo está em `objects` (mesmo sem relações) ou tem relações de entrada (mesmo sem linha em `objects`); só retorna `false` quando ambos estão ausentes.

Filtro de origem (`--origin` no Python, `-Origin` no wrapper; choices `kb-authored` e `packaged-module`):

- `list-by-type` lista só `kb-authored` por padrão; `--include-imported` remove esse filtro.
- `search-objects` por nome não filtra origem por padrão; `--origin` filtra e `--include-imported` é no-op. Busca só por `--instance-key` lista apenas autorais por padrão; `--include-imported` remove esse filtro.
- `css-classes` conserva sua regra: sem lookup nominal e sem origem explícita lista só autorais, e `--include-imported` remove esse filtro autoral; lookup por nome não filtra origem.
- `object-info`, `who-uses`, `what-uses` e `show-evidence` não recebem filtro de origem.
- O wrapper PowerShell define `PYTHONIOENCODING` com a codificação de saída do console apenas durante a chamada ao Python e restaura o valor anterior; assim JSON/texto mantêm Unicode ao atravessar o processo nativo.

## Objetos gerados por Pattern (autoral x gerado)

A tabela `objects` traz três colunas para separar objetos GERADOS por Pattern (WorkWith For Web) de AUTORAIS **de forma determinística**, sem heurística de nome (`ww*`/`*WC`/`*General`/`*Selection`):

- `is_generated_object` (`INTEGER NOT NULL DEFAULT 0`): `1` quando o objeto tem a propriedade de nível-objeto `IsGeneratedObject=True`; `0` caso contrário (autoral ou derivado).
- `pattern_object_id` (`TEXT`, nulável): o papel no Pattern (ex.: `TabGrid`, `TabTabular`, `View`, `Selection` em WebPanel; `ExportSelection`, `ExportTabGrid` em Procedure).
- `instance_key` (`TEXT`, nulável): a instância dona — `<type-GUID do WorkWithForWeb>-<nome da instância WorkWith>`. Pode ser nulo mesmo com `is_generated_object=1` (ex.: alguns Procedures gerados).
- `instance_name` (campo **derivado**, não é coluna): o nome da instância extraído de `instance_key` pelo motor de query, em `object-info`/`search-objects`/`list-by-type` (não em `attribute-info`, nem em `transaction-attributes`/`transaction-writable-attributes`). Sempre presente na saída, `null` quando não derivável (`instance_key` nulo ou não-canônico). Derivação ancorada no GUID canônico (`8-4-4-4-12`) + primeiro hífen; nunca `split` cego (hífens internos do nome são preservados). O mapeamento `pattern_object_id → forma-do-nome` (`Selection`=`WW<nome>`, `TabTabular`=`<nome>General`, etc.) é **convenção GeneXus, não contrato do repositório**.

A extração é **escopada ao `<Properties>` do objeto RAIZ** (parse XML por bytes; fallback regex do último bloco `<Properties>` só em XML malformado), nunca de `<Object>` aninhado em tipo-contêiner (`PackagedModule`, que empacota uma lib com objetos internos marcados). Os três campos aparecem no JSON de `object-info`/`search-objects`/`list-by-type`; no `--format text`, `object-info` mostra os três mais `instance_name`; `search-objects`/`list-by-type` mostram `generated=0/1` e, quando derivável, `instance_name=<nome>` (saída de lista compacta). A metadata do índice traz `generated_objects_count`.

Filtro determinístico (`--generated` / `--authored`, mutuamente exclusivos, em `search-objects` e `list-by-type`; switches `-Generated`/`-Authored` no wrapper `.ps1`):

- `Query-KbIntelligenceIndex.ps1 -IndexPath <sqlite> -Query list-by-type -ObjectType WebPanel -Generated` — só gerados
- `Query-KbIntelligenceIndex.ps1 -IndexPath <sqlite> -Query list-by-type -ObjectType WebPanel -Authored` — só autorais

### Reverse lookup por instância (`-InstanceKey`)

`search-objects` aceita `-InstanceKey` (`--instance-key`) para listar os objetos gerados por uma instância WorkWithForWeb. O motor **auto-detecta** a forma do argumento (regra de contrato):

- **nome plano** da instância (ex.: `WorkWithWebVolume`) → correspondência **exata, ignorando caixa** (`casefold`) contra o `instance_name` derivado;
- **chave completa** `<GUID canônico 8-4-4-4-12>-<nome>` → correspondência **exata, ignorando caixa** (`LOWER` do SQLite) contra `instance_key`;
- `<GUID>-` sem nome → **erro** (chave incompleta); GUID puro sem hífen → cai em nome (nenhum objeto casa).

A correspondência é sempre **exata, nunca parcial** (`WorkWithWebFoo` não casa `WorkWithWebFooBar`). Combina com `-ObjectType`, `-Generated`/`-Authored` e `-Limit`; com `-ObjectName`, os dois filtros combinam em **AND**. `search-objects` passa a exigir **pelo menos um** entre `-ObjectName` e `-InstanceKey`. `-InstanceKey` **só** vale em `search-objects` (em outra consulta → erro `--instance-key is only valid with search-objects.`).

- `Query-KbIntelligenceIndex.ps1 -IndexPath <sqlite> -Query search-objects -InstanceKey WorkWithWebVolume` — objetos gerados pela instância (por nome)
- `Query-KbIntelligenceIndex.ps1 -IndexPath <sqlite> -Query search-objects -InstanceKey <GUID>-WorkWithWebVolume` — idem (por chave completa)

**Nota de caixa (ASCII):** a comparação sem caixa da **chave completa** usa `LOWER()` do SQLite (ASCII); a do **nome** usa `casefold()` do Python (Unicode). A diferença só importa para nome de instância não-ASCII — a convenção GeneXus é ASCII.

**Nota de desempenho:** no modo nome sem `-ObjectName`/`-ObjectType`, a consulta varre a tabela e deriva o nome de cada linha; o `-Limit` recorta **após** o filtro (não reduz a varredura).

## Triagem exploratoria no PowerShell

Use consultas curtas e auditaveis quando precisar medir massa de padrão antes de propor novo incremento. Em Windows, prefira etapas pequenas a um one-liner longo.

Ordem sugerida de triagem:

1. contar ocorrências brutas
2. agrupar por valor ou prefixo relevante
3. abrir amostra curta de casos reais positivos e negativos
4. medir quantos casos realmente resolvem contra o inventario local

Se um agrupamento ou regex retornar zero de forma inesperada, não concluir ausencia de sinal de imediato. Primeiro abra uma ocorrência real no XML da KB para conferir o formato efetivo da propriedade e só depois ajuste o extrator.

Depois de separar por prefixo, não tratar prefixo promissor como relacao resolvida. Antes de propor incremento, medir quantos casos daquele prefixo realmente apontam para objeto existente no inventario local. Prefixos textual ou semanticamente próximos, como `exo:` e `ext:`, podem ter comportamentos metodologicos diferentes e não devem ser fundidos por intuicao.

Contar ocorrências textuais de `ATTCUSTOMTYPE` no acervo:

```powershell
Get-ChildItem -Path "<PastaParalelaDaKb>\ObjetosDaKbEmXml" -Recurse -File |
  Select-String -Pattern 'ATTCUSTOMTYPE' |
  Measure-Object
```

Agrupar valores de `ATTCUSTOMTYPE` por prefixo observavel:

```powershell
Get-ChildItem -Path "<PastaParalelaDaKb>\ObjetosDaKbEmXml" -Recurse -File |
  Select-String -Pattern 'ATTCUSTOMTYPE="([^"]+)"' -AllMatches |
  ForEach-Object { $_.Matches } |
  ForEach-Object { ($_.Groups[1].Value -split ':', 2)[0].ToLower() } |
  Group-Object |
  Sort-Object Count -Descending
```

Abrir amostra curta de valores reais antes de decidir contrato:

```powershell
Get-ChildItem -Path "<PastaParalelaDaKb>\ObjetosDaKbEmXml" -Recurse -File |
  Select-String -Pattern 'ATTCUSTOMTYPE="([^"]+)"' -AllMatches |
  ForEach-Object { $_.Matches } |
  ForEach-Object { $_.Groups[1].Value } |
  Select-Object -First 30
```

Evitar:

- one-liner longo com muitas interpolacoes, `:` e subexpressoes na mesma linha
- decidir incremento novo apenas por ocorrência textual bruta
- pular da contagem direta para alteracao de contrato sem amostra real

## Buscar objetos por nome

```powershell
.\scripts\Query-KbIntelligenceIndex.ps1 `
  -IndexPath "<PastaParalelaDaKb>\KbIntelligence\kb-intelligence.sqlite" `
  -Query search-objects `
  -ObjectName "*PlanilhaVolume*" `
  -Limit 10 `
  -Format text
```

Use `-ExactName` (ou `--exact-name` em `Query-KbIntelligenceIndex.py`) para correspondência exata case-insensitive em vez de substring (rota usada pelo preflight de identidade). Assim como as demais buscas por nome no SQLite, a comparação usa `LOWER()` padrão (case-insensitive apenas para ASCII).

## Localizar um objeto

```powershell
.\scripts\Query-KbIntelligenceIndex.ps1 `
  -IndexPath "<PastaParalelaDaKb>\KbIntelligence\kb-intelligence.sqlite" `
  -Query object-info `
  -ObjectType Procedure `
  -ObjectName procPlanilhaVolumeMovimento `
  -Format text
```

## Consultar atributo e gravabilidade transacional

Para consulta leve de atributo, sem varrer XMLs em massa:

```powershell
.\scripts\Query-KbIntelligenceIndex.ps1 `
  -IndexPath "<PastaParalelaDaKb>\KbIntelligence\kb-intelligence.sqlite" `
  -Query attribute-info `
  -ObjectName ClienteTotal `
  -Format text
```

Para listar atributos de uma Transaction com classificação **automática materializada** de gravabilidade (paridade com o gate; exige índice compatível: `schema_version=5`, `writability_rule_version=3`, assinatura atual do extrator e contagens de ocorrências coerentes):

```powershell
.\scripts\Query-KbIntelligenceIndex.ps1 `
  -IndexPath "<PastaParalelaDaKb>\KbIntelligence\kb-intelligence.sqlite" `
  -Query transaction-writable-attributes `
  -ObjectName Cliente `
  -Format text
```

As consultas `transaction-attributes` e `transaction-writable-attributes` leem somente a classificação **automática** materializada no build (`transaction_attribute_writability`); não aplicam manifestos nem decisões humanas. A paridade por identidade de ocorrência é exigida por `Test-GeneXusKbIntelligenceWritabilityParity.ps1`. `Test-GeneXusTransactionWritability.ps1` (9-TXW) e `Test-GeneXusNewWritableTargets.ps1` (9-PNW) são fachadas PowerShell sobre `GeneXusWritabilityOperational.py`, que preserva `GeneXusTransactionWritabilityCore.py` como dono da classificação automática. Com `-RequestPath`, a fachada publica a solicitação legível; `-DecisionPath` valida um manifesto local com ator, recibo, escopo, provas e predecessoras revalidados. Apenas decisão `applied` pode fornecer contexto efetivo, e só `effectiveWritable=true` autoriza a atribuição. `unclassified-*` e pendência inferencial exigem resolução ou bloqueiam a atribuição. Para analisar atribuições dentro de blocos `New` em `Procedure`, use 9-PNW; uma seleção humana de Table não altera a classificação automática.

Somente `attribute-info` depende do `source_root` em `index-metadata` e lê no disco o XML apontado pelo índice. Se o snapshot foi movido, apagado ou regenerado fora desse caminho, essa consulta pode falhar com `Indexed XML file not found`; restaure o snapshot no caminho esperado ou regenere o índice a partir do `ObjetosDaKbEmXml` atual. `transaction-attributes` e `transaction-writable-attributes` leem as ocorrências materializadas em `transaction_attribute_writability` no SQLite e não dependem desses XMLs no disco.

## Validar consultas de atributo e gravabilidade transacional

Depois de gerar ou localizar um índice SQLite com contrato compatível (`schema_version=5`, regra de gravabilidade `3`, assinatura atual e contagens de ocorrências coerentes), valide `attribute-info`, `transaction-attributes` e `transaction-writable-attributes` com o comando abaixo. Para incluir `attribute-info`, o `source_root` e o XML apontado precisam estar acessíveis; as consultas transacionais leem os dados materializados no SQLite.

```powershell
.\scripts\Test-KbIntelligenceQueries.ps1 `
  -IndexPath "<PastaParalelaDaKb>\KbIntelligence\kb-intelligence.sqlite" `
  -ValidationCasesPath ".\scripts\kb-intelligence-kbexemplo.validation-queries-writability.json" `
  -ValidationReportPath "<PastaParalelaDaKb>\KbIntelligence\kb-intelligence-validation-queries-writability.json" `
  -FailOnValidationFailure
```

Esses casos conferem dispatch, inexistência e leitura pontual em disco apenas para `attribute-info`. `transaction-attributes` e `transaction-writable-attributes` leem dados materializados no SQLite e não falham com `Indexed XML file not found` apenas porque os XMLs do `source_root` estão ausentes. `attribute-info` não substitui gates de gravabilidade. `transaction-writable-attributes` reflete a classificação automática materializada com paridade ao gate; nem `GATE_OK` do índice nem a consulta autorizam atribuições. Blocos `New` em `Procedure` ainda exigem `Test-GeneXusNewWritableTargets.ps1` antes de empacotar, e uma decisão humana só vale quando o resultado efetivo mostra `decisionState=applied` e `effectiveCanAssignInNew=true`.

Como esses casos validam consultas e trazem `query`, eles pertencem ao executor `Test-KbIntelligenceQueries.ps1`, não ao fluxo de regeneracao via `Build-KbIntelligenceIndex.ps1`.

Uma decisão `resolve-inferred-relation` aplicada pode tornar contextual a classificação de um membro FK inferido: com a relação exata confirmada, busca completa e nenhum outro impedimento, `contextualAnalysis` retorna `extended-fk-key`/`writable=true`. A classificação automática continua `unclassified-relation-pending`/`null`; a consulta do índice não lê nem aplica essa decisão.

## Consultar quem usa um objeto

```powershell
.\scripts\Query-KbIntelligenceIndex.ps1 `
  -IndexPath "<PastaParalelaDaKb>\KbIntelligence\kb-intelligence.sqlite" `
  -Query who-uses `
  -ObjectType Procedure `
  -ObjectName procPlanilhaVolumeMovimento `
  -Limit 10 `
  -Format text
```

## Consultar o que um objeto usa

```powershell
.\scripts\Query-KbIntelligenceIndex.ps1 `
  -IndexPath "<PastaParalelaDaKb>\KbIntelligence\kb-intelligence.sqlite" `
  -Query what-uses `
  -ObjectType WebPanel `
  -ObjectName wpRelatoriosDeMovimentosDeVolumes `
  -Limit 10 `
  -Format text
```

## Consultar evidencia

```powershell
.\scripts\Query-KbIntelligenceIndex.ps1 `
  -IndexPath "<PastaParalelaDaKb>\KbIntelligence\kb-intelligence.sqlite" `
  -Query show-evidence `
  -SourceType WebPanel `
  -SourceName wpRelatoriosDeMovimentosDeVolumes `
  -TargetType Procedure `
  -TargetName procPlanilhaVolumeMovimento `
  -Format text
```

`source_file` nas consultas de evidência vem de `evidence.source_file`. Em aresta de action escopada por aba gerada, ele aponta para o XML da WorkWith, onde a linha da action existe; o XML da aba continua em `object-info`. Isso não é o mesmo que `source_file` do objeto de origem em `object-info`.

## Triagem de impacto básico

O comando `impact-basic` resume dependentes diretos e dependencias diretas do objeto, ainda sem alterar o escopo de extracao.

```powershell
.\scripts\Query-KbIntelligenceIndex.ps1 `
  -IndexPath "<PastaParalelaDaKb>\KbIntelligence\kb-intelligence.sqlite" `
  -Query impact-basic `
  -ObjectType Procedure `
  -ObjectName procPlanilhaVolumeMovimento `
  -Limit 10 `
  -Format text
```

Para auditar uma relacao específica retornada por `impact-basic`, use `show-evidence`.

Essa consulta representa impacto técnico direto baseado no índice. Ela não prova impacto runtime completo.

## Triagem funcional básica

O comando `functional-trace-basic` monta uma trilha inicial para perguntas funcionais curtas:

- localiza o objeto principal
- combina dependentes e dependencias diretas
- prioriza objetos resolvidos e locais antes de literais `CustomType`
- oculta literais `CustomType` redundantes quando houver relacao resolvida equivalente na mesma linha
- indica XMLs oficiais que o agente deve abrir
- devolve trilha estruturada para resposta funcional curta

Ele não abre XML automaticamente, não interpreta regra de negocio e não substitui a leitura do XML oficial.

```powershell
.\scripts\Query-KbIntelligenceIndex.ps1 `
  -IndexPath "<PastaParalelaDaKb>\KbIntelligence\kb-intelligence.sqlite" `
  -Query functional-trace-basic `
  -ObjectType Procedure `
  -ObjectName procAjustaCompraGadoIdDeAnimais `
  -Limit 20 `
  -Format text
```

## Catalogo e uso de classes CSS (`css-classes`, `css-class-usage`)

O índice cataloga as classes CSS da KB (tabela `css_class`) e rastreia onde são usadas (relacoes `uses_css_class` / `uses_css_class_dynamic` em `relations`/`evidence`), cobrindo as duas falhas de falso "não existe": o inventario incompleto (classes do `DesignSystem` não viram objeto) e o uso invisivel (atribuicao por código `Controle.Class = ...`, não só `class="..."` no layout).

Camada 1 — catalogo. `css_class` unifica os dois modelos de tema, com `model` (`legacy-theme` de objetos `ThemeClass` | `design-system` de SCSS em `DesignSystem`) e `origin` (`kb-authored` | `packaged-module` de libs importadas). `legacy-theme` e marcado `deprecated=true` (candidato a migracao para DesignSystem). A visao padrão lista só `kb-authored`; um lookup nominal (`-ObjectName`) **nunca** filtra origem, para não produzir falso "não existe" de classe importada.

```powershell
# catalogo autoral (kb-authored); use -IncludeImported ou -Origin packaged-module para libs
.\scripts\Query-KbIntelligenceIndex.ps1 `
  -IndexPath "<PastaParalelaDaKb>\KbIntelligence\kb-intelligence.sqlite" `
  -Query css-classes -Model design-system -Format text

# lookup de uma classe especifica (case-sensitive; acha tambem importada)
.\scripts\Query-KbIntelligenceIndex.ps1 `
  -IndexPath "<PastaParalelaDaKb>\KbIntelligence\kb-intelligence.sqlite" `
  -Query css-classes -ObjectName AttributeAvisos -Format text
```

Camada 2 — uso. `css-class-usage -ObjectName <classe>` lista os usos resolviveis (layout em `class`/`cellClass`/`rowClass`/`formClass`; código em `Controle.Class = "..." | 'A B' | StyleClass:x | ThemeClass:y`) com **localizador = objeto + snippet** (no layout tudo vem numa linha só, entao `line` e pouco útil). Sem `-ObjectName`, devolve um overview com os totais e a lista de classes **usadas mas não catalogadas** (cross-check da regra de ouro). A saida declara honestamente a cobertura: `dynamic_uses_total` conta as atribuicoes `.Class=` dinamicas (variável `&v` / `Format()`) que **não** são atribuiveis a uma classe por nome. `found_in_catalog=false` significa classe usada mas não catalogada (ex.: importada não varrida), **não** inexistente.

```powershell
.\scripts\Query-KbIntelligenceIndex.ps1 `
  -IndexPath "<PastaParalelaDaKb>\KbIntelligence\kb-intelligence.sqlite" `
  -Query css-class-usage -ObjectName AttributeAvisos -Format text
```

Salvaguarda: a tabela e acelerador de triagem com frescor por gate, não verdade exaustiva. Para operacao destrutiva (renomear/remover classe), conferir por busca literal no XML antes de agir.

## Validar consultas de impacto básico

Depois de gerar ou localizar um índice SQLite, valide o comportamento operacional de `impact-basic` com:

```powershell
.\scripts\Test-KbIntelligenceQueries.ps1 `
  -IndexPath "<PastaParalelaDaKb>\KbIntelligence\kb-intelligence.sqlite" `
  -ValidationCasesPath ".\scripts\kb-intelligence-kbexemplo.validation-queries-impact.json" `
  -ValidationReportPath "<PastaParalelaDaKb>\KbIntelligence\kb-intelligence-validation-queries-impact.json" `
  -FailOnValidationFailure
```

Esses casos conferem comportamento de consulta. Eles não regeneram o índice nem substituem as baterias de extracao.

Escolha o executor pelo formato do caso. Casos com campo `query` pertencem a validação de consultas; casos com `source`, `target` e `expected_rule` pertencem a validação de extracao/geracao.

### Campos dos casos de relação (extração / geração)

Além de `source`, `target`, `expected_rule` e `expectation` (texto livre):

| Campo | Papel |
| --- | --- |
| `should_exist` | Default `true`. Se `false`, o caso passa só quando a aresta **não** existe. |
| `require_source_exists` | Se `true`, falha quando o `source` não está no inventário do build. |
| `require_property_in_source` | String (valor esperado) ou objeto `{ "value": "..." }`. Exige Property `idBasedOn` com esse valor no XML da origem, **fora** de CDATA/comentário (mesma máscara do extrator). Serve para evitar falso verde em `should_exist:false` quando a Property nem existe de verdade. |
| `require_target_exists` | Se `true`, falha quando o `target` tipado não está no inventário. |
| `require_target_fully_qualified_name` | Compara o `fullyQualifiedName` do alvo (exige `require_target_exists`). Comparação case-insensitive. |

Precondições (`require_*`) rodam **antes** da checagem da aresta; se alguma falhar, o caso falha sem olhar `should_exist`.

## Cuidado com validacoes SQLite no Windows

Depois de gerar um SQLite temporario novo, prefira executar validacoes em sequência contra esse arquivo. Evite rodar validacoes paralelas contra o mesmo banco recem-gerado.

Se houver necessidade real de paralelizar, use copias temporarias independentes do SQLite para cada validação.

Falhas transitorias de acesso, lock ou tabela ainda não visivel no Windows devem ser reexecutadas primeiro em sequência antes de serem tratadas como falha real de contrato ou regressao do índice.

## Validar inventario ampliado de tipos

Depois de regenerar o índice, valide a presenca de tipos ampliados com:

```powershell
.\scripts\Test-KbIntelligenceQueries.ps1 `
  -IndexPath "<PastaParalelaDaKb>\KbIntelligence\kb-intelligence.sqlite" `
  -ValidationCasesPath ".\scripts\kb-intelligence-kbexemplo.validation-inventory-extended.json" `
  -ValidationReportPath "<PastaParalelaDaKb>\KbIntelligence\kb-intelligence-validation-inventory-extended.json" `
  -FailOnValidationFailure
```

Esses casos conferem inventario de objetos e comportamento conservador de `impact-basic` para tipos sem relacoes extraidas.

Cobertura mínima adicional recomendada para evitar falso verde de inventario:

- pelo menos um caso positivo de `Transaction` em `object-info`
- um caso de tipo com envelope próprio, como `Attribute`
- um caso de tipo recentemente acrescentado ao catalogo, quando houver

## Validar relacoes semanticas

Depois de regenerar o índice, valide a resolucao semantica aprovada com:

```powershell
.\scripts\Build-KbIntelligenceIndex.ps1 `
  -SourceRoot "<PastaParalelaDaKb>\ObjetosDaKbEmXml" `
  -OutputPath "<PastaParalelaDaKb>\KbIntelligence\kb-intelligence.sqlite" `
  -ValidationReportPath "<PastaParalelaDaKb>\KbIntelligence\kb-intelligence-validation.json" `
  -ValidationCasesPath ".\scripts\kb-intelligence-kbexemplo.validation-extraction-semantic.json" `
  -FailOnValidationFailure
```

Esses casos conferem relacoes semanticas. Eles devem ser executados junto com as baterias de extracao quando houver rodada oficial.

Para validar especificamente a extracao de criacao de WebComponent por `<WebPanel>.Create(...)`, use a bateria dedicada da KB paralela que tiver esse caso real. Exemplo em FabricaBrasil:

```powershell
.\scripts\Build-KbIntelligenceIndex.ps1 `
  -SourceRoot "C:\Dev\Prod\Gx_FabricaBrasil\ObjetosDaKbEmXml" `
  -OutputPath ".\Temp\kb-intelligence-fabricabrasil-webcomponent-create.sqlite" `
  -ValidationReportPath ".\Temp\kb-intelligence-fabricabrasil-webcomponent-create-validation.json" `
  -ValidationCasesPath ".\scripts\kb-intelligence-fabricabrasil.validation-extraction-webcomponent-create.json" `
  -FailOnValidationFailure
```

Essa bateria cobre `webpanel_dot_create` e deve ser tratada como validação de extracao/geracao, não como validação de consulta.

Self-test local (não depende de pasta paralela real) para `Property Formula` em `Attribute`:

```powershell
.\scripts\Test-KbIntelligenceAttributeFormulaExtractionSelfTest.ps1
```

Self-test local (não depende de pasta paralela real) para formas de chamada de `Procedure` resolvidas pelo inventario real, sem depender de prefixos como `proc*`, e para `WebPanel.Popup(...)` e actions escopadas por aba gerada (`workwith_tab_action_gxobject`, incluindo não vazamento entre abas e `source_file` no XML da WorkWith):

```powershell
.\scripts\Test-KbIntelligenceProcedureCallFormsSelfTest.ps1
```

Self-test local (não depende de pasta paralela real) para chamada de método em variável `exo:<ExternalObject>` e protecao contra falso positivo por substring em chamada direta de `Procedure`:

```powershell
.\scripts\Test-KbIntelligenceExternalObjectMethodExtractionSelfTest.ps1
```

Self-test local (não depende de pasta paralela real) para o sinal determinístico gerado-por-Pattern (`IsGeneratedObject`/`PatternObjectId`/`InstanceKey`) na tabela `objects`, com guarda contra marcadores de `<Object>` aninhado em `PackagedModule` e o caminho de fallback regex para XML malformado:

```powershell
.\scripts\Test-KbIntelligenceGeneratedObjectExtractionSelfTest.ps1
```

Self-test local (não depende de pasta paralela real) para `idBasedOn`→`Domain` (`based_on_domain`, funcionalidade introduzida no extrator 13): escopo além de `Attribute`, resolução de Domain em `PackagedModule` pelo FQFN, prioridade authored, skips auditáveis, filtros de origem, sugestões literais, avisos target-only, máscara CDATA/comentário em passagem única e dedup:

```powershell
.\scripts\Test-KbIntelligenceIdBasedOnDomainSelfTest.ps1
```

Self-test local do lexer/máscara de `Source` (incremento 17a): 1:1/CRLF, três estados, spans, classificação `code`/`events`/`layout`/`serialized`, bloco misto, `native-skip`, falha exit `9` com SQLite pre-existente intacto, `-AllowMaskDegraded` e metadata de máscara:

```powershell
.\scripts\Test-GeneXusSourceLexerSelfTest.py
.\scripts\Test-KbIntelligenceSourceMaskSelfTest.ps1
```

Self-tests Python locais do extrator, da assinatura e da gravabilidade do KbIntelligence:

- `Test-GeneXusKbIntelligenceExtractorSignatureSelfTest.py` — fixa vetores de versão, formato e hash e valida o contrato da assinatura.
- `Test-KbIntelligenceDirectCallMatcherSelfTest.py` — compara o casador de chamada direta com a alternância, inclusive a devolução pelo texto passado a `finditer`.
- `Test-GeneXusKbIntelligenceWritabilityQuerySelfTest.py` — cobre as consultas de gravabilidade e seus bloqueios fail-closed.
- `Test-GeneXusTransactionWritabilitySelfTest.py` — cobre classificação automática por ocorrência e contexto de gravabilidade.
- `Test-GeneXusWritabilityOperationalSelfTest.py` — cobre operações, provas, decisões e integração das fachadas 9-TXW/9-PNW.

Cada teste requer Python 3 utilizável. O teste operacional também requer PowerShell 7.4 (`pwsh`) para executar a integração das fachadas.

```powershell
python .\scripts\Test-GeneXusKbIntelligenceExtractorSignatureSelfTest.py
python .\scripts\Test-KbIntelligenceDirectCallMatcherSelfTest.py
python .\scripts\Test-GeneXusKbIntelligenceWritabilityQuerySelfTest.py
python .\scripts\Test-GeneXusTransactionWritabilitySelfTest.py
python .\scripts\Test-GeneXusWritabilityOperationalSelfTest.py
```

Casos positivos de `Property Formula` em KBs de producao ficam catalogados em `kb-intelligence-kbexemplo.validation-extraction-semantic.json` (ids `phase5-case-65..68`, como catálogo compartilhado) e em baterias dedicadas por KB: `kb-intelligence-fabricabrasil.validation-extraction-attribute-formula.json`, `kb-intelligence-wseducacaospteste.validation-extraction-attribute-formula.json`. Validar cada bateria no rebuild da pasta paralela correspondente — não no path genérico dos exemplos.

Esses casos usam `source`, `target` e `expected_rule`, entao devem rodar no gerador/indexador. Se forem enviados por engano para `Test-KbIntelligenceQueries.ps1`, o resultado deve ser tratado primeiro como executor incompativel, não como regressao real da regra.

## Validar triagem funcional básica

Depois de localizar ou regenerar o índice canonico, valide `functional-trace-basic` com:

```powershell
.\scripts\Test-KbIntelligenceQueries.ps1 `
  -IndexPath "<PastaParalelaDaKb>\KbIntelligence\kb-intelligence.sqlite" `
  -ValidationCasesPath ".\scripts\kb-intelligence-kbexemplo.validation-queries-functional-trace.json" `
  -ValidationReportPath "<PastaParalelaDaKb>\KbIntelligence\kb-intelligence-validation-queries-functional-trace.json" `
  -FailOnValidationFailure
```

Esses casos conferem apenas a montagem da trilha funcional básica. Eles não provam comportamento runtime nem substituem leitura do XML oficial.

Como esses casos validam consultas e trazem `query`, eles pertencem ao executor `Test-KbIntelligenceQueries.ps1`, não ao fluxo de regeneracao via `Build-KbIntelligenceIndex.ps1`.

### Amostra de envelope XML (Properties vs Part)

- `scripts/Invoke-ParallelKbEnvelopeScan.ps1`: varre pastas paralelas com `ObjetosDaKbEmXml` sob `C:\Dev\Test` e `C:\Dev\Prod` (ou `-KbRoots` explicitos) e classifica amostra por tipo (`only_properties_in_sample`, `has_part_in_sample`, `absent`). Uso tipico antes de alterar `queryableByKbIntelligence` no catalogo.

## Saidas

- `json`: formato padrão para consumo por agentes e automacoes
- `text`: formato curto para leitura rápida em conversa ou terminal

## Regras de uso por agente

- consultar por `tipo + nome`, nunca apenas nome
- procurar primeiro por `KbIntelligence\kb-intelligence.sqlite` na pasta paralela da KB
- ignorar pastas `ArquivoMorto`, salvo pedido explicito do usuário para análise histórica
- tratar o SQLite como derivado e regeneravel
- manter o XML oficial como fonte normativa
- antes de alterar objeto GeneXus coberto pelo índice, executar `impact-basic` apenas quando o tipo tiver `queryableByKbIntelligence=true`; para tipos com flag `false`, usar `object-info` e leitura XML (o query semantico retorna exit `11`)
- tratar `impact-basic` como impacto técnico direto, não como prova funcional completa
- para perguntas funcionais curtas, `functional-trace-basic` pode reduzir a coleta inicial, mas a resposta final ainda deve separar `Evidencia direta`, `Leitura adicional do XML`, `Inferencia forte` e `Hipotese`; esse contrato cobre só evidência derivada do XML, e relatos não rastreados (`Relato não rastreado`, nível da `02`) são classificados fora da resposta do índice
- usar a linha e o `snippet` apenas como evidencia técnica, não como prova funcional completa
- quando a mudanca exigir semantica GeneXus, abrir o XML e revisar o `Source` efetivo
