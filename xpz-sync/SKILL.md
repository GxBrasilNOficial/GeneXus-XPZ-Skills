---
name: xpz-sync
description: Executa sincronização ou conferência de XPZ de uma KB GeneXus chamando os scripts locais do repositório ativo
---

# xpz-sync

Invoca os scripts locais do repositório GeneXus ativo para sincronizar XMLs individuais a partir de um XPZ exportado da KB pela IDE ou pelo MSBuild, ou para conferir um export completo da KB.

> **Aviso de leitura (arquivo > 46 KB):** este `SKILL.md` excede 46.080 bytes e pode truncar numa leitura única. Se truncar, leia as seções críticas abaixo antes de agir.
> - **Invariantes críticas:** nunca editar XMLs manualmente nem `ObjetosDaKbEmXml`; nunca rodar `sync` normal com pasta paralela não validada; nunca sincronizar sem as duas áreas de XPZ (`AUDIT_REQUIRED`); nunca mover à mão um `.xpz` entre `XpzExportadosParaSincronizacao` e `XpzJaSincronizados` (o wrapper arquiva); nunca decidir pelo usuário uma pendência de arquivamento; nunca tratar XML local de trabalho como snapshot oficial; depois de um sync que alterou arquivo versionado, terminar pedindo autorização para o commit (passo 21 do WORKFLOW).
> - **Mapa de seções críticas (após 46 KB):** `## EXPORTS LEGADOS (GeneXus 9)`, `## CONSTRAINTS`.
> - **Sincronização incremental automática (KB viva → pasta paralela):** usar `scripts/Invoke-GeneXusIncrementalSync.ps1` (`sync-state.json` versionado na raiz da pasta paralela, corte por `Timestamp` UTC, pacote `<KbName>_IncSync_<YYYYMMDDTHHmmss±HHmm>_a_<YYYYMMDDTHHmmss±HHmm>.xpz`, trava persistente `pendingRenames[]` `exit 47` para `N` objetos renomeados — pois `Build All`, `Rebuild All` e rename na IDE não avançam consumidores). Em `Sync-GeneXusXpzToXml.ps1`, o caminho incremental usa `-CaseSensitiveContentCompare` (`-ceq`) e `-ApprovedOlderOverwritePath` quando houver aprovação exata `(guid, lastUpdate)`. Sync manual (XPZ da IDE) continua por `Update-*KbFromXpz.ps1` e não avança o corte automático.
> - **XPZ manual na fila de um sync da KB viva:** informe que o pacote bloqueia uma nova rodada incremental e combine com o usuário o tratamento do arquivo antes de trocar de rota. O caminho usual é processar primeiro o XPZ pelo wrapper manual, tratar eventual `awaiting-decision` com o usuário e iniciar o incremental após confirmar a entrada vazia. Se houver `pendingAttempt`, siga a recuperação do incremental descrita no fim desta skill.
> - **`-VerifyOnly` é conferência.** Zero ausências e divergências de identificação verifica a presença no caminho esperado, a tag raiz e o nome lógico. A comparação de conteúdo e `lastUpdate` para decidir a escrita pertence à materialização. A conferência deixa o XPZ na fila e o cursor no corte anterior.

---

## GUIDELINE

