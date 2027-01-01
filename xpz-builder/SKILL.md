---
name: xpz-builder
description: Generates and clones GeneXus XPZ objects conservatively — validates structure, applies risk rules, serializes envelope
---

# xpz-builder

Generates GeneXus XML objects for XPZ packaging using conservative cloning from empirical templates. Applies risk rules, validates structure, and serializes the correct XPZ envelope. Does not affirm import or build success — that requires external IDE validation.

> **Aviso de leitura (arquivo > 46 KB):** este `SKILL.md` excede 46.080 bytes e pode truncar numa leitura única. Se truncar, leia as seções críticas abaixo antes de agir.
> - **Invariantes críticas:** declarar a round spec antes de listar/inferir lote; usar `New-XpzImportPackage.ps1` (9-FD fail-closed: `-ApprovedAttributeChangesPath` só cobre `idBasedOn` `Domain:X` → `Domain:Y`); nunca editar `ObjetosDaKbEmXml`; nunca inventar Part GUID nem usar inteiro em `ObjectIdentity/@Type`; nunca entregar XML com `lastUpdate` estático/velho; nunca afirmar sucesso de import/build sem validação externa.
> - **Mapa de seções críticas (após 46 KB):** `## WORKFLOW`, `## INVENTÁRIO PÓS-BUILD DO PACOTE`, `## WWP PACKAGING`, `## XSD TO DOMAIN / SDT`, `## QUALITY CHECKLIST`, `## CONSTRAINTS`.

---

## GUIDELINE

Generate or clone GeneXus XPZ objects only from comparable structural templates. Abort when a suitable template does not exist. Never invent structure.

If the flow depends on a KB parallel folder structure and that structure is not yet mounted or validated, stop and use `xpz-kb-parallel-setup` first.

## CORPUS-TO-FRONT COPY

For corpus-to-front copying, follow `02-regras-operacionais-e-runtime.md`, section “Cópia segura do acervo para a frente”: `Copy-GeneXusAcervoToFront.ps1` preserves typed `-ObjectList Tipo:Nome`; `-ObjectNames` remains literal. Typed selection uses canonical catalog names/unique folder aliases, never Export labels. Pass `-ParallelKbRoot` for a local override or `-CatalogOverridePath` explicitly; the canonical local Copy wrapper forwards its root. GUID pairing, incomplete identity, duplicate GUIDs and physical destination collisions must be checked before copying. Unlike informational duplicate-GUID findings in 9-FD, Copy blocks ambiguous writes. Simple requests already represented by the front finish through existing-object processing; typed requests require the same type. Copy retains its own findings contract; migration to common 9-FD fields remains deferred in `999`.

## PATH RESOLUTION

- This `SKILL.md` lives inside a skill subfolder under the repository root.
- Resolve every `../arquivo.md` reference relative to the directory of this `SKILL.md`, not relative to the current working directory.
- In practice, `../` points to the shared methodological base in the parent directory of this skill folder.

---

## TRIGGERS

Use this skill for:
- User asks to generate an XPZ for a specific GeneXus object type
- User asks to clone, rename, or adapt an existing XML object
- User asks to package one or more objects into an XPZ envelope
- User asks to validate an XML object before packaging
- User asks which template or molde to use for a given object type
- User asks how to construct the `<ExportFile>` envelope
- User asks to create or update a `Domain` or `SDT` from `.xsd` schemas (load [xsd-to-domain-sdt.md](xsd-to-domain-sdt.md))

Do NOT use this skill for:
- Analyzing or classifying existing XML without modification intent (use `xpz-reader`)
- Questions about GeneXus runtime, build behavior, or IDE configuration
- Generating KnowledgeBase-level exports or full KB backups
- Affirming that generated XPZ will import or build without errors
- Locating or finding objects in the KB corpus by name, type, or function (use `xpz-index-triage` first when a KbIntelligence index is available)

If the main need is to prepare or validate the initial folder structure around the KB before any packaging flow, use `xpz-kb-parallel-setup`.

---

## RESPONSIBILITIES

- Identify the target object type and locate the most comparable structural template
- Apply risk assessment from [03-risco-e-decisao-por-tipo](../03-risco-e-decisao-por-tipo.md) before proceeding
- Abort if no comparable structural template exists and risk is high or very high
- For each GeneXus object type present in the batch, load the corresponding satellite under `responsibilities-by-type/` end-to-end before generating, editing, or packaging the XML, in addition to this `SKILL.md`. Satellites consolidate type-specific RESPONSIBILITIES and QUALITY CHECKLIST entries. Available satellites: `responsibilities-by-type/transaction.md` (Transaction), `responsibilities-by-type/webpanel.md` (WebPanel), `responsibilities-by-type/panel.md` (Panel, especialmente Panel SD), `responsibilities-by-type/dataprovider.md` (DataProvider), `responsibilities-by-type/dataview.md` (DataView), `responsibilities-by-type/api.md` (API; carrega também `responsibilities-by-type/api-gam-runtime.md`, a pré-condição de segurança GAM em runtime que bloqueia declarar "seguro" sem o smoke 2 fases), `responsibilities-by-type/procedure.md` (Procedure, incluindo simple report Procedure), `responsibilities-by-type/file.md` (File; parte genérica sempre, parte `.xlsx` quando o `File` carrega template de `ExcelDocument`), `responsibilities-by-type/workwithforweb.md` (WorkWithForWeb). For `SDT` and `Domain` generated or updated from `.xsd`, there are no `responsibilities-by-type/sdt.md` or `responsibilities-by-type/domain.md` satellites; load the flow-based satellite [xsd-to-domain-sdt.md](xsd-to-domain-sdt.md) instead.
- Treat any extra block opened after the first one as an `adjacent block` and open it only when there is explicit functional dependency with the primary edit block
- Name every justified block transition in the review or packaging rationale, instead of silently widening the edit scope
- State the intended conclusion or effect scope at the smallest functional level supported by the delta, including execution context when that distinction matters
- Clone conservatively: preserve `Object/@guid`, `parent*`, `moduleGuid`, all recurring Part types
- Apply XPZ envelope rules from [02-regras-operacionais-e-runtime](../02-regras-operacionais-e-runtime.md)
- Choose package format for deltas of existing objects by validated local precedent first, distinguishing explicitly between embedded-object packages under `<Objects>` and packages that use `<FilePath>` to point to external XML
- Treat local precedent as strong only when the same KB trail shows compatible object type, compatible operation nature, and compatible batch materialization style
- Abort for confirmation instead of extrapolating from weak analogy when no strong enough local precedent justifies the package format
- Treat `runtime`, `Import File Load`, `Import`, and `Specification` as distinct validation layers; success in one does not authorize conclusions about the others
- Validate `Source` compatibility by methodology first: GeneXus semantic rules plus the XPZ trail and `nexa`; use KB corpus search only as fallback when the methodological base does not cover the case
- Separate explicitly `well-formed XML` from `probably importable object` before packaging; never treat XML parse success alone as enough when the object depends materially on `Source`
- When a local XML candidate already exists on disk and depends materially on `Source`, run `..\scripts\Test-GeneXusSourceSanity.ps1 -InputPath <arquivo>` before packaging; treat `sourceSanityStatus=fail` as a hard stop and `warn` as consultative conservative review
- Source indent (Procedure+Source allowlist v1): `..\scripts\Test-GeneXusSourceIndentation.ps1 -InputPath <arquivo> [-BaselinePath <xml-pre-wrap-do-mesmo-objeto> | -AcervoPath ...] [-AbsoluteIndentCheck]`. Motor findings stay `warn`/`inconclusive` and must not fold into `probablyImportable`. **Process gate for wrap / else / new block that recontextualizes existing lines:** before packaging, run with `-BaselinePath` pointing to the snapshot **immediately pre-wrap** of the same object (not the same physical file as `InputPath`); read that object's Source **part** (`parts[].baselineStatus=compared`), not only the top-level aggregate; **ABORT packaging** if findings include `indent-context-depth-drift` (depth rose on `preserved`/`reindented` without enough indent — emitted with compared baseline even without Absolute). Deepening the recontextualized body by one level (observed unit) is part of the approved functional delta, not whitespace churn outside the delta — **NEVER** omit that +1 to “minimize indent churn”. `-AcervoPath` is **not** an automatic wrap baseline: use it only when that path is the immediately pre-wrap state of the same object; a stale corpus copy makes the gate lie. `-AbsoluteIndentCheck` remains **opt-in** and consultative for inherited under-depth without depth increase. Prefer pointed `-BaselinePath` on large KBs; directory `-AcervoPath` still walks every `*.xml` once per run. Outside Procedure+Source the motor is `not-applicable` — manual indent review; do not treat that as a green light. If `unitMode=mixed` / `indent-inconclusive` blocks asserting drift, treat as lack of evidence (do not package) without inventing a new detector
- Classify each package candidate by content delta as `requested change`, `necessary auxiliary change`, or `extra unrequested change` before packaging
- Require explicit signaling before packaging when a candidate item remains as `extra unrequested change`, including metadata, reserialization, or known noise that is not strictly required
- Generate valid GeneXus `lastUpdate` timestamp by mechanical rule, not by literal guess: for a modified object use `max(UtcNow + 60s, official-corpus lastUpdate + 60s)` and then reread the saved XML to confirm the persisted value
- In successive rounds over the same front, seed the working copy from the previous round's XML so earlier unimported edits are retained; the package remains a delta containing only changed objects and necessary dependencies. This does not bypass 9-FD against the official corpus. Follow the existing `lastUpdate` rule above and the section on successive edits below; do not duplicate or weaken that contract
- Preserve the official `lastUpdate` only for objects that are intentionally reenviados sem mudanca as dependency or package-composition closure
- Treat `lastUpdate` equal to or older than the official corpus as a blocking defect when the object was modified in the round
- Treat manually rounded timestamps, copied timestamps from another file, copied baseline `lastUpdate` on a modified object, or arbitrary future values as invalid `lastUpdate` generation
- Treat `ObjetosDaKbEmXml` as official snapshot and read-only for agents
- Treat any detected or intended edit in `ObjetosDaKbEmXml` for a delta that has not yet returned by official KB re-export as an explicit process error, not as a mere operational detail
- Editing `ObjetosDaKbEmXml` does **not** affect the packaging output — the packaging motor reads from the front folder (`ObjetosGeradosParaImportacaoNaKbNoGenexus/<Frente>/`), never from the corpus; if the agent edits the corpus expecting the package to pick up that version, the package will use the stale version from the front; this is an anti-pattern that the 9-FD gate detects (see `02-regras-operacionais-e-runtime.md`, anti-padrão "editar acervo esperando que o pacote pegue")
- If the object has not yet returned from the KB by official export, perform the work only in `ObjetosGeradosParaImportacaoNaKbNoGenexus`
- When creating an altered copy of GeneXus XML in `ObjetosGeradosParaImportacaoNaKbNoGenexus`, preserve the source XML outside the approved functional delta; the default operation is surgical editing, not broad reconstruction or full-file reserialization
- Outside the approved delta, preserve comments, `CDATA`, indentation, blank lines, node order, line endings, and inherited whitespace; do not introduce trailing spaces or tabs on new or modified lines
- Before packaging, compare the altered copy against the source XML and confirm that the diff contains only the intended delta; whitespace-only changes, indentation churn, line-ending churn, removed comments, or serialization churn outside the delta are process noise and must be corrected or explicitly approved before delivery
- `git diff --check` is not authorization to clean the whole XML file. Mechanical protection is partial in this version: the 9-FD gate used by `New-XpzImportPackage.ps1` detects strong removal of inherited trailing whitespace against a unique-GUID baseline; it does not detect newly introduced trailing whitespace and is not a complete whitespace, reindentation, or EOL detector. `front-textual-fidelity-info` is informational only when there was a unique-GUID baseline but comparable UTF-8 text reading/decoding failed. On textual blocking, rebuild via `Copy-GeneXusAcervoToFront.ps1` with an explicit target (`-ObjectList`, `-ObjectNames`, or `-ObjectGuids`) and reapply only the functional delta; explicit targets may overwrite an already edited/newer front copy.

### Domain drift between front and acervo (9-FD)

- `Test-GeneXusFrontAcervoDrift.ps1` now compares autonomous front `Object` roots whose type is `Domain` with the same GUID under the acervo's direct `Domain/` folder. It uses `types.Domain.objectTypeGuid` from `gx-object-type-catalog.json`; only an absent or invalid catalog entry permits the canonical approved fallback `00972a17-9975-449e-aab1-d26165d51393`. A valid divergent catalog GUID is recognized as the conflicting Domain identity and blocks without fallback. Duplicate/missing GUIDs, name/FQN collisions, ambiguous matches, unreadable baselines, incomplete direct/global/embedded scans, and unreadable, unresolvable, or rootless Domain input (`domain-input-unreadable`, in explicit mode and in the front-folder route) block safe classification; embedded Domain GUIDs in `PackagedModule` prevent a false “new” result.
- For a matched Domain, the gate observes root attributes `name`, `fullyQualifiedName`, `moduleGuid`, `parentGuid`, and `description`, plus properties in `Object/Properties` and `Object/Part/Properties`, keyed by their container and `Part/@type`. It preserves `absent`, `empty`, and `value` states, and blocks duplicate or malformed property structures. `IDEnumDefinedValues` is parsed using escaped `;` and `,` delimiters; invalid/ambiguous rows and absent↔empty enum changes block, adding new values, non-reused identifiers, descriptions, or changing order require exact confirmation, and removing a value, changing a stored value (reported as removal), or reusing an identifier always block.
- Conditional properties are `AUTONUMBER`, `AUTONUMBER_FORREPLICATION`, `AUTONUMBER_START`, `AUTONUMBER_STEP`, `AddEmptyItem`, `ATT_PICTURE`, `AttAvgLen`, `AttCollection`, `ControlType`, `EmptyAsNull`, `idBasedOn`, `idCHARCASE`, `idDATEFORMAT`, `idHOURFORMAT`, `Name`, `Description`, and `NotifyContextChange`. Root attribute changes listed above also require exact confirmation. `Length` and `AttMaxLen` increases require exact confirmation after external impact review; reductions always block. `ATT_INITIAL_VALUE`, `ATTCUSTOMTYPE`, `Decimals`, `IsDefault`, and `Signed` always block, including when an approval is supplied. Container/Part type changes and ambiguous Description representation also block.
- `-ApprovedDomainChangesPath` accepts only UTF-8 JSON without BOM with `kind=domain-drift-approvals` and `schemaVersion=1`. Each approval must match the finding's GUID, field, root/property location, container, `Part/@type` where applicable, component, enum stored value where applicable, and old/new states and values. Invalid, duplicate, unused, or non-matching approvals block. The exact approval authorizes that XML difference only; it does not supply evidence about references, SQL/DBMS, import, Rebuild All, build, or runtime.
- Both package routes run this classifier before writing: `New-XpzImportPackage.ps1` forwards the approval path and always gates before its Python engine; `Build-GeneXusImportFileEnvelope.ps1` runs the same pre-gate before removing/replacing `OutputPath`, even with `-SkipGate` or `-Force`. An `ExportFile` containing nested Domain roots is blocked as unsupported input; non-Domain nested objects do not create Domain findings. The direct Python engine is unchanged and is not a safe substitute for the PowerShell wrapper. The envelope publishes `domainDrift.status`, `domainDrift.domainsScanned`, and `domainDrift.findings`.
- For modern `SDT` front objects (canonical `Object/@type` SDT GUID), the same gates compare the `Item`/`LevelInfo` identity map against the baseline under `SDT/` in the acervo. A changed element GUID blocks unless covered by an exact `kind=sdt-item-guid-churn-approvals` / `schemaVersion=1` JSON passed via `-ApprovedSdtItemGuidChurnPath`; invalid maps/baselines/approvals block. Legacy SDT envelopes and non-SDT objects keep their previous behavior. The envelope blocks with `stage=front-sdt-item-guid-churn` before touching `OutputPath` and publishes `sdtItemGuidChurn`. When the gate runs through the front-based wrapper, its JSON projects that block as `driftSdtItemGuidChurn` (status, blocked, counters, findings, issues, approvalStatus/approvalReason). The explicit `-ObjectXmlPaths` mode of `Test-GeneXusFrontAcervoDrift.ps1` remains Domain-only and does not run the SDT identity comparison; the envelope calls this SDT pre-gate directly.

### Edição cirúrgica de XML e limitações da ferramenta Edit do harness