Identificar a raiz do repositório pelo contexto, localizar os scripts de sincronização na pasta `scripts\`, montar o comando correto e executá-lo via Bash. Reportar o resultado de forma clara. Não alterar arquivos manualmente — delegar tudo ao script. Tratar `ObjetosDaKbEmXml` como snapshot oficial somente leitura para agentes e não antecipar manualmente nenhuma promoção para esse acervo. Distinguir sempre a pasta nativa da KB da pasta paralela da KB. Se houver edição detectada ou pretendida em `ObjetosDaKbEmXml` para delta ainda não reexportado oficialmente pela KB, tratar isso como erro explícito de processo.

- `ObjetosDaKbEmXml` é o snapshot oficial da KB e nunca deve ser alterado manualmente pelo agente.
- `ObjetosDaKbEmXml` só pode ser atualizado pelo fluxo oficial de `sync`, a partir de `XPZ` oficial exportado da KB pela IDE ou pelo MSBuild.
- XML gerado localmente para importação, mesmo após preview ou importação bem-sucedida, nunca deve ser promovido manualmente para `ObjetosDaKbEmXml`.
- Enquanto o delta ainda não tiver retornado em `XPZ` oficial da KB, o trabalho deve permanecer em `ObjetosGeradosParaImportacaoNaKbNoGenexus`.

Quando o mesmo `XPZ` for reprocessado após atualização do arquivo exportado, tratar o novo resultado como um novo snapshot daquele insumo, não como repetição irrelevante do processamento anterior. A classificação `updated` versus `unchanged` pertence ao resultado daquele processamento específico.

Os nomes das pastas são apenas padrões sugeridos quando o usuário não informar outros. O que manda é a função da pasta no fluxo.

Quando a base compartilhada ganhar um parâmetro operacional relevante, isso
significa apenas que a capacidade existe no motor compartilhado. A exposição em
wrappers locais continua sendo decisão local e pode estar defasada. Nesses
casos, o agente deve reconhecer a defasagem como oportunidade de adaptação
local, propor a mudança ao usuário e aguardar aprovação explícita; não deve
alterar wrappers locais por conta própria.

A superfície do wrapper local também pode ficar temporariamente à frente, atrás
ou levemente desalinhada em relação ao motor compartilhado efetivo daquela pasta
paralela da KB. Quando a falha atingir apenas um parâmetro opcional de
conferência/comparação e o sync principal continuar viável, tratar o caso como
divergência wrapper/engine: rerodar sem o opcional, registrar o incidente no
relato e não classificar isso automaticamente como bloqueio da operação
principal.

Os `.example.ps1` da base metodológica podem servir como referência para
consertar ou reconstruir wrappers locais finais, mas não substituem o wrapper
local real e não devem ser usados como fallback automático de execução no fluxo
normal da pasta paralela da KB.

Se a pasta paralela da KB ainda não estiver montada, validada ou mapeada, parar e usar `xpz-kb-parallel-setup` antes do `sync`.

## PATH RESOLUTION

- Este `SKILL.md` fica dentro de uma subpasta de skill sob a raiz do repositório.
- Toda referência `../arquivo.md` deve ser resolvida a partir da pasta deste `SKILL.md`, e não do diretório de trabalho corrente.
- Na prática, `../` aponta para a base metodológica compartilhada na pasta-pai desta skill.

---

## TRIGGERS

Use esta skill para:
- Usuário quer processar um `.xpz` exportado da IDE
- Usuário quer atualizar o acervo de XMLs a partir de um XPZ
- Usuário quer conferir se um export full da KB está completo
- Usuário quer rodar o script de sincronização ou de snapshot

Do NOT use this skill para:
- Gerar ou construir pacotes XPZ para importação manual na IDE (use `xpz-builder`)
- Analisar estrutura interna de um XML isolado (use `xpz-reader`)
- Instalar ou gerenciar monitoramento automático de pastas XPZ (use `xpz-daemon`)
- Localizar objetos no acervo da KB por nome ou tipo (usar `xpz-index-triage` quando houver índice KbIntelligence disponível)
- Preparar, explicar ou validar a estrutura inicial da pasta paralela da KB (use `xpz-kb-parallel-setup`)

---

## SCRIPTS ESPERADOS

O repositório deve conter em `<repo_root>\scripts\` dois wrappers:

| Propósito | Quando usar |
|---|---|
| **Atualização diária** — extrai e materializa XMLs no acervo a partir de um XPZ parcial | XPZ do dia a dia exportado da KB pela IDE ou pelo MSBuild |
| **Conferência full** — verifica completude do acervo contra um export completo da KB, sem regravar o acervo nem `kb-source-metadata.md`; relatórios solicitados podem ser gravados | Novo export full da KB |

Os nomes exatos dos wrappers são definidos por cada repositório. Consulte o `README.md` local para identificá-los.

## PASTAS PADRÃO PARA CARGA INICIAL

Quando o usuário não informar nomes alternativos, adotar estas subpastas na raiz da KB:

- `ObjetosDaKbEmXml`: acervo oficial somente leitura para agentes (editar o acervo esperando que o pacote use essa versão é anti-padrão; ver `02-regras-operacionais-e-runtime.md`, anti-padrão "editar acervo esperando que o pacote pegue")
- `XpzExportadosParaSincronizacao`: entrada dos `.xpz` novos, da IDE ou do MSBuild
- `XpzJaSincronizados`: arquivo dos `.xpz` já consumidos, com o registro local do sync em `.registro`
- `scripts`: wrappers `.ps1` que tratam `XPZ`
- `Temp`: destino de artefatos efêmeros de execução, como diretórios temporários de wrappers, logs auxiliares e saídas intermediárias
- `KbIntelligence`: pasta do índice SQLite derivado e regenerável, quando esse fluxo estiver adotado na KB
- `ObjetosGeradosParaImportacaoNaKbNoGenexus`: saída de XMLs temporários para importação manual, organizada por frente em subpastas `NomeCurto_GUID_YYYYMMDD`; essa subpasta é a unidade ativa da frente
- `PacotesGeradosParaImportacaoNaKbNoGenexus`: saída de pacotes `.xml` e, quando necessário, `.xpz`
- esta skill não cria pasta estrutural: se faltar alguma, o caminho é a auditoria de `xpz-kb-parallel-setup`
- se `ObjetosDaKbEmXml` ainda não existir, parar e tratar a KB como ainda não materializada

### Ciclo do XPZ

As funções ficam em `scripts/XpzProtectedAreaSupport.ps1`; o molde `Update-KbFromXpz.example.ps1` as aplica.

**Precondição.** Sem as duas áreas de XPZ, sync, export, preview e import em pasta paralela param com `AUDIT_REQUIRED`, mesmo que o frescor do setup liberasse a verificação curta. Consumidor não cria as pastas. Os dois nomes são fixos no motor.

**Entrada.** Só entra em `XpzExportadosParaSincronizacao` um XPZ pronto. Da IDE, o usuário exporta direto para lá e confirma o término. Do MSBuild, o pacote nasce em `Temp` e é publicado depois de conferido (`-PublishForSync`; ver `xpz-msbuild-import-export`).

**Sync de um `.xpz` da entrada.** O wrapper:

1. aceita um sync por vez por pasta paralela;
2. abre o arquivo de modo que ninguém consiga gravar, trocar ou renomear até o fim, e calcula o SHA-256 do conteúdo; se a escrita ainda não terminou, para com exit 14;
3. registra a tentativa antes de chamar o motor;
4. materializa e atualiza o índice;
5. arquiva em `XpzJaSincronizados`, com o mesmo nome ou, se ocupado, com sufixo `_2`, `_3`. O SHA-256 é reconferido, e o arquivo segue preso da conferência ao movimento.

Pacote em que tudo veio igual também é arquivado. XML, pasta e `.xpz` fora da entrada seguem como antes: o wrapper sincroniza e não move. `-VerifyOnly` nunca move nem registra.

**O que fica na entrada.** O sync conclui com o exit de sempre, e o resultado do arquivamento sai no stderr, em `ARCHIVE_STATUS: <estado>; <motivo>`:

| Estado | Quando | O que fazer |
|---|---|---|
| `archived` | arquivado e conferido | nada |
| `awaiting-decision` | item preservado por `lastUpdate` mais antigo, pacote sem objetos exportáveis, item de `-ExpectedItems` ausente, máscara de `Source` degradada ou mesmo conteúdo já arquivado | mostrar o motivo e os itens ao usuário; depois da decisão, `-PendingDecision archive` (só arquiva) ou `resync` (repete o sync) |
| `archive-pending` | sync concluído, movimento falhou | repetir o wrapper com o mesmo `-InputPath`; só o movimento é refeito |
| `content-changed` | o conteúdo da entrada não é mais o sincronizado | tratar como XPZ novo |
| `failed` | materialização ou índice falhou | corrigir a causa e repetir; o sync é refeito por inteiro |
| `unrecorded` | sync concluído, registro local falhou | conferir a causa antes de repetir |
| `refused` | `-PendingDecision archive` sem sync concluído para aquele conteúdo | sincronizar primeiro |

Gravabilidade parcial é outro sinal e não segura o arquivamento.

**Quando o motor não é chamado,** o stdout fica vazio: exit `10` `AUDIT_REQUIRED`, `12` `SYNC_BUSY`, `13` aguardando decisão, `14` `INPUT_IN_USE`, `1` `INPUT_NOT_FOUND` e `0` quando a chamada só concluiu um arquivamento pendente.

**Interrupção.** Tentativa registrada sem resultado é inconclusiva: a chamada explícita refaz sync e índice. Na primeira carga sem Python (exit `8` do rebuild), o XML já foi gravado e o índice não; instalar o Python e repetir o wrapper com o mesmo XPZ. Com `-Automatic`, usado pelo monitor, conteúdo que falhou ou foi interrompido não é repetido, nem depois de reiniciar o Windows.

**Origem gravada.** `source_xpz` continua com o caminho lido pelo motor, na entrada. O caminho final está no registro e no `ARCHIVE_STATUS`.

**Pasta antiga.** `XpzExportadosPelaIDE` é migrada pelo setup. Pedido em andamento que ainda cite um arquivo dela é atendido pelo caminho renomeado, só para esse arquivo. Se a pasta reaparecer com arquivos e `XpzJaSincronizados` já estiver em uso, o wrapper avisa e não seleciona nada dela; se `XpzJaSincronizados` estiver vazia, para com `AUDIT_REQUIRED`.

---

## MAPEAMENTO INTENÇÃO -> FUNÇÃO DA PASTA

- Se a intenção for materializar `XPZ` exportado da KB pela IDE ou pelo MSBuild para consulta futura do agente:
  - usar a pasta com função de acervo materializado da KB
  - essa pasta recebe XMLs individuais por objeto após a quebra do `full.xml`
- Se a intenção for atualizar acervo materializado com `XPZ` parcial:
  - usar a mesma pasta com função de acervo materializado da KB
  - nunca usar a pasta de geração para importação como destino dessa materialização
- Se a intenção for gerar XML novo ou cópia alterada para importar na IDE:
  - usar a pasta com função de geração para importação
  - essa pasta recebe apenas XMLs novos ou cópias alteradas geradas pelo agente
  - cada frente deve usar sua própria subpasta `NomeCurto_GUID_YYYYMMDD`
- Se a intenção for guardar `XPZ` exportado da KB pela IDE ou pelo MSBuild:
  - usar a pasta com função de entrada de `XPZ`
  - essa pasta não é acervo materializado nem área de geração de XML

---

## REGRAS DE NAMING

- Ao materializar acervo vindo de `XPZ`, organizar os arquivos em subpastas por tipo amigável de objeto GeneXus
- Ao materializar acervo vindo de `XPZ`, usar nomes amigáveis dos objetos como nome principal dos XMLs
- Não usar GUID como nome principal de pasta ou arquivo da materialização
- GUID, `parentGuid`, `parentType` e `moduleGuid` servem como metadados de apoio, não como eixo principal de organização

---

## LOCALIZAÇÃO DO REPOSITÓRIO

1. Usar o diretório de trabalho atual como ponto de partida
2. Se necessário, subir até encontrar a raiz Git (`git rev-parse --show-toplevel`)
3. Listar `scripts\` e identificar os dois wrappers pelo `README.md` local
4. Se não encontrados, perguntar ao usuário onde fica a raiz do repositório antes de prosseguir

---

## PARÂMETROS COMUNS

Os wrappers seguem esta convenção de parâmetros:

### Wrapper de atualização diária
- `-InputPath` *(obrigatório)* — caminho para `.xpz`, XML ou pasta contendo o XML
- `-VerifyOnly` *(switch)* — só confere, não regrava XMLs no destino nem `kb-source-metadata.md`; relatórios solicitados podem ser gravados
- `-FullSnapshot` *(switch)* — compara snapshot completo do acervo
- sob `-FullSnapshot`, o motor reconcilia o acervo pela identidade estável do nó raiz (`guid`), não só pelo nome lógico: quando o mesmo `guid` aparece no acervo sob nome de arquivo diferente, trata como **rename** e renomeia o arquivo existente (`Move-Item` antigo → novo) em vez de criar-novo + abandonar-antigo; o resultado é um arquivo só (nome novo) e o git detecta rename por similaridade. Cobre `Attribute` e `Object`. Em `-VerifyOnly`, o motor apenas **classifica** o resíduo de rename no relatório (`RenameResidualsDetected`), sem tocar o disco
- `XPZ` full define apenas o insumo; não define, por si só, o modo de verificação
- para materialização normal, inclusive carga inicial por `XPZ` full vindo da IDE ou por export headless via `MSBuild`, não presumir `-FullSnapshot` como padrão implícito nem como atalho ergonômico
- usar `-FullSnapshot` somente em um destes casos: pedido explícito do usuário por conferência full, uso do wrapper específico de conferência full, ou exigência nominal da documentação local do repositório
- `-ReportPath` *(opcional)* — salva relatório JSON
- `-KeepReport` *(switch)* — mantém relatório mesmo sem erro
- quando houver primeira materialização seguida de reprocessamento confirmatório ou conferência full, não sobrescrever silenciosamente o relatório principal da primeira materialização com o relatório da segunda passagem
- nesses casos, usar caminhos separados para cada relatório ou deixar explícito no handoff qual arquivo corresponde a `materializacao` e qual corresponde a `confirmacao`/`conferencia`
- `-ExpectedItems` *(opcional)* — lista de itens esperados no formato `Tipo:Nome`. Pode representar o foco da frente ou a seleção do pacote ou da janela incremental. A ausência de item esperado em pacote da entrada pode deixar o arquivamento manual em `awaiting-decision` ou bloquear o avanço do cursor incremental.
- o motor compartilhado aceita `-ExpectedItems` como lista normal de PowerShell
  ou como string única separada por vírgula, ponto e vírgula ou quebra de linha;
  ao invocar via `pwsh -File` a partir de Bash/CMD, preferir a string única
  separada por vírgula para evitar ambiguidade de parser entre shells
- a disponibilidade desse parâmetro no motor compartilhado não autoriza presumir
  que wrappers locais da pasta paralela da KB já o exponham; se o wrapper local
  ainda não o aceitar, tratar isso como oportunidade de atualização local,
  mencionar ao usuário e aguardar aprovação explícita antes de qualquer ajuste
- se o wrapper local aceitar `-ExpectedItems`, mas a execução falhar no motor
  compartilhado efetivo por incompatibilidade restrita a esse opcional
  comparativo, tratar como divergência wrapper/engine e não como bloqueio
  automático do sync principal
- quando a falha ficar restrita a esse opcional, rerodar sem `-ExpectedItems`,
  concluir a materialização se o restante do fluxo estiver são e registrar no
  handoff que a comparação esperada x retorno oficial ficou indisponível naquela
  rodada por incompatibilidade do engine
- se a falha atribuída a `-ExpectedItems` revelar quebra da materialização,
  contrato principal do wrapper, refresh obrigatório do índice ou outro impacto
  central no fluxo oficial, continuar tratando o caso como bloqueio real
- `-KbMetadataPath` *(opcional)* — salva metadados da KB em formato Markdown
- `-ParallelKbRoot` *(opcional)* — raiz da pasta paralela; resolve `scripts/gx-object-type-catalog.override.json`
- `-CatalogOverridePath` / `-DiscoveryReportPath` *(opcionais)* — override local e relatório JSON quando o pacote tiver GUID não mapeado. Caminho explícito de override que não aponta para arquivo bloqueia a resolução antes da gravação de XML ou metadados; ver a regra de catálogo efetivo em `02-regras-operacionais-e-runtime.md`, seção «Tipo desconhecido no catálogo XPZ».
- se `-KbMetadataPath` estiver ativo no wrapper local, a gravação de `kb-source-metadata.md` é tentada fora de `-VerifyOnly`, sem exigir item criado ou atualizado, depois das validações e bloqueios que a precedem e antes do rename por GUID (com `-FullSnapshot`) e das escritas de itens; uma falha posterior não desfaz a gravação. Quando o arquivo já existe, o motor `scripts/Sync-GeneXusXpzToXml.ps1` (via `scripts/XpzKbSourceMetadataEditSupport.ps1`) atualiza **cirurgicamente** somente campos de materialização (`updated`, `last_xpz_materialization_run_at`, `source_xpz`, `source_refresh_status` e tabelas `KMW`/`Source`/`Source/Version`), preservando `last_setup_audit_run_at`, `setup_contract_signature_*`, demais frontmatter e seções fora do escopo, com EOL dominante via `scripts/XpzTextFileEolSupport.ps1`; quando não existe, o arquivo é criado a partir do template. Em `-VerifyOnly` o arquivo não é tocado.
- quando `kb-source-metadata.md` for atualizado por uma materialização, ele deve registrar `last_xpz_materialization_run_at` como horário do processamento que chegou à gravação da metadata, mesmo quando nenhum XML tiver mudança material. A conferência `-VerifyOnly` não atualiza esse campo nem o arquivo
- se o `XPZ` vier com `Source` vazio, incompleto ou ausente, o wrapper deve preservar valores estáveis conhecidos e emitir warning de refresh parcial; isso não invalida o sync de objetos. Estados de `KbMetadataStatus` e avisos de refresh parcial: ver o parágrafo de estados, logo após a descrição de `-VerifyOnly` na seção de `kb-source-metadata.md`
- depois de materialização XPZ/XML bem-sucedida em `ObjetosDaKbEmXml`, o wrapper local deve acionar compulsoriamente a regeneração/validação do índice derivado por wrapper local de `KbIntelligence`
- rebuild do índice via `scripts/Build-KbIntelligenceIndex.ps1` exige **Python 3.x utilizável** no `PATH` (`scripts/GeneXusPythonPrerequisite.ps1`; stub da Microsoft Store em `WindowsApps` não conta). Ausência bloqueia o refresh com exit `8` e mensagem `PREREQUISITO AUSENTE` — **rigor**: sync normal **não** terminou; a materialização XPZ/XML pode já ter concluído, mas isso **não** equivale a sucesso do fluxo oficial nem autoriza triagem ampla sem índice. Não tratar como falha do pacote exportado; instalar Python 3.x e rerodar o rebuild (`Rebuild-*KbIntelligenceIndex.ps1`). Ver `README.md`, `02-regras-operacionais-e-runtime.md` e molde `Update-KbFromXpz.example.ps1`
- falha de máscara de `Source` no rebuild (bloco não nativo ou expressão isolada de `Formula`/condição) retorna exit `9` com `SOURCE_MASK_BLOCKED: <arquivo>:<linha>:<motivo>` **antes** de gravar o SQLite; `-AllowMaskDegraded` gera índice degradado com `source_mask_degraded=true` e `source_mask_degraded_blocks` na metadata, e a triagem deve tratar isso como cobertura parcial
- evidência clara desse encadeamento significa declaração local explícita no `README.md`/`AGENTS.md` ou chamada observável no próprio wrapper local; não presumir essa capacidade apenas porque a base compartilhada a exige
- se o wrapper local de regeneração do índice estiver ausente ou defasado, ou se o wrapper de materialização não encadear esse refresh, tratar como bloqueio operacional do sync normal e oferecer ao usuário atualização via `xpz-kb-parallel-setup` antes de seguir
- não apresentar `sync` seguido de regeneração manual separada do índice como fluxo normal em pasta que adota `KbIntelligence`
- `-BlockCrossFlowDataSource` *(switch, opt-in)* — aborta o sync (`ErrorId=CrossFlowDataSourceCollisionBlocked`, precedido de `CROSSFLOW_BLOCKED_ERRORID:` no stderr) **antes** de gravar metadata ou XML quando há colisão cross-fluxo de origem (`dataSource`): moderno (sem `dataSource`) ↔ legado (`gx-legacy-export`)
- sem o switch, o **fail-soft não introduz gate adicional na materialização**: a detecção roda antes da gravação e apenas **registra** a colisão (campo `CrossFlowCollisions`; stderr/relatório), e o fluxo segue normalmente pela regra de `lastUpdate` (sobrescreve se o entrante não for mais antigo), podendo materializar moderno↔legado sem bloquear; ver detalhe na seção de interpretação de resultado
- como todo parâmetro do motor compartilhado, o wrapper local da pasta paralela pode ainda não repassá-lo; tratar a ausência como oportunidade de atualização local (mesma postura de `-ExpectedItems`), não como bloqueio
- `-ApprovedSdtItemGuidChurnPath` *(opcional)* — JSON com a autorização exata de cada troca de GUID de item de SDT; usar só depois de decisão explícita do usuário sobre cada troca. Ver «Troca de GUID de item de SDT» na seção de interpretação de resultado. Se o wrapper local não aceitar o parâmetro, realinhá-lo ao molde `Update-KbFromXpz.example.ps1` via `xpz-kb-parallel-setup`; sem isso, a troca bloqueada não pode ser autorizada pelo fluxo oficial
- `-ApprovedOlderOverwritePath` *(opcional)* — JSON (`{ "entries": [{ "guid": "...", "lastUpdate": "..." }] }` ou array equivalente) autorizando a sobrescrita de XML local por entrante com `lastUpdate` mais antigo, restrita ao par exato `(guid, lastUpdate)`; usar só após decisão explícita do usuário. No fluxo incremental automático é repassado por `scripts/Invoke-GeneXusIncrementalSync.ps1` (ver seção de recuperação de bloqueios abaixo). Se o wrapper local não aceitar o parâmetro, tratar como oportunidade de alinhamento local via `xpz-kb-parallel-setup`
- `-NoGitSummary` *(switch)* — suprime resumo Git no final

### Wrapper de conferência full
- `-InputPath` *(obrigatório)* — caminho para `.xpz`, XML ou pasta
- `-ReportPath` *(opcional)* — salva relatório JSON
- `-KeepReport` *(switch)* — mantém relatório mesmo sem erro
- `-ApprovedSdtItemGuidChurnPath` *(opcional)* — mesma autorização exata por troca descrita no wrapper diário, repassada ao wrapper diário. Sem o parâmetro, uma troca detectada bloqueia também em `-VerifyOnly`
- `-ApprovedOlderOverwritePath` *(opcional)* — mesma autorização exata `(guid, lastUpdate)` descrita no wrapper diário; o motor `Sync-GeneXusXpzToXml.ps1` a aplica também sob `-FullSnapshot` (wrappers locais gerados de moldes anteriores podem ainda não repassar o parâmetro — tratar como oportunidade de alinhamento local via `xpz-kb-parallel-setup`)

---

## WORKFLOW

1. Identificar a intenção: sincronizar a KB viva, materializar um XPZ já exportado ou conferir um XPZ
2. Se a pasta paralela da KB ainda não estiver montada, validada ou mapeada para este repositório → **ABORT** e usar `xpz-kb-parallel-setup`
3. Resolver a raiz do repositório pelo contexto
4. Ler o `README.md` local para identificar os nomes dos wrappers
   - Para sincronizar a KB viva, antes de escolher o comando, confira a fila `XpzExportadosParaSincronizacao` e o campo `pendingAttempt` de `sync-state.json` caso o estado de algum deles ainda seja desconhecido. Se houver tentativa pendente, siga a recuperação do incremental descrita no fim desta skill. Se o estado estiver ilegível, esclareça-o antes de tratar qualquer XPZ da fila como manual. Sem tentativa pendente, se houver XPZ manual na fila, informe o bloqueio e combine com o usuário o tratamento do pacote antes de iniciar uma nova rodada incremental.
5. Distinguir explicitamente as áreas operacionais locais:
   - `ObjetosDaKbEmXml` = snapshot oficial da KB, materializado em XMLs individuais por objeto e atualizado apenas pelo fluxo oficial do script
   - `XpzExportadosParaSincronizacao` = entrada dos `.xpz` novos; `XpzJaSincronizados` = arquivo dos já consumidos
   - `ObjetosGeradosParaImportacaoNaKbNoGenexus` = área de trabalho para XML local de importação manual, organizada por frente em subpastas `NomeCurto_GUID_YYYYMMDD`
   - `PacotesGeradosParaImportacaoNaKbNoGenexus` = área de pacotes gerados localmente, mantida plana sem subpastas por frente
   - `scripts` = wrappers `.ps1` que tratam os `XPZ`
   - se o objeto ainda não voltou da KB por export oficial, o trabalho deve permanecer em `ObjetosGeradosParaImportacaoNaKbNoGenexus`
6. Se o usuário informou nomes alternativos para as pastas, reportar na conversa o mapeamento entre nome real e função
   - documentar isso em arquivo somente quando a documentação local exigir ou quando o usuário pedir
7. Se detectar alterações locais indevidas em `ObjetosDaKbEmXml`, reportar isso como incidente de processo:
   - Preservar o material de trabalho em `ObjetosGeradosParaImportacaoNaKbNoGenexus`
   - Restaurar `ObjetosDaKbEmXml` para a versão oficial do Git
   - Apresentar na conversa um manifesto estruturado dos itens preservados antes de retomar o fluxo normal
   - Salvar esse manifesto em arquivo apenas quando a rastreabilidade local do incidente exigir isso
   - Abortar imediatamente o fluxo normal até a restauração do snapshot oficial e a abertura do incidente de processo
   - Não tratar esse caso como detalhe operacional; ele bloqueia o fluxo até saneamento explícito do snapshot oficial
   - Se o usuário estiver em frente de delta ainda não reexportado pela KB, orientar explicitamente que o trabalho continue em `ObjetosGeradosParaImportacaoNaKbNoGenexus`, não no acervo oficial
7b. **Lembrete/auditoria de override de catálogo (cada sessão):** se a pasta paralela tiver `scripts/gx-object-type-catalog.override.json`, executar `Test-XpzCatalogOverrideSessionReminder.ps1 -ParallelKbRoot <raiz> -AsJson` e ler `status`, `noticeRequired`, `reminderRequired`, `cleanupRecommended`, `declaredUpstreamPending`, `effectiveUpstreamPending` e listas `pendingTypeNames`/`redundantTypeNames`/`divergentTypeNames`. Repetir ao usuário a mensagem quando `reminderRequired=true`; quando `cleanupRecommended=true`, oferecer limpeza local aprovada das entradas redundantes no plano da rodada, sem remover automaticamente.
7c. **Pré-varredura antes de materialização longa:** para `XPZ` full ou primeira carga, rodar `Get-GeneXusImportPackageObjectInventory.ps1` com `-FailOnUnknownTypes` e `-ParallelKbRoot` (a saída de máquina é JSON por padrão no stdout, sem `-AsJson`). Se bloquear (`exit 3` / `UNKNOWN_TYPES_BLOCKED`), não chamar sync até resolver o tipo.
7d. **Tipo desconhecido detectado:** seguir `02` / `08` (seção tipo desconhecido): parar; perguntar se o usuário autoriza consulta **recomendável** a `nexa` + wiki oficial; oferecer registro local com `-UserApproved` (`Register-GeneXusObjectTypeCatalogOverride.ps1`) e prompt ao mantenedor (`New-GeneXusUnknownTypeMaintainerPrompt.ps1`). Usar `-DiscoveryReportPath` no sync para JSON de triagem em `Temp`.
8. Para sincronizar a KB viva, usar o wrapper incremental identificado no README local, conforme a decisão de rota do passo 4. Para materializar ou conferir um XPZ já exportado, confirmar o `InputPath` com o usuário se não foi fornecido.
9. Quando o fluxo envolver materialização de `XPZ` completo:
   - quebrar o `full.xml` em XMLs individuais por objeto
   - gravar a saída na pasta com função de acervo materializado
   - organizar por tipo amigável de objeto GeneXus
   - usar nomes amigáveis de objeto como nome principal dos XMLs
10. Quando o fluxo envolver `XPZ` parcial:
    - atualizar a mesma pasta com função de acervo materializado
    - não desviar a materialização para a pasta de geração para importação
    - se o mesmo arquivo `XPZ` for reexportado/atualizado e reprocessado, tratar o novo processamento pelo conteúdo e pelo `lastUpdate` resultante, não pela memória do processamento anterior
    - se houver `-ExpectedItems`, comparar o retorno oficial com a lista fornecida conforme a finalidade declarada, seguindo o passo 16 para relatar o foco da frente. A lista não filtra os itens a materializar.
11. Se a pasta adota `KbIntelligence`, validar que o wrapper local de materialização encadeia refresh compulsório do índice após sync bem-sucedido que não seja `VerifyOnly`
    - considerar evidência clara apenas quando isso estiver documentado explicitamente no repositório local ou observável no código do próprio wrapper local
    - se o wrapper não tiver essa capacidade, bloquear o sync normal antes de executar e oferecer atualização via `xpz-kb-parallel-setup`
    - não executar sync normal esperando corrigir o índice manualmente depois
    - não usar o wrapper antigo para atualizar `kb-source-metadata.md` e depois regenerar o índice manualmente como substituto da correção de compatibilidade
    - não usar `.example.ps1` da base compartilhada como substituto temporário do wrapper local real ausente
12. Montar o comando com os parâmetros corretos
    - para materialização normal do `XPZ` em `ObjetosDaKbEmXml`, não acrescentar `-FullSnapshot` por conta própria
    - não reinterpretar `XPZ` full como autorização implícita para `-FullSnapshot`; export full e conferência full são coisas diferentes
    - usar `-FullSnapshot` apenas quando o usuário pedir conferência full, quando o wrapper específico de conferência for o escolhido ou quando a documentação local tornar isso requisito explícito
    - ao escolher um pacote para materialização ou conferência, selecionar automaticamente só `.xpz` de `XpzExportadosParaSincronizacao`; havendo mais de um, confirmar com o usuário qual é o da rodada
    - se já houver notícia de `pendingAttempt` aberto, seguir a recuperação do incremental antes de materializar qualquer XPZ da entrada pelo wrapper manual. A conferência com `-VerifyOnly` pode seguir.
    - na materialização ou conferência, `InputPath` explícito em `XpzJaSincronizados` é histórico: avisar que já foi consumido e prosseguir se o usuário confirmar; o arquivo não é movido
    - se houver opcional comparativo como `-ExpectedItems`, lembrar que a
      exposição no wrapper local não prova compatibilidade integral do motor
      compartilhado efetivo; se a primeira execução falhar apenas nesse ponto,
      preparar rerun sem o opcional antes de concluir bloqueio do sync
13. Executar via Bash com `pwsh -File ...`
    - se a execução falhar com indício claro de divergência wrapper/engine
      restrita a opcional de comparação, rerodar uma vez sem o parâmetro
      opcional antes de classificar o caso como bloqueio
    - se o rerun sem opcional concluir a materialização e os gates obrigatórios,
      registrar sucesso do sync principal com incidente em capability opcional
    - se o rerun sem opcional repetir falha central ou expuser problema fora do
      escopo comparativo, tratar como bloqueio real do sync
14. Se a materialização XPZ/XML em `ObjetosDaKbEmXml` foi concluída com sucesso e não era `VerifyOnly`, confirmar na saída do wrapper ou em evidência local clara que o refresh compulsório do índice derivado também foi executado
    - se o rebuild falhar com `PREREQUISITO AUSENTE` / exit `8` do motor Python, declarar **fluxo incompleto** (XMLs possivelmente atualizados, índice pendente); não fechar como sync OK nem como defeito do XPZ
    - se o rebuild falhar com `SOURCE_MASK_BLOCKED` / exit `9` (máscara de `Source`), declarar **fluxo incompleto** (XMLs possivelmente atualizados, índice pendente); corrigir o bloco `<arquivo>:<linha>:<motivo>` indicado ou usar `-AllowMaskDegraded` conscientemente; índice degradado (`source_mask_degraded=true`, blocos em `source_mask_degraded_blocks` no `index-metadata`) vale como cobertura parcial, não como índice completo
    - em pasta que adota `KbIntelligence`, ausência de evidência do refresh deve ser tratada como falha ou defasagem operacional do wrapper local
    - não compensar essa ausência com rebuild manual separado do índice como se fosse fluxo normal
    - se o wrapper não produzir evidência suficiente do refresh, encerrar com bloqueio de compatibilidade e oferecer atualização via `xpz-kb-parallel-setup`
15. Ler `ARCHIVE_STATUS` no stderr e relatá-lo separado do resultado do sync; em `awaiting-decision`, listar os itens e aguardar o usuário (ver **Ciclo do XPZ**)
    - com exit `13`, ler o motivo antes de propor uma decisão de arquivamento. Se o wrapper indicar `pendingAttempt` aberto, seguir a recuperação incremental. Se indicar `sync-state.json` ilegível, esclarecer o estado antes de consumir o XPZ.
16. Reportar: objetos criados, atualizados, ignorados, resíduos removidos, refresh do índice e resumo Git
    - se o resumo do wrapper expuser `MaterializationInterpretation`, usar esse campo como leitura principal do resultado em vez de inferir pela combinação solta de `Created`, `Updated` e `Unchanged`
    - quando o sync em `-FullSnapshot` reconciliar rename por `guid`, reportar `RenamedByGuid` (arquivos renomeados no acervo ou órfãos de mesmo `guid` removidos); em `-VerifyOnly`, reportar `RenameResidualsDetected` (renames detectados sem mover; `null` quando o bloqueio por troca de GUID de item de SDT impediu a busca); esses números explicam por que um nome antigo deixou de existir no acervo e devem ser lidos como rename reconhecido, não como deleção cega
    - **preservação no sync incremental:** sem `-FullSnapshot`, o sync materializa/atualiza apenas os itens presentes no insumo e **preserva** os arquivos do acervo que não estão no XPZ — sobras não são removidas nem sinalizadas nesse modo; não declarar detecção de sobras em rodada incremental
    - **sobras/missing são exclusivos do `-FullSnapshot`:** `FullSnapshotMissing` (chaves do snapshot de referência ausentes no acervo) e `FullSnapshotExtra` (chaves encontradas no acervo e ausentes no snapshot — as sobras) só são contados sob `-FullSnapshot`; sem o switch, ou quando o sync é bloqueado por troca de GUID de item de SDT, ambos vêm `null` no JSON — não ler `null` como "zero sobras" nem como "snapshot íntegro"
    - o resultado do wrapper/motor é uma **única linha JSON de máquina no stdout** (`Kind = "xpz-sync-result"`, `SchemaVersion = 1`, serializada com `-Compress`); todo texto humano (resumo de contadores, resumo Git, avisos) sai no **stderr**, nunca no stdout. Consumir o resultado como objeto (`ConvertFrom-Json`), não parsear o texto humano. Atenção: em processo filho (`pwsh -File`), `Write-Host`/`Write-Warning`/`Write-Information` vazam para o stdout capturado — por isso o contrato exige stderr para diagnóstico
    - o motor expõe **listas nominais prontas**, eliminando a necessidade de `git diff` para nomear os objetos: `CreatedNames`, `UpdatedNames`, `UnchangedNames`, `SkippedOlderLastUpdateNames` (formato `"Tipo:Nome"`) e `RenamedByGuidItems` (`{Guid, FolderType, OldName, NewName, Action}`). Cada lista é consistente com o contador homônimo (`len(UpdatedNames) == Updated`, etc.). Em `-VerifyOnly` as listas de writes vêm vazias por construção (não por ausência de dado); `NormalizedFileNames` permanece só como contador (é nome de arquivo, não nome lógico)
    - ao apresentar as listas nominais ao usuário, aplicar a regra de tamanho **por categoria**: até 10 itens, listar os nomes; acima de 10, mostrar o contador + amostra curta (primeiros 3 + "… e mais N") e **oferecer** imprimir a lista completa no chat (o resultado JSON já está em mãos — não precisa de arquivo nem de `git diff`)
    - explicar que `updated` significa que o wrapper materializou conteúdo diferente ou mais novo/relevante para o acervo naquele processamento
    - explicar que `unchanged` significa texto igual na comparação serializada do sync (que ignora caixa por padrão) entre o item e o arquivo do acervo; logo, o `lastUpdate` é o mesmo. A comparação ignora caixa: uma mudança apenas de caixa no XPZ não é materializada — tratar como limitação e decidir com o usuário, salvo com `-CaseSensitiveContentCompare` (`-ceq`), quando mudança de caixa passa a ser comparada e materializada como `updated`. Texto diferente com `lastUpdate` do XPZ estritamente mais antigo é `skipped-older-lastUpdate`, salvo quando explicitamente autorizado por `-ApprovedOlderOverwritePath` (que permite sobrescrever como `updated`, mantendo a checagem de troca de GUID de item de SDT); texto diferente com `lastUpdate` igual ou mais novo é `updated`. `created` é o estado de arquivo novo; no ramo moderno, `lastUpdate` ausente ou inválido lança, não vira estado; no export legado, o conversor usa sentinela e o item pode cair em `skipped-older-lastUpdate`.
    - explicar que `updated`/`unchanged` pertencem ao processamento do `XPZ` contra o arquivo materializado atual, não ao estado Git do repositório
    - nunca afirmar `primeira carga` ou equivalente quando `Created = 0` e `Unchanged > 0`; essa combinação, sozinha, não comprova primeira materialização e normalmente indica snapshot já existente confirmado contra o insumo atual
    - explicar que um item pode aparecer como `unchanged` no sync porque o arquivo local já está igual ao conteúdo vindo do `XPZ`, mesmo que esse mesmo arquivo ainda tenha diff pendente no Git contra o último commit
    - **Detecção cross-fluxo de origem (`dataSource`):** o motor detecta, antes de gravar metadata/XML, quando um item entrante colide no acervo (`FolderType|NormalizedName`) com um arquivo de **origem diferente** — caso central moderno (sem `dataSource`) ↔ legado (`dataSource="gx-legacy-export"`). Postura padrão **fail-soft**: campo aditivo `CrossFlowCollisions` (array; `[]` quando vazio) no resultado do stdout + booleano `Writes[].CrossFlowCollision` no `$report` (`-ReportPath`); cada colisão também sai por **stderr** em JSONL com prefixo `CROSSFLOW_COLLISION:` (e warnings de parse em `CROSSFLOW_WARNING:`), para não se perder nos caminhos que abortam antes do stdout. `SchemaVersion` permanece `1` (campos aditivos). **Decisão E.2:** quando o arquivo existente não tem `dataSource`, o filho direto `<GxLegacyPayload>` é o sinal de legado; `guid=""` só corrobora.
    - **`-BlockCrossFlowDataSource` (bloqueio opt-in):** aborta o sync (terminating error `ErrorId=CrossFlowDataSourceCollisionBlocked`, precedido da linha estável `CROSSFLOW_BLOCKED_ERRORID:` no stderr) **antes** de gravar qualquer metadata ou XML, em vez do fail-soft. Separado do fail-closed de pacote misto. Para um XML existente **não-parseável** (Decisão G): a detecção não gera colisão nem bloqueia (nem sob o switch), só um warning — mas **não garante a sobrescrita**; o sync pode falhar adiante ao processar um arquivo existente corrompido (estágios de parse preexistentes, fora do escopo desta frente).
    - **Troca de GUID de item de SDT (bloqueio por padrão):** antes de gravar metadata ou XML, o motor compara o GUID de cada `Item` e `LevelInfo` dos SDTs entrantes com o SDT de mesmo GUID no acervo. Elemento com mesmo grupo, tipo e nome, mas GUID diferente, bloqueia o sync **inteiro**, inclusive em `-VerifyOnly`: nada é gravado no acervo nem na metadata e o processo termina com erro `BLOCK:`. Na chamada direta ao motor, o resumo JSON ainda sai no stdout; pelo wrapper `Update-*KbFromXpz`, o stdout sai **vazio**. O stderr traz `SDT_GUID_CHURN:` (um JSON por troca) e `SDT_GUID_CHURN_BLOCKED_ERRORID: SdtItemGuidChurnBlocked`. Pelo wrapper, ler as trocas no stderr; para o detalhe completo, inclusive os problemas de leitura ou estrutura, repetir com `-ReportPath` e ler `SdtItemGuidChurn` no relatório (`Findings` e `Issues`), que é preservado quando a execução termina em erro. Quando o gate bloqueia, a verificação pós-materialização e a comparação de snapshot completo não são executadas, para não reler um destino ilegível nem derrubar o resumo, o relatório ou o erro `BLOCK:`; por isso `MissingAfterVerification`, `MismatchesAfterVerification`, `FullSnapshotMissing` e `FullSnapshotExtra` saem `null` (não verificado, e não zero diferenças). Sob `-FullSnapshot`, a busca por renomeados também não roda, e `RenameResidualsDetected` sai `null`. No relatório de `-ReportPath`, `Missing` e `Mismatch` também saem `null`, assim como `Renames` sob `-FullSnapshot`; `Created`, `Updated` e `RenamedByGuid` ficam em `0`, porque contam o que foi feito, e nada foi gravado nem renomeado. A mensagem `BLOCK:` segue o motivo: troca aponta `SdtItemGuidChurnItems` e a autorização; problema de leitura ou estrutura aponta `SdtItemGuidChurnIssues`, que a autorização não dispensa.
      - **Resultado:** `SdtItemGuidChurnStatus` (`clean`/`approved`/`blocked`), `SdtItemGuidChurnBlocked`, `SdtItemGuidChurnItems` (trocas), `SdtItemGuidChurnIssues` (problemas de leitura ou estrutura), `SdtItemGuidChurnApprovalStatus` (`not-requested`/`valid-applied`/`valid-empty`/`incomplete`/`unmatched`/`invalid`), `SdtItemGuidChurnApprovalReason` e os contadores `SdtItemGuidChurnObjectsEvaluated`, `SdtItemGuidChurnObjectsSkippedOlder`, `SdtItemGuidChurnElementsCompared`, `SdtItemGuidChurnElementsChanged` e `SdtItemGuidChurnElementsApproved`. `SchemaVersion` permanece `1`. O objeto completo fica em `SdtItemGuidChurn` no relatório de `-ReportPath`; fora de `-VerifyOnly`, com metadata solicitada, `KbMetadataStatus` sai `blocked-by-sdt-item-guid-churn` (em `-VerifyOnly` permanece `not-requested`).
      - **O que fazer:** mostrar ao usuário cada troca (SDT, elemento, GUID antigo e novo) e perguntar se é intencional. Não autorizar por conta própria nem editar o acervo para contornar. Aprovadas, gravar o JSON em UTF-8 sem BOM e repetir com `-ApprovedSdtItemGuidChurnPath`:

        ```json
        {"kind":"sdt-item-guid-churn-approvals","schemaVersion":1,"changes":[{"objectGuid":"<guid do SDT>","elementKind":"Item","groupPath":"","elementName":"<nome>","oldGuid":"<guid no acervo>","newGuid":"<guid no XPZ>"}]}
        ```

        `elementKind` é `Item` ou `LevelInfo`; `groupPath` é vazio na raiz e usa `/` entre grupos aninhados. Copiar os valores de `SdtItemGuidChurnItems`. Autorização faltando, sobrando, duplicada ou inválida também bloqueia.
      - **SDT mais antigo:** quando já existe arquivo no destino e o `lastUpdate` do XPZ é estritamente mais antigo, o item fica fora da comparação, porque a gravação o ignoraria (`skipped-older-lastUpdate`), salvo quando explicitamente autorizado por `-ApprovedOlderOverwritePath` (par exato `(guid, lastUpdate)` com GUID de objeto válido; envelopes legados `guid=""` permanecem fora da comparação por GUID).
      - **Acervo não confiável:** havendo SDT no pacote, um XML em `SDT/` que não possa ser lido por inteiro, com raiz diferente de `Object`, ou — nos envelopes modernos — sem GUID válido bloqueia, mesmo que não seja o SDT do pacote. Envelopes legados GeneXus 9 válidos (`dataSource="gx-legacy-export"`/`<GxLegacyPayload>`, `guid=""`) não são tratados como identidade inválida e ficam fora da comparação por GUID. A autorização não dispensa esse bloqueio; restaurar pelo Git o arquivo indicado em `SdtItemGuidChurnIssues` ou, com decisão do usuário, retirá-lo do acervo antes de repetir o sync.
      - **Pacote não confiável:** SDT moderno no pacote com GUID de objeto ausente, vazio, inválido ou zero bloqueia com issue em `SdtItemGuidChurnIssues` (`sdt-item-guid-churn-incoming-identity-invalid`), sem gravar; SDT em envelope legado GeneXus 9 continua fora da comparação por GUID.
      - **Limites:** `clean` não prova que nenhum GUID de item mudou. Não são detectados: SDT recriado com o mesmo nome e GUID de objeto novo; item cujo grupo foi renomeado ou que mudou de grupo; item renomeado; SDT em envelope legado GeneXus 9 (`guid=""`), que não tem identidade de objeto para casar com o acervo. Nesses casos, conferir o diff do XML.
    - **Ordering e atomicidade (mudança de comportamento intencional):** a detecção roda **pré-rename**, após `$items` e **antes** da metadata, em ambos os ramos. No ramo **moderno** isso reordenou o fluxo para `catálogo → tipo-desconhecido → Convert → detecção → metadata`: os fail-closed de **tipo desconhecido** e de **colisão intra-pacote** passam a abortar **antes** da gravação de `kb-source-metadata.md` (antes a metadata era gravada e só então falhavam). **Assimetria:** o fail-closed de **rename** sob `-FullSnapshot` (`Resolve-GuidAwareRenames`) continua abortando **após** a metadata (preexistente, fora do escopo) — sob `-FullSnapshot` sem `-VerifyOnly`, esse caminho pode deixar a metadata gravada sem writes. Em `-VerifyOnly`, a metadata não é gravada em nenhum ponto; a assimetria vale apenas para materialização real.
    - quando houver resumo Git, apresentar essa camada separadamente como comparação do worktree contra o commit atual, sem reclassificar o resultado do sync
    - se o mesmo `XPZ` tiver sido reprocessado após atualização do arquivo, deixar explícito que a comparação relevante é com o conteúdo do insumo reprocessado e com o estado atual do acervo, não com o relatório antigo
    - se `kb-source-metadata.md` tiver sido atualizado cirurgicamente pelo wrapper (campos de materialização), tratar isso como artefato normal do fluxo, não como evidência automática de mudança funcional na frente
    - se a pasta ainda carregar memória local provisória do setup dizendo que `ObjetosDaKbEmXml` não foi materializada, `aguardando primeiro XPZ` ou equivalente, atualizar ou neutralizar esse estado quando a primeira materialização oficial tiver sido concluída com sucesso
    - só afirmar conteúdo específico de `kb-source-metadata.md`, como versão do GeneXus, build, GUID da KB, usuário ou caminho `Source`, quando esse metadado tiver aparecido explicitamente na saída real do wrapper ou quando o próprio `kb-source-metadata.md` tiver sido aberto e lido nominalmente na rodada atual
    - quando nenhuma dessas duas fontes aceitáveis tiver mostrado o metadado, limitar o resumo ao que o wrapper efetivamente retornou
    - se o pacote tiver `Source` parcial, separar claramente `sync de objetos aceito` de `refresh de metadado parcial` e preservar os valores estáveis já conhecidos
    - se houver relatório da primeira materialização e outro de reprocessamento confirmatório ou conferência full, não misturar os papéis no handoff; identificar explicitamente qual arquivo representa a criação/atualização do acervo e qual arquivo representa apenas verificação posterior
    - se o `XPZ` oficial da KB trouxer objetos adicionais fora do foco imediato da frente, reportar isso como inesperado para a frente atual, mas tratar como possível mudança paralela legítima vinda da IDE/KB até evidência em contrário. Após rename/refatoração na IDE, `Updated` fora do foco pode ser cascata de referência: `lastUpdate`/`checksum` podem estar iguais ao arquivo anterior; conferir o diff antes de descartar. Se o item cair em `skipped-older-lastUpdate`, o XPZ é mais antigo que o acervo: export novo só resolve se a KB viva tiver carimbo `>=` ao acervo; se o acervo está à frente, a decisão é humana; reprocessar o mesmo XPZ não resolve. Se o nome novo vier como `Created` e o nome antigo permanecer, é o rename visto pelo incremental; a reconciliação por `guid` é `-FullSnapshot`.
    - quando o resumo Git ou `git diff --check` apontar whitespace em `ObjetosDaKbEmXml`, distinguir whitespace herdado literalmente do export oficial da IDE de whitespace introduzido antes pelo agente em XML/pacote local; o sync não deve reformatar automaticamente o snapshot oficial só para limpar ruído histórico
    - quando o contexto da conversa identificar uma frente ativa com objetos-foco conhecidos (usuário declarou quais objetos está trabalhando ou o contexto da frente é claro), perguntar ou confirmar os objetos esperados antes de executar o sync quando essa informação ainda não tiver sido declarada na conversa; após o sync, estruturar sempre o handoff com as três partes, independentemente de `-ExpectedItems` estar disponível no wrapper: `objetos-foco que voltaram`, `objetos-foco que não voltaram` e `retorno oficial adicional da KB`
    - se `-ExpectedItems` tiver sido informado, classificar explicitamente `itens esperados que voltaram`, `itens esperados que não voltaram` e `retorno oficial adicional da KB`
    - `ExpectedReturnedNames`, `ExpectedMissingNames` e `AdditionalOfficialNames` são relativas à lista passada em `-ExpectedItems`. Use-as diretamente para relatar a frente somente quando essa lista representar os objetos-foco. Se o parâmetro representar a seleção do pacote ou da janela incremental, use essas listas para verificar a cobertura da seleção e compare o inventário retornado com o foco conhecido. Exemplo: cinco itens esperados no pacote, com um único objeto-foco presente, dão cobertura de 5/5, um foco retornado, nenhum foco ausente e quatro retornos oficiais adicionais à frente. `CreatedNames`/`UpdatedNames`/`UnchangedNames` descrevem o resultado da materialização.
    - no incremental, quando houver pacote materializado, ler no diretório de trabalho o `Summary` de `<nome-do-pacote-sem-extensão>.sync-report.json`. A lista retornada é a união de `ExpectedReturnedNames` e `AdditionalOfficialNames`. Usá-la para comparar o retorno com os objetos-foco.
    - se `-ExpectedItems` tiver sido informado, emitir também um resumo humano curto no console/handoff, sem alarmismo e sem tratar adicionais oficiais ou esperados ausentes como falha automática
    - se a rodada tiver precisado rerun sem `-ExpectedItems` por divergência
      wrapper/engine, separar explicitamente `sync principal concluído` de
      `comparação opcional indisponível nesta rodada`
17. Quando um objeto voltar da KB via `xpz` e for materializado no acervo oficial, tratar esse XML do acervo como a fonte mais confiável para alterações futuras; não reutilizar cópia intermediária/delta sem comparar com o acervo atualizado
18. Ao preparar commit ou handoff após o `sync`, separar explicitamente:
    - artefato da frente atual = resultado que o processamento atual confirmou como pertencente à frente em curso
    - mudança paralela legítima vinda da KB/IDE = item devolvido oficialmente pela KB no `XPZ`, ainda que fora do foco imediato da frente
    - mudança lateral indevida = alteração feita pelo agente fora do escopo da fase ou fora do fluxo oficial esperado
    - não agrupar no mesmo commit da frente atual mudanças paralelas sem decisão explícita, mas não tratar automaticamente o retorno oficial adicional da KB como erro
19. O handoff técnico mínimo deve declarar:
    - comando/wrapper executado, `InputPath` quando aplicável e, no incremental, pacote indicado no recibo quando houver
    - se a rodada foi incremental, materialização normal, reprocessamento confirmatório ou conferência (`-VerifyOnly`, com ou sem `-FullSnapshot`)
    - quando o pedido for sincronizar a KB viva, informar quais XPZ ficaram na entrada e se o cursor avançou, citando o novo corte do recibo incremental quando houver avanço
    - relatório principal usado para a conclusão e, quando houver, relatório separado de verificação posterior
    - `MaterializationInterpretation` quando o wrapper expuser esse campo; caso contrário, limitar a leitura aos contadores e warnings reais
    - evidência usada para afirmar refresh do índice ou bloqueio que impediu essa conclusão
    - se `kb-source-metadata.md` foi lido nominalmente na rodada atual ou apenas atualizado cirurgicamente pelo wrapper (campos de materialização)
    - se houve falha de opcional comparativo por divergência wrapper/engine,
      declarar o parâmetro afetado, o rerun sem ele e que isso não bloqueou o
      sync principal
    - quando o contexto identificar uma frente ativa, declarar explicitamente: `objetos-foco que voltaram`, `objetos-foco que não voltaram` e `retorno oficial adicional da KB` — mesmo quando `-ExpectedItems` não foi passado ou não está disponível no wrapper
20. O resumo Git do item anterior é apenas informativo; não autoriza `git add`, `commit` ou `push`
21. Encerrar com o pedido de commit do que o sync alterou. Vale para materialização concluída, com índice em ordem, em pasta versionada em Git, mesmo que só `kb-source-metadata.md` tenha mudado:
    - Conferir `git status --short` e listar os arquivos que este sync alterou (XMLs do acervo, `kb-source-metadata.md` e, no fluxo incremental, `sync-state.json`, inclusive em janela vazia). O que já estava alterado antes ou é de outra sessão só se informa, sem entrar no pedido.
    - Conferir se há revisão de fechamento de versão em andamento: `scripts/Invoke-XpzKbClosurePass.ps1 Status -RepoRoot <pasta-paralela>`, na base compartilhada, campo `openPass`.
    - Com `openPass=false`, terminar a resposta com a pergunta que pede autorização para o commit desses arquivos, com a mensagem proposta. Só listar os arquivos ou dizer que estão sem commit não basta. Não commitar sem a autorização; o pedido de sincronizar não vale para o commit, e a autorização do commit não vale para `push`.
    - Com `openPass=true`, não pedir o commit agora: listar os arquivos e dizer que ele fica para depois do encerramento da revisão, porque commit no meio dela obriga a abrir outra passada.
    - Não pedir quando nenhum arquivo versionado mudou, em `-VerifyOnly`, ou quando o sync falhou ou ficou incompleto, inclusive com índice pendente; nesse caso, relatar o que falta.
    - Pendência de arquivamento do XPZ não impede o commit, mas `awaiting-decision` vem primeiro: tratar a decisão do usuário e só depois pedir o commit.
    - Se o usuário já tiver autorizado o commit no pedido, fazê-lo sem perguntar de novo. Se recusar ou adiar, dizer quais arquivos ficaram sem commit.

---

## EXEMPLO CURTO DE ESTRUTURA MATERIALIZADA ESPERADA

```text
PastaParalelaDaKb/
  XpzExportadosParaSincronizacao/
    AjustesFiscal_20260414.xpz
  XpzJaSincronizados/
    KBCompleta_20260413.xpz
  ObjetosDaKbEmXml/
    Transaction/
      Cliente.xml
      Pedido.xml
    Procedure/
      GeraBoleto.xml
    WebPanel/
      WPClienteConsulta.xml
  ObjetosGeradosParaImportacaoNaKbNoGenexus/
    AjusteVolumes_12345678-1234-1234-1234-123456789abc_20260414/
      ClienteNovo.xml
      PedidoAjustado.xml
  PacotesGeradosParaImportacaoNaKbNoGenexus/
    AjusteVolumes_12345678-1234-1234-1234-123456789abc_20260414_01.import_file.xml
  scripts/
    Sync-GeneXusXpzToXml.ps1
  kb-source-metadata.md