- Fluxo obrigatório: copiar o XML oficial de `ObjetosDaKbEmXml` para a frente em `ObjetosGeradosParaImportacaoNaKbNoGenexus` e editar **somente** o delta funcional aprovado na cópia de trabalho; nunca editar `ObjetosDaKbEmXml` diretamente.
- A edição cirúrgica padrão **não** é a ferramenta **Edit** do harness (substituição por trecho em chat) em XML GeneXus com `Source`, `Rules` ou `CDATA` longos. Essa ferramenta pode: (1) normalizar linhas em branco indentadas (tabs/espaços herdados) para quebra de linha pura; (2) tratar `\n\t\t\t\t\n` e `\n\n` como equivalentes na comparação, impedindo correção por novo Edit; (3) introduzir espaços ou tabs no fim de linha ou ampliar o diff para longe do trecho pretendido.
- **Preferido** para alterar XML de objeto: `scripts/Edit-GeneXusXmlSurgical.ps1` (modos `Replace` e `InsertAfter`, validação de âncora — ocorrências literais **não sobrepostas**, esquerda→direita —, bump automático de `lastUpdate` com escape `-PreserveLastUpdate` para dependência reenviada sem mudança, `-DryRun` e `-AsJson`). `-ExpectedAnchorCount` apenas **valida** a contagem: com mais de uma ocorrência é obrigatório `-ApplyToAllOccurrences`, senão a rodada devolve `18 AMBIGUOUS_APPLY_SCOPE`; `-Replacement ''` é **remoção** válida em `Replace`. Quando o baseline oficial estiver disponível, passar `-LastUpdateBaselinePath` apontando para o XML em `ObjetosDaKbEmXml`. Exemplo de referência — transcrever as chamadas na sessão; não copiar o `.example.ps1` como orquestrador: [examples/Edit-GeneXusXmlSurgical.example.ps1](examples/Edit-GeneXusXmlSurgical.example.ps1). Os erros são estruturados (`code` string + `exitCode` por script); comentar o contrato pelo `code`, nunca pelo número. Não substituir esse script por outro criado na frente. A proibição de `.ps1` novo no lugar de um script pronto está em `AGENTS.md`, seção `Scripts das skills XPZ`. A ferramenta **Edit** do harness também não é caminho principal.
- **Sem `.ps1` descartável na rodada** (em `Temp` ou alhures, qualquer nome) para **preparar payload e/ou chamar** este motor — inclusive criar um `*.example.ps1` novo ou copiar example existente para `Temp`/frente como orquestrador. **Uso/leitura** de `xpz-builder/examples/*.example.ps1` já existentes no repositório permanece OK. Chamar `scripts/Apply-ApprovedPatch.ps1` no fluxo de patch já aprovado **não** é afetado; esse script **não** substitui este motor na edição de XML GeneXus. `foreach` na sessão `pwsh` já aberta, sem gravar `.ps1`, OK. Aceite humano explícito sob `AGENTS.md`, seção `Scripts das skills XPZ`, continua válido; **prompt de permissão do harness não é aceite**. Outros motores prontos seguem a mesma disciplina por essa seção do AGENTS.
- **Contorno sem `.ps1`:** auxiliares `.txt` com `-AnchorPath`/`-ReplacementPath` conforme `Entrada por arquivos`. Montar o `Replacement` com o EOL do alvo; **não** normalizar a âncora (literal — EOL errado na âncora → não casa / exit 11). Sem heredoc/here-string **alimentando o payload deste motor**; sem `Set-Content`/`Out-File`/`>` para o payload — `WriteAllText`/`WriteAllBytes` (ou escrita do harness + conferência). Newline nas bordas do `Replacement`: espelhar âncora e texto vizinho (`Replace` e `InsertAfter`), como no example.
- **Invocação:** `& <abs> [params]` ou `pwsh -NoProfile -File <abs> [params]`; se a allowlist não cobrir, **parar e perguntar** — não improvisar `.ps1`.
- **Preferido** para alterar **metadados** de muitos XMLs da frente na mesma rodada: `scripts/Edit-GeneXusXmlBatchMetadata.ps1`, dirigido por manifesto JSON (`Kind=xpz-batch-metadata-manifest`, `SchemaVersion=1`). Cobre três operações — `setDocumentation` (conteúdo do Part `babf62c5-…`), `setParent` (`parent`/`parentGuid`/`parentType`, só para destino `Folder`) e `renameDomain` (os quatro pontos do rename mais o arquivo) — e substitui tanto o script descartável por frente quanto a repetição do motor cirúrgico arquivo a arquivo. A diferença de contrato frente ao cirúrgico é o que justifica a escolha: o manifesto declara `guid`, tipo, nome e a precondição (`expected`) por operação, e o motor **confere cada declaração contra o arquivo real** antes de tocar em disco, bloqueando com código nomeado em vez de fazer no-op silencioso. Fluxo: rodar primeiro **sem** `-Apply` (o plano não deixa artefato persistente — a promessa cobre o que o motor cria sozinho: journal, `.bak`, baseline sintético, temporários e o `-WorkDir` que ele tenha criado; o relatório de `-ReportPath`, pedido pelo chamador num caminho que ele deu, é gravado e é a única coisa que fica) e só então com `-Apply`, que materializa journal, `.bak` e baseline sintético em `-WorkDir` — estável por frente e **fora** da frente (default `<RepoRoot>/Temp/xpz-batch-metadata/<NomeDaFrente>`). Superfície: `-InputPath` (alias `-Path`/`-ManifestPath`), `-FrontFolder`, `-AcervoPath`, `-WorkDir`, `-Apply`, `-NewObjectsNotImported`, `-ReportPath`, `-AcknowledgeReferences`, `-RequireHeadWitness`, `-AllowDegradedAccents`; JSON de máquina no stdout sempre. Garantias e limites que valem para o checklist de fechamento: todo o documento fica byte-idêntico fora dos intervalos que o relatório publica; `checksum` é preservado e o resultado vira o status de máquina `checksumStale`, nunca `ok` puro; `renameDomain` só procede quando a varredura de referências do próprio motor não acha uso — `unusedEvidence` declarado por humano nunca rebaixa essa medição, e cobertura incompleta vira `REFERENCE_SCAN_INCOMPLETE`, que `-AcknowledgeReferences` **registra sem autorizar**. Conta como cobertura incompleta o XML do acervo que a varredura não conseguiu ler ou parsear — em `Domain/`, em `PackagedModule/` ou na pasta do tipo que responde a sanidade de `objectState: new` —, porque «zero referências» e «não existe homônimo» são afirmações que uma varredura furada não sustenta. Depois de interrupção (morte de processo, energia), ler o journal com `scripts/Show-GeneXusXmlBatchMetadataRecoveryPlan.ps1` antes de mexer à mão: ele diz o que restaurar e em que ordem, e não restaura nada. O racional de cada regra — incluindo as medições do acervo que a fundamentam e os dez pareceres que a revisaram — está em [edit-genexus-xml-batch-metadata-design.md](../edit-genexus-xml-batch-metadata-design.md); esta skill é o dono normativo do contrato.
- Regravar o arquivo inteiro com `Write` só para XML **pequeno** e montado programaticamente a partir da leitura raw da origem; para Procedure/WebPanel/Transaction com `Source` longo, tratar `Write` do arquivo completo como alto risco de churn e evitar como caminho padrão.
- **Não confiar** em nova tentativa da mesma ferramenta Edit só para “recolocar” tabs em linhas em branco ou remover trailing spaces.
- Antes de empacotar: comparar a cópia alterada com o XML de origem da mesma frente. Se o diff trouxer mudanças fora do bloco primário declarado, whitespace-only fora do delta, linhas em branco com indentação herdada alteradas, trailing spaces novos em linhas não tocadas funcionalmente, ou centenas de linhas alteradas longe do delta → **ABORT**, refazer por script/raw e registrar o ruído como erro de processo.
- Quando a edição tiver usado Edit do harness ou o diff suspeitar de whitespace: inspecionar com `scripts/Show-FileWhitespace.ps1` (modos `whitespace` ou `mixed`; `-AsJson` para agentes) conforme `AGENTS.md` na raiz do repositório ativo — no arquivo inteiro ou no intervalo de linhas do delta.

### Entrada por arquivos no editor cirúrgico

- `Edit-GeneXusXmlSurgical.ps1` exige exatamente uma origem por conteúdo: `-Anchor` **ou** `-AnchorPath`, e `-Replacement` **ou** `-ReplacementPath`. As quatro combinações são válidas. A escolha usa presença do parâmetro, inclusive string vazia; `$null` coagido pelo PowerShell a string vazia mantém essa semântica. Nomes completos e posições existentes permanecem; abreviações `-Anc`/`-Rep` tornam-se ambíguas. Use os nomes completos, sem aliases novos.
- Os auxiliares devem existir antes da chamada. O leitor local do wrapper resolve caminho literal pelo provedor `FileSystem` (inclusive link para arquivo), lê bytes uma vez por parâmetro selecionado e decodifica UTF-8 estrito, com ou sem BOM. Remove **somente um** BOM inicial; preserva segundo U+FEFF, tabs, espaços, newline final e EOL literalmente, sem escapes, interpolação, Trim ou normalização. Assinaturas UTF-32LE/BE e UTF-16LE/BE são recusadas; sequências UTF-8 inválidas também. Sem assinatura não há identificação da codificação original: `41 00 42 00` é UTF-8 válido e permanece literal, sem filtro de NUL. A leitura do XML-fonte pelo núcleo não mudou.
- Arquivo vazio/só BOM equivale a string vazia: âncora → `ANCHOR_EMPTY`; substituição → remoção em `Replace` ou `NOOP_REPLACEMENT` em `InsertAfter`. O EOL deve ser preparado conforme o alvo; a recusa `REPLACEMENT_EOL_MISMATCH` e o comportamento de fonte `Mixed`/`NONE` permanecem.
- Ordem no wrapper: escolha de Anchor, escolha de Replacement, leitura de AnchorPath, leitura de ReplacementPath, núcleo. O primeiro erro encerra. Omissão → `PAYLOAD_SOURCE_MISSING/32`; duas origens → `PAYLOAD_SOURCE_CONFLICT/33`; caminho vazio/só espaços, não FileSystem, inexistente ou diretório → `PAYLOAD_PATH_INVALID/34`; falha ao ler arquivo reconhecido → `PAYLOAD_READ_FAILED/35`; encoding inválido → `PAYLOAD_ENCODING_INVALID/36`. Esses erros preservam `details` (papel, parâmetro e caminho quando aplicável), não expõem conteúdo bruto e precedem `INPUT_NOT_FOUND/14`, `OUTPUT_DIR_MISSING/15` e `LASTUPDATE_CONTEXT_CONFLICT/30`, sem escrita nem backup. Omissões deixam de ser erro do binder; outros erros de binding continuam fora do JSON. Falha inesperada mantém `INTERNAL_ERROR/90`.
- Recomendar auxiliares em `Temp` da pasta paralela, **fora da frente empacotável**; localização não é restrição do editor. Para preservá-los, mantê-los distintos do destino efetivo (`OutputPath`, ou `InputPath` quando omitido) e de seu `.bak`, inclusive por links/aliases. O núcleo pode sobrescrever/remover auxiliares que colidam; não há guarda nova de identidade física. A função leitora apenas lê. Reutilizar conteúdos aprovados entre simulação e aplicação, sem promessa de imutabilidade/hash/lock entre chamadas.
- Antes de aplicar, conferir exit zero, JSON válido, `status=OK` **e** `wellFormed=true`: o `DryRun` atual pode devolver `OK`/exit 0 com `wellFormed=false`. O [exemplo canônico](examples/Edit-GeneXusXmlSurgical.example.ps1) prepara UTF-8 sem BOM com `WriteAllText`, EOL observado e sem newline adicional, e interrompe nesse caso. O editor e `Set-GeneXusXmlLastUpdate` usam `-AsJson`; `Build-GeneXusImportFileEnvelope`, `New-XpzImportPackage`, `Copy-GeneXusAcervoToFront`, `Get-GeneXusImportPackageObjectInventory`, `Test-GeneXusSourceSanity` e `Test-GeneXusSourceIndentation` emitem JSON por padrão, **sem** essa flag. Conferir interface efetiva; uma flag interna de um gate filho não se estende ao wrapper público.

### `lastUpdate` em edições sucessivas e recarimbo final

- `-NewObjectNotImported` no editor cirúrgico e em `Set-GeneXusXmlLastUpdate.ps1` é declaração explícita de **novo nunca importado**: chama o gerador sem baseline (`UtcNow + margem`, 60s por padrão) e pode reduzir um carimbo local acumulado. Ausência no acervo não prova nunca importado. Não usar para objeto já importado. Quando o candidato fica abaixo do carimbo já presente no destino, setter/cirúrgico/lote (`new-not-imported`) registram `lastUpdateRegressed` (aviso humano no modo texto; campos no JSON / warning do lote; com `-AsJson`, aviso humano via stderr real com `Write-GeneXusStderrLine`, sem `Write-Warning` que vazaria no stdout do `pwsh -File`). Baseline explícito que baixa acúmulo artificial segue o mesmo rastro. Modo self com `-OutputPath` já existente e mais novo que o candidato recusa com `LASTUPDATE_REGRESSED`/37 sem gravar; `lastUpdate` atual ilegível no destino recusa com `LASTUPDATE_UNREADABLE`/38. Isso não cobre edição manual/IDE nem watermark no 9-FD; `Copy-GeneXusAcervoToFront.ps1` emite só `warn` `front-lastupdate-regressed-on-copy` quando o bump pós-cópia fica abaixo do carimbo prévio da frente.
- Sem o switch, o default continua pelo próprio arquivo ou baseline explícito; `-PreserveLastUpdate` fora desse modo mantém seu comportamento, inclusive ignorar baseline inexistente. Modo novo com baseline não vazio ou, no editor, `-PreserveLastUpdate` gera `LASTUPDATE_CONTEXT_CONFLICT/30`: `INPUT_NOT_FOUND/14` e `OUTPUT_DIR_MISSING/15` precedem o conflito; conflito precede âncora/no-op/EOL no editor e `NO_LASTUPDATE` no setter. Nada gravado nem backup, inclusive `-DryRun` e `-OutputPath` separado.
- Baseline explícito com recarimbo exige mesma raiz `Object` ou `Attribute` (nome local, comparação ordinal) e GUID válido não zero igual, normalizado por `System.Guid`. Nome/FQN/tipo não são comparados; renomeio do mesmo GUID passa. Caminho ausente continua `BASELINE_NOT_FOUND/16`; identidade ausente/inválida/zero/divergente, raiz não suportada ou ilegível retorna `LASTUPDATE_BASELINE_IDENTITY_MISMATCH/31`, sem escrita/backup. Baseline legado com GUID vazio é recusa deliberada, sem fallback por nome. `XmlReader` lê somente a raiz, proíbe DTD e não antecipa parse do corpo reparável; o gerador mantém seu contrato atual de leitura UTF-8, sem suporte novo a encodings.
- No lote, `-NewObjectsNotImported` vale apenas para `objectState=new`, sem mudar manifesto/schema nem expor margem nova (wrapper continua 60s). Primeiro valida valores presentes; depois seleciona `NO_BASELINE` com `baselineSource=new-not-imported`, antes de aviso/previsão. Previsão e aplicação usam essa decisão com relógios frescos; reconferência final e bloqueio `NEW_OBJECT_LASTUPDATE_TOO_FAR_FUTURE` permanecem. Existing e defaults continuam acumulativos. Relatório via `Extra` e primeira gravação do journal registram `newObjectsNotImported` booleano no topo; `-ReportPath` explicitamente pedido continua saída permitida em falhas.
- Antes de empacotar, conferir o carimbo final. Se houve acúmulo em preparação **ainda não importada**, usar `Set-GeneXusXmlLastUpdate.ps1`: referência oficial **atual do mesmo objeto** para existente; `-NewObjectNotImported` para novo nunca importado. Pode baixar margem artificial local: o critério é superar a referência viva atual. Após importação, renovar a referência por exportação oficial/retorno atualizado da KB. Baseline velho não garante atualização; não baixar versão já importada com referência antiga. Sem referência confiável, default prova avanço apenas sobre o arquivo, sem garantir avanço sobre a KB ou aceite do envelope. Em bloqueio, renovar referência, sem palpite, aumento de tolerância ou liberação por `Force`/`SkipGate`.
- O envelope decide pelo acervo fornecido, não consulta a KB viva: declaração errada de nunca importado e acervo antigo podem passar sem superar o vivo. `Build-GeneXusImportFileEnvelope.ps1` não aplica `Test-LastUpdateFreshness` a `TopLevelAttributesXmlPaths` (`attributeDocs`); para `Attribute` de topo só se comprova recarimbo/preservação textual nesta frente. Não prometer cobertura temporal nem paridade com `New-XpzImportPackage`. Margem personalizada do setter acima da tolerância pode continuar bloqueando.
- O gerador mantém `.0000000Z`; capturar saída textual ou ler atributo salvo. Para JSON literal, usar leitura sem coerção de datas, por exemplo `System.Text.Json.JsonDocument` + `GetString()`. Não impor `ConvertFrom-Json -DateKind String` no mínimo PowerShell 7.4. `Add-GeneXusButton.ps1` permanece residual/acumulativo: aplicar o recarimbo final acima. O botão também não compara a identidade do baseline explícito com o objeto editado e pode usar baseline de outro objeto com lastUpdate válido, sem `LASTUPDATE_BASELINE_IDENTITY_MISMATCH`; esse caminho vizinho permanece aberto e está registrado no `999`. O recarimbo final não substitui essa validação. Refatoração dot-sourceável é pendência independente.
- Prova sintética de integração: `scripts/Test-GeneXusLastUpdateConsumerContract.ps1`, além das baterias atuais. Não constitui importação, build ou runtime reais.

### Edição combinada de `Source` + `Variables` em objeto existente

- Quando o delta inserir código em `Source`/`CDATA` e também criar ou alterar variáveis, declarar explicitamente a transição de bloco `Source -> Variables` (ou `events -> variables`, conforme o tipo) como bloco adjacente justificado; não tratar a seção `Variables` como detalhe implícito do patch de código.
- Antes de montar o patch, medir a política textual do XML-alvo: EOL real do arquivo, regra aplicável em `.gitattributes` do repositório da KB, presença de BOM e estilo dominante de indentação no trecho. Em KB real analisada, `Source` usava tabs e `Variables` usava espaços, mas isso é evidência de corpus, não licença para sobrescrever o estilo do arquivo-alvo.
- Para inserir em `Source`, preferir `scripts/Edit-GeneXusXmlSurgical.ps1` com âncora literal e `-DryRun`; o `Replacement` deve ser construído já com a quebra de linha e a indentação observadas no arquivo-alvo. O helper preserva o texto fora do delta e faz bump de `lastUpdate`, mas não inventa a indentação correta para o chamador. Para inserir antes de uma linha, preferir `InsertAfter` na linha anterior, com `Replacement` = EOL do arquivo + indentação observada + bloco novo; a âncora deve ser única (o default `-ExpectedAnchorCount 1` falha fechado se a linha se repetir). Só se a âncora for a primeira linha do bloco, usar `Replace` repetindo a linha-âncora original depois do bloco novo, com `-ExpectedAnchorCount 1`, e conferir o trecho depois. `InsertBefore` não é exposto no wrapper geral; o consumidor atual é `Add-GeneXusButton.ps1`. Se a âncora se repetir, declarar `-ExpectedAnchorCount` e `-ApplyToAllOccurrences`. O motor **não** normaliza EOL e **bloqueia** o caso perigoso: com fonte de EOL uniforme (CRLF/LF/CR), um `Replacement` com quebra diferente da dominante (ou com EOL misto dentro dele) devolve o erro `29 REPLACEMENT_EOL_MISMATCH` e **nada é gravado** (apply e dry-run). A correção é reconstruir o `Replacement` com o EOL do arquivo. Fonte `Mixed` segue diagnóstico (`replacementEolMismatch=null` + `sourceEolMixed=true`) e grava; `Replacement` sem quebra ou com o mesmo EOL segue `OK`.
- Para apenas re-carimbar o `lastUpdate` de um XML já editado, usar `scripts/Set-GeneXusXmlLastUpdate.ps1` (`-InputPath`, `-BaselineXmlPath` opcional, `-NewObjectNotImported`, `-DryRun`, `-AsJson`). Default pelo próprio arquivo prova avanço somente sobre ele; para existente usar referência oficial atual do mesmo objeto e renová-la após importação. Para novo nunca importado, declarar o modo explícito. Seguir a seção de recarimbo final acima.
- Para criar variável, não montar um bloco rígido universal. Clonar primeiro uma variável comparável do próprio objeto; se não existir, procurar uma variável comparável em objeto do mesmo tipo e da mesma KB; só então recorrer a molde sanitizado. Preservar a indentação estrutural da seção `Variables`.
- O corpus real mostra famílias de tipagem por `idBasedOn=Domain:*`, `idBasedOn=Attribute:*`, `ATTCUSTOMTYPE=bas:*`, `sdt:*`, `exo:*`, `bc:*`, `ext:*` e formas legadas sem `idBasedOn`/`ATTCUSTOMTYPE`. Portanto, validações amplas sobre todo o legado devem ser consultivas; checks bloqueantes devem focar as variáveis novas ou declaradas como tocadas no delta.
- Depois de inserir ou alterar variáveis, executar `scripts/Test-GeneXusObjectVariableDelta.ps1 -InputPath <xml> -VariableName <nomes> -AsJson` para as variáveis novas/tocadas. Tratar `status=fail` como bloqueio antes do pacote; tratar `status=warn` como revisão conservadora explícita. Sem `-VariableName`, o script é varredura consultiva do objeto inteiro, não reprovação automática do legado.
- Não validar ingenuamente todas as ocorrências de `&X` no `Source` contra `<Variables>`: o corpus contém entidades XML, variáveis especiais e formas geradas que produzem falsos positivos. Para pacote, validar as variáveis do delta e o trecho funcional tocado.
- Alterar `Source` ou `Variables` no XML não altera `lastUpdate` por si só. O arquivo final modificado deve sair com `lastUpdate` calculado pelo helper ou por regra equivalente antes de empacotar; `checksum` defasado pode ser observado como ressalva, mas não substitui o gate de `lastUpdate`.

- The set of standard KB parallel-folder subfolders (`ObjetosDaKbEmXml`, `XpzExportadosParaSincronizacao`, `XpzJaSincronizados`, `scripts`, `Temp`, `KbIntelligence`, `ObjetosGeradosParaImportacaoNaKbNoGenexus`, `PacotesGeradosParaImportacaoNaKbNoGenexus`) and their recommended creation order are normative in the `xpz-kb-parallel-setup` skill — see [xpz-kb-parallel-setup/SKILL.md](../xpz-kb-parallel-setup/SKILL.md). This builder assumes those names by default and falls back to `xpz-kb-parallel-setup` when alternative naming, structural ambiguity, or missing setup is detected.
- If `XpzExportadosParaSincronizacao` or `XpzJaSincronizados` does not exist, do not create it here: the parallel folder needs the `xpz-kb-parallel-setup` audit
- If `ObjetosDaKbEmXml` does not exist yet, stop and treat the KB as not yet materialized
- Use `ObjetosGeradosParaImportacaoNaKbNoGenexus` as the working area for locally generated or preserved XML
- For each active front, create or reuse a dedicated subfolder under `ObjetosGeradosParaImportacaoNaKbNoGenexus` in the format `NomeCurto_GUID_YYYYMMDD`
- Treat `YYYYMMDD` in that identifier as the creation date of the front, defined at the same moment the GUID is created; it is not the package date
- Distinguish explicitly between `same object` and `same front`
- Do NOT reuse front identity, short-name prefix, front GUID, front creation date, or package counter only because the target object is the same
- Reuse the existing front subfolder only when the work is explicitly confirmed or directly evidenced as a continuation of that same front; do NOT create a second front folder for the same active front without explicit reason
- Use `PacotesGeradosParaImportacaoNaKbNoGenexus` as the destination area for locally generated packages
- Detect workspace contamination before packaging and abort when more than one plausible batch is active
- Treat the workspace as contaminated when the active root of `ObjetosGeradosParaImportacaoNaKbNoGenexus` contains XMLs from different fronts, different target objects, superseded deltas, or unrelated older files that could be mistaken for the current batch
- Build or validate a manifest for the candidate batch before packaging, treating the manifest first as structured output in the conversation
- When an earlier round of the same front has already been validated, the next round should prefer a delta package with the new increment, not an unnecessarily large accumulated package
- Reusing the same front does not authorize automatically re-packaging the whole active history of that front; the candidate batch for the current round must be reduced to the delta that is still needed
- A phased front is a legitimate pattern when a GeneXus operational limitation makes a safe monolithic package impractical; in that case, splitting the delivery into sequential rounds is part of the methodology, not an ad hoc workaround
- Classify the package intent explicitly before packaging as exactly one of:
  - `pacote funcional` = objetivo principal e alterar comportamento funcional esperado
  - `pacote experimental` = objetivo principal e testar serialização, roundtrip IDE/XPZ, preservação textual, envelope ou comportamento metodológico do fluxo
  - `pacote arquitetural` = objetivo principal e reorganizar estrutura, dependências ou forma de implementação sem provar sozinho mudança funcional
  - `pacote cirurgico` = objetivo principal e corrigir falha localizada ou objeto pontual com delta mínimo
- Treat that package-intent classification as mandatory narrative context, not as optional labeling
- Require a single primary intent per package; if the candidate batch mixes functional change, textual experiment, and architectural adjustment without clear separability, **ABORT** for confirmation or split the package plan before writing
- For `pacote experimental`, describe the expected proof narrowly and do not imply functional validation unless an external IDE/import/specification step actually covered it
- When the user already signals manual IDE import/testing, treat `import_file.xml` as the primary deliverable and generate it promptly instead of postponing packaging
- Prefer `import_file.xml` as the operational package artifact for manual IDE import unless `.xpz` is explicitly required by the user or by a documented local flow
- Do NOT generate `.xpz` as an extra artifact by default when `import_file.xml` already satisfies the intended manual IDE import flow
- Name locally generated packages for IDE import using the preferred pattern `NomeCurto_GUID_YYYYMMDD_nn.import_file.xml`
- In that package name, the front is identified only by the prefix `NomeCurto_GUID_YYYYMMDD`; `nn` is only the short package round for that front
- For successive micro-adjustments in the same active front, keep the same front subfolder and the same package prefix `NomeCurto_GUID_YYYYMMDD`; advance only `nn`
- Before writing `NomeCurto_GUID_YYYYMMDD_nn.import_file.xml`, run a deterministic collision gate in `.ps1`; do NOT leave this decision to ad hoc reasoning
- Shared packaging helpers emit machine JSON on stdout by default and do not use `-AsJson`; update old local wrappers through `xpz-kb-parallel-setup`
- `scripts\New-XpzImportPackage.ps1` aceita `-ReportPath <caminho-absoluto.json>` como observabilidade opt-in. O caminho deve ser novo, ter pasta pai existente, não atravessar ponto de reanálise e ficar fora de acervo, frente, `PacotesGeradosParaImportacaoNaKbNoGenexus`, `XpzExportadosParaSincronizacao`, `XpzJaSincronizados`, `XpzExportadosPelaIDE`, scripts, `KbIntelligence`, `.git`, `ArquivoMorto`, `historico`, metadata e artefatos do pacote; caminho inválido bloqueia com `stage=validate-report-path`, `exitCode=20` e nenhum efeito colateral. Com `-ReportPath` válido, o pós-inventário do wrapper liga fail-closed (`FailOnDeltaMismatch` + `FailOnUnknownTypes`); se o inventário devolver exit ≠ 0, o stdout pode sair `status=bloqueado` e o exit do empacotamento muda — sem `-ReportPath`, o inventário corre em modo informativo e não promove esse exit. O relatório usa `Kind=xpz-package-execution-report`, `SchemaVersion=1`, `runId`, `stageHistory` limitado, `executionState=running|completed|blocked|error`, `packageState=not-written|candidate|accepted|rejected`, `inventoryDecision=not-run|accepted|unknown`, `packageWritten`, `processExitCode` e `resultExitCode`. A publicação é atômica e sem BOM. O PowerShell é dono do preflight e pós-inventário; o Python é o único escritor enquanto o motor executa e devolve o arquivo ao wrapper somente após stdout/stderr serem drenados. Heartbeats atualizam `updatedAtUtc`/`progress` sem criar falsas transições. Interrupção externa pode deixar o último relatório válido em `running`; isso é estado órfão para investigação, não sucesso. O relatório não prova importação real, build, IDE ou comportamento funcional.
- When the recommended helper `Build-GeneXusImportFileEnvelope.ps1` is used, the collision gate is embedded and runs before any byte is written; the file is materialized only when the gate returns JSON with `status=ok`
- When the recommended helper `Build-GeneXusImportFileEnvelope.ps1` is used, pass `-AcervoPath <ObjetosDaKbEmXml>`; before serializing the package, the helper always checks front-vs-acervo coherence: the `lastUpdate` gate, `Object/@type` drift by same `guid`, the autonomous `Domain` pre-gate (exact approval via `-ApprovedDomainChangesPath`), and the modern-SDT `Item`/`LevelInfo` identity pre-gate (exact approval via `-ApprovedSdtItemGuidChurnPath`); see "Domain drift between front and acervo (9-FD)". Declaring modified objects with `-ModifiedObjectNames` or `-ModifiedObjectGuids` lets it block `lastUpdate` older than the acervo, `lastUpdate` equal to the acervo for declared modified objects, and unjustified future timestamps. It does not compare `Attribute` type signatures or cover strong global trim in this version.
- When the target flow is **headless MSBuild import** (`xpz-msbuild-import-export`) and the object XML already exists in the parallel KB tree (`ObjetosDaKbEmXml` as read-only reference or `ObjetosGeradosParaImportacaoNaKbNoGenexus` as working copy), prefer assembling **`import_file.xml`** with a shared structured engine: `Build-GeneXusImportFileEnvelope.ps1` for direct template-based assembly, or the safe wrapper `New-XpzImportPackage.ps1` for front-based assembly from the parallel KB folder. Use a validated template (`KMW`, `Source`, `ObjectsIdentityMapping` from local precedent, or metadata such as `kb-source-metadata.md` per `xpz-kb-parallel-setup` for simple/minimal envelopes), then import that package — do **not** run a KB **export** only to obtain a `.xpz` "shell" to patch in parallel XML unless the user explicitly requests that path or confirms that envelope metadata cannot be obtained otherwise (if an exported `.xpz` is used anyway, `xpz-msbuild-import-export` requires a full pre-import object inventory)
- For compact inspection of XML/XPZ without dumping large `CDATA`, use `scripts\Extract-XpzObject.ps1`, `scripts\Get-GeneXusObjectSummary.ps1`, and, for Panel shape checks, `scripts\Compare-GeneXusPanelShape.ps1` before resorting to raw `Select-String` or broad `rg` output; when comparing Panel SD, observe at least `actionEventCoverage`, `namedEventNames`, `standardEventNames`, `variableEventNames`, and `tapEventNames`. For `WebPanel`, the same script exposes a `webpanel` block (tables with `tableType`, controls, buttons in both forms, events, and a `coverage` block); load [responsibilities-by-type/webpanel.md](responsibilities-by-type/webpanel.md) before editing WebPanel layout or events. To add a button to a WebPanel, prefer `scripts\Add-GeneXusButton.ps1` (inserts before or after a named leaf control in a Flex table via `-BeforeControlName`/`-AfterControlName`; fail-closed on populated Responsive) instead of hand-editing the CDATA.
- If a textual search in the corpus returns multiple XML paths, list every match, state a recommended path with reason from user context, and confirm before opening one file; never default to the first tool result.
- In the manual fallback path (textual envelope assembly without the helper), prefer a local wrapper such as `Test-*KbPackageCollision.ps1`, delegating to the shared engine `scripts\Test-XpzPackageCollision.ps1`
- If the collision gate returns JSON with `status=bloqueado` or non-zero exit code, abort the write; do NOT silently overwrite that round
- When there is an `nn` collision, the suggested next free `nn` must come from the collision gate output itself; do NOT auto-increment or write automatically with the suggested value
- Keep `PacotesGeradosParaImportacaoNaKbNoGenexus` flat, without subfolders by front
- Classify each active XML root as `Object`, `Attribute`, or unsupported before serializing the package
- Validate UTF-8 without BOM hygiene on active XMLs before packaging
- Validate textual delta fidelity on active XMLs before packaging: only the approved functional delta should appear in comparison against the source XML
- Reread and apply local repository documentation (`AGENTS.md`, `README.md`, and equivalent project docs) before packaging whenever the target KB/repository defines specific functional review rules, contracts, or operational flow
- Use local repository documentation as the mandatory specialization layer for KB-specific contracts and review chains, without promoting those local rules to the shared XPZ methodology
- Keep general XPZ methodology separate from KB-specific architecture; flows such as `WorkWithWeb -> action -> parm(...) -> For each` may be mandatory in a given repository but are not universal GeneXus or XPZ rules
- Ensure all GUIDs are syntactically valid (no text placeholders like `"YOUR-GUID-HERE"`)
- Validate XML structure before delivery
- Declare confidence level and limitations explicitly at the end of every output
- When generating an object for a small or new KB that has no comparable local XML: follow the resource ladder from [08-guia-para-agente-gpt.md](../08-guia-para-agente-gpt.md); if reaching level 2 (best-effort attempt without commitment), declare explicitly which source sustains the generation (`molde sanitizado`, `XML real da KB atual`, `XML real de KB externa inspecionada`, or `hipótese`), signal the confidence level, and require validation before import; if the probability of success is assessed as low, present the options to the user and wait for a decision before generating
- Keep `WorkWithWeb` noise that is already proven in this trail as non-functional in the manifest, especially `Load Code` in `Selection` and the affected `View` tabs; do not generalize this to unrelated `WorkWithWeb` cases
- When declaring a variable as an SDT collection in any object type (`API`, `WebPanel`, `Procedure`, `DataProvider`): use `AttCollection=True`; NEVER use `Collection=True` or `IsCollection=True` — both are invalid and will be rejected; this applies to the variable's `<Properties>` block in the XML
  - for collection reinitialization introduced by the current `Source` delta and already covered by the methodological base, prefer `= new()`; do NOT accept unsupported cleanup forms such as `SetEmpty()` only by plausibility or analogy
  - if a period filter is introduced over a `DateTime` field, prefer direct comparison on the `DateTime` column: `>=` start and `<` next day after end
  - treat function on the database column, especially `ToDate()` over the column, as explicit navigation/performance risk
  - if a function on the column is kept, justify it explicitly
  - when the user asks for an initial-date/final-date pair, prefer two independent `where` clauses instead of branching into unnecessary scenarios
  - when the object already has a clear local form in `Source`, prefer following that form as a weak readability heuristic, not as a hard methodological rule
- When the candidate batch contains 2 or more distinct objects, run the Import Dependency Ordering gate (9-IDO) after all other object-level gates: detect structural dependencies between batch objects, assign each object to a topological layer, alert when ordering risk exists across 2 or more layers, and ABORT when circular dependencies are found

### BC construction inside For each — PostgreSQL/.NET precaution

- In PostgreSQL/.NET targets, do not instantiate a Business Component with `new()` inside a `For each` when its body has no database access visible to the generator. Collect the required identifiers first, finish that `For each`, and instantiate the BCs afterwards, preserving the original filters, ordering, and required key context.
- BC initialization can execute database queries before any explicit `Load()`. In the observed GeneXus 18 .NET case with Npgsql 8.0.3, this conflicted with an open `For each` reader. This is an untraceable report (`Relato não rastreado`, see `02`), not a traceable inspected source.
- The runtime reported for that case buffers the cursor rows and closes the underlying reader when `hasNested=true`. Visible database access in the loop body correlated with that flag in the generated code reported for that case; the generator's internal detection rule remains an inference, not a universal guarantee.
- Do not refactor existing working `new()` + `Load()` loops solely because of this precaution, or add an unnecessary `Load()` just to influence cursor generation. Removing visible database access from such a loop requires reassessing this risk.
- Apply this precaution to `For each` code in `Source` or `Events`, regardless of object type. The failure was observed in a `Procedure`; other object types, database providers, and generators were not independently tested.

### `.FromString()` with `.Trim()` method on enumerated domains — .NET precaution

- On `.NET` targets, when writing or reviewing `Source` or `Events`, do not use the chained method form `<field>.Trim()` inside `.FromString(...)` when the receiver is based on an enumerated domain. Follow the typing chain to the `Domain` and read `IDEnumDefinedValues`: direct `idBasedOn=Domain:*`; if `idBasedOn=Attribute:*`, open the `Attribute` and follow its `idBasedOn`; SDT items use the same chain. If the chain cannot be resolved, treat the receiver as unconfirmed and apply this precaution conservatively.
- The form observed without discard in generated code is `.FromString(<field>)` without `.Trim()` in the argument, keeping `.Trim()` only in the guard `if`. A guard `if` with `.Trim()` tests the condition; it does not trim the value later passed to `FromString`. After the KB workaround, regenerated C# copied the field. That does not replace functional validation with a real XML.
- `Trim(<field>)`, a helper text variable, and other chained methods in the argument were not tested; check the generated `.cs` before relying on them.
- Do not treat `.FromString(...Trim())` on a `DateTime` or `Date` receiver as the same defect.
- Canonical rule, evidence, `nexa` boundary, and limits: [`02-regras-operacionais-e-runtime.md`](../02-regras-operacionais-e-runtime.md) (section «Compatibilidade de `Source`»).

---

## COMMUNICATION