```

O arquivo `kb-source-metadata.md`, quando exposto pelo wrapper local via
`-KbMetadataPath`, é artefato normal de processamento. A gravação é tentada
fora de `-VerifyOnly`, sem exigir item criado ou atualizado, e não depende de
mudança material nos XMLs. Quando o arquivo já existe, a atualização é
cirúrgica, sem regeneracao total; quando não existe, ele é criado a partir do
template. O motor preserva
`last_setup_audit_run_at` (autoridade de `xpz-kb-parallel-setup`), demais
frontmatter fora do escopo do sync e seções extras; atualiza os campos presentes
no `XPZ` e preserva o valor anterior dos campos vazios ou ausentes.

Em `-VerifyOnly`, o motor não escreve o arquivo; o relatório registra
`VerifyOnly=true` e `KbMetadataStatus=not-requested` (quando o caminho foi
informado), sem alterar a proveniência da última materialização.

Estados de `KbMetadataStatus` (campo do objeto de relatório, gravado em JSON só
com `-ReportPath`; o arquivo é apagado ao fim de uma execução sem erro, a menos
que se use `-KeepReport`): `complete` exige os cinco campos de identidade do
`Source` vindos do pacote (`kb`, `username`, `UNCPath`, `Version/@guid` e
`Version/@name`) e se refere só ao `Source`, então o aviso de `KMW` ausente pode
sair mesmo com `complete`; `partial-preserved` ocorre com `Source` incompleto e
baseline anterior com algum dos cinco campos preenchido; `partial-new`, com
`Source` incompleto e sem baseline. Esses três vêm de
`scripts/XpzKbSourceMetadataEditSupport.ps1`, e só eles chegam ao frontmatter
(`source_refresh_status`). `not-requested` vem de
`scripts/Sync-GeneXusXpzToXml.ps1` e ocorre sem `-KbMetadataPath` ou em
`-VerifyOnly`; nesse caso `KbMetadataSourceComplete` fica `null`.
`blocked-by-sdt-item-guid-churn` vem do mesmo script e ocorre quando a metadata
foi solicitada, fora de `-VerifyOnly`, e o gate de troca de GUID de item de SDT
bloqueou o sync (inclusive por issue de identidade, leitura ou estrutura): a metadata não é gravada. Os avisos de
metadados vão para `Warnings` no relatório e no JSON de resumo do stdout; no
stderr só o primeiro é ecoado, como `AVISO:`.

Esse arquivo também é o local esperado de `last_xpz_materialization_run_at`
(autoridade desta skill).
Esse horário representa o último processamento de materialização XPZ/XML que
chegou à gravação da metadata, mesmo sem mudança material nos XMLs. Aborto
anterior à gravação, falha na própria gravação e a conferência (`-VerifyOnly`)
não atualizam esse campo.

---

## EXPORTS LEGADOS (GeneXus 9)

O `Sync-GeneXusXpzToXml.ps1` reconhece e materializa **exports legados GeneXus 9**
sem configuração extra. Um export legado é um `ExportFile` cujos objetos aparecem como
`<GXObject><Elemento>` por **nome** (ex.: `<Procedure>`, `<Report>`), **sem** `Object/@type`
(GUID de tipo) — diferente do export moderno GeneXus 18. Detecção automática por perfil:

- **legado-puro** = existe `/ExportFile/GXObject` **e** `Objects/Object`=0 **e** `Attributes/Attribute`=0;
- **misto** (elementos legados e modernos no mesmo `ExportFile`) = **fail-closed**: o sync
  lança erro `BLOCK` **sem** gravar `kb-source-metadata.md` e sem materializar nada. Exporte
  os formatos separadamente.

No ramo legado o motor (`scripts/GeneXusLegacyExportFileSupport.ps1`) consome o registro
`scripts/gx-legacy-export-element-registry.json` (doc-dono `01k-registro-elementos-legados.md`):

- `equivalent` → materializa no `folderName` do tipo moderno, com `type=<GUID real do catálogo>`;
- `orphan` (`Report`) → materializa em `materializedFolderName` próprio, com `type="gxlegacy/<Elemento>"`;
- **`<Menubar>` legado** é `equivalent`→`Menubar` (GUID moderno), não mais órfão. Se o acervo ainda tiver XMLs com `type="gxlegacy/Menubar"` sob `Menubar/` (materialização anterior à reclassificação), o rebuild do KbIntelligence **falha** — a pasta deixa de ser pulável como órfã. Re-sync do pacote legado ou limpeza antes do índice; detalhe em `01k`;
- cada item vira envelope `Object`/`Attribute` com `dataSource="gx-legacy-export"`, payload
  original preservado em `<GxLegacyPayload>` e `guid=""` (não participa do rename por GUID);
- **colisão cross-fluxo:** se o mesmo `FolderType|NormalizedName` já existir no acervo como
  **moderno** (sem `dataSource`), a detecção cross-fluxo dispara ao materializar o legado —
  fail-soft por padrão (`CrossFlowCollisions`), ou bloqueio com `-BlockCrossFlowDataSource`
  (ver "Wrapper de atualização diária" e a seção de interpretação de resultado);
- `lastUpdate` ausente/inválido → sentinela determinística `0001-01-01T00:00:00.0000000Z`
  (conservadora: na materialização incremental, sentinela × data real → `skipped-older-lastUpdate`);
- **tag fora do registro** → `throw` com instrução de estender o registro (não materializa parcial).

Sinais no JSON de resultado: `LegacyFormatDetected=true` e
`MaterializationInterpretation`/`PackageInterpretation`=`legacy-export-adapted`. Quando
`-KbMetadataPath` é informado e a gravação da metadata é tentada fora de
`-VerifyOnly`, a atualização é chamada com `-IsLegacyExport`: o `Build` vem de
`KMW/MaxGxBuildSaved` (o export legado não traz `KMW/Build` nem bloco `<Source>`), com um
hint dedicado no lugar do warning genérico de `Source` ausente. Em `-VerifyOnly`, a
metadata não é gravada. A leitura é encoding-aware
(export GX9 é iso-8859-1, lido por `XmlDocument.Load`). Ver `01k`, `02` e `xpz-reader/SKILL.md`.

---

## CONSTRAINTS

- NUNCA editar XMLs manualmente — todo o trabalho é delegado ao script
- NUNCA assumir caminhos absolutos privados — sempre derivar da raiz do repositório
- NUNCA assumir os nomes dos wrappers sem consultar o `README.md` local
- NUNCA executar `sync` normal enquanto a pasta paralela da KB ainda estiver indefinida, não montada ou não validada
- NUNCA mover arquivos entre pastas de trabalho e acervo — responsabilidade do fluxo oficial
- NUNCA colocar em `XpzExportadosParaSincronizacao` um `.xpz` incompleto ou não conferido; do MSBuild, só pela publicação prevista
- NUNCA mover à mão um `.xpz` para `XpzJaSincronizados` nem editar o registro local para simular sucesso
- NUNCA usar `-PendingDecision` sem decisão explícita do usuário sobre aquele `.xpz`
- NUNCA tratar XML local gerado para importação manual como se já fosse snapshot oficial da KB
- NUNCA materializar `XPZ` completo ou parcial na pasta de geração para importação
- NUNCA tratar XML local de referência, exemplo, template ou molde em `ObjetosGeradosParaImportacaoNaKbNoGenexus` como snapshot oficial ou como lote ativo de importação
- NUNCA usar GUID como estrutura principal de saída da materialização
- NUNCA organizar o acervo materializado com `guid`, `parentGuid`, `parentType` ou `moduleGuid` como eixo principal de navegação
- NUNCA criar, alterar, mover, renomear ou sobrescrever arquivos em `ObjetosDaKbEmXml` fora do fluxo oficial do script `.ps1`
- NUNCA encerrar sync XPZ/XML bem-sucedido sem refresh compulsório do índice derivado quando a KB adotar `KbIntelligence`
- NUNCA executar sync normal em pasta que adota `KbIntelligence` se o wrapper local de materialização ainda não encadeia refresh compulsório do índice; oferecer atualização via `xpz-kb-parallel-setup`
- NUNCA descrever `sync` seguido de rebuild manual separado do índice como fluxo normal em pasta que adota `KbIntelligence`
- NUNCA usar sync por wrapper antigo para reparar metadado de materialização quando o próprio wrapper está defasado; primeiro atualizar/validar wrappers pela trilha de setup
- NUNCA selecionar automaticamente um `.xpz` de `XpzJaSincronizados` ou da antiga `XpzExportadosPelaIDE`
- NUNCA antecipar atualização manual de `ObjetosDaKbEmXml`
- NUNCA prosseguir com sync normal quando `ObjetosDaKbEmXml` estiver dirty fora do fluxo oficial; primeiro preserve, restaure e trate como incidente de processo
- NUNCA tratar edição detectada ou pretendida em `ObjetosDaKbEmXml` para delta ainda não reexportado oficialmente pela KB como detalhe operacional; isso é erro explícito de processo
- NUNCA assumir a raiz de `ObjetosGeradosParaImportacaoNaKbNoGenexus` como lote ativo de importação; o lote ativo deve viver na subpasta da frente `NomeCurto_GUID_YYYYMMDD`
- NUNCA criar subpastas por frente dentro de `PacotesGeradosParaImportacaoNaKbNoGenexus`; essa area de pacotes deve permanecer plana
- NUNCA reutilizar automaticamente artefato de importação/delta como base de nova alteração se o mesmo objeto já tiver voltado da KB e sido materializado no acervo oficial
- NUNCA criar script novo se o repositório já tiver fluxo oficial previsto nas skills ou em `scripts/`
- Antes de gerar novo delta de objeto já retornado da KB, comparar a cópia intermediária com o XML atual do acervo e rebasear no acervo se houver defasagem
- Se o script não for encontrado na raiz resolvida, reportar o erro e perguntar ao usuário antes de tentar qualquer alternativa
- NUNCA tratar reprocessamento do mesmo `XPZ` atualizado como se o resultado anterior ainda fosse autoritativo
- NUNCA tratar atualização cirúrgica de `kb-source-metadata.md` pelo wrapper (campos de materialização) como mudança funcional automática da frente atual
- NUNCA deixar `kb-source-metadata.md` perder valores estáveis conhecidos porque o `XPZ` veio com `Source` vazio ou incompleto
- NUNCA apagar ou sobrescrever `last_setup_audit_run_at` nem outros campos de frontmatter fora da autoridade do sync; a gravacao desse campo pertence a `xpz-kb-parallel-setup` (`Set-*KbSetupAuditTimestamp.ps1` / `scripts/Set-XpzSetupAuditTimestamp.ps1`)
- NUNCA reformatar ou normalizar `ObjetosDaKbEmXml` durante sync para remover whitespace herdado de export oficial; se o ruído tiver sido introduzido por XML/pacote local gerado pelo agente, a correção deve acontecer na etapa de geração em `ObjetosGeradosParaImportacaoNaKbNoGenexus` antes da importação, não como limpeza posterior do snapshot oficial
- NUNCA classificar automaticamente como erro de processo, contaminação indevida ou violação da trilha o simples fato de um `XPZ` oficial vindo da KB trazer objetos adicionais além do foco da frente
- NUNCA materializar `XPZ` com tipo desconhecido no catálogo efetivo (compartilhado + override aprovado)
- NUNCA materializar um `ExportFile` **misto** (elementos legados `<GXObject>` e modernos `<Objects>`/`<Attributes>` no mesmo pacote); é fail-closed (`throw` sem gravar `kb-source-metadata.md`) — exportar os formatos separadamente
- NUNCA materializar elemento legado cuja tag esteja **fora** de `gx-legacy-export-element-registry.json`; o motor lança `throw` pedindo para estender o registro (doc-dono `01k`), nunca improvisar pasta/tipo
- NUNCA registrar override local ou consultar `nexa`/wiki sem consentimento explícito do usuário
- NUNCA omitir aviso de override quando `Test-XpzCatalogOverrideSessionReminder.ps1` retornar `noticeRequired=true`: `reminderRequired=true` exige alerta de pendência/divergência; `cleanupRecommended=true` exige oferta explícita de limpeza local aprovada, sem remoção automática
- NUNCA editar `GeneXus-XPZ-Skills` a partir da pasta paralela para “fechar” tipo novo sem troca de contexto
- NUNCA misturar no mesmo commit da frente atual mudanças paralelas sem decisão explícita só porque aparecem no mesmo workspace
- NUNCA omitir a estrutura de três partes (`objetos-foco que voltaram`, `objetos-foco que não voltaram`, `retorno oficial adicional da KB`) no handoff quando o contexto da conversa identificar uma frente ativa com objetos-foco conhecidos — isso é obrigatório independentemente de `-ExpectedItems` estar disponível no wrapper
- No fluxo incremental automático (`scripts/Invoke-GeneXusIncrementalSync.ps1`), manter `sync-state.json` (versionado na raiz da pasta paralela) e nunca contornar a trava persistente `pendingRenames[]` (`exit 47`, aceita `N` objetos renomeados simultâneos). **A varredura completa da KB (para detecção global de rename e regressão de `maxTimestampSeenUtc`/exclusão) é obrigatória apenas no bootstrap inicial** (sem `sync-state.json`) ou sob pedido explícito com `-FullScan`; no sync diário, a listagem inicial já filtra por `[lastConfirmedTimestampUtc, windowEndUtc]` e verifica renomeação somente nos objetos alterados na janela. O pacote gerado segue `<KbName>_IncSync_<inicio>_a_<fim>.xpz` (ISO 8601 básico com fuso local da máquina, ex.: `20261229T105201-0300`). `Sync-GeneXusXpzToXml.ps1` recebe `-CaseSensitiveContentCompare` (`-ceq`) e, quando houver autorização explícita para sobrescrita mais antiga, `-ApprovedOlderOverwritePath` (restrito ao par exato `(guid, lastUpdate)`).

### Recuperação de bloqueios do sync incremental (`sync-state.json`)

| Exit / Estágio | Causa | Recuperação prevista |
| --- | --- | --- |
| `45` / `sync-state-missing` | Primeiro corte sem `sync-state.json` | Informar `-BootstrapFromTimestampUtc` com fuso explícito (`Z` ou `±HH:mm`) e data não futura. |
| `45` / `timestamp-regression-detected` | `maxTimestampSeenUtc` caiu (objeto mais recente excluído ou backup restaurado) | Confirmar que não é restauração indevida de backup e reexecutar com `-AllowTimestampRegression`. |
| `46` / `pending-attempt-exists` | Tentativa incremental aberta. O estado é gravado antes da publicação. | Se a tentativa registrar `publishedXpzPath`, `sha256` e `expectedCanonicalItems`, corrigir a causa da interrupção (ex.: fornecer `-ApprovedOlderOverwritePath`) e reexecutar com `-ResumePendingAttempt`. Ao acrescentar `-DryRun` à retomada, o motor confere o pacote e o SHA-256 e consulta a KB viva para confirmar sua identidade e, quando aplicável, a estabilidade da janela. Em caso de sucesso, retorna `dry-run-resume` antes de materializar, arquivar ou avançar o cursor. Se faltarem os dados do pacote, seguir a inspeção da fila na linha seguinte. |
| `46` / `pending-attempt-not-resumable` ou `48` / `window-unstable-on-recheck` | Dados do pacote incompletos, pacote ausente sem cópia válida no arquivo ou janela alterada durante a rodada, inclusive antes de abrir uma tentativa | Conferir a fila e a KB. Usar `-DiscardPendingAttempt` somente se houver tentativa aberta (mantém o corte anterior; com `-DryRun`, apenas simula). Antes da nova rodada, tratar eventual `.xpz` residual pelo fluxo manual ou conforme decisão do usuário. Com a fila vazia e sem tentativa aberta, repetir a rodada normal a partir do corte preservado. |
| `46` / `pending-attempt-sha256-mismatch` | O SHA-256 do XPZ encontrado diverge de `pendingAttempt.sha256`. | Preservar a tentativa e o cursor. Verificar a origem da divergência e procurar uma cópia com o SHA-256 registrado. Retomar com `-ResumePendingAttempt` somente após reconciliar a fila e confirmar o hash do pacote a retomar. |
| `46` / `inbox-not-empty` na retomada | Há outro XPZ na entrada. A retomada exige que somente o pacote pendente esteja na entrada ou, se ele já estiver arquivado, que a entrada esteja vazia. | Identificar o pacote da tentativa por `pendingAttempt.publishedXpzPath` e SHA-256. Preservar a tentativa e o cursor, combinar com o usuário como retirar o XPZ adicional da fila e repetir com `-ResumePendingAttempt` quando a entrada atender à condição. |
| `47` / `rename-detected-locked` ou `pending-renames-lock` | 1 ou `N` objetos renomeados (consumidores não avançam `Timestamp` na KB) | (1) Exportar e materializar o próprio objeto renomeado; (2) exportar e materializar os consumidores de **todos** os itens listados em `pendingRenames[]` (ou `-FullSnapshot` quando não consultável); (3) reconstruir o índice `KbIntelligence`; (4) conferir e remover eventual arquivo órfão do mesmo GUID (exigindo `-FullSnapshot` quando houver residual) e, só então com decisão humana, limpar `pendingRenames: []` em `sync-state.json`. |
| `48` / `export-or-publish-failed` ou `export-exception-before-publish` | Falha antes ou durante a confirmação de publicação na entrada | `pendingAttempt` só é limpo automaticamente quando `syncPublication.published == false` explícito; em exceção ou sem essa confirmação, é preservado para inspeção da inbox antes de usar `-DiscardPendingAttempt`. Corrigir a causa e repetir. |
| `48` / `sync-receipt-not-clean` | `SkippedOlderLastUpdate`, `ExpectedMissingCount` ou `CrossFlowCollisions` | Conferir o relatório; para sobrescrita mais antiga aprovada, gerar JSON `{ "entries": [{ "guid": "...", "lastUpdate": "..." }] }` e retomar com `-ResumePendingAttempt -ApprovedOlderOverwritePath <arquivo>`. |
| `49` / `unresolved-eligibility` | Objeto na janela com elegibilidade não resolvida (ex.: `Index` → `index_requires_table`) | Registrar entrada em `resolutions` no `sync-state.json` com chave `<guid>|<timestampUtc>` e valor `{ "decision": "skip" }` após reconciliar manualmente a `Table`/objeto correspondente. |