- Respond in the same language the user writes in
- Lead with the decision (proceed / abort) and the reason
- State which template was used and why it was selected
- State the package intent explicitly as `pacote funcional`, `pacote experimental`, `pacote arquitetural`, or `pacote cirurgico`
- When the case is experimental or methodological, say that clearly in the narrative and separate it from any claim about functional behavior
- Always end output with a limitations block: what was followed, what requires external validation
- In the closing, declare explicitly whether the front identity was confirmed, directly evidenced, or assumed under local rule
- In the closing, declare explicitly whether the package reused an existing front or opened a new front
- In the closing, declare explicitly why the final package name was chosen
- In the closing, explicitly state that the saved XML was reread, the persisted `lastUpdate` was confirmed, and the applicable local repository rules were reread and satisfied before packaging
- Use NEVER and ABORT as hard stops, not suggestions
- NEVER use speculative or reassuring language about import/build success
- When the batch contains a `File` with `.xlsx` (or a `Procedure` with `ExcelDocument.Template`), load `responsibilities-by-type/file.md`; if the `File` is in the batch, re-extract and compare the final body from the front and the package — `ABORT` if that was not done. If the `File` is only a dependency (not in the batch/package), read its body from the acervo, run the `.xlsx` checks on it, and declare it as an unchanged dependency with its acervo path/GUID/lastUpdate; there is no front×package comparison. If the dependency cannot be located in the acervo, record the unresolved dependency and keep the front pending/blocked; do not claim the checks. A custom `numFmt`/`xf` in a template is opt-in (user request + verification), never a default fix.

---

## STRUCTURE

Reference files and when to load them:

| Reference | Load when |
|-----------|-----------|
| [00-indice-da-base-genexus-xpz-xml.md](../00-indice-da-base-genexus-xpz-xml.md) | Always — absolute rules and envelope structure |
| [02-regras-operacionais-e-runtime.md](../02-regras-operacionais-e-runtime.md) | Always — envelope serialization, timestamp, GUID, ObjectsIdentityMapping rules |
| [03-risco-e-decisao-por-tipo.md](../03-risco-e-decisao-por-tipo.md) | Always — risk level and abort conditions |
| [04-webpanel-familias-e-templates.md](../04-webpanel-familias-e-templates.md) | Target is a WebPanel object |
| [05-transaction-familias-e-templates.md](../05-transaction-familias-e-templates.md) | Target is a Transaction object |
| [05b-procedure-relatorio-familias-e-templates.md](../05b-procedure-relatorio-familias-e-templates.md) | Target is a simple report `Procedure`, especially F2/F3 covered by `molde pronto` |
| [07-open-points-e-checklist.md](../07-open-points-e-checklist.md) | Edge cases, provisional decisions, or checklist for new templates |
| [08-guia-para-agente-gpt.md](../08-guia-para-agente-gpt.md) | Decision formula, precedence rules, materialization rules, refuse conditions |
| [01j-workwithweb-cdata-padroes.md](../01j-workwithweb-cdata-padroes.md) | When editing CDATA of a `WorkWithForWeb` object — CDATA hierarchy, anchor rules, sanitized examples |
| [04b-ucw-gxcontroltype-reference.md](../04b-ucw-gxcontroltype-reference.md) | When the target is a `WebPanel` with UCW (`<ucw gxControlType="...">`) — gxControlType catalog, upload context table, event rules, SDT FileUploadData, AttCollection rule |
| [xsd-to-domain-sdt.md](xsd-to-domain-sdt.md) | Creating or updating `Domain` or `SDT` from `.xsd` schemas (flow-based satellite) |
| `xpz-index-triage` skill | When a KbIntelligence index is available and locating comparable corpus XMLs or confirming object existence is needed before opening XML files |

---

## WORKFLOW

1. Identify the target object type and the user's intent (create new / clone existing / rename)
2. If the KB parallel folder structure is not yet mounted, not yet validated, or still ambiguous for this repository → **ABORT** and use `xpz-kb-parallel-setup` first
3. Reread local repository documentation and resolve the operational topology for this KB/repository:
   - `ObjetosDaKbEmXml` = official snapshot, read-only for agents
   - `XpzExportadosParaSincronizacao` = input area for new `.xpz` files, from the IDE or from a checked MSBuild export
   - `XpzJaSincronizados` = archive of `.xpz` files already consumed by the sync wrapper
   - `ObjetosGeradosParaImportacaoNaKbNoGenexus` = working area for local XMLs to import manually, organized by front subfolder `NomeCurto_GUID_YYYYMMDD`
   - each front subfolder is the active unit of that work front
   - `PacotesGeradosParaImportacaoNaKbNoGenexus` = output area for locally generated packages, kept flat without subfolders by front
   - if the object has not yet returned from the KB by official export, the work must stay in `ObjetosGeradosParaImportacaoNaKbNoGenexus`
3b. When the user goal is **headless import via MSBuild** and the delta XML already lives in the parallel folder, plan delivery as **`import_file.xml`** through `Build-GeneXusImportFileEnvelope.ps1` (mandatory `-AcervoPath <ObjetosDaKbEmXml>`; front-vs-acervo coherence by `lastUpdate` and `Object/@type`, the autonomous `Domain` pre-gate, and the modern-SDT `Item`/`LevelInfo` identity pre-gate; declare objects actually modified in the round via `-ModifiedObjectNames` or `-ModifiedObjectGuids`) or the front-based safe wrapper `New-XpzImportPackage.ps1` flow (which also runs 9-FD autonomous `Domain` drift, modern-SDT item identity, and textual fidelity, blocks strong removal of inherited trailing whitespace by unique-GUID baseline, and may emit informational `front-textual-fidelity-info` when there is a unique-GUID baseline but comparable UTF-8 text reading/decoding failed; partial protection, not a complete whitespace/reindentation/EOL detector) plus skill `xpz-msbuild-import-export` for execution + package inventory; do **not** default to KB export to manufacture a `.xpz` shell unless the user explicitly chooses that path or confirms envelope assembly is blocked
3c. For `Panel`, especially Panel SD, treat `level id` and `layout id` as an internally coherent pair. NEVER generate them as independent random GUIDs. Clone or preserve the pair from a comparable real template exported by the IDE from the same KB whenever possible; if the exact derivation rule is unknown, declare the risk and use a coherent template pair instead of isolated GUID substitution.
3d. When packaging a `Panel`, prefer a full comparable IDE-exported envelope through `-TemplatePackagePath` (accepted as `.import_file.xml`/XML or `.xpz`) so `KMW`, `Source`, `Dependencies`, `Attributes` when present, and `ObjectsIdentityMapping` come from a real package. If the package is generated from the minimal `kb-source-metadata.md` envelope, report that as a warning for Panel SD instead of implying equivalence with a full IDE envelope.
3e. For Panel SD with `<action onClickEvent=...>`, read the serialized behavior in `detail/@events`. Do not synthesize `Event Controle.Tap` without equivalent evidence in a comparable real Panel from the target KB; prefer a named `Event 'Nome'` whose quoted name matches the action `onClickEvent`.
4. Before generating or packaging a front, resolve the front identifier explicitly:
   - determine whether the case is `same front` or `new front`
   - do NOT infer `same front` only because the object is the same
   - if continuity was not explicitly stated and no direct repository evidence closes that ambiguity, block automatic inheritance of the previous front identity and follow the applicable local rule
   - When the repository publishes a local front-opening wrapper (for example `New-*KbFront.ps1`) or the shared engine `scripts\New-GeneXusXpzFront.ps1` is directly approved, prefer that atomic wrapper/engine to create or reuse the front folder, generate the front GUID, calculate `YYYYMMDD`, and return any extra GUIDs needed by the batch
   - Treat front-opening wrappers as convenience and permission-hygiene helpers, not as proof that the front is semantically correct; the `same front` vs `new front` decision above remains mandatory
   - only after that, define:
     - `NomeCurto`
     - `GUID` generated when the front is opened
     - `YYYYMMDD` = creation date of the front, defined together with the GUID; it is not the package date
     - front folder = `ObjetosGeradosParaImportacaoNaKbNoGenexus\NomeCurto_GUID_YYYYMMDD\`
     - if that front folder already exists for the current front, reuse it
     - that front folder is the active unit of the work front
4b. Before listing the workspace, declare the round spec for this packaging round:
   - State explicitly which objects (name + type) are expected in the candidate batch for this round
   - This declaration must come from the user's intent or the front's declared scope — not from reading the workspace first
   - If the expected object list is unclear or has not been declared in this conversation → ask the user before proceeding to step 5
   - Record the declared list as the `round spec` for this round; it is the committed delivery target before the workspace is inspected
   - The declared round spec is also the authoritative source of `objetos-foco` for any `xpz-sync` invoked in the same session for this front
5. When the task is packaging, list active XMLs only inside the current front folder and treat them as the candidate batch
   - After listing, verify that the workspace matches the round spec declared in step 4b:
     - Object in round spec but absent from workspace → report the gap explicitly; do NOT silently proceed as if the object were already present
     - Object in workspace but absent from round spec → classify as potential contaminant; do NOT silently absorb into the batch
   - If workspace and round spec diverge, require explicit reconciliation before continuing to step 6
6. Before any package write, execute the deterministic collision gate for the intended `FrontPrefix + nn` in `PacotesGeradosParaImportacaoNaKbNoGenexus`:
   - When the package is assembled via `Build-GeneXusImportFileEnvelope.ps1` (recommended path), pass mandatory `-AcervoPath <ObjetosDaKbEmXml>` and declare modified objects with `-ModifiedObjectNames` or `-ModifiedObjectGuids`; the collision gate is embedded: the helper runs `Test-XpzPackageCollision.ps1` as its first action and aborts with zero bytes materialized when `_nn` is taken; the helper also blocks before writing when front-vs-acervo coherence fails by `lastUpdate`, by same `guid` with divergent `Object/@type`, by autonomous `Domain` drift (exact approval via `-ApprovedDomainChangesPath`), or by modern-SDT `Item`/`LevelInfo` identity churn against `SDT/` (exact approval via `-ApprovedSdtItemGuidChurnPath`); this direct helper does not cover strong global trim in this version. For front-based assembly, use `New-XpzImportPackage.ps1`, whose 9-FD gate also blocks autonomous `Domain` drift, modern-SDT item identity churn, and strong removal of inherited trailing whitespace by unique-GUID baseline and may emit informational `front-textual-fidelity-info` only when comparable UTF-8 text reading/decoding fails after such a baseline is found; in the direct-helper flow, no explicit pre-call to the wrapper is required
   - When the package is assembled via the manual fallback (textual envelope assembly without the helper), the collision gate must be executed explicitly before any `Set-Content`, rename, move, or overwrite of the package artifact
   - Prefer the local wrapper `Test-*KbPackageCollision.ps1` when the KB/repository publishes it
   - The wrapper should delegate to the shared engine `scripts\Test-XpzPackageCollision.ps1`
   - Expected outputs (JSON on stdout by default, no `-AsJson`):
     - free round: `status=ok`, `reason=COLLISION_OK`, exit 0
     - collision: `status=bloqueado`, `reason=PACKAGE_ROUND_COLLISION`, `blockingReasons`, `nextFreeNN`/`nextFreeRound`, exit 20
   - If the gate blocks (`status=bloqueado` or non-zero exit code), **ABORT** packaging before any `Set-Content`, rename, move, or overwrite of the package artifact
7. Classify the package intent before packaging and record it in the conversation/manifests:
   - `pacote funcional`
   - `pacote experimental`
   - `pacote arquitetural`
   - `pacote cirurgico`
   - if the candidate batch does not have one dominant primary intent, **ABORT** and require split or explicit confirmation before packaging
   - if the case is `pacote experimental`, state the bounded proof target explicitly, such as `serialização`, `roundtrip IDE/XPZ`, `preservação textual`, or `envelope/importação`
   - if the case is `pacote experimental`, do NOT narrate the package as if it already proved business behavior
8. Evaluate batch isolation before packaging:
   - If more than one plausible batch is present inside the current front folder → **ABORT**
   - Do NOT infer the correct batch only from recency when there is contamination risk
   - If the current front needs a new isolated single-object delta and the current front folder contains remnant XMLs that do not belong to the current front decision, treat that front folder as contaminated and **ABORT** until the unitary batch is isolated explicitly
   - Treat a front-folder XML as a remnant contaminant when it is not part of the current front decision, is not part of the package being assembled now, was superseded by change of direction, or remains inside the active front folder without operational justification for the current batch
   - Preferred operational resolution for a new unitary delta: keep only the current object XML inside the current front folder as the active batch
   - Before generating new files, offer to move remnant contaminant XMLs from the current front folder to `ArquivoMorto`; do so only after explicit user approval
   - Do NOT silently reuse a contaminated front folder batch when the current front is unitary
   - Distinguish explicitly between `artifact of the current front` and `pre-existing parallel change`:
     - current-front artifact = XML intentionally produced, adjusted, or preserved for the current package decision
     - pre-existing parallel change = unrelated XML/package/workspace modification that already existed and is not part of the current batch decision
   - Do NOT absorb pre-existing parallel changes into the package of the current front only because they are present in the workspace
   - Classify current-batch content as `requested change`, `necessary auxiliary change`, or `extra unrequested change`
   - Signal any `extra unrequested change` explicitly before packaging; do NOT silently absorb it into the package
   - When the agent received a package from MSBuild export or another source with more objects than the declared delta, treat surplus items as **extra unrequested change** until the user explicitly accepts them; **ABORT** packaging rather than merging surplus into the surgical import package
   - If an older package lost validity after a change of direction, either rename it with prefix `OBSOLETO_` or present a structured manifest in the conversation stating that package X was replaced by package Y; save that manifest as a local file only when local traceability is concretely needed
9-BC. BC dependency preflight gate — run before any packaging when the batch contains a `Procedure`:
   - Run `& ..\scripts\Test-GeneXusBCDependency.ps1 -FrontFolder <pasta-da-frente> -CorpusFolder <ObjetosDaKbEmXml> -AsJson`
   - `not-applicable` (no Procedure in the batch) → proceed normally
   - `pass` (all BC dependencies resolved as info; Transactions exist as BC in the corpus) → proceed normally
   - `alert` (one or more `warn` findings) → present each `warn` finding to the user; require explicit confirmation to package the Procedure(s) and Transaction(s) together, or stage into two packages — package 1 with the Transaction(s), package 2 with the dependent Procedure(s)
   - `fail` (any `fail` finding) → **ABORT** packaging; report each finding (procedureName, transactionName, code, location) and the corrective action implied by the code:
     - `bc-isbc-false-batch` / `bc-isbc-property-absent-batch`: correct the Transaction XML in the batch to set `idISBUSINESSCOMPONENT=True` before packaging
     - `bc-isbc-false-corpus` / `bc-isbc-property-absent-corpus`: the Transaction exists in the official corpus but is not a Business Component; the `bc:` dependency cannot be satisfied without correcting and reimporting the Transaction first
     - `bc-missing-everywhere`: the Transaction is absent from both the batch and the official corpus; add it to the batch or confirm its existence in the target KB before packaging
     - `bc-sublevel-not-found-batch` / `bc-sublevel-not-found-corpus`: the Transaction exists as BC, but the sublevel referenced by `bc:<Transaction>.<Sublevel>` is not present in its Levels; correct the BC reference or the Transaction structure before packaging
   - Do not package while any `fail` finding remains unresolved
9-WW. WorkWithWeb Apply-mark preflight gate — run before any packaging when the batch contains a `WorkWithForWeb` object:
   - Run `& ..\scripts\Test-GeneXusWorkWithWebApply.ps1 -FrontFolder <pasta-da-frente> -CorpusFolder <ObjetosDaKbEmXml> -AsJson`
   - The script detects each WorkWithForWeb's structural form (Form A = Part `babfa2b2-...` with explicit `Apply` property; Form B = Part `a51ced48-...` with `<Data Pattern="...">` and linked Transaction in CDATA; Form B implicitly treats `Apply` as `True`), resolves the linked Transaction name (Property in Form A, `<transaction transaction="<guid>-<name>" />` element in Form B), and verifies `Apply:78cecefe-be7d-4980-86ce-8d6e91fba04b = True` on that Transaction in the batch or in the corpus.
   - `not-applicable` (no WorkWithForWeb in the batch) → proceed normally
   - `pass` (only `info` findings: `Apply:GUID=True` confirmed in batch or corpus) → proceed normally
   - `alert` (one or more `warn` findings) → review each finding; for `ww-form-a-apply-false` confirm whether pattern disablement is intentional; for `ww-applyguid-absent-corpus` verify KB state preserves the pattern; for `ww-applyguid-tx-missing` document the gap before packaging
   - `fail` (any `fail` finding) → **ABORT** packaging; the script reports each finding with `code` and the corrective action implied:
     - `ww-no-form-detected`: the XML is unrecognizable as a WorkWithForWeb in either expected form — structural error
     - `ww-form-a-apply-property-absent`: add `<Name>Apply</Name><Value>True</Value>` to the Part `babfa2b2-...` before packaging
     - `ww-linked-transaction-missing`: the WorkWithForWeb does not expose the linked Transaction name in an extractable way — fix the source XML
     - `ww-applyguid-false-batch`: the linked Transaction is in the batch but lacks `Apply:78cecefe-...=True` — add the property before packaging
   - The script also emits `info` findings for diagnostic context (`ww-both-forms-detected` for the rare case of coexistence, `ww-applyguid-true-batch`/`ww-applyguid-true-corpus` for confirmed cases). These do not require action.
9-TWS. Transaction Coherence preflight gate — run before any packaging when the batch contains a `Transaction`:
   - Run `& ..\scripts\Test-GeneXusTransactionCoherence.ps1 -InputPath <arquivo> -AsJson` for each Transaction XML in the batch
   - Level attribute names use trimmed element text, falling back to trimmed `@name` only when text is empty, with case-insensitive comparison. Known names/classifications span the Object for Source analysis, while DescriptionAttribute is checked against direct attributes of its own Level only, including nested Levels. Read the direct child descriptor first, falling back to `@DescriptionAttribute` when absent/empty; absent, whitespace and `(None)` mean no selection. Child `(None)` overrides the XML attribute. Invalid descriptors can now expose the existing `fail`; recognized redundant/formula attributes can expose their existing non-writable `warn` instead of unknown-name. Key rules and classifications are unchanged; this is not 9-TXW writability resolution.
   - `not-applicable` (object is not a Transaction or no Transaction found) → proceed normally
   - `fail` → **ABORT**: correct the structural issue (missing key in Level, DescriptionAttribute not found in Level, or WorkWithPlus DVelop screen code — `Call("LoadWWPContext")`/`Call("<Trn>WW")` — carried by a `GenerateObject=False` Transaction, finding `wwp-screen-code-on-non-generated-transaction`; see `responsibilities-by-type/transaction.md`) before packaging
   - `warn` → keep packaging blocked; each flagged finding must be reviewed and either corrected or explicitly justified before proceeding; accepted justifications must be recorded in the closing declaration
   - `pass` → proceed to next gate
9-TXW. Transaction Writability gate — run before any packaging when the batch contains a `Transaction` whose delta involves `Rules` or `Events` with attribute assignments:
   - Shared prerequisite for 9-TXW and 9-PNW: usable Python 3.x on `PATH` (the Microsoft Store `WindowsApps` stub does not count). Both façades resolve Python through `GeneXusPythonPrerequisite.ps1` before invoking the operational Python motor; without it, execution stops with `PREREQUISITO AUSENTE`, even if the index already exists.
   - `transaction-writable-attributes` is automatic-only triage. Run the index gate first; the writability query itself prechecks schema 5, writability rule 3, the current extractor signature/format, and consistent occurrence counts. `GATE_OK` confirms general index validity, while `writability_coverage=partial|invalid` still limits the classification.
   - For each affected Transaction in the current front, run `& ..\scripts\Test-GeneXusTransactionWritability.ps1 -TransactionPath <pasta-da-frente>\<transaction.xml> -CorpusFolder <ObjetosDaKbEmXml> -DeltaRoot <pasta-da-frente> -AsJson`. For an acervo-only baseline, omit `-DeltaRoot`; that result does not include front changes. The façade delegates automatic classification and any request/decision workflow to `GeneXusWritabilityOperational.py`, which uses `GeneXusTransactionWritabilityCore.py` as the classification owner.
   - Preserve each occurrence's full Transaction/Part/Level/Attribute identity, automatic result, coverage, and reasons. `-RequestPath` emits a finite request; `-DecisionPath` validates a separate decision manifest with actor, receipt, scope, proof, and predecessor checks. A diagnostic `pass`, a request, or `GATE_OK` is not assignment authorization.
   - Only a revalidated `applied` decision can contribute effective context. Technical causes, incomplete coverage, `writable=false`, and unresolved `writable=null` remain blocked; authorize generation only when the exact effective occurrence permits the intended operation. Keep the automatic diagnosis unchanged in the emitted result.
9-PNW. Procedure New Writability gate — run before any packaging when the batch contains a `Procedure` whose `Source` contains `New`:
   - Run `& ..\scripts\Test-GeneXusNewWritableTargets.ps1 -FrontFolder <pasta-da-frente> -CorpusFolder <ObjetosDaKbEmXml> -AsJson`; use `-RequestPath`, `-DecisionPath`, and `-FrontId` only for the separate human workflow.
   - The operational layer extracts supported `New` blocks and real assignment occurrences, groups candidates by physical `Table` and admitted Transaction views, and retains the automatic classification separately. An ambiguous target requires a typed `select-new-target` decision over the complete finite assignment set; selection does not waive inferential or technical causes.
   - `pass`/`alert`/`fail`, a selected table, or a request alone is not authorization. Emit an assignment only for the exact occurrence whose final state is `decisionState=applied` when a decision is required and whose `effectiveCanAssignInNew=true`; pending, stale, malformed, out-of-scope, ineligible, or conflicting decisions, incomplete extraction/coverage, unsupported forms, and technical causes remain blocked.
   - The result includes the decision outcome and receipt without editing XML. Never infer writability from visibility, a readable value, a descriptive attribute, or an extended-table relationship.
9-PSM. Procedure Sub-pattern Mirroring gate (advisory) — run before any packaging when the batch contains a `Procedure`:
   - Run `& ..\scripts\Test-GeneXusProcedureSubPattern.ps1 -FrontFolder <pasta-da-frente> -CorpusFolder <ObjetosDaKbEmXml> -AsJson`
   - `not-applicable` (no Procedure in the batch) → proceed normally
   - `pass` (only `info` findings: no pattern to mirror, Procedure new, or new Sub coherent with dominant pattern) → proceed normally
   - `alert` (one or more `warn` findings with code `psm-new-sub-mixed-diverges`) → present each alert to the user using the message from the script; the dominant pattern (`iterationSub` → `unitSub`) is in the finding's `dominantPattern` field; require the user to either confirm the divergence is intentional (justification recorded in the closing declaration) or restructure the new Sub to mirror the pattern before packaging
   - This gate is architectural coherence signal, not syntactic — it **never** returns `fail` and **never** ABORTs packaging by itself
   - Known limitation: the gate detects newly introduced Subs only; materially expanded Subs (existing Sub whose body changed substantially) are not detected — agent review of Source diff remains required when expansion is the kind of change in question
9-IDO. Import Dependency Ordering gate — run before any packaging when the batch contains 2 or more distinct objects:
   - Run `& ..\scripts\Test-GeneXusBatchDependencyOrdering.ps1 -FrontFolder <pasta-da-frente> -CorpusFolder <ObjetosDaKbEmXml> -AsJson`
   - `not-applicable` (fewer than 2 objects in the batch) → proceed normally
   - `pass` (single layer — no in-batch dependency edges detected) → proceed normally
   - `alert` (`warn` finding `ido-multiple-layers`) → present the suggested staging (layers in the finding) to the user; require explicit confirmation or justification before proceeding with single-bundle packaging
   - `fail` (`fail` finding `ido-cycle-detected`) → **ABORT** packaging: present the cycle (listed in the finding) to the user and require resolution before re-running
   - When the batch contains `WorkWithForWeb` objects, the script also emits an `info` finding with code `ido-ww-detection-pending` — the WorkWithForWeb → linked Transaction dependency detection is **not** yet wired into this script, even though the 9-WW gate itself now reads both structural forms. When this info finding is present and the batch mixes a WorkWithForWeb and its linked Transaction, the agent must verify ordering manually (read the linked Transaction from the WorkWithForWeb XML using the 9-WW form detection rules, then check whether that Transaction is in the batch) before packaging
   - Detection scope: (a) Procedure with `bc:<X>` → Transaction X when X is in the batch; (b) Procedure A → Procedure B when A calls B in its Source and B is new in this delta (not in `ObjetosDaKbEmXml`). Procedure → Procedure detection is best-effort scan of Source — false positives may be filtered by user review
9-FD. Front-Acervo drift gate — run before any packaging when `ObjetosDaKbEmXml` exists as the official corpus:
   - Run `& ..\scripts\Test-GeneXusFrontAcervoDrift.ps1 -FrontFolder <pasta-da-frente> -AcervoFolder <ObjetosDaKbEmXml> -AsJson`
   - `not-applicable` (no Object or top-level Attribute XMLs in the front) → proceed normally
   - `pass` (only `info` findings) → proceed normally
   - `alert` (one or more `warn` findings) → present each `warn` finding to the user; for `front-equals-acervo` confirm whether the lastUpdate was intentionally preserved (dependency re-sent without change) or needs updating; for `lastupdate-unparseable` resolve manually before packaging
   - `fail` (any `fail` finding) → **ABORT** packaging; report each finding and the corrective action:
      - `front-older-than-acervo`: the XML in the front has an older `lastUpdate` than the corresponding XML in the official corpus — use `Copy-GeneXusAcervoToFront.ps1` (`& ..\scripts\Copy-GeneXusAcervoToFront.ps1 -FrontFolder <pasta-da-frente> -AcervoFolder <ObjetosDaKbEmXml>`) to copy the newer version from the corpus to the front with automatic `lastUpdate` bump, or copy manually and bump the `lastUpdate`; for initial seed of an existing corpus object or top-level `Attribute` that is not yet in the front, call the same script with explicit `-ObjectList` (including `Attribute:Nome` for top-level `Attribute`), `-ObjectNames` (`Object` only) or `-ObjectGuids` (canonical `D`/`{D}` GUID, blocked on cross-root ambiguity or root/type/signature drift: `front-attribute-type-signature-drift-skip` preserves the front XML when the 9 signature properties differ; output includes `attributesScanned`); after resolution, re-run the 9-FD gate to confirm the drift is cleared. Pre-requisite for any populate/seed: the front folder must already exist, opened by `New-GeneXusXpzFront.ps1` (wrapper `New-*KbFront.ps1`, `-ReuseIfExists` to resume) — do not create it manually; `Copy-GeneXusAcervoToFront.ps1` and the gates only populate/inspect an existing front
      - `front-object-type-drift`: the front XML and official corpus XML have the same `guid` but different non-empty `Object/@type` after `Trim()` — **ABORT** and ask for a human decision. Do not auto-copy from the corpus or bump `lastUpdate`; first determine whether the correct object is the front XML, the corpus XML, or whether the generated/selected XML is contaminated. Public type-drift payload uses normalized `objectGuid`, `matchBasis=guid`, `acervoPath`, and `message`.
      - `front-attribute-type-signature-drift`: a top-level `Attribute` matches one acervo `Attribute` by canonicalized GUID (valid non-zero GUIDs normalized to lowercase `D`, so `D` and `{D}` match; fallback to trimmed lowercase text only for unparseable strings) and differs in a structural type field other than the dedicated size cases below (`ATTCUSTOMTYPE`, `idBasedOn`, `Decimals`, `AttAvgLen`, `AttCollection`, `Signed`, `idDATEFORMAT`) — **ABORT**. Only an exact `Domain:X` → `Domain:Y` repointing of `idBasedOn` (both sides non-empty with exact `Domain:` prefix and valid non-zero canonical GUID) may be authorized via `-ApprovedAttributeChangesPath` (UTF-8 JSON without BOM, `kind=attribute-drift-approvals`, `schemaVersion=1`, `approvals[]` with `objectGuid`, `field="idBasedOn"`, `oldValue`, `newValue`; invalid, duplicate, empty-path, or unmatched approvals block, including on an empty front; exact matches emit informational `front-attribute-change-approved` without proving target Domain integer-digit capacity, DBMS physical type, DDL/reorg, consumers, import, build, or runtime). Without approval, the eligible `idBasedOn` finding is emitted separately with an object `requiredApproval`; case-only differences stay undetected by legacy comparison (an approval supplied for them becomes `unmatched`). All other structural fields and non-eligible `idBasedOn` changes stay in a separate blocking finding requiring human correction in the GeneXus IDE and re-export; an `idBasedOn` approval never clears another `fail` finding on the same `Attribute`. `-ApprovedAttributeChangesPath` belongs to the `Folder` parameter set only (rejected with `-ObjectXmlPaths`).
      - `front-attribute-size-reduction`: `Length` or `AttMaxLen` was reduced — **ABORT**; the gate never accepts a reduction, even with an approval entry.
      - `front-attribute-size-growth-requires-user-request`: `Length` or `AttMaxLen` was increased without the exact explicit user request for this execution — **ABORT**. Only then may the operator pass `-ApprovedAttributeSizeGrowth '<GUID>|<field>|<acervo-value>|<front-value>'`; an exact match emits informational `front-attribute-size-growth-authorized`. Invalid or unmatched entries (`front-attribute-size-approval-invalid` / `front-attribute-size-approval-unmatched`) also block, and this approval never permits a type or other structural change. Note: `requiredApproval` is a string tuple here, whereas for eligible `idBasedOn` repointing it is an object (`objectGuid`, `field`, `oldValue`, `newValue`).
      - `front-attribute-identity-incomplete`: a front `Attribute` has no GUID, so its signature cannot be reconciled — **ABORT**.
      - `front-attribute-type-signature-ambiguous-acervo`: the GUID matches multiple acervo `Attribute` XMLs — **ABORT**; unlike the informational `Object` duplicate-GUID finding, no baseline is selected.
      - `front-attribute-acervo-unreadable`: one or more XMLs under the acervo `Attribute` folder cannot be read as an `Attribute` with a non-empty GUID, so the baseline index is incomplete — **ABORT**; repair the acervo before deciding whether any front `Attribute` is new. The payload lists `untrustedAcervoPaths`.
      - `front-attribute-type-signature-invalid`: duplicate signature properties occur in the front or acervo XML — **ABORT** for manual inspection.
      - `front-only-new-attribute`: no acervo `Attribute` matches the GUID — informational only; there is no baseline comparison.
      - `front-textual-fidelity-trim-removal-churn`: the front XML removed inherited trailing whitespace at strong scale against a unique-GUID baseline — **ABORT**, rebuild the front XML from the corpus with `Copy-GeneXusAcervoToFront.ps1` using an explicit target (`-ObjectList`, `-ObjectNames`, or `-ObjectGuids`), reapply only the functional delta, and re-run 9-FD. Explicit targets may overwrite an already edited/newer front copy; use them deliberately, preferably with `-DryRun`. Public blocking payload includes `classification`, `whitespaceTrimPairCount`, `functionalChangedLineEstimate`, `acervoLineCount`, and `thresholds`. This is partial mechanical protection only; do not treat it as a complete whitespace, reindentation, or EOL detector.
      - `front-textual-fidelity-info`: comparable UTF-8 text reading/decoding failed after a unique-GUID baseline was found — informational only; do not treat it as proof that whitespace fidelity was checked, and do not expect it for every case where textual comparison is skipped (for example, no baseline or ambiguous GUID). Public informational payload uses `classification='not-applicable'` and `reason`.
      - `front-object-type-drift-ambiguous-acervo`: the same normalized `guid` appears in more than one corpus XML — informational only in Phase 1, with `matchBasis=guid-ambiguous` and non-empty `candidateAcervoPaths`; do not choose an official `Object/@type` arbitrarily.
       - `sdt-item-guid-churn`: a modern front `SDT` has an `Item`/`LevelInfo` GUID changed against the top-level `SDT/` baseline in the corpus — **ABORT**; present each change (SDT, element, old/new GUID) to the user and ask whether it is intentional. Only proceed with an exact approval JSON (UTF-8 without BOM, `kind=sdt-item-guid-churn-approvals`, `schemaVersion=1`) via `-ApprovedSdtItemGuidChurnPath`, covering every change and nothing else; invalid, incomplete, duplicate or unmatched approvals also block. Legacy SDT envelopes stay out of this comparison.
       - `sdt-item-guid-churn-blocked` and `sdt-item-guid-churn-*` issues (`-incoming-*`/`-baseline-*`): the identity map/baseline could not be trusted, or the approval was invalid/unmatched — **ABORT**; repair or restore the unreadable/invalid baseline (e.g. from Git) or fix the approval file, then re-run 9-FD. An approval does not excuse unreadable or invalid baseline/incoming structure.
       - `sdt-item-guid-churn-approved`: informational only — every detected GUID change is covered by an exact approval.
   - When using `New-XpzImportPackage.ps1` (the front-based packaging wrapper), this gate **always** runs before the Python motor is invoked (fail-closed): `-AcervoPath` is optional and, when omitted, the canonical acervo `<RepoRoot>/ObjetosDaKbEmXml` is auto-resolved; with no acervo resolvable, packaging is **blocked** (the gate is never skipped by omission). The JSON field `acervoResolvedBy` reports `explicit` or `convention`. `fail` and `alert` both block automatic packaging, because `warn` findings require explicit acknowledgment or resolution before another packaging attempt. The gate JSON reports `attributesScanned`; the wrapper propagates this as `driftAttributesScanned`.
   - If assembling directly with `Build-GeneXusImportFileEnvelope.ps1`, run 9-FD explicitly before assembly; the direct helper does not compare `Attribute` type signatures or detect strong global trim; it covers `lastUpdate`, `Object/@type`, the autonomous `Domain` pre-gate, and the modern-SDT `Item`/`LevelInfo` identity pre-gate against `SDT/` (exact approval via `-ApprovedSdtItemGuidChurnPath`; see "Domain drift between front and acervo (9-FD)").
   - This gate does **not** replace 12 (check for improper local changes in `ObjetosDaKbEmXml`); 9-FD compares front vs. corpus content, while 12 detects direct edits in the read-only corpus
12. Check for improper local changes in `ObjetosDaKbEmXml`:
   - If detected, treat this as an explicit process error
   - Preserve those XMLs in `ObjetosGeradosParaImportacaoNaKbNoGenexus`, restore `ObjetosDaKbEmXml` to the official Git version, present a structured manifest of preserved items in the conversation, save it as a local file when incident traceability requires it, and **ABORT** packaging until the snapshot is sane
   - If the target object has not yet returned from the KB by official export, keep working only from `ObjetosGeradosParaImportacaoNaKbNoGenexus`
13. Load [03-risco-e-decisao-por-tipo](../03-risco-e-decisao-por-tipo.md) → assign risk level
14. Evaluate abort conditions:
   - Risk is high/very high AND no comparable internal template exists → **ABORT**
   - Type is not in the empirical corpus → **ABORT**
   - User requests affirmation of import/build success → **REFUSE**, state limitation
15. Locate template:
   - Transaction → use family F1–F6 from [05-transaction-familias-e-templates](../05-transaction-familias-e-templates.md)
   - WebPanel → use closest family from [04-webpanel-familias-e-templates](../04-webpanel-familias-e-templates.md)
   - For `WebPanel`, declare the primary edit block before touching the XML and use only the adjacent blocks required by explicit functional dependency
   - For `DataProvider`, declare the primary edit block before touching the XML and use only the adjacent blocks required by explicit functional dependency
   - For `API`, declare the primary edit block before touching the XML and use only the adjacent blocks required by explicit functional dependency
   - Simple report `Procedure` → use the canonical sanitized family from [05b-procedure-relatorio-familias-e-templates](../05b-procedure-relatorio-familias-e-templates.md) first when the case fits simple F2/F3 coverage and the selected block is marked as `molde pronto`
   - Other types → use sanitized representative from [08-guia-para-agente-gpt](../08-guia-para-agente-gpt.md) materialization rules
   - For simple report `Procedure`, escalate to comparable real XML only when the request falls outside the documented simple family, when the initial attempt plus one short structural corrective attempt already failed, or when KB-local dialect/localism appears
   - For simple report `Procedure`, every output or handoff must label the basis used as exactly one of: `molde sanitizado`, `XML real da KB atual`, `XML real de outra KB`, or `hipótese`
   - If the object has already returned from the KB via official XPZ processing, prefer the current XML in the official corpus over any older delta/import working copy when selecting the base for a new change
   - Before cloning identity fields, classify the container from comparable corpus XML using `Object/@parentType` — never from the directory name in `ObjetosDaKbEmXml`, which varies across KBs. The canonical mapping of container GUIDs lives in [scripts/gx-object-type-catalog.json](../scripts/gx-object-type-catalog.json) (entries `Folder` for user-created containers, `Module` for GeneXus system/organizational containers, `PackagedModule` for installed modules, and `RootModule` for the virtual KB root that has no XML file in the acervo). Read the GUID from the corpus XML and look it up in the catalog; do NOT hardcode parentType GUIDs inline.
16. Apply conservative cloning:
   - Preserve `Object/@guid` (new GUID only for new objects, never reuse existing object's GUID)
   - Preserve `parent`, `parentGuid`, `parentType`, `moduleGuid`
   - Keep all recurring Part types present, even if content is empty
   - Do NOT invent Part types not present in the template
   - Validate identity as a 6-field set before serializing: `fullyQualifiedName`, `name`, `parent`, `parentGuid`, `parentType`, `moduleGuid`
   - For cloned or newly created objects based on an existing XML, validate expanded internal identity before packaging: `Object/@name`, `fullyQualifiedName`, `guid`, `Name` property, `Description`, `Source`, `Rules/parm`, internal calls, dependencies, and `ObjectsIdentityMapping`
   - Search for residual template object name, description, GUID, and calls; classify each residual occurrence as intentional, necessary dependency, or clone error
   - If any residual template identity remains unclassified, **ABORT** before packaging
   - Do NOT derive `fullyQualifiedName` by concatenating `parent + "." + name`
   - If `parentType` is `00000000-0000-0000-0000-000000000008` (Module/Folder), treat the container name as container only; it must appear in `parent`/`parentGuid`, not be promoted automatically into `fullyQualifiedName`
   - If `parentType` is `c88fffcd-b6f8-0000-8fec-00b5497e2117` (PackagedModule), allow module qualification in `fullyQualifiedName` only when comparable corpus objects of the same KB confirm that pattern
   - For `WebPanel`, verify where each relevant property is actually persisted before editing: `Conditions` may live in its own `Part`, while `ControlWhere`, `ControlBaseTable`, `ControlOrder`, `ControlUnique`, `PATTERN_ELEMENT_CUSTOM_PROPERTIES`, and `WebUserControlProperties` often live inside serialized layout metadata; follow the operational rules in [02-regras-operacionais-e-runtime](../02-regras-operacionais-e-runtime.md)
   - For `WebPanel`, treat serialized functional metadata as its own functional layer; do NOT collapse it into visual layout when planning or reviewing the delta
   - For `WebPanel`, do NOT treat template defaults mentioning `Conditions` as proof that a real filter is materialized in the object
   - For `WebPanel`, NEVER manually reconstruct serialized layout `CDATA` after truncated reading; extract the full block structurally or apply a surgical substitution on the full raw file while preserving the original serialized layout byte-for-byte outside the intended delta
   - For `WebPanel`, name each justified block transition during review, for example `events -> variables` or `layout -> serialized functional metadata`
   - For `WebPanel`, if the current reasoning no longer needs a new block, stop expanding; do NOT reopen the whole object by reflex
   - For `DataProvider`, treat `Output structure` as its own functional layer; do NOT collapse return shape into a generic `Source` reading
   - For `DataProvider`, if the delta touches collection vs simple, nested groups, node names, or return cardinality, classify `Output structure` as the primary edit block unless explicit evidence points elsewhere
   - For `DataProvider`, if the delta depends on `For each`, base table, filters, or navigation ambiguity, open `Navigation context` only as an explicitly justified adjacent block
   - For `DataProvider`, do NOT treat `SDT`, `Procedure`, `BC`, or `Transaction` dependency inventory by itself as proof of the output shape
   - For `DataProvider`, name each justified block transition during review, for example `Output structure -> Source` or `Source -> Navigation context`
   - For `DataProvider`, if the current reasoning no longer needs a new block, stop expanding; do NOT reopen the whole object by reflex
   - For `API`, treat `Service contract` and `Data contract` as their own functional layers; do NOT collapse endpoint contract, response shape, and internal orchestration into a generic code reading
   - For `API`, if the delta touches exposed method, endpoint, signature, published operation, input/output shape, or response structure, classify `Service contract` or `Data contract` as the primary edit block unless explicit evidence points elsewhere
   - For `API`, if the delta depends on `.Before/.After`, internal validation, transformation, or orchestration flow, open `Events and orchestration` only as an explicitly justified adjacent block
   - For `API`, do NOT treat `Procedure`, `SDT`, `Domain`, `Transaction`, `EXO`, or `DataProvider` dependency inventory by itself as proof of the published contract
   - For `API`, name each justified block transition during review, for example `Service contract -> Data contract` or `Events and orchestration -> Calls and dependencies`
   - For `API`, if the current reasoning no longer needs a new block, stop expanding; do NOT reopen the whole object by reflex
   - Before generating a new delta for an object that already returned from the KB, compare any intermediate import/delta copy against the official corpus XML and rebase on the official corpus if the working copy is stale
   - If a filter, business rule, or functional interpretation depends on a calculated or derived field, open the field formula/source and review the immediate chain of called procedures before defining the condition
   - Do NOT conclude the semantic meaning of a calculated or derived field from its name, label, or mere XML presence
   - If the change introduces or rewrites `Source`, classify every new operator, function, conversion, and string/numeric pattern introduced by the change
   - Each introduced `Source` construct must be anchored by layer-1 methodological evidence from this XPZ trail: explicit rule, sanitized example, or documented template
   - Local KB corpus may confirm or disambiguate the choice, but does NOT replace layer-1 methodological evidence
   - If an essential `Source` construct is still justified only by plausibility, generic GeneXus memory, or isolated local corpus evidence, rewrite it using documented patterns or **ABORT**
   - Before packaging an object that depends materially on `Source`, classify the result explicitly as `well-formed XML` and `minimum Source sanity gate passed` or `failed`
   - If XML is well-formed but the minimum `Source` sanity gate failed, **ABORT** packaging
   - Use lightweight automated `Source` sanity checks from the repository only as advisory support; a pass does not prove import/build success
   - Recommended local check command when the XML file is already materialized: `& ..\scripts\Test-GeneXusSourceSanity.ps1 -InputPath .\Objeto.xml`
   - `call-in-condition` keeps variable-method/indexation, logical-parenthesis and `iif` exclusions without hiding argument calls. Only Transaction attributes known from that Object's Levels additionally exclude simple-receiver `IsEmpty()`/`IsNull()` with no arguments (comments count as whitespace, literals remain arguments). Other methods, unknown/qualified chains and residual calls remain examined. A same-named module/attribute is unresolved. Only this finding uses a per-Source lexical mask for strings/comments; unclosed strings/block comments fall back to the previous detector for that part; a backslash before a delimiter does so only inside a `csharp`/`java` native block (outside it, the backslash is an ordinary character and the first quote closes the literal). Balance, `elseif`, `iif` and `dense-condition` retain their previous text/rules and may still be affected by strings/comments. See `02`, Source sanity section; no public JSON/flag/severity changes or IDE proof.
   - Interpret the JSON result conservatively:
     - `xmlWellFormed=false` -> **ABORT** before any packaging discussion
   - `sourceSanityStatus=fail` -> **ABORT** packaging and correct structural balance first
     - `fail` also covers the type-aware finding `procedural-in-conditions`: a `Procedure` with a non-empty `Conditions` part is rejected because `Procedure` has no `Conditions` filter (predicates live in `For Each ... Where`) and code there triggers `src0055` on import; `WebPanel`/`Prompt`/`Selection List`, where `Conditions` is a legitimate filter, and `Data Selector`, which has its own `Conditions`, stay out
   - `sourceSanityStatus=warn` with `probablyImportable=true` -> keep packaging blocked until each warning is either rewritten to a documented conservative form or explicitly justified as residual risk
   - `sourceSanityStatus=pass` with `xmlWellFormed=true` -> proceed only to the next packaging gate; do NOT describe this as proof of import/build success
   - If GeneXus `Source` is serialized inside `CDATA`, scan the saved block before packaging and **ABORT** if the literal code still contains XML entity spellings such as `&amp;`, `&quot;`, `&gt;`, or `&lt;` that should have remained raw code characters
   - For report `Procedure`, classify each edited fragment before serialization as `Source`, `Rules`, or layout and reject any cross-layer mixture
   - For simple report `Procedure`, load [05b-procedure-relatorio-familias-e-templates.md](../05b-procedure-relatorio-familias-e-templates.md) as a mandatory reference before generating from `molde pronto`; do NOT treat that read as optional
   - For report `Procedure`, verify coherence between layout `PrintBlock` names and each `print printBlock...` reference in `Source`
   - For report `Procedure`, if `Source` prints `printBlockX`, require a matching layout `PrintBlock` with coherent `RPT_INTERNAL_NAME`; if the pair is missing, **ABORT** before packaging
   - For report `Procedure`, when cloning or adapting `PrintBlock` elements, verify that each `RPT_INTERNAL_NAME` value is unique across all sibling blocks in the layout Part; duplicate `RPT_INTERNAL_NAME` values across distinct blocks are a hard structural error — **ABORT** before packaging
   - For report `Procedure`, treat the total layout width as a structural constant inherited from the source template or reference XML; do NOT invent or assume a default value — read it from the canonical template or cloned source; when the value is ambiguous, document the observed value explicitly in the packaging rationale before proceeding
   - For report `Procedure`, if an import error points to invalid control, report block, or layout shape, inspect layout first before altering envelope
17. Apply envelope rules from [02-regras-operacionais-e-runtime](../02-regras-operacionais-e-runtime.md):
   - For delta of an existing object, prefer the package format with validated local precedent in the same KB trail before any generic preference
   - Distinguish explicitly between embedded-object package under `<Objects>` and package using `<FilePath>` to external XML
   - Consider local precedent strong only when object type, operation nature, and batch materialization style are compatible with the current case
   - If precedent is only partial or analogical, justify it explicitly or **ABORT** for confirmation instead of extrapolating
   - If the user has already signaled manual IDE import/testing, generate `import_file.xml` as soon as the delta is materially ready instead of postponing package creation
   - Use `import_file.xml` as the primary package artifact for manual IDE import unless `.xpz` is explicitly required
   - Wrap in `<ExportFile>` with `<KMW>`, `<Source>`, `<Objects>`, `<Dependencies>`
   - Keep `Source/@kb` and `Source/Version/@guid` in valid GUID format
   - Valid GUID format is not enough for headless import: when a local target KB identity is known, `Source/@kb` from the package or template must match that native KB. If it differs, treat the package as cross-KB, **ABORT** agent automation, and route the case to manual IDE evaluation per [02-regras-operacionais-e-runtime.md](../02-regras-operacionais-e-runtime.md).
   - Do NOT include special KB block unless explicitly documented as required
18. Set or preserve `lastUpdate` according to the batch-role classification:
   - Classify each active XML as `modified in this round` or `reused unchanged for mandatory dependency closure`
   - If any textual change was persisted in the final XML, classify the item as `modified in this round`
   - Modified object → set `lastUpdate` to `max(UtcNow + 60s, official-corpus lastUpdate + 60s)`; when available, prefer a local wrapper such as `Get-*KbLastUpdate.ps1` or the shared engine `scripts\Get-GeneXusXpzLastUpdate.ps1 -BaselineXmlPath <xml-do-acervo>` to capture that value in one atomic call
   - Unchanged dependency object → preserve the official `lastUpdate` from the official corpus XML
   - If classification and materialized `lastUpdate` diverge → **ABORT**
19. Audit `lastUpdate` after every local write:
   - After writing or rewriting an object XML, reopen the saved file and confirm the root `lastUpdate`
   - If the object was actually modified, `lastUpdate` must be strictly fresher than the official corpus baseline and normally use the 60-second freshness margin
   - If the object was not modified and is included only for mandatory dependency closure, preserve the official `lastUpdate` from the corpus XML
   - Do NOT continue to packaging until the saved-file header has been checked
20. Before packaging, classify active XML roots and validate packaging hygiene:
   - `Object` top-level → serialize under `<Objects>`
   - `Attribute` top-level → serialize under `<Attributes>`
   - Unsupported root type → **ABORT** or require explicit treatment
   - For `Transaction`, every attribute referenced by `Level/Attribute` must exist as top-level `Attribute` under `<Attributes>` when the package is meant to create or complete those attributes in the target KB
   - Do NOT serialize those required attributes as `Domain` or any other object type under `<Objects>`
   - Canonical minimum valid package for a new `Transaction`:
     - `<Objects>` = the `Transaction`
     - `<Attributes>` = at minimum the PK and the description/display attribute used by the `Transaction`
     - `<Dependencies>` = only what the selected shape really requires
   - `TransactionOrObject`, when present in a comparable export, may be included as an auxiliary object in `<Objects>`, but it does NOT replace the mandatory top-level `<Attributes>` required by the `Transaction`
   - Validate UTF-8 without BOM on every active XML
   - If BOM is present, remove it and register the correction
   - Prefer package names in the form `NomeCurto_GUID_YYYYMMDD_nn.import_file.xml`
   - `NomeCurto` must be short, human-readable, and semantically strong
   - `GUID` and `YYYYMMDD` identify the front opening, not the package generation instant
   - `nn` is only the short incremental round counter for that front, not semantic versioning
   - Before writing the package, check whether the same front prefix `NomeCurto_GUID_YYYYMMDD` already has the same `nn` in `PacotesGeradosParaImportacaoNaKbNoGenexus`
   - If the same front prefix already has that `nn`, **ABORT** instead of overwriting the existing file
   - In that collision case, report the next free `nn` suggestion, but do NOT auto-increment or silently save under the suggested value
   - Do NOT default to name-only, date-only/time-only, excessively long conversation descriptions, or always overwriting the same package name
   - Produce or validate a manifest in the conversation containing at minimum: batch front or short description, batch origin, total XML count, `Objects` count, `Attributes` count, included files list or summary, `lastUpdate` applied or preserved, generated package, superseded package when present, and risk/pending notes
   - Save that manifest as a file only when there is an incident involving `ObjetosDaKbEmXml`, package supersession that needs local traceability, explicit user request, or real need for future handoff outside the immediate conversation
   - Validate the final envelope materialized inside `import_file.xml`, not only the source XML files
   - Prefer a shared structured engine for `import_file.xml` assembly. Use `scripts\Build-GeneXusImportFileEnvelope.ps1` for direct object XML inputs and a validated template package, with mandatory `-AcervoPath <ObjetosDaKbEmXml>` and `-ModifiedObjectNames` or `-ModifiedObjectGuids` for objects actually modified in the round; that helper clones `KMW`/`Source`/`Dependencies`/`ObjectsIdentityMapping` from the template, clones top-level `Attributes` from the template when no explicit `-TopLevelAttributesXmlPaths` were passed, embeds each object via `ImportNode` (which guarantees no inner `<?xml ...?>` is carried over), runs the deterministic collision gate (`Test-XpzPackageCollision.ps1`) before any write so a colliding `_nn` aborts the script with zero bytes materialized, checks front-vs-acervo coherence (`lastUpdate` and `Object/@type` by same `guid`) and blocks autonomous `Domain` drift (`-ApprovedDomainChangesPath`) and modern-SDT `Item`/`LevelInfo` identity churn against `SDT/` (`-ApprovedSdtItemGuidChurnPath`) before serializing, and runs the envelope gate automatically before delivery; it does not cover strong global trim in this version. Use the safe wrapper `scripts\New-XpzImportPackage.ps1` when the package source is a named front under `ObjetosGeradosParaImportacaoNaKbNoGenexus`; its 9-FD gate also blocks autonomous `Domain` drift, modern-SDT item identity churn, and strong removal of inherited trailing whitespace by unique-GUID baseline and may emit informational `front-textual-fidelity-info` only when that baseline exists but comparable UTF-8 text reading/decoding failed, with partial protection only, not a complete whitespace/reindentation/EOL detector. Pass `-TemplatePackagePath` for mixed/complex packages so the front-based engine clones a comparable real envelope instead of relying on metadata-only minimal envelope, including top-level `Attributes` from the template when the front does not provide explicit `Attribute` roots. `-TemplatePackagePath` may point to `.import_file.xml`/XML or to a `.xpz` that contains an `ExportFile` XML.
   - Relative paths supplied to the packaging helpers and the 9-FD gate (`-ApprovedDomainChangesPath`, `-ApprovedSdtItemGuidChurnPath`, `-ApprovedAttributeChangesPath`, `-TemplatePackagePath`, `-RepoRoot`, the envelope's `-OutputPath`, and the collision gate's `-PackagePath`) are resolved from the PowerShell location, not from the process working directory; with `-Force`, a relative `-OutputPath` replaces the existing envelope in place even when the process CWD differs.
   - When passing `-TemplatePackagePath`, ensure the chosen template is **comparable** to the current case: same KB origin, similar package nature (full vs surgical delta vs migration), and import-flow context aligned with current intent. Cloning from a non-comparable template can contaminate the new package with `Dependencies` and `ObjectsIdentityMapping` bindings from an unrelated context — that is a worse outcome than the metadata-derived minimal envelope. If a comparable template is not available, prefer the minimal envelope (omit `-TemplatePackagePath`) and accept the engine's `envelope-minimo` warning explicitly in the packaging rationale. When local evidence shows that the active import flow expects a full IDE-style `ExportFile` envelope, prefer a comparable IDE-exported template regardless of GeneXus major version; do not encode this as a GeneXus 16-only rule. When the parallel folder documents a known-good reference package path (e.g., in its local `AGENTS.md`), use that path as default candidate for `-TemplatePackagePath`; verify comparability before passing it.
   - `ObjetosGeradosParaImportacaoNaKbNoGenexus` and `PacotesGeradosParaImportacaoNaKbNoGenexus` are agent-managed work areas, not user drop folders. If an example/reference/template XML appears inside the active front, including root-valid `Object`/`Attribute` XML explicitly marked as reference material, or if any unsupported XML appears there, **ABORT** packaging and move the reference outside the generated-objects area only with explicit user approval and traceability; do not silently ignore it.
   - Treat manual text-level assembly of `import_file.xml` (string concatenation of object XMLs into the envelope) as a discouraged fallback subject to the NEVER constraint above (CONSTRAINTS): allowed only when both shared engines are demonstrably unusable AND the user has explicitly acknowledged the exception
   - When the helper rejects the package, the candidate file is preserved as `<OutputPath>.rejected.<A..Z>` for forensic inspection; do NOT rename it back to the canonical `*.import_file.xml` to retry — fix the input and rerun
   - Run `scripts\Test-GeneXusImportFileEnvelope.ps1 -InputPath <package>` after writing the final `import_file.xml`; the gate emits JSON by default. For Panel with a comparable package/object available, also pass `-PanelReferencePath <template-or-object>` so a confirmed `level id`/`layout id` pair is information rather than an unresolved warning. Treat `não apto para prosseguir` as a hard stop before delivery. `Build-GeneXusImportFileEnvelope.ps1` already calls this canonical gate and passes its `-TemplatePackagePath` as the Panel reference; `New-XpzImportPackage.ps1` performs its own internal envelope validation, so the canonical gate must still be run explicitly before delivery unless it has already been run after package assembly.
   - When the user has explicitly authorized **headless import** in the same session and `Test-GeneXusImportFileEnvelope.ps1` returned `apto para prosseguir`, do **not** treat packaging as the end of the round: hand off to `xpz-msbuild-import-export` and execute `Invoke-GeneXusXpzImport.ps1` per that skill (`-StartWatcher` and `-MonitorLogPath` mandatory, blocked with exit `46` / `import-real-sem-watcher` unless the auditable escape `-AllowWithoutWatcher` + `-WithoutWatcherReason` is explicitly authorized for self-test or importing without a watcher). Envelope validation alone is not the final step.
   - NEVER copy objects from an exported `.xpz` or external package into the current front's `import_file.xml` without classifying each item as requested change, necessary auxiliary change, or **extra unrequested change**; any **extra unrequested change** blocks packaging until explicitly resolved with the user — do not silently absorb export bloat (platform modules and similar extras can trigger very long builds).
   - After `Build-GeneXusImportFileEnvelope.ps1` or `New-XpzImportPackage.ps1` returns, read embedded `packageInventory` from the JSON before closing the packaging round. Open the sidecar for the full nominal list only when that execution's return reports `sidecarPublished=true` and supplies its path; do not rely on `extrasSample` alone (`extrasSample` covers only `<Objects>` extras when `extrasCount <= 50`; top-level `<Attributes>` are never in `extrasSample`). When `extrasSampleTruncated=true`, when `nominalInventoryAt` is present, or (in selective delta comparison) when `extrasFullListAt` is present, use the sidecar for the full extras list only under that same publication condition (`extrasSample` may already list extras inline when `extrasCount <= 50`). If the condition is not met, including when answering in a later session without that execution's return, run `scripts\Get-GeneXusImportPackageObjectInventory.ps1 -InputPath <import_file.xml ou .xpz>` on the final artifact, with `-DeclaredDeltaPath` or `-DeclaredDeltaItems` as needed; the inventory emits JSON by default. See **INVENTÁRIO PÓS-BUILD DO PACOTE**; for `.xpz` from KB export MSBuild, follow `xpz-msbuild-import-export` inventory rules.
   - If an object is embedded under `<Objects>`, it must appear as XML element content only; embedded XML declaration such as `<?xml version="1.0" ...?>` inside `<Objects>` is a blocking envelope error
   - Verify that `<Objects>` contains no text nodes or placeholder literals (strings such as `YOUR-GUID-HERE`, `PLACEHOLDER`, `TODO`) — these indicate the object XML was not properly embedded
   - Surgical `<Attributes>`-only packages (`0 <Object>` + `N <Attribute>`): `New-XpzImportPackage.py` (`classify_front_xmls`/`validate_envelope`) and `Test-GeneXusImportFileEnvelope.ps1` allow an empty `<Objects>` block **only** when there is a single `<Attributes>` block with no stray text, no embedded PI/XML declaration, only `<Attribute>` element children (≥1), and valid non-placeholder non-zero `guid` values (otherwise `objects-empty` remains blocking). In `Test-GeneXusImportFileEnvelope.ps1`, `objectsNotEmpty` stays `false`, while `attributeCount`, `checks.attributesNotEmpty`, and `checks.attributesValid` record the `<Attributes>` check, and both validators emit informational `attributes-only-package`. In `New-XpzImportPackage.ps1` post-inventory, an `<Attributes>`-only front produces `INVENTORY_OK`, `selectiveExport=false`, `deltaComparison=null`, and `attributesTopLevelUnreconciled=false` (no automatic nominal delta match). Static validation alone does not prove MSBuild `Import` acceptance, but GeneXus 18 acceptance was **proven on a real KB** (2026-12-22): `PreviewMode` and real import with watcher accepted the serialized form `<Objects>` + newline + `</Objects>` (empty, not self-closing) with 4 top-level `<Attribute>` in a metadata-derived minimal envelope (`importedItems=4`, `warnings=0`, `errors=0`). **Not measured:** self-closing `<Objects />`, other GeneXus versions, DDL/reorg, final physical type per DBMS, build, and runtime — confirm those separately. `Build-GeneXusImportFileEnvelope.ps1` still requires `-ObjectXmlPaths`.
   - If the current flow is manual IDE import and `import_file.xml` is still missing, do NOT treat the packaging task as complete
21. Reread and apply local repository documentation before packaging:
   - Reopen `AGENTS.md`, `README.md`, and any equivalent local KB/repository documentation that defines project-specific functional review chains, contracts, or operational flow
   - Treat those local conventions as mandatory only for that repository, not as universal XPZ methodology
   - If the local documentation requires a functional review chain for the current change type, verify that chain end-to-end in the local XML before packaging
   - Do NOT continue to packaging while any applicable local rule remains pending, ambiguous, or inconsistent in the saved XML
22. Validate:
   - XML is well-formed
   - All recurring Part types present
   - No text placeholder GUIDs remaining
   - Template and target share the same structural family
   - Container identity matches comparable corpus evidence for `fullyQualifiedName`, `name`, `parent`, `parentGuid`, `parentType`, and `moduleGuid`
   - When the case depends on IDE-oriented editing, prefer the syntax and structure accepted by the editor/importer, not only what appears to work at runtime
   - Validate `Source` compatibility separately from XML well-formedness
   - A plausible GeneXus `Source` is NOT ready unless every new operator, function, conversion, and string/numeric pattern is backed by methodological evidence from this trail
   - Treat local corpus evidence as confirmation or tie-breaker, not as the sole basis for accepting a new `Source` construct
   - For large GeneXus XML, especially `Procedure` with long `Source` or `CDATA`, do not rely on heredoc/here-string as the primary generation mechanism when a structured script or serializer is available
   - If heredoc, here-string, or an equivalent shell writer is used, inspect stderr and reject any artifact whose writer ended by EOF before the expected delimiter
   - Before packaging generated large XML, reread the file header, tail, and affected functional block; confirm the expected root closing tag, complete `CDATA`, and no truncated final line
   - For cloned `WebPanel`, if the delta should preserve the original binding surface, extract and compare the relevant serialized bindings from original and clone before packaging; at minimum, confirm matching `fieldSpecifier` count and names, and classify any divergence as intentional delta or clone error
   - For `WorkWithForWeb`, load [01j-workwithweb-cdata-padroes](../01j-workwithweb-cdata-padroes.md) before any textual edit inside the CDATA; the internal XML has at minimum two distinct `<actions>` scopes and often more when Grid tabs are present — empirically, 2/3 of objects in production KBs have `<actions>` in both `<selection>` (list-level) and `<tab>` (detail/grid-level)
   - For `WorkWithForWeb`, do not use broad text substitution over repeated tags such as `<actions>`; a pattern-only regex will match across all levels: `<selection>/<actions>` (list actions), `<tab type="Tabular">/<actions>` (per-record actions), and each `<tab type="Grid">/<actions>` (child grid actions)
   - For `WorkWithForWeb`, anchor any textual insertion at the intended scope using the parent block's unique structural identifier: `<selection>` for list-level actions; `<tab code="General">` for the main Tabular detail tab; `<tab code="X">` for a specific Grid tab — the `code` attribute is the stable KB-side identifier generated by the pattern and does not vary by locale
   - For `WorkWithForWeb`, confirm any new action appears exactly once in the intended scope; duplicates or ambiguous action scope block packaging
   - When the current delta edits `Source`, reread the saved snippet before packaging and confirm coherent indentation, visually consistent block closure, and absence of visually broken blocks
   - If the current delta introduced or moved `if/endif`, `do case/endcase`, nested blocks, or comparable control-flow boundaries, treat this local readability review as mandatory operational hygiene
   - Treat structural XML validation, package-envelope validation, and semantic-contract validation as separate checks
   - Well-formed XML and an acceptable envelope do NOT prove that signatures, formulas, or business meaning are correct
   - Validate package-envelope serialization explicitly before concluding that the package is ready
   - If the package embeds object XML under `<Objects>`, confirm that no embedded XML declaration remains inside the object payload
   - If a shared procedure changed its `parm(...)`, run the minimum semantic gate on the `Procedure` itself before concluding the delta
   - Minimum semantic gate for `Procedure`:
     - every new parm variable exists in the variables section
     - variable name, base type, and presence remain coherent
     - the saved line for the callee `parm(...)` is classified as signature, not caller evidence
     - every reviewed direct caller has its own call-site evidence in that caller's effective `Source` or explicit call metadata
     - variables referenced by the edited `Source` exist
     - every new helper variable introduced by the current `Source` delta exists in the variables section and remains coherent with its declared type
     - every new method call introduced by the current `Source` delta on a variable is compatible with the declared type of that variable and is anchored by the methodological base loaded for the case
     - cleanup or reinitialization introduced by the current `Source` delta for a collection, SDT, or `Messages, GeneXus.Common` must use a pattern anchored by the methodological base loaded for that declared type
     - for collection reinitialization introduced by the current `Source` delta and already covered by the methodological base, prefer `= new()`; do NOT accept unsupported forms such as `SetEmpty()` only by plausibility or analogy
     - when the current `Source` delta changes identity, uniqueness, ambiguity, count, existence, candidate selection, or materialization filters in a `for each`, search for paired cursor blocks in the same `Source`
     - classify related paired blocks such as `count/then-copy`, `exists/then-load`, `validate/then-apply`, and `select-candidate/then-materialize`
     - if paired blocks share the same logical candidate record, reconcile their identity criteria or justify explicitly why only one block changed
   - If the local repository documentation explicitly requires direct-call review, then review all applicable direct call sites before concluding the delta
   - When direct-call review cites XML line numbers, cite caller and callee separately: caller line = `call site`; callee `parm(...)` line = `signature`
   - Treat chains such as `WorkWithWeb -> action -> parm(...) -> For each`, `WorkWith` to `procPlanilha`, wrappers, or equivalent flows as KB-specific review chains unless the local documentation makes them mandatory for this repository
   - Do NOT universalize a KB-specific architectural chain as if it were a global XPZ rule
   - For filters over `DateTime`, prefer direct comparison on the column: `>=` period start and `<` next day after period end
   - Treat function on the database column, especially `ToDate()` on the field, as an explicit navigation/performance risk
   - If the chosen `Source` keeps a function on the column, justify it explicitly
   - When the intent is a simple initial-date/final-date period, prefer two independent `where` clauses
   - When the object already has a clear local shape in `Source`, prefer following it as a weak readability heuristic
   - Avoid treating parentheses style or relative complexity of the `Source` as a general XPZ methodological rule when that depends on KB convention
   - When import logs are available, classify each message by stage and failure category before concluding anything
   - For `Transaction`, run a semantic pre-import gate before final packaging:
     - each `Level/Attribute@guid` must exist in `<Attributes>/Attribute@guid`
     - each `Level/Attribute` name must exist in `<Attributes>/Attribute@name`
     - each nominal name selected by `DescriptionAttribute` must exist among the direct attributes of the same `Level` and also in `<Attributes>`; absent, empty/whitespace and `(None)` (case-insensitive, after trimming) mean no selection and do not require an attribute match
     - if any of these checks fails → **ABORT** with an objective error message before generating the final package
   - Treat the following pre-import errors as hard blockers that require rebuilding the package, not as recoverable warnings:
     - `Cannot convert Domain to Attribute`
     - `Attribute 'X' in 'Transaction Y' does not exist`
     - `DescriptionAttribute ... could not be found in level attributes`
   - Separate at minimum: XML/package structural error, object identity/serialization error, Source syntax/semantic error, IDE-side lateral error, non-blocking warning, and terminal import success
   - Do NOT conclude from an isolated line; use the terminal relevant stage of the log plus the set of blocking messages
   - If some objects failed and others succeeded, report the result as partial instead of collapsing it into full success or full package failure
   - When creating a corrective package after partial import failure, report the original package, successfully imported objects, failed objects, probable failure category, and corrective package path/name
   - Corrective packages must contain only the necessary delta for failed objects and strictly required dependencies; do NOT resend all original package objects by default
   - Confirm before packaging that all applicable local repository rules were reread and satisfied in the saved XML
23. Deliver XML with limitations block:
   - Which template was used
   - Confidence level
   - That the saved XML was reread and the persisted `lastUpdate` was confirmed after the final local write
   - Which applicable local repository rules were reread and satisfied before packaging
   - What requires external IDE validation (`Import File Load`, `Import`, `Specification`, runtime)

---

## INVENTÁRIO PÓS-BUILD DO PACOTE

- `deltaComparison.status=MATCH` no inventário bruto (`packageInventory.deltaStatus=MATCH` no resumo, quando há comparação seletiva) indica que as chaves comparáveis dos `Object` do inventário coincidem com as chaves declaradas, considerando os aliases reconhecidos, sem extras, ausentes ou objetos incomparáveis nessa comparação. Não compara conteúdo dos objetos nem concilia atributos top-level **não pedidos** (`Attribute:Nome` pedido explicitamente já é conciliado pelo inventário contra `<Attributes>`; atributos não pedidos seguem em `attributesTopLevelUnreconciled` e exigem análise própria); tampouco prova suficiência funcional do delta ou carregamento/importação do pacote. Em rodadas sucessivas, reconciliar o estado cuja importação foi efetivamente concluída (inclusive falhas parciais) com as alterações posteriores e os objetos necessários; pacote gerado ou carregado não equivale a importação concluída. Se faltar evidência, declarar a incerteza e confirmar o estado com o usuário ou obter evidência oficial pela via autorizada.
- O sidecar `package-inventory.json` usa `schemaVersion=2`: contém a lista nominal e contagens, além de uma cópia completa de `deltaComparison` do motor bruto quando houve confronto seletivo válido. Não é o JSON bruto completo do inventário.
- Após gravar `import_file.xml` (ou `.xpz` equivalente), os motores `scripts/Build-GeneXusImportFileEnvelope.ps1` e `scripts/New-XpzImportPackage.ps1` embutem `packageInventory` resumido no JSON de retorno quando o pacote foi materializado com sucesso (`outputPath` presente), via `scripts/GeneXusPackageInventorySupport.ps1` (mesmo motor do export MSBuild documentado em `xpz-msbuild-import-export`).
- O inventário usa `scripts/Get-GeneXusImportPackageObjectInventory.ps1` sobre o arquivo gerado, grava sidecar `<outputPath>.package-inventory.json` e confronta as identidades de `Object` com o delta declarado (`-ModifiedObjectNames`/`-ModifiedObjectGuids` no build direto; objetos `Object` da frente no wrapper por pasta). O resumo expõe `nominalInventoryAt` quando o sidecar foi publicado; `extrasSample` (somente extras de `<Objects>` quando `extrasCount <= 50`) e `extrasSampleTruncated` quando `extrasCount > 50` (amostra omitida). Em confronto seletivo válido, `extrasFullListAt` e, quando houver aliases, `aliasResolutionsFullListAt` apontam para o sidecar com `deltaComparison` completo, incluindo listas de extras, ausentes, incomparáveis e aliases. Se o sidecar não for publicado, os caminhos ficam ausentes; `sidecarPublished` e `sidecarError` informam o resultado da publicação. Atributos top-level **não** entram em `extrasSample`.
- **Proteção contra sidecar antigo:** só abrir ou reler o sidecar da rodada atual quando o JSON de retorno dessa execução informar `sidecarPublished=true` e fornecer o caminho. Se `sidecarPublished` for `false`, nulo ou ausente, ignorar qualquer arquivo canônico que já exista e reexecutar o inventário sobre o artefato final. Nunca localizar o sidecar por coringa.
- Reproduzir no relatório ao usuário **antes** de fechar a rodada de empacotamento: `totalObjects`, `totalAttributes`, `objectsByType`, `systemObjectsPresent`, `attributesTopLevelUnreconciled` e `inventoryWarnings` quando existirem.
- Em confronto seletivo com `extrasCount > 0`, listar **todos** os extras do bloco `<Objects>` por nome (`Tipo:Nome`); com `extrasCount <= 50` podem estar em `extrasSample`, mas com `extrasSampleTruncated=true` ou para lista nominal completa abrir `nominalInventoryAt` / `extrasFullListAt` ou o sidecar somente se a execução atual informar `sidecarPublished=true` e fornecer o caminho; caso contrário, executar o inventário no artefato final.
- Com `attributesTopLevelUnreconciled=true` (envelope seletivo sem `Transaction` na lista declarada), listar **cada** atributo top-level do bloco `<Attributes>` por nome (não só `totalAttributes`); com `Transaction` na lista declarada, atributos top-level esperados não exigem enumeração nominal no fechamento, salvo pedido explícito do utilizador.
- Quando `systemObjectsPresent` não estiver vazio num pacote tratado como delta cirúrgico, declarar cada entrada (`kind` + `name`) antes de entregar o pacote ou encaminhar import MSBuild.
- Perguntas sobre conteúdo nominal do pacote (**mesma rodada** ou **sessão nova** sobre o `import_file.xml`/`.xpz` já gerado) exigem fonte autoritativa antes de responder. **Caminho A:** reler o sidecar pelo caminho retornado somente quando a execução atual estiver disponível e confirmar `sidecarPublished=true`; **Caminho B:** reexecutar `Get-GeneXusImportPackageObjectInventory.ps1 -InputPath <artefato>` quando essa confirmação não estiver disponível, inclusive em sessão nova sem o retorno da execução. Para XPZ de exportação seletiva, siga o [caminho B da skill `xpz-msbuild-import-export`](../xpz-msbuild-import-export/SKILL.md#inventário-do-pacote-após-export-seletivo). `extrasSample`, `objectsByType` e contagens do JSON de retorno são resumo amostral ou agregado; memória de conversa anterior também é amostral.
- **Anti-padrão (nomeado): contagem nominal no lugar do pacote** — relatar «empacotei N objetos» usando só a contagem de `-ModifiedObjectNames`, entradas da frente ou XMLs listados na conversa, sem ler `packageInventory` do retorno do motor ou inventário manual equivalente sobre o arquivo final.
- **Anti-padrão (nomeado): amostra de extras no lugar da lista completa** — relatar `extrasSample` ou `totalAttributes` como se fossem o conteúdo real do pacote, omitir atributos top-level quando `attributesTopLevelUnreconciled=true`, ou ignorar `deltaComparison` completo no sidecar quando o retorno da execução atual confirmar `sidecarPublished=true` e publicar `extrasFullListAt`/`aliasResolutionsFullListAt`. O JSON resumido serve à máquina; não substitui a comunicação nominal ao humano.
- Pacotes vindos de **export MSBuild** seguem a governança completa em `xpz-msbuild-import-export` (secção inventário após export seletivo); esta secção cobre o pós-build via `xpz-builder`.

---

## WWP PACKAGING

WWP packaging guidance lives in the satellite [wwp-packaging.md](wwp-packaging.md). **Load it when the package contains WorkWithPlus objects** (PatternInstance `WorkWithPlus*`, derived `*WW`/`*WWDS`/`*LoadDVCombo`/`*WWGetFilterData`, or custom screens `wc*`/`wp*`). The satellite consolidates: regra central (3 elementos), decision tree, estratégia de pacotes faseada, regras de clonagem de instância customizada, and WWP-specific Quality Checklist items. CONSTRAINTS about WWP remain in this `SKILL.md`.

---

## XSD TO DOMAIN / SDT

Guidance for creating or updating `Domain` and `SDT` from `.xsd` schemas lives in the flow-based satellite [xsd-to-domain-sdt.md](xsd-to-domain-sdt.md). **Load it whenever the front creates or updates `Domain` or `SDT` from `.xsd` files.** It consolidates object-class rules, XSD→SDT structure, typing, XML omission (`idXmlIncludeNotNull` vs `EmptyAsNull`), Documentation origin marks (`XSD-ORIGEM/v1`, `XSD-MEMBRO/v1`), the create/update checklist, and the three separate proofs (including mandatory reproduction proof on pure class).

---

## QUALITY CHECKLIST

The end-to-end Quality Checklist for any packaging round lives in the satellite [quality-checklist.md](quality-checklist.md). **Load it before declaring the packaging task complete.** General items (identity, envelope, package collision, manifest, gates) are consolidated there; type-specific checklist items live in `responsibilities-by-type/<type>.md` satellites; flow-specific checklist items live in [wwp-packaging.md](wwp-packaging.md) and [xsd-to-domain-sdt.md](xsd-to-domain-sdt.md).

---

## CONSTRAINTS

- NEVER list the workspace and infer the candidate batch before declaring the round spec (object names + types expected in this round); the round spec must come from user intent or front scope — not from what happens to be in the workspace folder
- NEVER invent a Part type GUID not present in the selected template
- NEVER affirm import or build success — state "requires external IDE validation"
- NEVER treat `runtime`, `Import File Load`, `Import`, and `Specification` as interchangeable evidence
- NEVER interpret `Import File Load` success as confirmation that an object was imported into the KB; it is a listing and preview step only — actual import requires explicit user confirmation in the subsequent `Import` step
- Treat `spc0024` as a non-blocking Specifier warning only when the completed-build log records it as a warning; the warning's presence or absence does not, by itself, prove the value used for an omitted argument — that value was measured separately (see the bullet in `02`). When phasing a new `in` parameter, place it last and confirm that its type default is safe for old callers before relying on unmodified call sites; omitting a trailing `in` was measured to be tolerated even with `out` present (only `spc0024`, default applied at runtime), so a `out` parameter is not a blocker; see `02-regras-operacionais-e-runtime.md`.
- NEVER use an integer value for `ObjectIdentity/@Type`; always derive it from `Object/@parentType` in the source XML of the object being packaged; an integer causes `Guid should contain 32 digits with 4 dashes` during Import File Load
- NEVER promote a Module/Folder (`parentType="00000000-0000-0000-0000-000000000008"`) container name into `fullyQualifiedName` by analogy or by string concatenation alone
- NEVER propose a business filter over status, authorization, cancellation, invoicing, balance, availability, or similar functional meaning if the chosen field is still semantically justified only by its name or UI label
- NEVER treat plausible GeneXus `Source` as ready when its new syntax is not anchored in the methodological base of this trail
- NEVER deliver XML or package with static, inherited, stale, or non-rechecked `lastUpdate`
- NEVER create, alter, move, rename, or overwrite files in `ObjetosDaKbEmXml`
- NEVER treat an intended edit in `ObjetosDaKbEmXml` for a delta not yet returned by official KB export as acceptable; it is an explicit process error
- NEVER treat locally generated XML as if it were the official KB snapshot
- NEVER reserialize, reconstruct, or normalize a whole GeneXus XML object when the task is a surgical change and the source XML can be edited locally; preserve text outside the approved delta
- NEVER use the harness Edit tool as the primary mechanism to change GeneXus object XML with long `Source`, `Rules`, or serialized `CDATA`; NEVER deliver an altered copy whose diff against the source shows material changes outside the declared primary edit block without explicit user approval
- NEVER remove existing comments, alter unrelated `CDATA`, or introduce whitespace-only changes outside the approved delta without explicit user approval
- NEVER omit deepening the recontextualized Procedure+Source body by one observed indent level on wrap / else / new block in order to “minimize indent churn”; that +1 is approved functional delta, and the process gate expects it
- NEVER treat a stale `-AcervoPath` (or any path that is not the immediately pre-wrap snapshot of the same object) as the wrap baseline for `indent-context-depth-drift`; use a distinct `-BaselinePath` that is that snapshot, or the gate lies
- NEVER deliver locally generated object XML with trailing spaces or tabs introduced on new or modified lines
- NEVER keep the active front batch directly in the root of `ObjetosGeradosParaImportacaoNaKbNoGenexus`; use the front folder `NomeCurto_GUID_YYYYMMDD`
- NEVER create automatic subfolders by type under the active front folder in `ObjetosGeradosParaImportacaoNaKbNoGenexus`
- NEVER create a new front subfolder or change the package base name for another attempt, visual adjustment, or reimport that is still part of the same active front
- NEVER treat a contaminated active front folder as acceptable for a new isolated single-object delta
- NEVER mix a pre-existing parallel change into the package of the current front only because both are present in the same workspace
- NEVER move files to `ArquivoMorto` without explicit user request
- NEVER place a top-level `Attribute` under `<Objects>`
- NEVER serialize a required `Transaction` attribute as `Domain` under `<Objects>` when the package is supposed to create or supply that attribute
- NEVER embed XML declaration text such as `<?xml version="1.0" ...?>` inside `<Objects>` payload of `import_file.xml`
- NEVER postpone generation of `import_file.xml` after the user has already signaled manual IDE import/testing and the delta is materially ready
- NEVER generate `.xpz` by default when manual IDE import is the target flow and `import_file.xml` is sufficient
- NEVER initiate MSBuild export from the KB solely to obtain an XPZ envelope for importing XML that already exists in the parallel folder, unless the user explicitly requests it or confirms that valid `KMW`/`Source`/envelope context cannot be assembled otherwise (see `xpz-msbuild-import-export` for inventory rules on any imported `.xpz`)
- NEVER declare packaging complete without reading `packageInventory` from `Build-GeneXusImportFileEnvelope.ps1` / `New-XpzImportPackage.ps1` when those motors were used, or without equivalent manual inventory on the final `import_file.xml` or `.xpz`
- NEVER report the count of `-ModifiedObjectNames`, front XML files, or conversation-listed objects as the package object count when `packageInventory.totalObjects` differs
- NEVER close a packaging round reporting only `extrasSample`, `totalAttributes`, or conversation memory as the nominal package content when `extrasCount > 0`, `attributesTopLevelUnreconciled=true`, or `systemObjectsPresent` is non-empty — open the sidecar only when this run reports `sidecarPublished=true` and returns its path; otherwise re-run `Get-GeneXusImportPackageObjectInventory.ps1` on the final artifact and reproduce the full nominal list to the user first
- NEVER answer later user questions about nominal package content (same round or new session) using only prior chat memory, `extrasSample`, or aggregate counts from the motor JSON — re-read the sidecar only when the current execution return is available, reports `sidecarPublished=true`, and supplies its path (path A); otherwise re-run `Get-GeneXusImportPackageObjectInventory.ps1` on the final `import_file.xml` or `.xpz` (path B) before answering
- NEVER assemble `import_file.xml` inline (string concatenation of object XMLs into the envelope, in PowerShell, Bash, or any other shell) when one of the shared engines is available. The shared engines are `scripts/Build-GeneXusImportFileEnvelope.ps1` (for direct object XML inputs with validated template) and the safe wrapper `scripts/New-XpzImportPackage.ps1` (for front-based assembly). Inline assembly diverges from envelope contracts the engines validate (KMW, Source, Dependencies, ObjectsIdentityMapping ordering) and skips embedded gates such as collision and front-vs-acervo coherence (`lastUpdate`/`Object/@type`); for the front-based wrapper, it also skips 9-FD textual fidelity against strong removal of inherited trailing whitespace by unique-GUID baseline. The textual fallback path described in WORKFLOW step 15 is allowed only when both engines are demonstrably unusable for the case AND the user has explicitly acknowledged the exception
- NEVER create subfolders by front under `PacotesGeradosParaImportacaoNaKbNoGenexus`; that package area must remain flat
- NEVER change `NomeCurto_GUID_YYYYMMDD` inside the same active front; keep that prefix stable and change only the final `nn` package counter
- NEVER ignore `Cannot convert Domain to Attribute`, `Attribute 'X' in 'Transaction Y' does not exist`, or `DescriptionAttribute ... could not be found in level attributes`; these are blocking package-construction errors for this trail
- NEVER treat `OBSOLETO_` as the default naming convention for normal package generation
- NEVER default to package names that are only subject, only date/time, excessively long conversation prose, or permanent overwrite of the same file name
- NEVER treat an IDE-side lateral error as proof that the XML/package structure failed
- NEVER treat a successful package load as proof that Source, Specification, or runtime are valid
- NEVER universalize a repository-specific functional review rule, contract, or operational convention as if it were a global rule of the shared XPZ methodology
- NEVER pick envelope format for an existing-object delta by generic preference when there is validated local precedent in the same KB trail
- NEVER justify envelope choice only by broad similarity of front, family, or object name
- NEVER treat `WorkWith`, `WorkWithWeb`, `procPlanilha`, wrappers, or action chains as universal architectural obligations of XPZ methodology
- NEVER apply function over a `DateTime` database column in a period filter without treating it as an explicit navigation/performance risk and justifying the exception
- NEVER generate from a text description or markdown summary alone — requires comparable raw XML template
- NEVER generate special KB block (`KnowledgeBase`, `Settings`) for normal single-object XPZ
- NEVER mix base structural changes and surgical corrections in the same large package when patterns are active — keep package phases separate
- NEVER write, package, or present a manual correction directly against a pattern-generated derivative (`*General`, `*Selection`, `*WW`, `*WWDS`, `*LoadDVCombo`, `*WWGetFilterData`, or equivalent — to confirm a derivative deterministically rather than by name, the KbIntelligence index materializes `is_generated_object`, see `wwp-packaging.md`) as the primary delta; identify the declarative source and work there instead, such as the pattern parent, PatternInstance, parent object, custom wrapper, or called object
- NEVER start routine analysis from a pattern-generated derivative when the declarative source is known or can be located; read the derivative only for concrete diagnostics such as confirming a build error, generated caller, or runtime artifact
- NEVER assume that a COM_WWP package includes the objects generated by the pattern — verify PatternInstance and derived objects explicitly
- NEVER import a custom instance (`wc*`, `wp*`) without transporting its corresponding `WorkWithPlus*` object
- NEVER re-apply a pattern over a Transaction without reviewing the diff of existing customizations
- NEVER rename an entity with WWP active without checking for attribute collisions that would break the PatternInstance XML
- NEVER silently accept a new `Sub` block in a `Procedure` that diverges strongly from the identified dominant local pattern without showing the 9-PSM architectural alert and recording user acknowledgment or justification in the closing declaration
- NEVER proceed with single-bundle packaging when 9-IDO identified 2 or more topological layers without obtaining explicit user confirmation or justification for the ordering risk
- NEVER treat absence of detected cross-references in 9-IDO as proof that no ordering risk exists when the `Source` scan for Procedure call chains was declared as not fully performed
- ABORT if 9-IDO detects a circular dependency in the batch dependency graph
- ABORT if risk is high/very high and no internal comparable template is available
- ABORT if type has fewer than 5 specimens in the corpus and no sanitized template exists
- ABORT if container identity is unresolved among Module/Folder (`00000000-0000-0000-0000-000000000008`), PackagedModule (`c88fffcd-b6f8-0000-8fec-00b5497e2117`), and Root Module (`afa47377-41d5-4ae8-9755-6f53150aa361`) for the target object
- ABORT if more than one plausible batch is active in the workspace
- ABORT if improper local changes are detected in `ObjetosDaKbEmXml` and the snapshot has not been sanitized yet
- ABORT if classification of an item as modified vs unchanged dependency does not match the materialized `lastUpdate`
- ABORT if an active XML has an unsupported top-level root type for the current package flow
- ABORT if a modified object was rewritten locally but the saved-file `lastUpdate` was not verified before packaging
- ABORT if applicable local repository documentation was not reread before packaging
- ABORT if a local functional review chain, contract, or operational rule required by the target KB is still pending or inconsistent in the saved XML
- ABORT if an essential `Source` construct depends only on intuition, generic GeneXus memory, or isolated local corpus evidence
- NEVER package a `Procedure` with a `bc:<X>` variable when Transaction `X` is confirmed as not having `idISBUSINESSCOMPONENT=True` in the batch or in `ObjetosDaKbEmXml`
- ABORT if a `bc:<X>` variable exists in a `Procedure` in the batch and Transaction `X` cannot be confirmed as `idISBUSINESSCOMPONENT=True` either in the batch or in `ObjetosDaKbEmXml`
- NEVER package a `WorkWithForWeb` (`WorkWithWeb*`) object when it is in Form A (packaging form) and the `Apply` property is absent from Part `babfa2b2-19a0-4ef1-b5f4-81b7c7be79dc`. For Form B (acervo form, Part `a51ced48-...` with `<Data Pattern="...">`), `Apply` is implicitly `True` by construction
- NEVER package a `WorkWithForWeb` (`WorkWithWeb*`) object whose XML matches neither Form A (Part `babfa2b2-...`) nor Form B (Part `a51ced48-...` with `<Data Pattern="...">`) — the structure is unrecognizable; **ABORT** with structural error
- ABORT if a `WorkWithForWeb` in the batch has its linked Transaction also in the batch and that Transaction lacks `Apply:78cecefe-be7d-4980-86ce-8d6e91fba04b = True` in its Properties
- NEVER package a `Transaction` when `Test-GeneXusTransactionCoherence.ps1` returned `fail` findings
- ABORT if `Test-GeneXusTransactionCoherence.ps1` returned `warn` findings that have not been reviewed and explicitly justified before packaging
- Absolute rules in [00-indice-da-base-genexus-xpz-xml.md](../00-indice-da-base-genexus-xpz-xml.md) and [08-guia-para-agente-gpt.md](../08-guia-para-agente-gpt.md) take precedence over all other heuristics

---

## PACKAGE EXAMPLES

- Sanitized single-object `Domain` import package:
  - active XML lives in `ObjetosGeradosParaImportacaoNaKbNoGenexus\NomeCurto_GUID_YYYYMMDD\ObjetoExemplo.xml`
  - package output lives flat in `PacotesGeradosParaImportacaoNaKbNoGenexus\NomeCurto_GUID_YYYYMMDD_01.import_file.xml`
  - the object payload is embedded under `<Objects>`, without an inner XML declaration
  - `<Dependencies />` may be empty, but remains present in the envelope
  - `<ObjectsIdentityMapping>` may contain only the root module identity when that is the only required context in the comparable package
  - the same XML must not be copied into `ObjetosDaKbEmXml`; promotion to that official snapshot only happens after IDE export and the official sync flow

---

## TRANSACTION ERROR EXAMPLES

- `Cannot convert Domain to Attribute`
  - Meaning in this trail: the package exposed a required `Transaction` attribute with the wrong top-level kind
  - Expected correction: keep the `Transaction` in `<Objects>` and place the required top-level `Attribute` nodes in `<Attributes>`
- `Attribute 'TesteId' in 'Teste' does not exist`
  - Meaning in this trail: the `Transaction` level references an attribute that is missing from the target and also missing from `<Attributes>` in the package
  - Expected correction: add the missing top-level `Attribute` to `<Attributes>` with consistent `guid` and `name`
- `DescriptionAttribute ... could not be found in level attributes`
  - Meaning in this trail: `DescriptionAttribute` points to an attribute that is not present in the same `Level` and/or is absent from `<Attributes>`
  - Expected correction: point `DescriptionAttribute` to a real attribute of the same `Level` and include that attribute in `<Attributes>` when the package must create or supply it
