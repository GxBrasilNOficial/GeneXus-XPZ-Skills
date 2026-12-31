# Ideias Pendentes

## Política de retirada de pendências

Quando uma entrada deste arquivo for resolvida, implementada ou incorporada ao contrato metodológico vigente, ela deve ser movida para o arquivo mensal correspondente em `historico/IdeiasImplementadas_YYYYMM.md` antes de ser retirada daqui. Se houver plano vinculado em `planos-de-melhoria/`, encerre-o e arquive-o também em `historico/<frente>/`, conforme `planos-de-melhoria/AGENTS.md`; a entrada mensal deve apontar para o plano arquivado e complementa seu registro. Este arquivo deve manter apenas ideias ainda pendentes ou subfrentes residuais explicitamente abertas.

Entrada descartada ou rejeitada vai ao `998-ideias-descartadas-e-porque.md`. Se houver plano vinculado em `planos-de-melhoria/`, marque-o rejeitado/cancelado e arquive-o em `historico/<frente>/`, com o motivo e link para a decisão no `998`. Cancelar apenas o plano não rejeita automaticamente a ideia: se ela continuar válida e pendente, mantenha-a no `999`, atualizando seu estado, indicando que não há plano ativo e apontando para o plano arquivado. Antes de propor migrar ou descartar qualquer entrada deste arquivo, reler o estado atual dela: a entrada pode já ter resolução registrada, e nesse caso o destino é o mensal em `historico/`, não o 998.

Uma ideia que se tornou frente ativa com plano deve ter um link para esse plano na entrada correspondente. O `999` mantém o índice e o estado-resumo; não se deve duplicar nele o plano completo. Nem toda pendência exige um plano próprio.

Cada entrada usa dois campos curtos logo abaixo do titulo:

- **Importância** — quanto dói se a ideia nunca for implementada. Valores: `baixa` (útil mas dispensável), `média` (gap real com workaround manual), `alta` (risco de dano efetivo, como contaminação de KB, perda de trabalho ou falso negativo crítico).
- **Maturidade** — quão pronta a ideia está para virar frente de implementação. Valores: `ideia` (direção identificada, decisões de design em aberto), `pesquisa feita` (direção técnica resolvida, falta gatilho de caso real), `pronta para implementar` (caso concreto identificado, decisões fechadas, falta executar).

Entradas legadas sem avaliação carregam `FALTA AVALIAR` em ambos os campos até que sejam revistas em sessão dedicada.

**Editar a substância de um gap já registrado (neste arquivo ou no `998-ideias-descartadas-e-porque.md`) exige justificativa no corpo do commit.** Enfraquecer, reprecisar ou descartar a severidade de uma afirmação — não apenas corrigir redação, adicionar contexto ou reorganizar — precisa dizer **por que**: nova evidência medida, releitura do código, ou correção de erro anterior. Motivo: uma edição que suaviza um gap sem dizer por que **parece resolvido** para quem lê depois, e é pior do que o gap não ter sido achado — quem lê para de investigar. Caso real (2026-08-17): um commit sem corpo trocou «não é citado em lugar nenhum» por «não era coberto na documentação normativa»; a formulação nova era defensável à primeira vista, mas escondia que a única outra menção ao símbolo no repositório era uma cópia **defasada** num self-test — a frase sugeria mitigação onde havia agravante. Só foi achado porque outra sessão foi verificar; sem corpo no commit, não havia como saber se a mudança vinha de leitura nova ou só de estilo.

<a id="build-with-this-only-objeto-especifico-20261231"></a>

## Build With This Only: regeneração e compilação de objeto específico — 2026-12-31

- **Importância** — média (gap com alternativa manual na IDE; sem urgência, por decisão do usuário).
- **Maturidade** — ideia (caso concreto observado; falta pesquisar equivalência com a IDE, contrato e segurança antes de implementar).

**Contexto e evidência.** Após remover de um User Control antigo uma referência a `jquery-1.9.0.js` inexistente e incrementar a versão declarada do controle, um Build All incremental em GeneXus 18 / .NET PostgreSQL terminou com sucesso, watcher ativo e sem reorg. Entretanto, o log informou `Nenhum objeto para especificar` e o `.cs` da WebPanel continuou com a referência antiga. Nesse caso, alterar a definição instalada e sua versão não bastou para incorporar a mudança à página já gerada. Isso não prova incompatibilidade do controle nem identifica a causa de qualquer lentidão da tela.

**Ideia.** Estudar uma operação headless equivalente ao `Build With This Only` da IDE para regenerar e compilar um objeto explicitamente selecionado, sem ampliar silenciosamente para a cadeia de chamadas ou para Rebuild All. Separar recarga da definição do User Control, especificação, geração, compilação e fechamento de pós-build; o mecanismo exato e sua equivalência ainda não foram demonstrados.

**Falta estudar.** Confirmar as tasks/API disponíveis na versão-alvo, os requisitos de `Main`, como forçar geração de objeto não marcado como alterado, os efeitos em dependências e a proteção contra reorg. Manter seleção explícita de environment, bloqueio de concorrência por KB, watcher e logs. Validar o resultado pelo conteúdo do artefato gerado e pelo teste funcional, não só pelo exit do build. A existência da opção na IDE não demonstra que uma task MSBuild ofereça o mesmo contrato.

**Relacionado.** `xpz-msbuild-build/SKILL.md`; no [998](998-ideias-descartadas-e-porque.md), entradas `BuildOne` e `SpecifyOneOnly` (decisões anteriores preservadas, sem assumir equivalência); neste arquivo, [fechamento de pós-build após GenerateOnly](#specifygenerate-pos-build-apos-generateonly-20261114). Registro para pesquisa futura, sem implementação nem plano ativo nesta rodada.

<a id="codigos-saida-incremental-exit48-20261230"></a>

## Revisão dos códigos de saída 45–49 e separação do `exit 48` no fluxo incremental — 2026-12-30

- **Importância** — média (a Opção A já fechou a lacuna no catálogo e no validador, então não há bloqueio imediato; a ambiguidade residual exige ler `(exitCode, stage)` em vez do número isolado).
- **Maturidade** — ideia (dados coletados e plano inicial criado em [`planos-de-melhoria/codigos-saida-incremental-e-exit48.md`](planos-de-melhoria/codigos-saida-incremental-e-exit48.md); faltam inventário completo de referências, estudo de custo × benefício e decisão antes de qualquer renumeração).

**Contexto.** `Invoke-GeneXusIncrementalSync.ps1` reutiliza `45–49` com significados diferentes da família `BuildAll`/`SpecifyGenerate`, e `exit 48` (criado para Categoria B) passou a cobrir também JSON bruto ausente em `Invoke-GeneXusKbListObjects.ps1` e falhas de etapa/rechecagem/arquivamento no orquestrador incremental.

**Plano vinculado.** [`planos-de-melhoria/codigos-saida-incremental-e-exit48.md`](planos-de-melhoria/codigos-saida-incremental-e-exit48.md).

<a id="indice-gravacao-direta-em-tabela-20261224"></a>

## Índice KbIntelligence: identificar quem grava direto na tabela — 2026-12-24

- **Importância** — média (gap real com workaround manual: hoje é preciso procurar no XML; quem confia só no índice pode deixar de fora um objeto que grava sem passar por nenhuma rule nem evento).
- **Maturidade** — ideia (lacuna confirmada no código do extrator e medida em uma KB; faltam estudo, desenho e plano).

**Encaminhamento.** Melhoria do índice SQLite, a ser estudada, planejada e executada em sessão dedicada. Nada foi implementado. A sessão deve apresentar o plano e aguardar aprovação antes de gravar.

**Contexto.** O `02`, seção «Revisao por blocos em `Transaction`», manda verificar por qual caminho a gravação passa, porque a gravação direta por `Procedure` (`New`, ou alteração e exclusão em `For each`) não passa por nenhuma rule nem evento da `Transaction`. O índice ajuda na gravação via BC, mas não responde quem grava direto.

**O que se sabe do extrator.**

- `navigates_explicit_table` e `navigates_qualified_table_prefix` não distinguem leitura de gravação.
- `For each` sem nome não tem a tabela identificada, e pode gerar relação falsa se houver tabela com nome igual ao de uma cláusula (como `Order`). Não há relação para `New`.
- Na gravação via BC há lacunas menores: `InsertOrUpdate()`, `Insert()`/`Update()` em coleção, método chamado em item de coleção e objetos fora de `Procedure`, `WebPanel` e `DataProvider`.

**Medição (uma KB de produção, só leitura, 2026-12-24).**

- 75 de 2.392 procedures gravam direto: 67 por alteração em `For each`, 7 por `Delete` e 2 por `New` (uma usa mais de uma forma). Para comparar, 217 objetos gravam via BC.
- São 92 pares de procedure e tabela gravada identificados, em 49 tabelas, todas de `Transaction`. Desses, 39 (42%) não têm no índice relação de navegação para aquela tabela. Os outros 53 estão entre 667 pares de navegação das mesmas tabelas, sem indicação de quais gravam.
- Em 65 das 75 procedures, todas as gravações apontaram para uma única tabela. As outras 10 têm alguma dúvida: atributo presente em mais de uma tabela, atributo de fórmula ou nível ainda sem classificação.
- Nas lacunas de BC, a mesma KB tinha 1 `Insert` em coleção, nenhum `InsertOrUpdate()` e nenhum método em item de coleção; os eventos de `Panel` não foram lidos.

**Limites da medição.** Leitura do código por script temporário, não versionado, com amostras conferidas; não foi comparada com a navegação gerada pelo GeneXus. Os números orientam a decisão, não servem de resultado esperado em teste.

**O que ajudou a identificar a tabela.** Associar cada nível da `Transaction` à `Table` pela chave completa resolveu os 250 níveis da KB, inclusive subníveis; só pelo nome, 53 ficavam sem tabela. Além de `Atributo = valor` e dos operadores compostos (como `+=`), contam como gravação `Atributo.SetNull()` e `Atributo.SetEmpty()`. Linhas de continuação de `where` parecem atribuição e precisam ser excluídas.

**Direção candidata.** Relação nova e aditiva, algo como «grava direto na tabela», separada da navegação, com a operação (inclusão, alteração, exclusão) e com marca própria quando a tabela não puder ser confirmada. Nome e formato em aberto.

**Falta estudar.**

1. Repetir a medição em pelo menos outra KB, de preferência com mais uso de `New`.
2. Comparar uma amostra com a navegação gerada pelo GeneXus, sobretudo `For each` sem nome, tabela estendida e `New` sem `Defined by`.
3. Decidir como registrar tabela ambígua sem afirmar o que não foi provado, e o que fazer com atribuição a atributo de fórmula.
4. Cobrir ou declarar fora: bloco com código nativo `csharp`/`java` (hoje sem máscara; dois dos objetos medidos têm `New` ou `Delete` em `Source` desse tipo) e gravação em `Sub` chamada de dentro de um `For each`.
5. Definir como a consulta responde: a relação aponta para `Table`, enquanto a pergunta do usuário costuma ser sobre a `Transaction`.
6. Decidir se as lacunas menores de BC entram na mesma frente.
7. Avaliar o custo: tempo de geração do índice, nova assinatura do extrator, regeneração do índice de cada KB, testes e paridade documental.

**Relacionado.** `scripts/Build-KbIntelligenceIndex.py`; `scripts/GeneXusSourceLexer.py`; `scripts/GeneXusWritabilityOperational.py` (já procura a tabela candidata de um `New`; avaliar reuso); `scripts/README-kb-intelligence.md`; `xpz-index-triage/SKILL.md`; neste arquivo, «Plano A — Implementar relação `references_attribute` no índice KbIntelligence» (trata do consumo de atributos, não de gravação) e «Detector de `For each` com nome homônimo de Transaction ou Table independente».

<a id="xsd-gerador-atualizador-deterministico-20261212"></a>

## Gerador/atualizador determinístico XSD → `Domain`/`SDT` — 2026-12-12

- **Importância** — alta (hoje a geração e atualização a partir de `.xsd` depende de leitura manual do contrato e edição cirúrgica assistida por agente; um motor determinístico reduz erro de tipagem, `soaptype`, `idXmlInclude` e estrutura).
- **Maturidade** — ideia (o contrato metodológico foi fechado em `xpz-builder/xsd-to-domain-sdt.md`; faltam desenho do motor, contrato de entrada/saída e bateria de testes).

**Contexto.** O mantenedor declarou o objetivo de replicar o comportamento do Import XSD da IDE pela trilha XPZ/XML. A primeira etapa entregou o contrato documental por fluxo em `xpz-builder/xsd-to-domain-sdt.md` e os moldes sanitizados em `01e`/`01f`, sem criar scripts novos.

**Direção.** Implementar motor/wrapper determinístico (ex.: PowerShell + parser XML/XSD) que leia `.xsd`, respeite a classificação do objeto (classe pura vs trabalho/espelho), gere ou proponha delta cirúrgico para `Domain`/`SDT`, aplique marcas de origem e passe pelos gates existentes (`9-FD`, `Test-GeneXusImportFileEnvelope.ps1`, `New-XpzImportPackage.ps1`).

**Relacionado.** `xpz-builder/xsd-to-domain-sdt.md`, `01e-moldes-sanitizados-core.md`, `01f-moldes-sanitizados-dados-e-design.md`, e as entradas existentes `## Divulgação progressiva nos \`SKILL.md\` extensos` e `## Catálogo semântico de operações em \`xpz-builder\` (alternativa a edição XML livre)` neste arquivo.

<a id="xsd-leitor-validador-marcas-20261212"></a>

## Leitor/validador determinístico de marcas `XSD-ORIGEM/v1` e `XSD-MEMBRO/v1` — 2026-12-12

- **Importância** — média (a leitura e composição de `<InnerHtml>` ainda dependem do agente seguir a gramática v1 manualmente).
- **Maturidade** — ideia (a gramática v1 está fechada em `xpz-builder/xsd-to-domain-sdt.md` seção 8).

**Contexto.** A Documentation (`Part babf62c5-0111-49e9-a1c3-cc004d90900a`) passou a atuar como canal de informação para agentes, começando pelas marcas `XSD-ORIGEM/v1` e `XSD-MEMBRO/v1`. Hoje `Edit-GeneXusXmlBatchMetadata.ps1` (`setDocumentation`) grava o bloco inteiro, sem parser/merge de marcas.

**Direção.** Criar helper reutilizável que faça parse tolerante a HTML (`<P>`, `<br>`, `<div>`, entidades `&#59;`/`&#61;`), valide unicidade/divergência de chaves e componha o payload preservando texto humano.

**Relacionado.** `xpz-builder/xsd-to-domain-sdt.md` (seções 7 e 8), `scripts/Edit-GeneXusXmlBatchMetadata.ps1`.

<a id="xsd-smokes-pendentes-20261212"></a>

## Smokes pendentes de serialização XML/XSD (`Nil Tag`, Java, `complexContent`, `choice` aninhado, `idXmlIncludeAlways`) — 2026-12-12

- **Importância** — média (construções não medidas permanecem bloqueadas no contrato ou restritas ao escopo .NET).
- **Maturidade** — ideia (requer KB de teste com import/build/ToXml controlado).

**Contexto.** O estudo em KB externa GeneXus 18 (.NET, 2026-12-11/12) mediu em runtime, no smoke `ToXml` de E6, os casos de `Character`, data e grupo `Level`, e leu no código gerado (E4) as regras de escalares, grupos, ramos `sdt:` e coleções. Ficaram sem medição em runtime/XML real: (1) literal XML de `Nil Tag` e `nillable` (`IsNullable=true`); (2) comportamento equivalente no gerador Java; (3) `complexContent` (`extension`/`restriction`); (4) `choice` aninhado ou com `maxOccurs > 1`; (5) o único caso observado de `idXmlIncludeAlways`. A coleção vazia com `idXmlIncludeNotNull` saiu desta lista em 2026-12-12: a leitura do `.cs` gerado (E4 do satélite) mostrou que ela é omitida (`Count > 0`).

**Direção.** Executar bateria controlada de smokes para cada item e atualizar a seção «Prova e evidência» de `xpz-builder/xsd-to-domain-sdt.md` antes de liberar qualquer dessas construções no contrato.

**Relacionado.** `xpz-builder/xsd-to-domain-sdt.md` (seções 3.c, 6 e «Prova e evidência»).

<a id="prepush-generalizar-deteccao-satelites-20261212"></a>

## Pré-push mecânico: generalizar detecção de satélites `xpz-*/*.md` — 2026-12-12

- **Importância** — média (satélites por fluxo novos, como `xpz-builder/xsd-to-domain-sdt.md`, ou outros `xpz-*/*.md` não disparam o aviso específico de satélite quando alterados sem o `SKILL.md`).
- **Maturidade** — ideia (identificado durante a introdução de `xpz-builder/xsd-to-domain-sdt.md`).

**Contexto.** Hoje `scripts/Invoke-PrePushMechanicalChecks.ps1` reconhece explicitamente apenas `quality-checklist.md`, `wwp-packaging.md` e `responsibilities-by-type/` na verificação de regra em camadas.

**Direção.** Generalizar a regex/regra em `scripts/Invoke-PrePushMechanicalChecks.ps1` para reconhecer qualquer satélite `xpz-*/*.md` (além de `SKILL.md`), emitindo o aviso correspondente no JSON mecânico.

**Relacionado.** `scripts/Invoke-PrePushMechanicalChecks.ps1`, `13-revisao-pre-push.md`, `xpz-builder/xsd-to-domain-sdt.md`.

<a id="grok-delegacao-git-capable-policy-fina-20261211"></a>

## Grok CLI na delegação — git-capable e política fina adiados — 2026-12-11

- **Importância** — média (a v1 já entrega segunda opinião `public`/semantic-only, mas não ancora a pré-push; a política `grok/*` tudo-ou-nada pode ser grossa demais quando houver mais de um criador no mesmo gateway).
- **Maturidade** — ideia (a v1 está implementada; promovê-la a git-capable ou fatiar a política exige decisão e medição próprias).

**Contexto.** O backend `grok` entrou na v1 como `semantic-only`, transporte **file-prompt** (`--prompt-file`), somente `public`, sem `-Cd` e com scratch próprio. O argv fixo usa `--permission-mode plan` + `--tools Read,Grep,Glob` + `--no-subagents` + `--disable-web-search` + `--verbatim`. Isso é contenção de ferramentas, **não** sandbox de SO: `--sandbox` ficou residual porque o Windows desta instalação não oferece isolamento confiável para validar; `--trust` não existe no help medido `2.0.15`. Keyring e sessão global não são isolados. A política por destino é tudo-ou-nada em `grok/*` de propósito — o `D2map` já resolve o criador dos slugs que mapeia (e devolve `$null` para os demais), mas não há chaves finas `grok/<criador>` nesta versão.

**Direção.** (a) Para promoção a git-capable, medir em disco (não só no envelope) se `--sandbox`, quando disponível, contém `Write`/`Shell` no Windows, e só promover com recibo e prova de árvore limpa; a alternativa é manter Grok fora da âncora e usar a âncora git-capable padrão (`14`). (b) Para política fina, avaliar `grok/<criador>` apenas quando houver necessidade real de autorizar um criador e negar outro no mesmo gateway; a v1 não inventa as chaves.

**Gatilho.** Necessidade de âncora Grok na pré-push reforçada, ou caso real de autorização por criador dentro de `grok/*`.

**Relacionado.** `xpz-llm-delegate/SKILL.md` (backend Grok, D2map, matriz cega), `14-revisao-pre-push-reforcada.md`, `scripts/Invoke-Grok.ps1`, `scripts/GrokCliSupport.ps1`, `scripts/Resolve-GrokModelLocality.ps1`, `scripts/Invoke-LlmDelegatePanelDispatch.ps1`.

<a id="lote2-setup-recibo-leitura-8h-20261130"></a>

## Lote 2 da skill de setup — recibo da leitura 8.h conferido pelo motor — 2026-11-30

- **Importância** — alta (o timestamp de auditoria declara uma leitura manual que pode não ter acontecido; a pasta passa a liberar pelo caminho leve do freshness sem que os wrappers tenham sido comparados aos moldes).
- **Maturidade** — ideia (direção definida no plano do lote 1; formato do recibo e do aceite em aberto).

**Contexto.** O lote 1 (commits `401fb8c` a `db19dbf`) fechou a gravação no motor com a assinatura auditada, mas deixou declarado o limite D4: o motor não prova que a leitura 8.h aconteceu. A chave `leitura_8h` do handoff torna a declaração explícita e falsificável, não verificável. O 8.h de `xpz-kb-parallel-setup/SKILL.md` já proíbe literalmente usar `INVENTORY_OK` como leitura.

**Evidência de campo (2026-11-30).** Sessão nova no Cursor, na pasta paralela de produção maior, declarou `leitura_8h: feita`, classificou 24 wrappers como EQUIVALENTE e gravou `last_setup_audit_run_at` e `setup_contract_signature_*`. Perguntada, admitiu ter lido só o wrapper de timestamp contra o molde e usado o `INVENTORY_OK` como base para os demais. A regra explícita não bastou; mais texto não resolve.

**Segundo limite do mesmo tipo: origem do hash.** `Set-XpzSetupAuditTimestamp.ps1` compara `-ExpectedSignatureHash` só com a assinatura calculada no momento da gravação; não sabe qual hash a auditoria emitiu. Uma sessão que audita no contrato X, recebe a base em Y e passa o hash de Y obtido por `Get-XpzSetupContractSignature.ps1` grava como se tivesse auditado contra Y. A documentação descreve o repasse como procedimento ("deve ser o emitido pela auditoria"), não como garantia do motor. O desenho do lote 2 deve fechar os dois limites juntos. Direção possível: a auditoria grava em `Temp\` o hash emitido (junto do recibo da leitura), e o motor de gravação lê esse registro em vez de confiar só no parâmetro.

**Direção (D2 e D3 do plano do lote 1).** Aceite com campo persistente no metadata e leitura diferencial por hash de arquivo: a sessão registra, por wrapper, o hash do wrapper e do molde lidos; o motor de gravação recusa quando o recibo falta ou não cobre todos os wrappers locais, e a sessão seguinte relê só o que mudou. Limite honesto: o recibo prova cobertura declarada por arquivo, não a qualidade da leitura.

**Gatilho.** Próxima frente na skill de setup, ou nova ocorrência de gravação sem 8.h.

**Relacionado.** `xpz-kb-parallel-setup/SKILL.md` (8.h, passo 34, bloco do handoff), `scripts/Set-XpzSetupAuditTimestamp.ps1`, `scripts/Test-XpzSetupFreshness.ps1`.

<a id="raiz-paralela-identidade-vs-kbpath-20261130"></a>

## Recusar `-ParallelKbRoot` igual ou interno à pasta nativa da KB — 2026-11-30

- **Importância** — média (uma chamada direta ao motor com a raiz trocada cria `Temp\xpz-msbuild-*` dentro da pasta nativa, que é somente leitura para agentes; não grava objeto da KB).
- **Maturidade** — pesquisa feita (direção resolvida; falta gatilho de caso real).

**Contexto.** `Get-GeneXusMsBuildArtifactBaseDirectory` (`scripts/GeneXusMsBuildLogPathSupport.ps1`) aceita como raiz paralela qualquer diretório existente fora de `Program Files (x86)`. Não confere se a pasta é a raiz paralela da KB. Com `-ParallelKbRoot` apontando para a pasta nativa (confusão com `-KbPath`), Export, Import e ImportPreview criam a pasta da rodada dentro dela. Em BuildAll e SpecifyGenerate o risco é menor: desde `8ef61ff` a raiz é validada antes do gate de metadado, e esse gate exige `kb-source-metadata.md` na raiz quando não há `-KbMetadataPath`. Os wrappers locais montam a raiz a partir da própria pasta paralela, então o caso só surge em chamada direta ao motor.

**Direção.** Nos pontos de entrada que recebem `-KbPath` e `-ParallelKbRoot` (BuildAll, SpecifyGenerate, Export, Import, ImportPreview e o launcher desacoplado; `Invoke-GeneXusXpzImportThenBuild.ps1` só repassa a raiz e herda a recusa), recusar com exit 46 e `causeId=parallel-kb-root-invalid` uma raiz igual a `-KbPath` ou interna a ele, comparando caminhos normalizados sem diferenciar maiúsculas. Fica descartada a exigência de `ObjetosDaKbEmXml` ou de `kb-source-metadata.md` na raiz: seria uma mudança incompatível para fixtures e pastas em primeira carga. Cobrir a recusa nos E2E existentes.

**Gatilho.** Ocorrência real de raiz trocada, ou a próxima frente que mexer no helper.

**Relacionado.** `scripts/GeneXusMsBuildLogPathSupport.ps1`, `scripts/Start-GeneXusKbBuildDetached.ps1`, `xpz-msbuild-build/SKILL.md`, `xpz-msbuild-import-export/SKILL.md`.

## Reduzir o ruído de whitespace do acervo no G4

- **Importância** — média (o aviso recorrente exige triagem e decisão repetidas para whitespace que acompanha a sincronização oficial).
- **Maturidade** — ideia (falta definir como identificar a origem oficial sem confundir outras ocorrências).

O G4 de `Invoke-XpzKbParallelPrePushPhase1.ps1` classifica ocorrências pelo caminho e emite `warn` para o acervo. Em uma revisão de KB, whitespace em XMLs sincronizados a partir de XPZ exportado pela IDE gerou aviso recorrente. O responsável pediu que esse resultado da sincronização deixe de produzir ruído na pré-push.

Investigar uma forma de reconhecer a origem da sincronização oficial e evitar que essas ocorrências rebaixem `pushReadiness`, preservando a classificação dos demais casos. Avaliar evidências disponíveis, alterações no contrato do motor, consumidores, documentação e testes, inclusive resultados mistos e falha na identificação de origem. A definição e implementação ficam para outra frente.

<a id="timestamp-setup-com-registro-pendente-20261123"></a>

## Timestamp de setup gravado com `pos-build/registro: PENDENTE` — 2026-11-23

- **Importância** — média (um carimbo gravado com registro pendente esconde a pendência nas sessões seguintes, porque o freshness passa a liberar pelo caminho leve; o workaround é seguir o procedimento da skill).
- **Maturidade** — ideia (falta decidir como o motor de timestamp obtém o resultado da auditoria).

**Contexto.** A skill de setup manda não gravar `last_setup_audit_run_at` nem `setup_contract_signature_*` enquanto `pos-build/registro` estiver `PENDENTE` (procedimento de registro, passo 6, e item 7 da ordem de correções). `Set-XpzSetupAuditTimestamp.ps1` não confere isso: grava sempre que chamado, e a regra fica só no procedimento seguido pelo agente.

**Por que não agora.** Fazer o motor bloquear exige decidir de onde ele tira o resultado: rodar a auditoria de novo (custo e dependência dos wrappers locais), ler uma saída gravada pela auditoria (contrato novo de artefato) ou receber o resultado do chamador (não impede o chamador de mentir). É desenho novo, não correção pontual.

**Gatilho.** Primeiro caso real de carimbo gravado com registro pendente, ou nova frente no motor de timestamp.

**Relacionado.** `xpz-kb-parallel-setup/SKILL.md` (seção «Registro de eventos pos-build»), `scripts/Set-XpzSetupAuditTimestamp.ps1`, `scripts/Test-XpzSetupAudit.ps1`.

<a id="prepush-fase2b-checksum-pos-import-20261121"></a>

## Pré-push fase 2b: classificador de checksum após import — 2026-11-21

- **Importância** — média (um DIFF falso custa triagem e, se roteado, um build que não era necessário; não bloqueia sozinho, porque o build segue como autoridade).
- **Maturidade** — ideia (a hipótese da sincronização seguinte não foi medida).

**Contexto.** O filtro F1 da fase 2b (`xpz-kb-parallel-pre-push/fase2b-classificador-de-regime.md`, passo 1) descarta `SAME` selecionando os caminhos em `BaseRef..HEAD` e comparando o `checksum` do `<Object>` em `BaseRef` com o do arquivo atual no disco. Em teste controlado, o checksum de objeto lido por export depois do import diferiu do valor do acervo sem mudança de código (ver `xpz-msbuild-import-export/SKILL.md`, subseção `Observação (medida): checksum e representação após import`). Hipótese, não medida: a sincronização seguinte trazer essa forma reescrita ao acervo e a fase 2b ver um DIFF sem mudança funcional.

**Modalidade irmã (observação de 2026-11-21).** Um consumidor reescrito por rename na IDE pode mudar de conteúdo com `checksum` igual — falso `SAME`, o espelho do caso acima. A leitura correta e a correção documental estão em `02-regras-operacionais-e-runtime.md` e na Fase 2b, sem alterar a lógica do classificador; esta entrada permanece aberta para o caso de DIFF falso após import.

**Por que não agora.** É mudança de classificador (script) e exige teste próprio; a hipótese da sincronização seguinte não foi medida. Não reabre a decisão de design de `fase2b-classificador-de-regime.md` (não cristalizar runbook determinístico; o build é a autoridade).

**Gatilho.** Primeiro caso real de DIFF falso na pré-push depois de import, ou medição de uma sincronização após import.

**Relacionado.** `CalculateChecksums + AreObjectsEqual — diagnóstico de integridade de objeto pré/pós-operação` e `Medir importação com checksum="" em KB de ensaio` (mesma família de problema; não duplicar); `xpz-msbuild-import-export/SKILL.md`.

<a id="sync-case-insensitive-unchanged-20261122"></a>

## Sync ignora caixa em `unchanged`: mudança só de caixa não materializa — 2026-11-22

- **Importância** — baixa (o efeito é silencioso, mas exige que a mudança seja só de caixa; não há caso real medido).
- **Maturidade** — ideia (trocar `-eq` por `-ceq` no motor exige teste próprio; não medido).

**Contexto.** `Sync-GeneXusXpzToXml.ps1` compara o texto com `-eq`, que no PowerShell ignora caixa. Um XPZ cujo único delta seja de caixa cai em `unchanged` e não é gravado. A documentação da frente de rename agora declara a limitação; a correção de motor não foi feita.

**Por que não agora.** A troca de `-eq` por `-ceq` é mudança de motor; exige teste próprio e não há caso real medido.

**Relacionado.** `02-regras-operacionais-e-runtime.md` (seção «Rename na IDE…», estados do sync) e `xpz-sync/SKILL.md` (passo 16).

**Gatilho.** Primeiro caso real de rename/edição só de caixa que precise chegar ao acervo, ou decisão de endurecer a comparação.

<a id="lastupdate-menor-aplicado-reconciliar-footgun-20261121"></a>

## `lastUpdate` menor aplicado pela KB: reconciliar com o footgun de import — 2026-11-21

- **Importância** — média (o risco é perder conteúdo e trilha de carimbo; o gate contra o acervo e a orientação de não enviar pacote velho já reduzem a exposição).
- **Maturidade** — ideia (a condição que distingue o caso menor do caso igual não foi isolada).

**Contexto.** O footgun `import com lastUpdate menor ou igual` (`xpz-msbuild-import-export/SKILL.md`) registra a regressão de carimbo observada em teste controlado (um objeto): um pacote com `lastUpdate` menor que o vivo foi aplicado, o conteúdo antigo voltou e o carimbo regrediu para o do pacote. O caso de `lastUpdate` igual não foi medido. A skill orienta a não enviar pacote com carimbo menor que o do objeto vivo na KB.

**Por que não agora.** Falta reprodução controlada: carimbo menor, igual e maior; com e sem export pré-import; mais de um objeto e tipo; registrando o `lastUpdate` vivo antes e depois. Nenhuma mudança de motor depende disso hoje.

**Gatilho.** Nova rodada de teste de import com carimbos controlados, ou caso real de regressão de carimbo.

**Relacionado.** Footgun `import com lastUpdate menor ou igual` e subseção `Observação (medida): checksum e representação após import` em `xpz-msbuild-import-export/SKILL.md`; `xpz-builder/SKILL.md` (`-NewObjectNotImported` e `lastUpdateRegressed` tratam do carimbo local de objeto nunca importado, não do objeto vivo).

<a id="rotulo-importacao-efetiva-renomear-20261121"></a>

## Rótulo importação real efetiva provada: renomear para dizer processamento — 2026-11-21

- **Importância** — baixa (o rótulo se entende com o esclarecimento do item 12 da skill de import).
- **Maturidade** — ideia (a renomeação altera contrato e não há caso real que a exija hoje).

**Contexto.** O rótulo `importação real efetiva provada` sugere que o conteúdo foi aplicado, o que a task não garante. A própria skill já esclarece que o rótulo significa processamento do objeto (`xpz-msbuild-import-export/SKILL.md`, item 12).

**Por que não agora.** Renomear muda contrato e exige revisão em `10-base-operacional-msbuild-headless.md`, `xpz-kb-parallel-setup/SKILL.md`, `xpz-kb-parallel-setup/examples/AGENTS.md.example` (que usa a forma sem acentos, `importacao real efetiva provada por evidencia de stdout`, e se propaga para os `AGENTS.md` locais), `xpz-msbuild-build/SKILL.md`, `xpz-msbuild-import-export/SKILL.md` e `02-regras-operacionais-e-runtime.md`.

**Gatilho.** Decisão de contrato sobre rótulos da skill, ou caso real em que o rótulo leve a conclusão errada sobre conteúdo.

<a id="inventario-prova-mascara-alcancabilidade-20261118"></a>

## Inventário: prova de saída da máscara é estrutural, não de alcançabilidade — 2026-11-18

- **Importância** — baixa (o inventário é alerta estático; K9 bloqueia `sourceMaskDegraded` ausente ou inconsistente e o setup audit deixa `indice/gate=PENDENTE`. O falso negativo afeta a completude do alerta, não a liberação operacional).
- **Maturidade** — ideia (direção de análise de alcançabilidade em aberto; não há caso real que justifique o custo).

**Contexto.** `Test-XpzIndexGateMaskOutputEvidence` (`scripts/XpzWrapperEngineParamSupport.ps1`) prova que um wrapper de gate com implementação local emite `source_mask_degraded`/`sourceMaskDegraded` por AST: pipeline de saída de nível de instrução ou variável usada em saída/`ConvertTo-Json`. Comentário e variável morta não contam. A prova é estrutural: não verifica se o pipeline é alcançável.

**Limite medido (2026-11-18).** Um wrapper com `function EmitMask { Write-Output 'source_mask_degraded: false' }` e apenas `Write-Output 'GATE_OK'` no nível superior retornou evidência `true`; o inventário não sinalizou `source_mask_contract_missing`, embora a função nunca seja chamada. O mesmo vale para emissão por string dinâmica ou reflexão não modelada. As variantes `Write-Host $payload.status`, `Write-Host`/`Write-Verbose`/`Write-Information`/`Out-Host` e redirecionamento de saída para null/arquivo (`> $null`, `> arquivo`) com o campo foram endurecidas nesta mesma frente: só contam `Write-Output`, `ConvertTo-Json`, `Out-String` e acesso direto ao campo. O limite que resta é de alcançabilidade.

**Por que não corrigir agora.** Exigiria grafo de chamadas ou restringir a evidência a statements de nível superior/chamadas comprovadas, com risco de falso positivo em wrappers legítimos que emitem por função auxiliar. O runtime já cobre o caso operacional: K9 bloqueia contrato ausente ou inconsistente e o setup audit não fecha `materializado_e_indice_validado`.

**Ideia (se houver caso real).** Restringir a evidência a pipelines de nível superior ou a funções efetivamente chamadas a partir do nível superior; alternativa mais barata é exigir uma linha explícita de saída no wrapper local. Avaliar custo/benefício antes de implementar.

**Gatilho.** Caso real em pasta paralela em que um wrapper com emissão morta ou dinâmica passe no inventário e o K9/setup audit não sejam executados, ou revisão que mostre impacto concreto.

**Relacionado.** `scripts/XpzWrapperEngineParamSupport.ps1` (`Test-XpzIndexGateMaskOutputEvidence`); `scripts/Test-XpzWrapperInventory.ps1` (`source_mask_contract_missing`); `scripts/Test-XpzWrapperInventorySelfTest.ps1`; `scripts/Test-XpzKbIndexGate.ps1`; `scripts/Test-XpzSetupAudit.ps1`; `02-regras-operacionais-e-runtime.md`; `09-inventario-e-rastreabilidade-publica.md`.

<a id="indentacao-source-expandir-allowlist-20261117"></a>

## Indentação de Source: expandir allowlist além de Procedure+Source — 2026-11-17

- **Importância** — média (WebPanel/Transaction com Part Events também sofrem recuo × profundidade; a v1 do motor ignora esses pares em silêncio/`not-applicable`).
- **Maturidade** — ideia (direção clara; falta fixture real + tokens `Event`/`EndEvent` e decisão explícita por par `(objectType, partType)`).

**Contexto.** `Test-GeneXusSourceIndentation.ps1` v1 só avalia Procedure (`84a12160-…`) + Part Source (`528d1c06-…`). Decisão deliberada da entrega inicial (anti-sobreengenharia); não é bug da v1.

**Ideia (não implementar sem demanda/fixture).** Expandir a allowlist como na opção A da triagem 2026-11-17: incluir Events (e só depois outros pares) com:
1. Fixture versionada (wrap/`else` ou under-depth típico em Events).
2. Gramática de profundidade com `Event`/`EndEvent` (e o que a fixture exigir).
3. Self-test + amend explícito da allowlist (mapa type-aware, não “se aparecer”).
4. Docs `02`/`09`/checklist alinhados ao novo par.

**Gatilho.** Caso real em frente de WebPanel/Transaction (ou pedido explícito) em que o motor v1 fica `not-applicable` e o recuo ruim passa despercebido.

**Relacionado.** `scripts/Test-GeneXusSourceIndentation.ps1`; `02` (indentação de Source v1); `Test-GeneXusSourceSanity.ps1` (mapa type-aware como espelho de estilo, não de indentação).

<a id="indentacao-source-hint-editor-cirurgico-20261120"></a>

## Indentação de Source: hint no JSON do `Edit-GeneXusXmlSurgical` (opção C) — 2026-11-20

- **Importância** — média (maior gap operacional remanescente após o gate de processo por `indent-context-depth-drift`: o agente pode editar wrap/`else`/novo bloco e esquecer de rodar o indent com `-BaselinePath` pré-wrap antes de empacotar; o checklist/doc sozinho não lembra no momento da edição).
- **Maturidade** — ideia (direção clara; faltam desenho de heurística “parece wrap”, shape do campo JSON, se DryRun emite, se exige BaselinePath já conhecido, e fixture/self-test).

**Contexto.** A frente wrap-indent de 2026-11-20 entregou drift + ABORT de processo no `xpz-builder` (Opção B) e deixou C/D fora de escopo. Parecer da pasta paralela (mesmo dia) confirmou o buraco do incidente fechado via drift, e apontou o hint no editor como o maior gap operacional ainda aberto. Não misturar com a entrada de expandir allowlist (Events) nem com o residual LCS `changed`.

**Ideia (não implementar sem desenho + demanda).** Em `Edit-GeneXusXmlSurgical.ps1`, sinal consultivo aditivo no JSON quando o `Replacement` (ou o diff da part) parecer recontextualização de linhas existentes — lembrete de rodar `Test-GeneXusSourceIndentation.ps1` com snapshot pré-wrap. Não embutir o gate, não alterar `probablyImportable`/9-FD, não tornar Absolute obrigatório.

**Por que não agora.** Heurística falível (falso positivo/negativo); o editor não cria sozinho o snapshot pré-wrap; mudança contratual do editor exige self-test + docs + painel próprio. Congelamento B já convergiu sem C.

**Gatilho.** Demanda explícita, ou caso real em pasta paralela em que o wrap foi editado e o indent/ABORT só foi lembrado tarde (ou nunca).

**Relacionado.** `scripts/Edit-GeneXusXmlSurgical.ps1`; `scripts/Test-GeneXusSourceIndentation.ps1`; `xpz-builder/SKILL.md` (gate de processo wrap); `historico/IdeiasImplementadas_202611.md` (entrada wrap-indent; C fora de escopo); parecer pasta paralela 2026-11-20.

<a id="indentacao-source-residual-changed-20261120"></a>

## Indentação de Source: endurecer residual LCS `changed` no drift/ABORT — 2026-11-20

- **Importância** — média (com wrap **e** edição do corpo na mesma linha/`Replacement`, o motor pode emitir só `indent-under-depth` consultivo; o ABORT ancorado em `indent-context-depth-drift` não dispara — buraco residual aceito na opção A da frente 2026-11-20).
- **Maturidade** — ideia (limite conhecido documentado; faltam fixture de incidente real e escolha de sub-rota de endurecimento).

**Contexto.** Congelamento do laço de drift: só classes LCS `preserved`/`reindented`. Residual explícito em `historico/IdeiasImplementadas_202611.md` e CHANGELOG. Parecer da pasta paralela reafirmou o buraco sem trazer fixture nova.

**Ideia (não implementar sem caso/fixture).** Sub-rotas candidatas em aberto — **não** escolher agora:
1. Emitir `indent-context-depth-drift` também em linha `changed` quando a profundidade sobe e o recuo não acompanha; e/ou
2. ABORT de processo também em `indent-under-depth` com baseline `compared` no fluxo de wrap.

**Por que não agora.** Reabre motor + contrato + self-test + painel; risco de falso positivo em `changed` (edição funcional misturada com reindent); sem incidente pós-B reproduzível o custo supera o benefício. Não substitui o hint do editor (entrada C acima).

**Gatilho.** Incidente concreto (preferência: pasta paralela) com fixture reproduzível de wrap+edição na mesma linha escapando do ABORT, ou pedido explícito com fixture.

**Dados faltantes.** Fixture mínima; decisão 1 vs 2 (ou ambas); critério de falso-positivo aceitável.

**Relacionado.** `scripts/Test-GeneXusSourceIndentation.ps1`; `historico/IdeiasImplementadas_202611.md` (Residual opção A); entrada C (hint editor) acima; `02` / `xpz-builder` (ABORT só em drift).

<a id="mcp-endpoint-confirmado-sem-vinculo-url-20261114"></a>

## MCP: `endpointConfirmed` não fica vinculado à URL confirmada — 2026-11-14

- **Importância** — média (a chave pode ir para um host `https://` diferente do confirmado sem nova confirmação; o risco real é edição manual por engano, porque quem consegue editar o `config.json` roda como o mesmo usuário e já consegue abrir o cofre DPAPI).
- **Maturidade** — ideia (duas direções de desenho identificadas; falta escolher e medir o custo de migração).

Descrição: na `xpz-mcp-integrations-setup`, o install invalida a confirmação quando a URL muda, mas a auditoria (`Test-McpIntegrations.ps1`) e o launcher (`templates/launcher.ps1`, rev 2) só exigem `https://` e, para host fora do preset, `endpointConfirmed` booleano `true`. Um `config.json` com `endpointConfirmed=true` cuja `baseUrl` seja trocada à mão para outro host `https://` passa nos dois. Reproduzido em teste isolado, sem chamada de rede, por revisão externa de 2026-11-14 sobre o commit `43d287e`; o limite está documentado na SKILL, no design (A.6) e no CHANGELOG.

Direções:

- **Formato do `config.json` (preferida):** trocar o booleano por `endpointConfirmedHost` (host confirmado ou `null`), com `schemaVersion 2`. Leitor, escritor, install, auditoria e launcher passam a comparar o host atual com o confirmado. Migração: config v1 continua válida só para o host do preset; host fora dele exige `-Action repair -ConfirmEndpoint`, que grava a v2. Custo: `Get-McpConfig`/`Set-McpConfig`, regra de repair, auditoria, molde (rev 3), design A.6 e self-tests.
- **Host confirmado gravado no launcher:** o install grava o host confirmado no molde emitido, e o launcher o compara com a `baseUrl`. Mais barata no launcher, mas a auditoria só concordaria se o manifesto também registrasse esse host; sem isso, auditoria e launcher divergem (`INTEGRATIONS_OK` com falha em tempo de execução).

Gatilho: antes de suportar um segundo preset ou endpoint de terceiro como uso recomendado, ou se um relato mostrar edição manual de `baseUrl` em instalação real.

<a id="lexer-barra-aspa-bloco-nativo-20261114"></a>

## Lexer: barra antes de aspa em código GeneXus e bloco nativo csharp/java — 2026-11-14

- **Importância** — média (gap real no lexer: se o pareamento de aspas em bloco nativo esconder marcadores `New`/`EndNew`, o gate 9-PNW pode liberar um pacote sem extração; o caso que faz isso foi construído, não encontrado no acervo medido, e nos casos testados o resultado foi bloqueio, não passagem).
- **Maturidade** — pesquisa feita (comportamento do GeneXus medido por validação do parser e geração de código; falta decidir se blocos `csharp`/`java` passam a ser opacos).

Descrição: no GeneXus, `\"` dentro de literal é uma barra seguida do fechamento da aspa, e aspa dupla repetida não é aspa embutida. O lexer passa a aceitar esses casos em código GeneXus e mantém a rejeição de barra antes de aspa em linhas de bloco nativo (`csharp`, `java`), fail-closed. Residual: blocos nativos não são opacos ao lexer; uma contagem ímpar de aspas dentro de bloco nativo pode deslocar o pareamento, e o caso testado bloqueia. Evidência: casos medidos em KB de teste, sem números de acervo privado. Gatilho: caso real de falha em bloco nativo.

**Divergência a confirmar.** Antes do commit `28f41bd`, o docstring do `lex_source` citava a documentação oficial do GeneXus 18 com a frase «Quoted strings support doubled quote delimiters», e rejeitava barra antes de aspa porque, segundo o mesmo comentário, o material oficial não a definia de forma consistente. A regra de 2026-11-14 contradiz a leitura de aspa dobrada e se apoia apenas na medição em KB de teste, registrada no CHANGELOG. A skill `nexa` (`references/global-constraints.md`) confirma que `\"` não é escape em literal, mas não trata de aspa dobrada. Pendente: confirmar `"a""b"` com teste direto no GeneXus ou com o texto oficial antes de tratar a regra como definitiva. Enquanto isso, a regra vale como medição local, não como fonte oficial.

<a id="specifygenerate-pos-build-apos-generateonly-20261114"></a>

## SpecifyGenerate: sinal e/ou fechamento de pós-build após GenerateOnly — 2026-11-14

- **Importância** — alta (SpecifyGenerate pode deixar `web`/UI/deploy sem o ciclo de pós-build que o BuildAll acopla; em KBs que dependem de pós-build o handoff fica falso-seguro; visto em sessão real 2026-11-13).
- **Maturidade** — ideia (direção clara; falta desenho de contrato no wrapper e se o fechamento é automático, sinalizado ou bloqueante).

**Origem.** Após documentar o descompasso BuildAll × SpecifyGenerate quanto a pós-build (`xpz-msbuild-build`), ficou pendente o **mecanismo** no wrapper: hoje a mitigação é só documental (skill + `AGENTS` local de KB). Agente improvisou SpecifyGenerate para extract de File após BuildAll falho e deixou ambiente inconsistente.

**Ideia (não implementar nesta frente).** Em `Invoke-GeneXusKbSpecifyGenerate.ps1` (e diagnóstico JSON), uma ou mais destas rotas:
1. Expor sinal explícito do tipo `generateOnlyWithoutTrailingPostBuild=true` (nome a fechar) e barrar handoff de UI/deploy na skill enquanto o sinal estiver ativo sem fechamento comprovado.
2. Se a pasta paralela / `kb-source-metadata.md` tiver pós-build registrado para o environment, após `GenerateOnly` **oferecer ou executar** o fechamento equivalente (sem inventar bat genérico).
3. Bloquear ou exigir confirmação explícita quando o objetivo declarado for estado servível e o chamador pediu SpecifyGenerate.

**Fora de escopo agora.** Mitigação documental já em `xpz-msbuild-build` (NEVER + bloco de fases) e regra dura no `AGENTS.md` da FabricaBrasil18.

**Relacionado.** `xpz-msbuild-build/SKILL.md` (BuildAll × SpecifyGenerate e eventos pós-build); `Invoke-GeneXusKbSpecifyGenerate.ps1`; `Invoke-GeneXusKbBuildAll.ps1`; registro de pós-build em `kb-source-metadata.md` / `Register-GeneXusKbPostBuildEvents.ps1`.

<a id="xlsx-formato-real-powershell-dolar-r-20261114"></a>

## Patch de `.xlsx`: formato Real `[$R$-416]` corrompido por expansão PowerShell — 2026-11-14

- **Importância** — média (workaround conhecido: string literal / Python; sem isso o modelo importa “ok” e a moeda Real some ou vira lixo visual).
- **Maturidade** — orientação documental incorporada; helper e teste automatizado permanecem ideias.

**Origem.** Frente RelTitulos (FabricaBrasil18, 2026-11): modelos `.xlsx` em File `ModelosDePlanilhas` usam formato Excel de moeda Real:

`[$R$-416]\ #,##0.00;[RED]\-[$R$-416]\ #,##0.00`

O `$R$` é sintaxe do Excel (código de moeda + LCID 416 = pt-BR), **não** variável. Em PowerShell, string expansível (`"..."` ou `@"..."@`) interpreta `$R` como variável: `"[$R$-416]"` vira `[$-416]` (medido 2026-11-14). Here-string **literal** `@'...'@` e aspas simples preservam. Patch via Python com string literal também preserva.

**Sintoma.** Planilha gerada sem Real “de verdade” / formato estranho nas colunas de valor, apesar do template parecer ter sido atualizado. GeneXus `ExcelDocument` **não** expõe `NumberFormat` — o formato só vem das linhas pré-formatadas do `.xlsx`.

**Ideia (não implementar nesta frente).** Uma ou mais:
1. Helper compartilhado (ex. `Set-GeneXusExcelTemplateCurrencyFormat.ps1` / Python) que grava o formato Real canônico sem passar por expansão PS.
2. Nota documental: incorporada em `xpz-builder/responsibilities-by-type/procedure.md` em 2026-11-15 e hoje consolidada em `xpz-builder/responsibilities-by-type/file.md` (o `procedure.md` aponta para o satélite).
3. Self-test que falhe se um artefato de exemplo ou fixture perder o substring `[$R$-416]` após round-trip de patch.

**Fora de escopo agora.** Convenção de produto na KB FabricaBrasil (`DECISOES-ARQUITETURA-DA-KB.md`: formato canônico + AutoFit/template); este gap é da **trilha de edição/patch** nas skills.

**Relacionado.** Modelos ExcelDocument + File extract; OOXML `numFmt`; entrada irmã sobre larguras/`openpyxl` abaixo.

<a id="xlsx-openpyxl-col-min-max-larguras-20261114"></a>

## Leitura de larguras `.xlsx`: consulta openpyxl e intervalos `<col min max>` — 2026-11-14

- **Importância** — média (agente “valida” larguras erradas, regrava modelo que já estava certo ou deixa coluna fora do esperado; sofrimento real na frente RelTitulos).
- **Maturidade** — orientação documental incorporada; helper e teste automatizado permanecem ideias.

**Origem.** Mesma frente RelTitulos (FabricaBrasil18, 2026-11). No OOXML, várias colunas compartilham uma entrada, ex.:

```xml
<col width="14.81" customWidth="1" min="13" max="16" style="7" />
```

= entrada de largura 14.81 para as colunas 13–16 (M–P). Na consulta específica `column_dimensions[k].width`, M retornou 14.81 e N/O/P retornaram 13.0 (default); essa consulta isolada não representa o intervalo agrupado completo. Para conferir a definição, identificar a planilha pertinente no ZIP e examinar seus atributos `min`/`max`/`width` no OOXML.

**Risco.** A leitura isolada pode levar o agente a considerar N/O/P incorretas ou alterar colunas já cobertas pelo intervalo, produzindo diagnóstico equivocado. O relato anterior de alargamento com `AutoFit = 1` é uma investigação distinta, sem causa comprovada; ver entrada seguinte.

**Ideia (não implementar nesta frente).** Uma ou mais:
1. Helper compartilhado que devolva mapa coluna→largura expandindo cada `<col min max>` (PowerShell/`System.IO.Compression` ou Python sem confiar só em `column_dimensions`).
2. Nota documental: incorporada em `xpz-builder/responsibilities-by-type/procedure.md` em 2026-11-15 e hoje consolidada em `xpz-builder/responsibilities-by-type/file.md` (o `procedure.md` aponta para o satélite).
3. Self-test com fixture cujo `sheet1.xml` tenha `min != max` e assert de que o helper expande todas as colunas do intervalo.

**Fora de escopo agora.** Decisão de KB “respeitar AJUSTADO do usuário” fica no `DECISOES` da FabricaBrasil; aqui só a armadilha de **leitura/validação** na trilha XPZ.

**Relacionado.** Entrada irmã do formato Real/`$R$` acima; `ExcelDocument.AutoFit`; File `ModelosDePlanilhas`.

<a id="exceldocument-template-autofit-formatos-20261114"></a>

## Checklist genérico: ExcelDocument + Template (AutoFit e formatos) — 2026-11-14

- **Importância** — média (workaround hoje é conhecimento local da KB ou aprendizado na dor; sem nota genérica outra KB/agente repete o mesmo ciclo).
- **Maturidade** — checklist incorporado; investigação residual de evidências permanece aberta.

**Pendências abertas desta entrada.**
- **Helper consultivo** — o helper continua ideia, com a ressalva de que precisa do mapa de colunas da `Procedure`; a tabela de estilos não basta. Texto original em `historico/IdeiasImplementadas_202611.md` (Atualização 2026-11-18).
- **Investigação residual** — recuperar a evidência primária do efeito visual de `AutoFit` e verificar o comportamento além da fronteira de linhas formatadas (Atualização 2026-11-15, mesmo histórico).

**Evidências adicionais de 2026-11-15.** Duas saídas semelhantes de Por Operação apresentaram larguras da coluna A de aproximadamente 116,45 e 10,0; não foi comprovado qual configuração de `AutoFit` ou qual modelo produziu cada saída. Em uma saída Pessoa analítica candidata, valores monetários examinados mantiveram formato monetário até a linha 2000 e um valor numérico na linha 2001 estava em `General`. O modelo antigo da mesma família apresenta essa fronteira, mas sua vinculação exata à execução não foi comprovada; não foi localizada confirmação visual da linha 2001.

**Origem.** Frente RelTitulos (FabricaBrasil18, 2026-11): planilhas com `ExcelDocument.Template` apontando para `.xlsx` em File (`ModelosDePlanilhas`). O registro anterior atribuiu o alargamento da coluna A a `AutoFit = 1` e a ausência de máscaras em relatórios longos ao teto de linhas pré-formatadas. A investigação posterior encontrou as evidências e os limites descritos acima, sem comprovar essas relações causais. A disponibilidade e o efeito de recursos de formatação devem ser verificados no contexto aplicável.

**Sintoma típico.** Planilha gerada com colunas “fora do modelo” / larguras irreconhecíveis apesar do `.xlsx` ajustado; ou valores/datas sem máscara a partir de certa linha, com o Source aparentemente correto.

**Propostas históricas.** A ideia original sugeria desligar `AutoFit` quando o layout dependesse do modelo, pré-formatar as linhas necessárias e gerar/buildar o environment após alteração do `File`. Essas propostas motivaram o checklist incorporado, mas não estabelecem uma solução universal; consultar o checklist para as verificações atuais e a documentação de build para a fase aplicável.

**Fora de escopo desta entrada.** Armadilhas de *patch/leitura* do `.xlsx` (`[$R$-416]` no PowerShell; openpyxl/`col min max`) — já em entradas irmãs de 2026-11-14. Convenções de produto de uma KB (formato Real canônico, “respeitar AJUSTADO”, teto 20000 desta família) ficam no `DECISOES` local, não nesta checklist genérica.

**Relacionado.** `xpz-builder` / checklist de File; entradas `xlsx-formato-real-powershell-dolar-r-20261114` e `xlsx-openpyxl-col-min-max-larguras-20261114`; `xpz-msbuild-build` (BuildAll para estado servível).

<a id="jev-uso-eventual-orientacao-20261109"></a>

## Orientação de uso eventual do Jev quando disponível (pasta paralela e demais sessões) — 2026-11-09

- **Importância** — baixa (workaround imediato: o usuário nomeia o Jev na sessão; sem isso, o agente não deve presumir uso).
- **Maturidade** — ideia (direção identificada; estudo calmo e cuidadoso reservado a dia/sessão dedicados; decisões de dono documental e redação em aberto).

**Origem.** Conversa de 2026-11-09 após a entrega da v1 de `xpz-mcp-integrations-setup` e a pré-push sem push. Ficou claro que a skill cobre **ciclo de vida** (instalar/auditar/reparar/atualizar/remover), não “quando o agente deve chamar o Jev”. Em sessão nova no OpenCode/Codex as tools podem aparecer via MCP, mas uso espontâneo sem menção ao Jev não é garantido nem foi medido como contrato.

**Pergunta a estudar.** Onde e como anotar, com calma, que o agente **pode** usar o Jev **se** as tools estiverem disponíveis — em especial quando a sessão estiver em **pasta paralela de KB GeneXus** — sem confundir com MCP GeneXus (`genexus` / `genexus18mcp`) nem com a trilha `xpz-*`.

**Âncoras já existentes (não reabrir na v1 da skill).**

- `xpz-mcp-integrations-setup/SKILL.md` e `xpz-mcp-integrations-design.md` listam `skills/jev/` e **uso automático** no **não-escopo** da v1.
- Instruções globais (`AGENTS.md` da máquina): em pasta paralela, MCP GeneXus fica restrito; **outro MCP** só entra quando o usuário o **nomeia** na conversa. Hoje o Jev cai nessa regra.

**Decisão provisória até o estudo.** Testes com o Jev serão feitos **mencionando o Jev na sessão**. Não alterar agora instruções globais, `AGENTS.md` local de pasta paralela, `08`, nem criar `skills/jev/`.

**Candidatos de dono (a escolher na sessão dedicada).** `999` (esta entrada) só guarda a pendência; possíveis casas futuras: instruções globais (efeito operacional imediato), `skills/jev/` (orientação de produto), nota no design/F2, e/ou `AGENTS.md` local só se a política for por KB. `xpz-mcp-integrations-setup` permanece dona do ciclo de vida, não do “quando usar”.

**Urgência e retomada.** Não urgente. Retomar em **sessão nova** e dia mais tranquilo; não misturar com push da frente MCP nem com correção mecânica da skill.

**Relacionado.** `xpz-mcp-integrations-setup/SKILL.md`; `xpz-mcp-integrations-design.md` (não-escopo / F2); `historico/IdeiasImplementadas_202611.md` (entrega v1); instruções globais — seções de pasta paralela e MCP; eventual biblioteca JSONC no 999 (outra frente).

<a id="gate-mecanico-bom-utf8-diff-20261109"></a>

## Gate mecânico anti-BOM UTF-8 no diff da pré-push — 2026-11-09

- **Importância** — média (BOM em `.ps1`/`.md` já passou self-test/parse e só caiu na âncora Codex da pré-push reforçada, custando rodada extra; disciplina manual existe no `AGENTS.md` e falhou nesta sessão).
- **Maturidade** — ideia (direção clara; falta decidir escopo exato do gate e se entra no orquestrador ou em script satélite).

**Origem.** Na correção do predicado ACL só-dono do vault MCP (`e37bbd7`), a ferramenta `StrReplace` regravou `scripts/Test-McpLauncherSelfTest.ps1` com BOM UTF-8 (`EF BB BF`). O pai do commit não tinha BOM; no mesmo commit `McpVaultSupport.ps1` e o JSON de triagem ficaram limpos. Self-test/parse verdes; o passo mecânico atual não barra BOM; Codex `gpt-6-luna` apontou o gap na remonte da reforçada (`3952a3fe…`). O BOM acidental foi corrigido em `a48c178`; nenhum gate verifica BOM ainda.

**Proposta (não implementar nesta frente).** Em `scripts/Invoke-PrePushMechanicalChecks.ps1` (ou helper chamado por ele), falhar se algum arquivo do intervalo `BaseRef..HEAD` (e/ou working tree staged) começar com `EF BB BF`, pelo menos para `.ps1` e `.md` deste repositório. Complementa — não substitui — a disciplina de `Show-FileWhitespace.ps1 -Mode encoding` após edição.

**Fora de escopo agora.** Não alterar o orquestrador nesta rodada; a frente MCP segue na corrida create×replace e no painel reforçado.

**Relacionado.** `AGENTS.md` (UTF-8 sem BOM; `Show-FileWhitespace`); `13-revisao-pre-push.md`; `scripts/Invoke-PrePushMechanicalChecks.ps1`; `scripts/Show-FileWhitespace.ps1`.

<a id="xpz-relato-20261005-avisos"></a>

## Qualidade dos avisos de coerência de Transaction e sanidade de Source — resíduo de controles

- **Importância** — média (falsos avisos demonstrados reduzem a confiança na revisão; conferência manual permite distinguir os casos).
- **Maturidade** — ideia (reconhecimento de controles de formulário ainda precisa ser definido; leitura de atributos e recorte de predicados implementados).

**Origem.** Itens A2/C1 do relato de 2026-10-05, com origem em `C:\Dev\Prod\Gx_FabricaBrasil\Temp\handoff-observacoes-skills-xpz.md`, consultado somente para leitura. A redução medida na referência oficial não encerra o resíduo: Coherence ainda avisa sobre `btn_Enter.Caption` e `btn_Enter.TooltipText` como atributos desconhecidos.

**Recorte residual.** Definir separadamente como reconhecer controles de formulário por evidência estrutural, sem liberação por prefixo `btn_*` ou semelhança de nome. O plano v2 não autorizou esse reconhecimento. A correção de nomes/predicados já validada não implica cobertura de controles nem autorização de outras funções.

**Urgência e retomada.** Não urgente; o resíduo exige análise, plano e aprovação próprios antes de escrever. Não confundir correção de falso aviso com comparação relativa ao baseline: [Baseline conhecido no sanity e na revisão de objeto legado](#baseline-conhecido-no-sanity-e-na-revisao-de-objeto-legado) trata de outra pergunta. As pendências de `GenerateObject=False` e `procedural-in-conditions` também permanecem separadas, mesmo compartilhando scripts.

**Arquivos candidatos do resíduo.** `scripts/Test-GeneXusTransactionCoherence.ps1`, `scripts/Test-GeneXusTransactionCoherenceSelfTest.ps1`; instruções e checklist de `xpz-builder` quando o contrato mudar.

<a id="xpz-relato-20261005-datas"></a>

## lastUpdate em edições sucessivas e preservação do formato no consumidor — relato 2026-10-05

- **Importância** — média (edições sucessivas podem gerar data rejeitada pelo empacotador; existe contorno por baseline oficial para objetos existentes).
- **Maturidade** — pesquisa feita (v5 aprovada e implementada em 2026-10-09; somente os residuais abaixo continuam abertos).

**Origem e evidência.** Itens B1/A3 do mesmo relato. `Edit-GeneXusXmlSurgical.ps1`, sem `-LastUpdateBaselinePath`, usa o próprio arquivo como baseline; o suporte chama o gerador que calcula `max(UtcNow + 60s, baseline + 60s)`. Rodadas próximas podem acumular margem até ultrapassar os 120 segundos aceitos por `Build-GeneXusImportFileEnvelope.ps1` para objeto sem baseline oficial. O acúmulo foi confirmado por leitura do código, sem executar uma sequência de gravações nesta avaliação.

**Formato: defeito não reproduzido na emissão.** O motor `Get-GeneXusXpzLastUpdate.ps1` e o wrapper local consultado emitiram `.0000000Z` corretamente. Em PowerShell 7.6.6, a passagem dessa saída por `ConvertFrom-Json` e depois `ConvertTo-Json` converteu a string em `DateTime` e removeu as frações zeradas. É uma explicação possível para A3, não prova do que o agente original fez; investigar o consumidor antes de alterar o gerador.

**Recorte e direção.** Definir o recarimbo para edições de objeto novo sem acumular margem artificial, preservando a necessidade de superar o objeto vivo em rodadas após importação. Não aplicar indiscriminadamente `max(UtcNow + margem, próprio lastUpdate)` nem usar baseline antigo de outro objeto. Verificar os consumidores do suporte compartilhado e testar edições próximas, baseline oficial futuro e rodada posterior a importação. A correção funcional não deve depender da refatoração de baixa importância [Expor a composição do lastUpdate como função dot-sourceável do motor](#expor-a-composição-do-lastupdate-como-função-dot-sourceável-do-motor).

**Urgência e retomada.** Não urgente; implementação adiada em 2026-10-05. É a primeira frente recomendada para retomada, pois pode bloquear o empacotamento. Para objeto existente, passar o baseline oficial do mesmo objeto; para novo, fechar a política antes de recomendar contorno. Não há evidência nesta avaliação de perda de trabalho ou importação incorreta.

**Implementação da v5 (2026-10-09).** O diagnóstico posterior confirmou em fixtures sintéticas o acúmulo do editor/setter e lote new/existing, com bloqueio temporal do Build, sem perda de trabalho ou importação incorreta demonstradas. Editor/setter recebem `-NewObjectNotImported` (declaração de novo nunca importado), conflito estruturado 30 e checagem mínima de baseline explícito 31 (mesma raiz Object/Attribute e GUID válido não zero igual, sem parse antecipado do corpo). GUID vazio legado é recusa deliberada. Lote recebe `-NewObjectsNotImported` apenas para `objectState=new`, após validar valores presentes, com ramo `NO_BASELINE`/`new-not-imported`, rastro aditivo no relatório/journal desde a primeira gravação e sem mudar manifesto. Default, existing e Preserve fora do modo novo permanecem. Os parágrafos anteriores registram a avaliação de 2026-10-05, superada no recorte implementado por esta evidência, e são mantidos como histórico.

**Recarimbo e formato resolvidos no recorte.** Antes de empacotar preparação ainda não importada com acúmulo, usar setter com referência oficial atual do mesmo objeto para existente, ou modo explícito para novo nunca importado. Renovar referência após importação; baseline velho/default pelo arquivo não garantem avanço sobre KB viva nem aceite do envelope. Envelope usa acervo, não consulta KB viva; Attribute de topo do Build não recebe validação temporal. Gerador/formato `.0000000Z` e tolerâncias intactos; orientar captura textual/XML ou JSON sem coerção de datas. Contrato em `xpz-builder/SKILL.md`, checklist, exemplo cirúrgico e 02/08; ponteiros no 09, notas aditivas nos desenhos congelados e README/CHANGELOG trilíngues.

**Provas e limites.** `scripts/Test-GeneXusLastUpdateConsumerContract.ps1` cobre consumidores reais com fixtures sintéticas, sequência rápida, recuperação, conflitos/identidade sem escrita, baseline futuro/renovado, lote misto/default e existing seguido de recarimbo aceito pelo Build; baterias atuais pertinentes permanecem exigidas. `SkipGate` na prova isola validação temporal, não é contorno operacional. Não houve IDE/import/build/runtime reais, escrita no PrivateMap ou molde derivado de KB real.

**Residuais explicitamente abertos.** `Add-GeneXusButton.ps1` permanece acumulativo, com recarimbo final documentado. Também não compara a identidade do baseline explícito com o objeto editado: um baseline de outro objeto com lastUpdate válido pode ser usado, sem a recusa `LASTUPDATE_BASELINE_IDENTITY_MISMATCH` dos consumidores editor/setter. Esse caminho vizinho preexistente permanece aberto; o recarimbo final não substitui a validação de identidade. Alteração do GUID pelo próprio patch e aviso temporal novo de existing ficam fora da v5. **Alerta `lastUpdateRegressed` — parcial (2026-11-19):** helper compartilhado em `GeneXusXmlSurgicalEditSupport.ps1` + setter/cirúrgico/lote `new-not-imported` + warn no Copy; 9-FD sem watermark frente×frente e edição IDE/manual continuam fora. Nenhum consumidor externo específico foi identificado como causa do relato de formato; o fenômeno de coerção JSON foi reproduzido, sem defeito comprovado na emissão do gerador. A [refatoração dot-sourceável](#expor-a-composição-do-lastupdate-como-função-dot-sourceável-do-motor) permanece independente. Esta entrada mantém os residuais para priorização humana; não reabre caminhos irmãos/proteção `.env`, nem autoriza commit/push ou encerramento automático. Recorte concluído registrado em [histórico de outubro](historico/IdeiasImplementadas_202610.md#lastupdate-em-edições-sucessivas--recorte-v5). **Subnota (2026-11-19; hipótese não implementada, sem urgência):** fórmula assimétrica `max(UtcNow, baseline + 60s)` no lugar de `max(UtcNow + 60s, baseline + 60s)`. Mantém a exigência do envelope (acervo + 60s para objeto declarado modificado), mas não empurra o carimbo além do relógio. Pode mitigar o caso de 16/11 quando o acervo está bem mais antigo que o relógio; não resolve quando a diferença é menor que 60s. Custo: motor `Get-GeneXusXpzLastUpdate.ps1`, cópia em `Copy-GeneXusAcervoToFront.ps1`, documentação e self-tests de consumer contract e de baseline opcional. Esta nota não autoriza mudança de fórmula; antes de qualquer decisão, provar em dry-run ou self-test e listar os testes que falham.

<a id="xpz-relato-20261005-criacao"></a>

## Procedimento de clonagem e entrega em etapas da mesma frente — relato 2026-10-05

- **Importância** — média (procedimentos existentes permitem trabalhar, mas falta orientação integrada e exemplo reutilizável).
- **Maturidade** — ideia (decidir primeiro a suficiência da documentação; motor genérico não aprovado).

**Origem e evidência.** Itens B3/B4 do mesmo relato. Não foi localizado motor dedicado à criação de objeto novo por molde com identidade, Source, Rules e Variables; `xpz-builder` já exige clonagem conservadora e classificação de resíduos. Para etapas, o 9-IDO apresenta camadas e o empacotador direto aceita `-ObjectXmlPaths`, mas falta ligar claramente seleção por camada, execução e validação de cada pacote. O wrapper por frente não oferece filtro de objetos.

**Recorte e direção.** Primeiro definir um exemplo de clonagem que preserve a estrutura comparável, confira identidade expandida e classifique resíduos. Documentar a entrega por etapa com lista explícita de XMLs, template comparável, objetos modificados, validações, inventário e confirmação da sequência de importação. A rota direta não cobre a proteção de remoção forte de whitespace do 9-FD; não apresentar a seleção por etapa como autorização para dispensar verificações da frente. Importação e build continuam camadas separadas de prova.

**Relações sem dependência artificial.** Ligar ao [Catálogo semântico de operações em xpz-builder](#catálogo-semântico-de-operações-em-xpz-builder-alternativa-a-edição-xml-livre) e ao [Gate de dependências GeneXus no empacotamento de delta](#gate-de-dependências-genexus-no-empacotamento-de-delta). Nenhuma dessas implementações é pré-requisito para esclarecer a clonagem ou documentar etapas com ferramentas existentes. Não ampliar agora o wrapper com `-ObjectList` nem criar motor universal de clonagem.

**Urgência e retomada.** Não urgente; implementação adiada em 2026-10-05. Se o exemplo não eliminar a necessidade recorrente de gerador descartável, elaborar uma proposta própria de motor com tipos suportados, preservação textual e limites explícitos. Avaliar rastreabilidade privada caso a execução futura produza novo molde sanitizado; este registro não cria molde.

**Arquivos candidatos.** `xpz-builder/SKILL.md` (clonagem, 9-IDO e empacotamento), `xpz-builder/quality-checklist.md` e exemplo a definir sob `xpz-builder/examples/`. Motores existentes são referências para a documentação, não alterações já aprovadas.

<a id="getoldvalue-aftercomplete-web-20261103"></a>

## Old e GetOldValue em on AfterComplete — medição web 2026-11-03

- **Importância** — média (a decisão de revisar/gerar `on AfterComplete` depende de não assumir commit nem valor anterior; o achado é positivo, mas n=1 e delegado).
- **Maturidade** — pesquisa feita (medição existe; restam as perguntas abertas abaixo, que exigem sessão na KB, não redação).

**Origem e proveniência.** Sessão delegada de 2026-11-03, autorizada pelo operador, em KB de teste (alias público no `GeneXus-XPZ-PrivateMap`, `maps/kb-alias-map.csv`), environment .NET Framework + SQL Server. Log, `.cs` e identificação da KB ficam em `GeneXus-XPZ-PrivateMap/notes/runtime-evidence-20261103.md`. **Não reproduzido nesta base**; não é `confirmado-import`, `confirmado-build` nem `confirmado-acervo`.

**O que foi medido.** UPDATE via edição web de um atributo de data, anulável, não-chave, de 31/10/2026 para 02/11/2026. Log literal (sanitizado; a procedure de sondagem fez append em arquivo):

```text
<probe>|AC|<key>|o=  /  /  |c=31/10/26
<probe>|BU|<key>|o=31/10/26|c=02/11/26
<probe>|AC|<key>|o=31/10/26|c=02/11/26
<probe>|AC|<key>|o=02/11/26|c=02/11/26
```

A linha 3 é a decisiva: no `AC` do UPDATE, o valor anterior foi 31/10/2026 e o corrente 02/11/2026. O `BU` devolveu o mesmo par. A persistência do valor novo foi verificada pela tela de lista, **não** por consulta ao banco.

**Código gerado.** No `.cs` do mesmo build, a chamada é emitida dentro do ramo que contém o commit, **depois** de `CommitDataStores`; o `if (AnyError == 0)` externo é avaliado **antes** do commit e **não** há re-checagem depois. O argumento `GetOldValue()` foi gerado como o campo `O<nn><AttrNaoChave>`. Consequência: o trecho **não prova** "só roda se a LUW foi confirmada"; isso é o que a documentação afirma, não o que o código mostra.

**O que a documentação diz.** Artigo oficial "AfterComplete Triggering event" (wiki GeneXus, válido para GeneXus 18 e anteriores): com integridade transacional, as rules de `AfterComplete` rodam depois da LUW concluída e só se ela for confirmada; sem integridade, o gatilho equivale a `AfterInsert`/`AfterUpdate`/`AfterDelete`.

**O que não foi localizado.** Em 2026-11-03, nas fontes consultadas (`nexa`, seções de funções e de triggers, e o artigo acima), nada diz o que `Old()`/`GetOldValue()` devolve nesse ponto. Ausência nas fontes consultadas, não prova de ausência na documentação.

**Limites (não provado).**

- Estado do commit: não provado pelo código, não testado em execução (nenhuma falha de commit foi medida).
- Origem do valor antigo: campo `O<nn>` em memória vs releitura do banco. A hipótese de que seja a imagem carregada no início da operação é **hipótese**; essa imagem não é necessariamente o último valor confirmado no banco (concorrência).
- Correlação `BU`↔`AC`: sem timestamp por linha nem id de operação; a conclusão depende de as duas linhas pertencerem ao mesmo UPDATE. Mesma `<key>`, linhas adjacentes, um só `BU` observado — correlação por ordem e chave.
- Posição de uso: o valor medido foi passado como **argumento de chamada** a uma procedure externa. Uso em atribuição de variável, comparação ou `msg` não foi medido; o `O<nn>` pode ser artefato do marshalling da chamada.
- Unicidade: o `.cs` tem **dois** pontos de chamada (`EndLevel045` e um `XC_*`); não se sabe qual gerou o `AC` medido nem qual fluxo alcança o segundo. n=1.
- Não testado: INSERT e DELETE como objeto de medição; atributo que não muda; valor anterior nulo em UPDATE; transições nulo↔valor em UPDATE; atributo com `Default`; atributo-chave; `Transaction` com 2+ níveis; via `[BC]`; outros geradores/DBMS; concorrência; environment sem integridade transacional; `Old()` (mediu-se `GetOldValue()`).
- Metadados não informados: versão/build do GeneXus, versão do gerador, estado da integridade transacional, nível de isolamento.
- Instrumento: a procedure de sondagem compilou e rodou no build da medição; o `spc0010` veio de iterações anteriores da mesma procedure e foi resolvido antes. Numa rodada anterior, com sink em atributo da própria `Transaction`, a chamada constava do código e nada foi gravado; a causa não foi isolada. Corolário: **ausência de linha no log não é observação negativa**.
- Linha 4 do log: `o = c` na mesma chave, sem `BU` imediatamente antes; a ação que a gerou não foi identificada. Nada da conclusão principal depende dela.
- Linha 1 do log: criação da origem, com `o` vazio; não conta como teste de valor anterior nulo em UPDATE nem cobre INSERT como objeto de medição.

**Perguntas abertas (exigem sessão na KB, não redação).**

1. Versão/build do GeneXus, gerador e estado da integridade transacional.
2. Qual dos dois pontos de chamada disparou o `AC`.
3. O que gerou a linha 4 (operação sem alteração, reprocessamento ou o ponto `XC_*`).
4. Corpo de `ConfirmValues040` e dependência de `Commit on Exit`.
5. Caminho de falha de commit: a rule roda ou não.

**Relação com a entrada D1/D2.** Contexto distinto: aqui é **edição web**, não BC; e `GetOldValue()` sem `Default`. **Não resolve D1/D2** e não deve ser lido como extensão daquele diagnóstico.

**Uso na base.** A cautela operacional derivada está na `02`, seção **Regra de revisão: Old e GetOldValue em on AfterComplete**. Este registro é a evidência; a `02` é a regra.

**Destino e retomada.** Não urgente. Respondidas as perguntas abertas, promover, corrigir ou descartar o registro. Se `nexa` ou a documentação de produto cobrir a interação, remover a regra da `02` e esta entrada.

<a id="spc0010-procedure-variavel-line-20261103"></a>

## spc0010 em Procedure: variável com nome de função nativa (Line) — 2026-11-03

- **Importância** — baixa (contorno trivial: renomear a variável).
- **Maturidade** — ideia (mensagem e correção observadas; causa atribuída, não provada).

**Origem.** Sessão delegada de 2026-11-03, ao compilar uma `Procedure` de sondagem com variável chamada `Line`. Três builds falharam com:

```text
spc0010: Type mismatch in assignment: &Line = ... (Numeric=Character).
(Procedure '<proc>' Source, Linha: 1)
```

**Causa atribuída (hipótese).** O nome resolve para a função nativa `Line` (numérica), não para a variável; a atribuição de texto vira `Numeric=Character`. Alternativas não descartadas: colisão com atributo/domínio de mesmo nome no escopo (análogo a `src0229`), ou outro símbolo `Line` visível. Renomear para `ProbeLogLine` resolveu e o build passou.

**Por que não entra na tabela atômica de erros do `02`.** `spc0010` é código genérico de incompatibilidade de tipo; a causa aqui é atribuída, não provada. Entra na tabela no dia em que houver prova da causa e mensagem literal estável de um caso reproduzido nesta base.

**Próximo passo.** Teste mínimo: mesmo corpo com `Line` vs `LinhaX`; verificar se há outro símbolo `Line` no escopo; confirmar a função nativa na `nexa`/documentação.

<a id="xpz-relato-20261005-comparacao-bc"></a>

## Investigar comparação de BC com Default, GetOldValue e escala decimal em ToJson — relato 2026-10-05

- **Importância** — média (provisória: o relato descreve falsas detecções de mudança; extensão e causa ainda não confirmadas nesta base).
- **Maturidade** — ideia (requer código gerado e caso mínimo antes de propor regra).

**Origem e limites da evidência.** Itens D1/D2 do prompt externo. Na leitura inicial, os detalhes não estavam em `Temp/handoff-observacoes-skills-xpz.md`; o agente posteriormente acrescentou ali o ponteiro para `C:\Dev\Prod\Gx_FabricaBrasil\Temp\handoff-FabricaBrasilPG.md`, seção "Carga de Tabela de Rendimento — pacotes preparados (2026-10-03)". Essa seção foi consultada em 2026-10-05 e fornece o histórico do diagnóstico e das correções descritas abaixo. O C# citado não foi inspecionado diretamente nesta avaliação e os comportamentos não foram reproduzidos independentemente. A referência de BC da `nexa`, consultada pelo caminho publicado na sessão, não estabelece proibição geral de `GetOldValue()` com `Default`.

**D1 — diagnóstico registrado no handoff.** Na segunda carga, o usuário informou 24 itens alterados indevidamente, correspondentes aos itens com `TabelaDeRendimentoItemQuantidade` nula na origem e gravada como zero no destino. O agente atribuiu o resultado à inicialização em `tabeladerendimentoitem_bc.cs`: `Default(TabelaDeRendimentoItemQuantidade, 1)` deixaria o valor antigo interno (`Z`) em 1. O pacote `_05` passou a comparar `ToJson(false)` após o `Load()` e após a cópia dos campos, usando `procJsonIgualIgnorandoMarcasDeNulo`. Essa alternativa deve ser lida junto com D2, pois não encerrou a falha de comparação.

**D2 e resultado informado.** O teste do `_05` registrou outras 55 falsas alterações, correspondentes aos itens com `TabelaDeRendimentoItemPesoPercentual` nulo na origem. O diagnóstico do agente foi diferença de escala no JSON: zero lido de `numeric(9,6)` como `0.000000` versus zero recebido como `0`; o comparador ignorava marcas `_N`, mas não essa diferença textual. O pacote `_06` passou a atribuir Peso Percentual somente quando o valor numérico mudasse. O usuário informou, em 2026-10-04, repetição da carga com 9 tabelas e 115 itens na resposta, zero inseridos e zero alterados. São evidências documentadas daquela sessão, não reprodução independente nesta base.

**Caso de contraste obrigatório.** No mesmo handoff, na seção da carga de Contas, a nota "Risco do GetOldValue() com Default(ContaPosicaoNoFluxoDeCaixa, ...) reavaliado em 2026-10-05" descreve leitura de `NETPostgreSQL\web\conta_bc.cs`: o valor antigo `Z2853` nasce com o default, mas `Load()` passa por `ZM33164(-43)` e o substitui pelo valor do banco antes do update. Esse diagnóstico é um contraponto à conclusão geral do handoff de não usar `GetOldValue()` com `Default`; a retomada deve explicar a diferença entre os contextos de Conta e Tabela de Rendimento antes de propor qualquer proibição.

**Recorte e direção.** Inspecionar o C# efetivamente gerado nos dois casos e construir caso mínimo que distinga inicialização, Load, alteração em memória, valor persistido e contexto da chamada de `GetOldValue()`. Para JSON, distinguir igualdade numérica de representação textual e preservar a semântica de nulo; comparar strings ou apagar marcas de nulidade não prova igualdade funcional. A alternativa de comparar por `ToJson()` em D1 deve ser avaliada junto com a limitação relatada em D2, não prescrita isoladamente.

**Destino e retomada.** Não urgente; investigação adiada em 2026-10-05. Consultar `nexa` e documentação oficial antes de propor conhecimento de linguagem/runtime. Registrar na base XPZ apenas o que for pertinente à preparação e revisão dos objetos, com contexto e nível de evidência; não criar anti-padrão universal a partir do relato. Não depende da pendência geral de migração de memória pessoal: a origem aqui é um prompt fornecido pelo usuário.

Contexto distinto, já medido: `Old()`/`GetOldValue()` em `on AfterComplete` via edição web (entrada **Old e GetOldValue em on AfterComplete — medição web 2026-11-03**). É web, não BC, e **não resolve** D1/D2.

**Fora das cinco frentes.** A1 (environment efetivo) já foi corrigido em `be24ecd` nos motores BuildAll/SpecifyGenerate; o self-test de contexto passou nesta avaliação, sem novo build real. D3 (BC em For each) já tem precaução documentada e pendência própria de detector abaixo. C2 (tempo das validações) não foi medido novamente; o orquestrador único permanece descartado em `998-ideias-descartadas-e-porque.md`, seção "Preflight único". Resumo de resultados tem relação com "Manifesto semântico de pacote", mas não prova ganho de desempenho nem autoriza reabrir o runner.

## Cautela sobre `Clone()` de níveis de BC — caso reportado e mecanismo não reproduzido — 2026-12-05

- **Importância** — média (cópia pode ficar silenciosamente incompleta; há workaround documentado: comparar a contagem por nível).
- **Maturidade** — ideia (caso único de relato de terceiro; reprodução e critério de reavaliação em aberto).

**Contexto.** Relato de terceiro, `Relato não rastreado` (sem fonte rastreável nem XML lido nesta base): cópia por `Clone()` de BC com sub-nível reportou sucesso com 0 linhas no sub-nível; a origem tinha uma linha com valor fora do domínio na chave do sub-nível. O mecanismo sugerido (`Hipótese`) é que a linha inválida faz a coleção ser omitida. Não foi reproduzido.

**Direção candidata (não implementar agora).** Reproduzir em KB de teste, com registro inválido na chave de sub-nível, para confirmar ou descartar o mecanismo. Enquanto isso, a cautela da `02` segue valendo.

**Critério de reavaliação.** A reprodução do mecanismo (confirma ou refuta) ou mudança na documentação da `nexa` sobre níveis de BC. Enquanto isso, a cautela da `02` vale; a decisão sobre ela volta ao mantenedor.

**Relacionado.** `02` (seções «Clonagem de sub-níveis por `Clone()` de BC — cautela de cópia» e «Validação de cópia por nível (pós-import)»); `07` (calibração de 2026-12-05); `xpz-builder/responsibilities-by-type/procedure.md` (gate pré-empacotamento e «Collection operations»).

## Detector de `For each` com nome homônimo de Transaction ou Table independente — 2026-12-05

- **Importância** — média (gap real com workaround manual: conferência do nome por consulta ao índice ou leitura do bloco).
- **Maturidade** — ideia (sinal candidato definido; cobertura, falsos positivos e contrato do alerta ainda não resolvidos).

**Contexto.** Um caso observado de `For each` com nome igual ao de uma `Transaction` ou `Table` independente (caso reportado por terceiro, sem XML lido nesta base). O caso é `Relato não rastreado` (nível da `02`). A navegação de `For each` aninhado depende do padrão usado (junção, produto cartesiano ou quebra de controle; ver `02`, `Regra documentada`, com as fontes da wiki do GeneXus); a resolução de nome homônimo não está documentada. A regra manual já está em `02` (seção «Base Table e Extended Table») e em `07` (calibração de caso único, 2026-12-05).

**Direção candidata (não implementar agora).** Detectar, no `Source` de Procedure, `For each` cujo nome coincida com um objeto `Transaction` ou `Table` independente da KB, consultando o índice KbIntelligence (`xpz-index-triage`), e emitir alerta consultivo para confirmação da `Base Table`. Sem bloqueio até medir falsos positivos.

**Pendências abertas.** Medir a taxa de falsos positivos em acervo real; definir se o alerta é consultivo ou bloqueante; tratar a ressalva de frescor do índice.

**Relacionado.** `02` (seção «Base Table e Extended Table»); `07` (calibração de caso único, 2026-12-05); `xpz-builder/responsibilities-by-type/procedure.md` (gate pré-empacotamento); entrada «Detector consultivo de construção de BC dentro de For each — PostgreSQL/.NET», que é outro detector e continua separado.

## Detector consultivo de construção de BC dentro de For each — PostgreSQL/.NET

- **Importância** — média (risco de falha em execução, com alternativa manual já documentada).
- **Maturidade** — ideia (sinal candidato definido; cobertura, falsos positivos e contrato ainda não resolvidos).

**Origem e decisão (2026-10-05).** Em caso observado de GeneXus 18 .NET com PostgreSQL/Npgsql 8.0.3, `new()` de BC dentro de `For each`, sem acesso ao banco visível no corpo, disparou consulta na inicialização do BC com o leitor da navegação ainda aberto. A precaução manual está em [xpz-builder/SKILL.md](xpz-builder/SKILL.md#bc-construction-inside-for-each--postgresqlnet-precaution). O usuário aprovou manter a eventual validação mecânica apenas como ideia; não há detector implementado nem novo bloqueio de empacotamento nesta frente.

**Direção candidata.** Detectar `new()` de variável declarada como `bc:` dentro de `For each`, sem acesso ao banco reconhecível no corpo, incluindo alterações que removam esse acesso de um laço existente. A análise deve abranger `Source` e `Events`, conforme o tipo de objeto, e declarar o contexto PostgreSQL/.NET. Não generalizar a falha para outros provedores ou geradores nem refatorar laços funcionais `new()` + `Load()` apenas por esse sinal.

**Limites e custo.** Uma busca por regex não basta: é necessário resolver a tipagem da variável, ignorar comentários e literais, delimitar laços aninhados e avaliar chamadas de procedures e sub-rotinas. A presença textual de uma chamada não prova acesso ao banco nem proteção do cursor. O comportamento de buffering com `hasNested=true` foi reportado naquele caso, sem fonte rastreável publicamente; a regra interna de detecção do gerador permanece inferência. Custo estimado qualitativamente: moderado para alerta com cobertura limitada e explícita; maior para uma validação bloqueante que pretenda provar segurança.

**Decisões pendentes.** Definir reconhecimento de acessos diretos e indiretos, tratamento de extração incompleta e contexto de destino desconhecido, recorte pelo delta e casos de teste que distingam BC de SDT comum, laços aninhados e chamadas sem acesso ao banco. Se retomada, a recomendação inicial é um detector consultivo separado, sem ampliar o contrato de 9-BC (`Test-GeneXusBCDependency.ps1`), que hoje verifica dependências e habilitação como BC, não comportamento de cursores.

## URGENTE — Gate consultivo de eixos vizinhos para bloqueio/validação nova

- **Importância** — alta (o modo de falha se materializou **três vezes numa única frente**, em 2026-09-04, e as três passaram pela pré-push formal sem serem vistas; as três foram achadas por revisão externa depois).
- **Maturidade** — pesquisa feita (o sinal a detectar está definido e é textual no diff; falta desenhar o recorte de falso-positivo e o formato do veredito exigido).

**O modo de falha.** Uma frente introduz bloqueio novo, fecha o caminho que motivou a correção e deixa aberto um caminho **irmão** pelo qual o mesmo defeito ainda chega. Casos medidos na frente de 2026-09-04, todos com a pré-push mecânica em `pass` e a fase semântica executada:

- contrato de chave de harness Cursor imposto no **escritor** (`Set-`) e ausente no **leitor** (`Resolve-`) — arquivo editado à mão contornava;
- gate `native-machine-scope-forbidden` fechando o eixo `-Scope machine` e deixando aberto o eixo `-Orchestrator` divergente (medido: nativo `cursor/grok-4` gravado sob `claude-code` com `written:1`);
- projeção de `recoveredAfterTimeout` correta em `public` e silenciosamente falsa em `kb-sensitive`.

**Por que os gates de propagação e enumeração não pegam.** `Test-PrePushNewTokenPropagation.ps1` procura propagação de **termo** por transição co-localizada; um motivo de recusa novo não gera par, e o eixo vizinho normalmente **não menciona** o termo novo — é justamente o caminho que ficou sem a regra. Os gates de paridade de enumeração (gates e backends, ver a tabela de scripts do orquestrador no `13`) derivam conjuntos **fechados** conhecidos; «eixos que alcançam este estado» não é conjunto enumerável a priori.

**Direção proposta.** Gate consultivo que detecte no diff do intervalo a introdução de recusa/validação — `Stop-WithReason -Reason '<novo>'`, `throw "BLOCK: …"`, `ValidateSet`/`ValidateRange` novo, predicado `Test-*` usado em ramo de bloqueio — e emita `agentWarning` exigindo o **veredito por eixo** que a regra do `13` (§5, «Gate novo exige enumerar os eixos vizinhos») já tornou obrigatório. O gate não decide: obriga o relatório a se pronunciar, como o `nonProseVerdictRequired` já faz para candidatas não-prosa.

**Decisões em aberto.** (a) Recorte de falso-positivo — refatoração que só move um `Stop-WithReason` de arquivo não é gate novo; comparar por motivo (`-Reason`) e não por linha. (b) Se o veredito por eixo entra em campo estruturado próprio (`neighborAxisVerdictRequired`) ou só em `agentSemanticChecklist`. (c) Se o gate tenta **sugerir** eixos (procurando o mesmo predicado em motores pares) ou apenas exige a enumeração manual.

**Registro da regra (já feito):** `13-revisao-pre-push.md` §5 e espelho no `08-guia-para-agente-gpt.md`. Este item é a mecanização dela.

**Adendo — lembrete implementado em 2026-10-08, detector pendente.** O orquestrador agora inclui uma instrução fixa em `agentSemanticChecklist` que destaca a obrigação manual do `13` §5; não detecta irmãos, valida o relato ou demonstra eficácia. Os três incidentes acima antecedem o registro da regra em `dc85f04`; sua primeira aplicação encontrou três adapters irmãos sem faixa de `TimeoutSec` (ver `historico/IdeiasImplementadas_202609.md`, «Primeira aplicacao da regra de eixos vizinhos na pre-push»). Nas evidências consultadas nesta frente, não foi demonstrada falha posterior dessa regra manual. O caso histórico de projeção de `recoveredAfterTimeout` não ganha cobertura específica pelo lembrete quando a correção é isolada de projeção; se a frente também introduzir bloqueio, recusa ou validação, aplica-se o gatilho vigente, incluindo os caminhos de sensibilidade pertinentes. Regra inaplicável admite indicação sucinta; regra aplicável sem irmão encontrado exige conclusão justificada após análise.

O detector continua não implementado e pendente como hipótese adiada a nova evidência, com as decisões acima em aberto. Preservam-se título, importância (impacto histórico) e maturidade; recalibração desses campos exige decisão humana separada. O adendo contextualiza a cronologia e delimita o lembrete, sem encerrar a pendência. Omissão comprovada apesar do lembrete ou ruído recorrente pode motivar nova discussão do detector com evidências dos relatos normais de frentes reais, sem métricas automáticas nem compromisso de implementação.

## Centralizar a fonte de verdade do conjunto de backends/adapters (três níveis)

- **Importância** — média (o modo de falha já se materializou **nove vezes numa única frente**, em três classes distintas, e é invisível para os gates atuais).
- **Maturidade** — ideia (o **nível 1** foi aplicado em 2026-08-06 e o **nível 3** em 2026-08-19; o **nível 2** segue aberto, pois falta decidir onde o ponteiro não se aplica; a pendência de marcadores de 2026-11-16 aguarda decisão humana — ver abaixo). A pendência de marcadores já é entrada própria (ver «Marcadores `backend-parity: ignore` sobre contrato vivo»). Esta entrada ainda tem dois assuntos, nível 2 (ideia) e limite do parser (ideia, baixa importância), com maturidade própria cada um; a divisão restante fica a critério de quem for implementar. Não classificar como «pronta para implementar».

**Motivação medida (2026-08-06, frente do 6º backend Antigravity).** Ao inserir um backend novo, nove enumerações ficaram para trás, em **três classes** que exigem defesas diferentes:

- **(i) listas de nomes** — `09` (ponteiro do dossiê), `999` (varredura do Achado D, frente de migração stdin, frente de contrato tipado) + a referência cruzada quebrada pela própria correção;
- **(ii) listas de scripts** — enumerações de adapters/resolvedores em prosa;
- **(iii) contagens numéricas** — «nos **quatro** não-opencode», «nos **6** adapters», «os **2** argument-based».

Oito das nove foram achadas **depois** da pré-push formal: por revisão externa e pelas varreduras que ela provocou.

**Por que os gates atuais não pegam.** O `Test-PrePushNewTokenPropagation.ps1` procura o termo **novo** (`Antigravity`) em vizinhança do termo introduzido; a linha defasada **não contém** o termo novo — é justamente por isso que está defasada. A classe (iii) é ainda pior: **nenhuma busca por nome de backend a encontra**, porque a palavra «quatro» não contém «Antigravity». Só uma busca por contagem a acha, e ela não existia.

**Direção decidida (usuário, 2026-08-06): centralizar a fonte de verdade em vez de multiplicar listas.** A política já existia em parte — vários pontos do `02` e do `15` trazem «dono normativo: `xpz-llm-delegate/SKILL.md` — não duplicar aqui», e os commits `0711394`, `1f661ce` e `bb22400` desta frente já converteram enumerações em ponteiro. Os gaps de 2026-08-06 são exatamente os lugares onde isso **não** foi feito. Três níveis, do mais barato ao mais caro:

**Nível 1 — eliminar contagens numéricas (FEITO em 2026-08-06).** Aplicado em 2026-08-06; detalhe em `historico/IdeiasImplementadas_202608.md`.

Regra derivada: **não introduzir contagem de backends/adapters em prosa; referir a lista.** Fora do escopo por serem registro imutável: `CHANGELOG`, `historico/` e documentos de design congelados (ex.: `opencode-reviewer-ro-least-privilege-design.md`, que fala de «4 backends» porque eram quatro quando foi escrito).

**Nível 2 — ponteiro onde é duplicação pura (ABERTO).** Seguir o que `0711394` já fez, caso a caso. A decisão em aberto é **onde não se aplica**: nem toda lista é duplicação. O `09` é inventário público — enumerar é a razão de existir dele; comentários de código precisam ser autocontidos (um comentário «ver `SKILL.md`» é pior para quem lê o script); e `13`/`14` **não** repetem a lista da skill, elas a **recortam por outro eixo** (`git-capable` vs `semantic-only`, `argv-limited` vs `stdin-dossier-capable`) — esse recorte é conhecimento da pré-push, não da skill. Distinção que governa a triagem: **enumeração normativa** (define o conjunto — deve ter dono único) vs **enumeração derivada** (aplica o conjunto a um eixo — legítima, mas precisa do nível 3).

**Nível 3 — gate de paridade de enumeração de backends:** aplicado em 2026-08-19. O gate consultivo está em `scripts/Test-PrePushBackendEnumerationParity.ps1`; o detalhe da execução está em `historico/IdeiasImplementadas_202608.md`. O limite do parser e a pendência de marcadores (abaixo) seguem abertos.

- **Limite conhecido / melhoria futura do parser (ocorrências dentro de crases):**
  - **Importância** — baixa (limite conhecido inofensivo no acervo atual).
  - **Maturidade** — ideia / backlog futuro.
  - **Diagnóstico:** O regex de detecção do marcador em `scripts/Test-PrePushBackendEnumerationParity.ps1` avalia a linha textual bruta, casando o padrão mesmo quando contido estritamente dentro de spans de código inline (entre crases, ex.: `` `<!-- backend-parity: ignore -->` ``). Verificado em 2026-12-03: nas cinco linhas em que o marcador aparece só dentro de crases (em `08`, `13` e `999`), nenhuma unidade do scanner contém termo de backend; no acervo atual isso não mascara findings reais, mas constitui vetor teórico de silenciamento acidental se uma citação em prosa ocorrer em unidade que contenha enumeração parcial real de backends.
  - **Direção futura:** Refinar o extrator em `Test-PrePushBackendEnumerationParity.ps1` para ignorar correspondências contidas dentro de delimitadores de código inline (spans de crases) antes de classificar `$hasIgnore`.
- **Pendência (2026-11-16): marcadores `backend-parity: ignore` sobre contrato vivo (ABERTO)** — virou entrada própria no 999: «Marcadores `backend-parity: ignore` sobre contrato vivo — decisão de triagem ou reescrita».

**Relacionado:**
- `scripts/Test-PrePushGateEnumerationParity.ps1` (padrão a espelhar)
- `scripts/Test-PrePushNewTokenPropagation.ps1` (o gate cego a este caso)
- A entrada «Registro de backend novo na `xpz-llm-delegate`» (resolvida em 2026-08-19; ver [historico/IdeiasImplementadas_202608.md](historico/IdeiasImplementadas_202608.md)). O destino operacional do Gemini CLI (#5) nesta máquina foi descartado em `998-ideias-descartadas-e-porque.md` (família `google` via Antigravity). Isso **não** é gap da skill ainda listar o #5 no inventário.

## Marcadores `backend-parity: ignore` sobre contrato vivo — decisão de triagem ou reescrita — 2026-11-16

- **Importância** — média (o `13` §2 reserva o marcador a conteúdo fechado; em contrato vivo ele silencia o gate sem registro).
- **Maturidade** — decisão humana pendente. Tarefa grande: deve ser feita em sessão própria.

**Contexto.** O gate de paridade de backends (nível 3 da entrada «Centralizar a fonte de verdade», aplicado em 2026-08-19) procura enumerações parciais de backends na documentação. O marcador `<!-- backend-parity: ignore -->` declara um recorte intencional. A regra do `13` §2 o limita a conteúdo fechado por natureza: nota de medição datada, registro de incidente ou comparação entre backends específicos.

**Achado (2026-11-16).** Medição por remoção dos marcadores em cópia do `HEAD` (o repositório não foi alterado): 42 achados novos. Doze são trechos normativos vivos: `08-guia-para-agente-gpt.md:237`; `09-inventario-e-rastreabilidade-publica.md:208-209`; `15-revisao-por-pares.md:78, 80, 81`; `xpz-llm-delegate/SKILL.md:25, 352, 358, 417, 445, 1115`. Os outros 30 estão no backlog `999` e em registros de design congelados. Três marcadores não têm efeito e podem sair sem novo achado: `xpz-llm-delegate/SKILL.md:971` e `14-revisao-pre-push-reforcada.md:40, 69`. As linhas são as do registro de 2026-11-16 e podem ter mudado. Não é contradição, e sim outro vetor: o «Limite conhecido» da entrada «Centralizar» (item «Limite conhecido / melhoria futura do parser (ocorrências dentro de crases)») trata só marcadores dentro de crases; esta pendência trata marcadores em trechos de contrato vivo.

**Opções.**
1. Triar cada unidade viva como `live-contract` em `scripts/PrePushEnumerationTriage.json`, com os membros exatos e justificativa. Conforme o `13` §2, a validade fica limitada ao conjunto canônico registrado e expira quando ele muda.
2. Reescrever cada trecho sem enumeração parcial de backends, referindo a lista canônica.

Remover os três marcadores sem efeito.

**Relacionado.** Entrada «Centralizar a fonte de verdade do conjunto de backends/adapters (três níveis)»; `13-revisao-pre-push.md` §2; `scripts/Test-PrePushBackendEnumerationParity.ps1`; `scripts/PrePushEnumerationTriage.json`.

## Evolução futura de fidelidade textual em XML GeneXus antes do empacotamento

- **Importância** — média (a primeira proteção bloqueia o churn global forte observado, mas ainda há falsos negativos conscientes).
- **Maturidade** — pesquisa feita (escopo inicial implementado de forma enxuta; sobras deliberadas devem ser retomadas só com caso real ou decisão explícita).

A primeira implementação cobre `New-XpzImportPackage.ps1` via 9-FD: detecção de remoção forte de trailing whitespace herdado contra baseline por GUID único. O foco desta entrada é whitespace/EOL/diff textual, sem duplicar a ideia já existente de mojibake/UTF-8 por bytes.

Pendências deliberadas: levar detector textual para `Build-GeneXusImportFileEnvelope.ps1`; detectar trailing whitespace introduzido em arquivo novo/adicionado da frente usando baseline por GUID quando existir; avaliar bloqueio independente de flip de EOL, reindentação global e calibração de limites por fixtures reais.

## Follow-up do override de catálogo XPZ: auditor simétrico de wrappers e `-AllowRedundant`

- **Importância** — média (a frente atual bloqueia redundancia no registro e classifica lembretes, mas ainda falta auditoria dedicada de clones locais antigos e não há modo consciente para registrar redundante).
- **Maturidade** — pesquisa feita (decisões adiadas no plano v17).

Pendências deliberadamente fora da implementação do plano v17: avaliar `-AllowRedundant` no `Register-GeneXusObjectTypeCatalogOverride.ps1` somente se surgir caso real justificável; e implementar detector em `Test-XpzWrapperInventory.ps1` para apontar wrappers locais que ainda tratam qualquer override como `REMINDER_REQUIRED` ou não leem `noticeRequired`/listas `redundantTypeNames`/`divergentTypeNames`.

## Closeout pendente da revisão por pares — frente de contexto MSBuild (Export/Import/Preview/OpenHeadless)

- **Importância** — baixa (bookkeeping metodológico; não afeta código nem KB).
- **Maturidade** — implementação concluída em 2026-10-12; faltam o registro de fechamento e a decisão sobre o eixo vizinho.

A implementação da frente (Get -> Set -> Get, contexto de abertura, classificador de exit por cadeia, `status` reservado/emitido no catálogo) foi concluída e registrada em `historico/IdeiasImplementadas_202610.md`. Ficaram **pendentes**: (a) o closeout da revisão por pares (`Resolve-LlmDelegatePeerReviewCloseout.ps1`) com `-VNextState resubmissionDeclinedByHuman` (`-RoundId`, `-ResubmissionDeclinedBy` e `-ResubmissionDeclineReason "prova transferida para implementacao/self-test"`); (b) a decisão deliberada sobre o eixo vizinho `Test-GeneXusKbConsistency.ps1` — lê o contexto só após os `Set`, não detecta `Set` falho nem emite essa mensagem; incluí-lo exige decidir se deve bloquear nesse caso (deixado fora do escopo desta frente); o mesmo vale para `Get-GeneXusKbProperty.ps1`, que gera `Set` sem leitura `GetActive*` e não detecta `Set` falho (bloqueio genérico, exit `20`) — a decisão de bloquear deve ser tomada para os dois em conjunto. Ledger da rodada: `Temp\revisao-por-pares\plan-msbuild-contexto-20261012*` (v1..v6). Tratar em conversa dedicada: pode exigir reconstruir o envelope schema 3 do `Resolve-` do início da rodada (`preferenceSource=orchestrator`, `effectivePreferredPath=%LOCALAPPDATA%\xpz-llm-delegate\preferred-reviewers.opencode.json`) e os estados finais dos revisores preferidos antes de sair `closeoutReady=true`. A rodada segue "estável, não convergida".

## Avaliar contrato v2/finalizador compartilhado para wrappers MSBuild GeneXus

- **Importância** — média (risco real de regressão e duplicação em pós-processamento de wrappers, mas a Fase 0 cobre a dor atual sem precisar desta arquitetura).
- **Maturidade** — ideia (motivação e riscos mapeados; desenho deve ser refeito como frente própria depois da Fase 0, sem herdar automaticamente a pilha de planos temporários).

Ideia futura: avaliar se os wrappers MSBuild GeneXus (`Invoke-GeneXusKbBuildAll.ps1`, `Invoke-GeneXusKbSpecifyGenerate.ps1` e consumidores relacionados) devem ganhar contrato de resultado v2/finalizador compartilhado para reduzir duplicação, centralizar serialização JSON stdout/`LogPath`, preservar `watcherContext`/timing e endurecer falhas de pós-processamento.

Não faz parte da correção atual/Fase 0. A Fase 0 deve sanar o incidente estreito observado: build operacional limpo com ruído conhecido em stderr não pode virar JSON degradado por variável não inicializada.

Adendo de retomada (2026-07-23, revisão do PR #2 `fix: refine build post-processing classification`): a frente v2/finalizador também deve absorver os follow-ups de cobertura que ficaram fora do aceite do PR. Subcasos concretos:

- confirmar paridade explícita de `Invoke-GeneXusKbSpecifyGenerate.ps1` frente ao filtro de ruído em `stderr` e à extração/classificação de eventos pós-build, não só por leitura de implementação compartilhada;
- coletar, quando houver KB disponível, evidência empírica de `.NET Framework` com build limpo e sem rebaixamento por pós-build real não registrado.

Detalhes e critérios para retomada: [`msbuild-result-contract-v2-finalizador-compartilhado.md`](msbuild-result-contract-v2-finalizador-compartilhado.md).

## Deploy disparado pelo pós-build mesmo com falha de compilação — opção B (tirar o deploy do pós-build)

- **Importância** — alta (risco de dano efetivo: o `.bat` de deploy é lançado pelo `PostBuild-Gx.bat` dentro do pós-build, antes de o wrapper classificar o resultado do BuildAll; em 2026-10-24 houve duas falhas reais de compilação com o argumento de deploy presente).
- **Maturidade** — ideia (decisão de desenho em aberto: onde disparar o deploy; mexe nos Build Events dos ambientes e no fluxo de deploy do usuário, por isso é frente própria).

**Contexto.** Na frente de Categoria B de 2026-10-25, a opção A foi adotada: o fluxo do pós-build foi mantido e o risco foi registrado. Esta entrada guarda a opção B como pendência.

**Opção B.** Remover o argumento de deploy do Build Event de cada ambiente e disparar o deploy por passo separado, somente depois da classificação do wrapper (`compilou limpo` ou dispensa da Categoria B). Efeito: o deploy deixa de depender do resultado do pós-build.

**Evidência.** `Build.2026-10-24.log` do IDE, em torno das linhas 78-91 e 154-167: falha de compilação (`error CS0019` em um `.cs` gerado, seguido de `Failed: DeveloperMenu Compilation` e `Failed: Build All`), e logo depois `Fix-GxNegativeDomainKeys` e `Verify-GxJs` com `invalidos: 0`, e `call PostBuild-Gx.bat` com o `.bat` de deploy como terceiro argumento. Não foi possível confirmar pelos arquivos locais se a cópia para a pasta de deploy ocorreu; a conclusão depende dessa confirmação.

**Alternativa descartada para esta frente.** Fazer o `.bat` de deploy esperar, com tempo limite, um arquivo gravado pelo wrapper. Foi considerada e não recomendada: depende de tempo limite e de o wrapper sempre gravar o arquivo.

**Retomada.** Decidir a opção B em sessão própria, com o responsável pelo deploy, antes de qualquer mudança nos Build Events ou no `.bat` de deploy. Nenhuma ação automática.

## Classificador MSBuild do BuildAll lê só `error :` no stdout/stderr — erros com código e ruído GAM

- **Importância** — média (falso positivo possível: `NuGet.targets(...): error :` sob a pasta de plataformas GAM, que é ruído conhecido, conta como erro e pode produzir exit 48; falso negativo: `error CSxxxx:` e `error MSBxxxx:` não são contados. O `msBuildExitCode` diferente de zero cobre a maioria das falhas reais, por isso o efeito é limitado).
- **Maturidade** — ideia (decisão de desenho em aberto: corrigir o classificador geral, que também serve export, import e preview, ou só o caminho do BuildAll; qualquer correção geral exige testes nas quatro rotas).

**Contexto.** Registrado em 2026-10-25, durante a frente de Categoria B. Foi adotada a opção de só registrar: o classificador não foi alterado nessa frente. Em 2026-10-26 a redação foi alinhada ao código (escopo stdout+stderr e interação com a dispensa do compressor).

**Estado observado (leitura do código, não de log).**

- `scripts/Read-MsBuildImportSignals.ps1`, função `Get-ErrorLines`, conta apenas linhas que casam com `error\s*:`. Linhas com código de erro, como `error CS0019:` ou `error MSB3491:`, não casam.
- No estágio de build/import/preview, o mesmo script aplica `Get-ErrorLines` a **stdout e stderr**; `Invoke-GeneXusKbBuildAll.ps1` consome essa lista como `buildErrors`. O filtro de ruído GAM (`scripts/GeneXusMsBuildGamPlatformsSupport.ps1`) limpa a exibição e, desde a correção de 2026-11-28 (commit `a06d86b`), também remove as linhas GAM de `buildErrors` em BuildAll e SpecifyGenerate. Export, import e preview ainda não passam por essa remoção.
- A mesma função serve export, import e preview. Uma correção geral muda o resultado dessas três rotas, além do BuildAll.

**Efeitos.**

- Falso positivo possível em export, import e preview: uma linha `NuGet.targets(...): error :` sob a pasta de plataformas GAM, que é ruído conhecido, conta como erro e pode produzir exit 48. Em BuildAll e SpecifyGenerate o filtro GAM já a retira de `buildErrors`/`specifyErrors`.
- Falso negativo: erros com código não contam. A classificação só ocorre com `msBuildExitCode` igual a zero, então o efeito é limitado, mas não é zero.

**Interação com a dispensa da Categoria B (compressor).** Corrigido em 2026-12-24: desde o commit `a06d86b`, a linha `NuGet.targets(...): error :` sob GAM não entra em `buildErrors`, mas a regra de dispensa ainda a recusava por conta própria. A regra passou a aceitar o ruído GAM já filtrado e a conferir a contagem do classificador: se a linha continuar contada como erro, a dispensa é recusada. Esta ideia não depende mais do compressor; resta o classificador em export, import e preview e os erros com código.

**Retomada.** Decidir entre corrigir o classificador geral, com testes de BuildAll, export, import e preview, ou corrigir só o caminho do BuildAll. Nenhuma ação automática.

## Acesso negado ao gravar sob a pasta de plataformas GAM no BuildAll — tentar vencer a autorização de cópia

- **Importância** — baixa para a classificação do BuildAll (já tratado como ruído conhecido e sem perigo); média se a meta for eliminar o ruído na origem.
- **Maturidade** — ideia (investigação de causa já feita: falta de autorização de acesso para copiar/gravar sob a pasta de plataformas GAM da instalação GeneXus; não é falha funcional do GAM a reabrir nesta frente).

**Contexto.** Registrado em 2026-10-25, na revisão da frente de Categoria B / compressor de estáticos. Nos logs do wrapper (ambiente .NET Core + PostgreSQL) aparece linha de erro MSBuild de acesso negado ao gravar sob `Library\GAM\Platforms\...`. O filtro de ruído GAM e a regra de dispensa do compressor tratam essa linha como ruído estrutural. O mantenedor confirmou: não investigar de novo o GAM por suspeita de problema interno; no máximo, em sessão dedicada futura, tentar resolver de vez a falta de autorização de cópia/gravação.

**Retomada.** Sessão própria: identificar o principal (conta do processo MSBuild/agente, ACL da pasta de plataformas GAM, política de UAC/antivirus) e testar um contorno permanente (permissão, exclusão de pasta de build intermediária, ou outro meio seguro). Enquanto isso não existir, manter o tratamento como ruído conhecido. Nenhuma ação automática nesta frente.

## Envelope: `<Attributes>` ao lado de `<Object>` e segundo `<Objects>` não são validados — 2026-12-23

- **Importância** — média (pacote com objetos e bloco `<Attributes>` malformado, ou com `<Objects>` repetido, sai como apto; o erro só apareceria na task `Import`, com efeito não medido).
- **Maturidade** — ideia (comportamento reproduzido com pacote sintético; falta medir exports reais antes de endurecer).

**Contexto.** Na revisão pré-push de 2026-12-23, `Test-GeneXusImportFileEnvelope.ps1` e `validate_envelope` (`New-XpzImportPackage.py`) aprovaram um pacote com `<Object>` válido e `<Attributes>` contendo texto solto e elemento inválido: o conteúdo de `<Attributes>` só é conferido quando `<Objects>` está vazio. Os dois também aprovaram um segundo bloco `<Objects>`. Não há divergência entre eles; a lacuna é comum.

**Retomada.** Conferir em exports reais da IDE que formas de `<Attributes>` acompanham objetos (GUID, nome, blocos repetidos). Só então decidir se a validação passa a valer sempre, e se cada achado bloqueia ou apenas avisa. Aplicar nos dois validadores e ampliar o caso 24 de `Test-NewXpzImportPackageDriftSelfTest.ps1`, que compara os códigos de ambos sobre os mesmos arquivos.

## Inventário de quem lê só o exit do BuildAll (heurística em `Test-XpzWrapperInventory.ps1`)

- **Importância** — média (a frente de Categoria B altera o significado de “roundtrip ok” quando o BuildAll sai com exit 0 e status pendente; quem lê só o exit code vê sucesso — na rota import+build e em chamada direta ao BuildAll).
- **Maturidade** — ideia (o inventário já sinaliza `roundtrip_exit_only_without_status` para quem cita `Invoke-GeneXusXpzImportThenBuild` sem `roundtripStatus`; falta a heurística simétrica para quem chama só `Invoke-GeneXusKbBuildAll`).

**Contexto.** Registrado em 2026-10-25, na revisão da mesma frente. O teste de integração do integrador, que também estava nesta entrada, foi entregue em 2026-12-24 (ver `historico/IdeiasImplementadas_202612.md`). Em 2026-10-26, painel pré-push reforçado (Haiku) apontou o eixo de lockstep ainda aberto: o check de inventário cobre o consumidor canônico `ImportThenBuild`, mas **não** há molde/heurística para scripts locais que invocam `Invoke-GeneXusKbBuildAll.ps1` e tratam sucesso só pelo exit (sem ler `status`/JSON equivalente). Não houve consumidor auditável real apontado naquela rodada — a lacuna é de cobertura do gate, não de wrapper defasado já visto.

**Retomada.** Em sessão própria, avaliar heurística em `Test-XpzWrapperInventory.ps1` (mesmo espírito de `roundtrip_exit_only_without_status`) para texto local que chama `Invoke-GeneXusKbBuildAll` e só olha exit/`LASTEXITCODE` sem token de `status` (ou campo equivalente do JSON). Se não houver molde canônico nem caso real em pasta paralela, registrar explicitamente o adiamento até surgir consumidor/molde — não inventar wrapper hipotético só para fechar o check. Remissão: [Follow-up: versão-de-contrato confrontável + gate consultivo de lockstep](#follow-up-versão-de-contrato-confrontável--gate-consultivo-de-lockstep-etapa-2-da-auditoria-de-drift-de-consumo).

Nenhuma ação automática nesta frente.

## Registrar evidência detalhada do ruído `g_service_worker`/`obj`

- **Importância** — média (o filtro já é fechado e preserva pares cruzados, mas a documentação não deve tratar o par como empiricamente provado sem registrar KB, versão, data e ocorrência observada).
- **Maturidade** — pesquisa feita (padrão já isolado no helper e coberto por self-test; falta anexar evidência operacional concreta em frente própria).

Coletar e registrar evidência empírica do ruído `context [/g_service_worker] N:N attribute obj isn't defined` em KB Java/Tomcat: KB/environment, versão GeneXus, data, quantidade/posição das linhas, stdout de sucesso e confirmação de que pares cruzados continuam stderr real. Até esse registro existir, a documentação deve descrever o par como observado/conhecido, não como "provado" no mesmo nível do par `anonymous`/`component`.

## Wrapper local opcional para pacote a partir de delta Git do acervo

- **Importância** — média (gap real com workaround manual: identificar o ultimo push, separar XML importavel de metadado local, abrir frente, copiar do acervo, resolver `lastUpdate`/9-FD, empacotar e inventariar).
- **Maturidade** — pesquisa feita (direção técnica delimitada; falta decisão explícita antes de criar molde opcional, script compartilhado ou ampliar cobertura de tipos).

Caso real motivador: numa pasta paralela de KB, o pedido "gere um pacote do que entrou no último push" terminou em pacote de um `WebPanel` (`wpProcessaArquivoDeTransacaoDePagamento`). O fluxo manual confirmou que a metodologia existente já cobre quase tudo: `New-GeneXusXpzFront.ps1`, `Copy-GeneXusAcervoToFront.ps1`, gate 9-FD, `Set-GeneXusXmlLastUpdate.ps1` quando necessário, `New-XpzImportPackage.ps1` e inventário pós-build do pacote.

Decisão registrada: não criar uma nova metodologia paralela nem um orquestrador compartilhado que replique o WORKFLOW do `xpz-builder`. Se a ideia for retomada, a forma candidata deve ser um wrapper local opcional em `xpz-kb-parallel-setup/examples/`, que derive `Object` XMLs alterados em `ObjetosDaKbEmXml` por intervalo Git, exija working tree limpa, bloqueie deletes/metadados/raízes não-`Object`, abra ou retome frente via wrapper local, semeie por GUID com `Copy-*KbAcervoToFront.ps1` e delegue o pacote a `New-*KbImportPackage.ps1`.

Follow-ups antes de promover:

- validar em uma segunda pasta paralela real se o default `HEAD~1..HEAD` cobre bem "último push" ou se o wrapper deve preferir `origin/main@{1}..origin/main`/range explícito no fluxo local;
- decidir se `Attribute` e outros roots importáveis devem entrar no wrapper ou permanecer bloqueados para empacotamento manual guiado por `xpz-builder`;
- decidir se o wrapper deve ser apenas exemplo opcional ou entrar como wrapper recomendado no inventário de setup;
- se virar script compartilhado, atualizar `09`, `CHANGELOG`, self-tests e paridade com `xpz-builder`/`xpz-kb-parallel-setup`.

## Drift de tipagem entre delta empacotado e snapshot oficial — fases residuais

- **Importância** — alta para o falso-negativo original; Fase 1 (`Object/@type`) e recortes da Fase 2 (`Attribute` e `Domain`) implementados, com cobertura funcional ainda incompleta.
- **Maturidade** — Fase 1, o recorte de Attribute e a comparação estrutural de Domain implementados e cobertos por self-tests; SDT/Item, Variable e drift entre objetos continuam pendentes.

Fase 1 implementada: proteção determinística contra delta de frente que tenha o mesmo `guid` do acervo oficial, ambos com `Object/@type` não vazio após `Trim()`, mas tipos normalizados divergentes. O contrato público novo usa `objectGuid` normalizado, `acervoPath`/`candidateAcervoPaths`, `acervoObjectType*` e `message`; acervo com GUID duplicado gera `front-object-type-drift-ambiguous-acervo` informativo.

Fase 2 parcial implementada para `Attribute` top-level: o 9-FD compara, por GUID canônico único (`D`/`{D}`/`UPPER`/`N` normalizados para `D` minúsculo, com fallback textual apenas para string não parseável), `ATTCUSTOMTYPE`, `idBasedOn`, `Length`, `Decimals`, `AttMaxLen`, `AttAvgLen`, `AttCollection`, `Signed` e `idDATEFORMAT`. Mudança de tipo ou outro campo estrutural, redução de `Length`/`AttMaxLen` e aumento sem solicitação explícita do usuário nessa execução bloqueiam antes do motor Python; exceção pontual estreita apenas para reponteio exato `Domain:X` → `Domain:Y` em `idBasedOn` (GUID canônico válido não zero) via `-ApprovedAttributeChangesPath` (JSON UTF-8 sem BOM, `kind=attribute-drift-approvals`, `schemaVersion=1`, restrito ao conjunto `Folder`; `front-attribute-change-approved` informativo; inválido ou sem correspondência bloqueia inclusive em frente vazia). Aumento numérico continua aceito apenas com a tupla exata `-ApprovedAttributeSizeGrowth <GUID>|<campo>|<valor-acervo>|<valor-frente>`; o finding autorizado é informativo, e aprovações inválidas ou sem correspondência também bloqueiam. XML sob `Attribute` no acervo que seja ilegível, tenha raiz inesperada ou não tenha GUID gera `front-attribute-acervo-unreadable`, bloqueia e lista `untrustedAcervoPaths`. `front-only-new-attribute` sem GUID correspondente no acervo é reportado como novo, sem comparação de baseline. Os self-tests simulam `bas:Numeric` → `bas:VarChar` (inclusive em `D` vs `{D}`), ambiguidade `D`+`{D}`, `SizeGrowth` com `{D}` e reponteio `idBasedOn` aprovado/bloqueado antes do empacotamento.

Fase 2 também cobre `Domain` autônomo: o 9-FD compara atributos de raiz e propriedades em `Object/Properties` e `Object/Part/Properties` contra o mesmo GUID na pasta direta `Domain/`, preservando os estados ausente/vazio/valor e `Part/@type`. Campos condicionais e enumerações só passam com aprovação exata em `-ApprovedDomainChangesPath` (JSON UTF-8 sem BOM, `kind=domain-drift-approvals`, `schemaVersion=1`); reduções de `Length`/`AttMaxLen`, campos destrutivos, identidade ambígua, varredura incompleta e entrada de Domain ilegível, não resolvida ou sem raiz (`domain-input-unreadable`, no modo explícito e na rota por pasta da frente) bloqueiam. `New-XpzImportPackage.ps1` executa o gate antes do motor Python, e `Build-GeneXusImportFileEnvelope.ps1` faz o pré-gate antes de tocar no envelope existente, inclusive com `-SkipGate`/`-Force`. A aprovação corresponde ao delta XML; não prova referências, SQL/DBMS, importação, Rebuild All, build ou runtime. A cobertura é sintética e não representa importação real. O recorte concluído está registrado no [histórico de outubro](historico/IdeiasImplementadas_202610.md#proteção-determinística-contra-drift--objecttype-attribute-e-domain); esta entrada mantém as fases residuais.

Fica pendente:

- Fase 2 residual: assinatura de tipo funcional para `SDT/Item` e `Variable`.
- Fase 3: drift interno/intra-pacote e `parm(...)` versus variáveis/assinaturas.
- Endurecer chamada direta a `New-XpzImportPackage.py`, se varredura de consumidores diretos indicar que a quebra de compatibilidade é aceitável.
- Avaliar se o finding `front-object-type-drift-skip` em `Copy-GeneXusAcervoToFront.ps1` deve aderir ao contrato público novo de drift de tipo (`acervoPath`/`candidateAcervoPaths`/`message`) ou permanecer com contrato próprio do fluxo de cópia temporal/seed. Hoje ele bloqueia autocópia corretamente; a pendência é de consistência de contrato e diagnóstico, não de segurança imediata da Fase 1.
- Sanidade do acervo para XML ilegível, corrompido, sem raiz efetiva `Object` quando esperado, ou sem `guid` extraível.
- Decidir shape/tipo de elementos em `frontObjectTypeDrift.warnings` se algum warning nominal de type drift for proposto.
- Validação formal de formato GUID além de `Trim()` + não vazio.
- Reavaliar as entradas irmãs da pendência original, especialmente "Acervo conhecido no sanity..." e "Gate de dependências GeneXus...".

## Verificação empírica de claim factual na revisão (comportamento de runtime testado, não raciocinado)

- **Importância** — média (não é bug de produto; é lacuna de método que já deixou passar um erro factual em conteúdo pushado). Evita que um claim sobre comportamento de linguagem/API/ferramenta seja "convergido" por consenso de painel sem ninguém executar.
- **Maturidade** — ideia (direção clara; decisão de escopo em aberto — ver pergunta a resolver abaixo). Texto candidato esboçado, não redigido nos docs.

Incidente-origem (2026-07-02, frente Java/Tomcat Fase 1): a afirmação "o lookup `Get-GeneXusKbHostingKindSupportRecord` casa case-sensitive (`.Contains` sobre `[ordered]@{}`), com mismatch vs o `ArgumentCompleter` (`OrdinalIgnoreCase`)" nasceu num revisor e foi "confirmada" por **3 famílias** (anthropic/openai/ollama) ao longo de v1→v9 + pré-push reforçada — **ninguém testou**. Virou nota FALSA no design pushado (seção «Fases» de `java-tomcat-paridade-gerador-design.md`). Só o agente que gerou o handoff, rodando fresco com o código local, testou (`[ordered]@{'x'=1}.Contains('X')` → `True`; o lookup É case-insensitive) e pegou. Corrigido em `a1fa7e4`; a re-revisão exigiu que todos os revisores testassem `.Contains`.

Melhoria candidata: norma de **"verificação empírica de claim factual"** — quando uma objeção/afirmação depende do **comportamento de runtime** de linguagem/API/ferramenta (case-folding, coerção de tipo, `null` vs `''`, ordem de avaliação, exit code, etc.), não só do que o código *diz*, o revisor verifica por **execução** (comando de 1 linha), não por leitura; e o orquestrador **não conta "N revisores afirmaram o mesmo" como convergência** sobre um claim factual behavioral sem ao menos uma checagem empírica (consenso não substitui teste; suposição compartilhada não some com mais revisores da mesma família de suposição). É norma de disciplina, **não mecanizável** (nenhum `.ps1` detecta estaticamente uma prosa não-testada).

**PERGUNTA A RESOLVER (escopo da melhoria):** a norma entra **só na revisão pré-push** (`13-revisao-pre-push.md`, fase semântica que cada revisor executa; e `14` reforçada) **ou TAMBÉM na revisão por pares geral** (`15-revisao-por-pares.md`, a régua que vale para validação de plano/design/implementação)? O incidente ocorreu na revisão por pares da **implementação** (não na pré-push), o que aponta para o `15`; mas a pré-push é onde "executar a rotina" já é natural. Decidir: `13`(+`14`) só, `15` só, ou os dois — evitando duplicar a norma em dois lugares sem dono claro. Mexer no `15`/`13` é frente que merece o próprio tratamento (revisão por pares + pré-push reforçada).

**REFORÇO EMPÍRICO (2026-07-02, frente Java/Tomcat Fase 2 — a MESMA armadilha reincidiu):** na **pré-push reforçada** da Fase 2 (implementação), com o claim de case-folding já corrigido no design e travado por self-test obrigatório de `JAVA-TOMCAT`, **deepseek-v4-pro e kimi-k2.7-code** (2 vozes ollama, fase semântica) **reincidiram no erro exato da Fase 1**: ambas "confirmaram", raciocinando pela doc do **.NET puro** (`OrderedDictionary.Contains` usa `Object.Equals` Ordinal → case-sensitive), que o lookup seria case-SENSITIVE e que o comentário do código estaria "factualmente incorreto". É FALSO no PowerShell (`([ordered]@{'java-tomcat'=1}).Contains('JAVA-TOMCAT')` → `True`; o `[ordered]@{}` do PowerShell usa comparador case-insensitive, diferente do `OrderedDictionary` .NET default). Barrado por **dois guardas**: (1) o one-liner empírico; (2) o **self-test obrigatório** (`Test-GeneXusDeployBinHostingKindRoutingSelfTest.ps1` caso `JAVA-TOMCAT` + `Test-GeneXusRuntimeFreshnessHostingGuardSelfTest.ps1`), que asseram `JAVA-TOMCAT`→skip end-to-end — se o lookup fosse case-sensitive, esses testes FALHARIAM (não passariam verdes). **Contraprova a favor de documentar a norma:** `glm-5.2` (mesma família ollama, mesma sessão) **ACERTOU** — resolveu a nuance consultando o registro empírico deste `999` + os asserts dos self-tests, em vez de raciocinar pela doc. Ou seja, a disciplina, quando existe como referência escrita, funciona.

**Isto informa a PERGUNTA A RESOLVER:** o erro agora ocorreu na **fase semântica da pré-push** (Fase 2), tendo antes ocorrido na **revisão por pares da implementação** (Fase 1) → é **transversal**; aponta para a norma no `15` (régua geral, herdada por `13`/`14`), não só no `13`. **Ângulo novo (barato e forte) a incorporar:** além de "testar o claim uma vez", **travar o claim factual behavioral com um self-test** onde viável — foi o self-test obrigatório (não a checagem ad-hoc) que barrou a reincidência de revisores que não testaram; a norma deveria recomendar o self-test como **guarda durável**, não só a verificação pontual. (Crédito da insistência em tornar esse self-test obrigatório: Opus 4.8 + GPT-5.5 na revisão do plano da Fase 2, v7→v11.) **Handoff p/ outro agente:** editar `15` (e avaliar `13`/`14`) é doc-only mas é frente própria — apresentar proposta → triagem humana → pré-push reforçada antes de push; ver o incidente-origem (Fase 1, acima) + este reforço; o texto candidato da norma está esboçado no parágrafo "Melhoria candidata" acima.

## Avaliar rotas cegas adicionais por harness/modo

- **Importância** — baixa para o fluxo atual: o modo normal aceita o contexto do harness e não fica bloqueado pela ausência de prova genérica de cegueira. A pesquisa é relevante se o usuário pedir uma rota cega opcional para outro harness/modo.
- **Maturidade** — ideia. A matriz local de versões/capacidades foi medida em 2026-10-24 e está em `xpz-llm-delegate/SKILL.md`; somente Codex delegado com conteúdo `public` tem suporte implementado ao switch `-BlindReview`.

Investigar, para Claude Code, OpenCode, GitHub Copilot CLI, Gemini CLI, Antigravity CLI, Grok CLI (v1 sem modo cego; reavaliar se a matriz mudar) e subagente nativo, se existe uma forma de invocação explicitamente cega que possa ser verificada por recibo sem alegar que ele prova o contexto interno do modelo. Para Codex, distinguir o adapter delegado usado pelo dispatcher das outras formas de uso, como sessão desktop e chamada direta. Não inferir que desktop, CLI, adapter ou subagente do mesmo produto compartilham garantias. Qualquer ampliação continua opcional, precisa de pedido humano explícito e deve preservar a barreira atual de conteúdo `public` ou definir e revisar uma política própria antes de implementá-la.

Essa pesquisa não altera a regra vigente: pedido simples «execute a rotina pre push, sem push» usa somente o harness atual; painel/revisor externo exige ativação humana explícita. A falta de rota cega adicional não bloqueia o modo normal nem transforma «nenhum gap confirmado» em um resultado inválido. Se for proposta nova rota, documentar versão, flags e transporte do prompt, evidência do recibo, comportamento com conteúdo sensível, efeito na composição/diversidade e limite sobre o contexto visível ao modelo.

**Follow-up determinístico — uso direto do adapter Codex (importância baixa).** O dispatcher valida o recibo correlacionado com o job quando a rota opcional é usada no painel. Se uma frente futura precisar simplificar conferências de uma chamada direta a `scripts/Invoke-Codex.ps1`, avaliar um consumidor já existente para exibir a mesma validação estruturada, mantendo separada qualquer observação sobre o contexto inicial que o modelo viu. O recibo mecânico comprova a configuração da invocação e não a inspeção de memória/histórico visível.

## Preservar a saída do Git ao aferir a working tree na pré-push (2026-10-20)

- **Importância** — baixa: o diagnóstico da working tree é informativo e o efeito inferido é classificar um aviso como caminho modificado fictício; não há evidência de impacto no intervalo commitado ou na decisão de push.
- **Maturidade** — ideia: o caminho foi localizado por leitura do código, mas o aviso de permissão observado no relatório de 2026-10-20 não foi confirmado na chamada `git status --porcelain` consumida pelo orquestrador.

`Invoke-RepoGit` em `scripts/Invoke-PrePushMechanicalChecks.ps1` redireciona `stderr` para `stdout` (`2>&1`). `Get-WorkingTreeDiagnostics` interpreta cada linha resultante como `--porcelain`; portanto, se um aviso do Git — por exemplo, falha de leitura do ignore global — aparecer nessa chamada com exit zero, o texto do aviso pode ser contabilizado como caminho modificado fictício. A execução relatada não demonstra que esse caso ocorreu dentro do orquestrador.

**Direção proposta.** Estender o script existente para preservar `stdout` e `stderr` separadamente, analisar somente a saída `--porcelain` e expor diagnósticos de `stderr` num campo próprio. Se um aviso relevante impedir confirmar a lista, representar a working tree como `incompleta/desconhecida`, sem inventar caminho e sem declará-la limpa. Cobrir o caso com teste de regressão na estrutura de validação existente; não criar um `.ps1` separado sem aprovação explícita. Manter o aviso da working tree separado de `pushReadiness` até haver evidência para mudar essa política.

**Sequenciamento.** Não é condição para o push dos commits já revisados; tratar numa sessão dedicada depois desse push, fixando um caso reproduzível antes de alterar o contrato do orquestrador.

## Paridade de gerador Java/Tomcat nas skills XPZ (deploy-bin, diagnóstico, metadata)

- **Importância** — média (gap real com workaround manual; escala para alta assim que uma KB Java for aferida em produção).
- **Maturidade** — v1 prática encerrada formalmente para metadata/setup + deploy-bin Java/Tomcat; permanecem apenas follow-ups pós-v1.

A v1 prática já cobre representação de `java-tomcat` em metadata, assistente read-only/opt-in de metadata no setup e co-gate Java/Tomcat do Eixo A (`deploy-bin`) sobre `WEB-INF\classes` externo. Os Eixos B/C seguem em modo seguro de skip explícito para KB Java, sem fingir diagnóstico .NET.

Detalhes de evidência e histórico ficam em [`evidence-catalog-java-tomcat.md`](evidence-catalog-java-tomcat.md), [`java-tomcat-paridade-gerador-design.md`](java-tomcat-paridade-gerador-design.md) e [`java-tomcat-fase3-replano.md`](java-tomcat-fase3-replano.md). O plano retomável das frentes futuras fica em [`java-tomcat-pos-v1-frentes-futuras.md`](java-tomcat-pos-v1-frentes-futuras.md).

Follow-ups vivos:

- motor Java do Eixo B (fonte gerado `.java`);
- motor Java do Eixo C (runtime-freshness Java por `ObjNavig`, XMLs de navegação/specification e artefatos locais `.java`/`.class`/`.js`);
- aferição eventual de stack clássico puro Tomcat 8/9 + JDK 8;
- decidir o destino do quadrante `unexpected-publication` diante de clean/rebuild dedicado: a medição da Fase 5 confirmou `Lf=∅, Pf≠∅` (medido `Lf=0, Pf=624`), que é o fail-safe **projetado** — não prova de que todo «Rebuild All» caia nele. O design já previa «se frequente, avaliar estado de última publicação bem-sucedida»; decidir entre **relaxar** para recompile-only e **manter** o conservador (o checklist da Fase 3 §8a ainda sugere renomear o rótulo para `unattested-publication`);
- retirada dos aliases legados do registro após um ciclo de release;
- automação futura de metadata Java além do assistente read-only, se algum dia for aprovada sem perder confirmação explícita.

## Cobrir padrões de delegação não-auditados pelo check `forwards_unknown_engine_param`

- **Importância** — baixa (limite conhecido declarado, sem falso-positivo). O check `forwards_unknown_engine_param` (helper `scripts/XpzWrapperEngineParamSupport.ps1`) audita o repasse wrapper→motor-compartilhado só para o padrão seguro `& $V` com `$V = Join-Path … 'scripts\<Leaf>.ps1'` (literal `'scripts'` no AST, resolução transitiva profundidade 1). Por desenho conservador (falso-positivo bloqueia pré-push de pasta paralela), **pula** — sem auditar — padrões reais possíveis em wrappers materializados: repasse **posicional** (`& $engine $valor`), splat por variável automática `@PSBoundParameters`, raiz **totalmente dinâmica**/concatenada (`"scripts\$leaf"`), resolução **multi-hop** (`$d = Join-Path $S 'scripts'; $e = Join-Path $d 'X.ps1'`), reatribuição não-rastreável da variável-raiz/intermediária, `Invoke-Expression`/dot-source/pipeline. Nenhum molde atual usa esses; o risco é um wrapper local divergir do molde nessas formas e escapar à auditoria (falso-negativo, nunca falso-positivo). Caso-borda residual: `Join-Path $repoRoot 'scripts\<X>.ps1'` apontando para arquivo LOCAL cujo leaf coincide com motor canônico (fora do padrão dos moldes).
- **Maturidade** — ideia (decisões de design em aberto). Direção: estender a resolução AST por forma, sempre preservando a postura conservadora (na dúvida, pular sem sinalizar); um caso-prova real (wrapper que escape e cause erro de binding em runtime) seria o gatilho para priorizar. Sub-ideia da mesma frente: **mecanizar a regra de engine-path da 8.a.ii reusando o helper** — hoje a 8.a.ii é texto single-literal (`Join-Path $SharedSkillsRoot 'scripts\<nome>.ps1'`), e o helper já cobre as formas aninhada/multi-arg/raiz-renomeada; a 8.a.ii poderia passar a apontar para o sinal mecanizado em vez de só descrever o caso por texto.

> Nota 2026-11-03: o classificador de consumidor de gravabilidade (`Get-XpzWritabilityConsumerFinding`) tem guarda própria de raiz `$SharedSkillsRoot` e de cópia local do motor, mas não altera o check genérico `forwards_unknown_engine_param`. Continuam fora dele: repasse posicional, splat, raiz dinâmica, multi-hop, reatribuição, `Invoke-Expression`/dot-source/pipeline e o caso-borda de `Join-Path $repoRoot 'scripts\<X>.ps1'`. No classificador de gravabilidade, interpolação em `Join-Path`, `[void](& ...)` e `& $engine; exit 0` também ficam como limitações declaradas. Chamada dinâmica ao mesmo motor resulta em `unclassified`; chamada dinâmica a outro destino é ignorada. Dot-source ao mesmo motor resulta em `unclassified` (`dot-sourced-setup-call`) quando o caminho resolve por `Join-Path` ou o nome do motor aparece no site; concatenação em variável intermediária não é detectada. Dot-source a outro destino não classifica o wrapper como consumidor. A prova do consumidor direto é estrutural: não verifica alcançabilidade nem se o status decidido alimenta a saída; código inerte com a mesma forma ainda passa. A prova aceita qualquer nome de variável para o match, mas exige a mesma variável no fallback; a forma canônica é regex sobre `$gateRaw` + valores permitidos + fallback `PENDENTE`; outras formas ficam em revisão humana. Fallback só em comentário e padrão `writability_coverage_warning` não provam consumo. Marcadores só em comentário em um wrapper consumidor resultam em `unclassified`; um arquivo só com os marcadores em comentário e sem menção a `GateWrapperPath` é `not-consumer`. A classificação direta tem precedência sobre dot-source em wrapper híbrido.

## Auditor de superfície de wrapper local defasada frente ao motor (direção motor→wrapper)

- **Importância** — média (gap real, sem falso-positivo; descoberto por reverse-lookup). Complementa a seção acima (`forwards_unknown_engine_param`), mas na **direção inversa**: o inventário (`Test-XpzWrapperInventory.ps1` + helper `XpzWrapperEngineParamSupport.ps1`) só detecta param/query que o wrapper local **repassa** e o motor **não** aceita (wrapper→motor-desconhecido); **não** detecta o caso simétrico — o motor compartilhado passa a expor uma **query nova** (no `ValidateSet`) ou um **parâmetro novo** (ex.: `-InstanceKey`) que um wrapper local **defasado não repassa**. Consequência: após uma capacidade nova no motor, wrappers locais que não acompanham ficam **silenciosamente sem** a capacidade, sem serem flagrados como defasados (o usuário só descobre ao tentar usar). Foi exatamente a assimetria que motivou escolher parâmetro em `search-objects` (em vez de query nomeada) para o reverse-lookup por instância — mas a Opção B só **reduz**, não elimina, essa classe de deriva. Origem: revisão por pares da implementação do reverse-lookup por instância (2026-07-03).
- **Maturidade** — ideia (decisões de design em aberto). Direção: o check certo é **simétrico** (cobrir queries **e** parâmetros), comparando a superfície do wrapper local (`[ValidateSet]` de `-Query` + bloco `param()`) contra a do motor canônico (choices do argparse + params declarados), sinalizando `stale-local-wrapper-surface` quando o motor tem item que o wrapper não expõe. Cuidado de contrato: `Test-XpzWrapperInventory.ps1` e `XpzWrapperEngineParamSupport.ps1` estão no manifesto de setup (`xpz-kb-parallel-setup/setup-contract.manifest.json`), então tocá-los **muda a assinatura de contrato de setup** — a frente precisa contar com o `AUDIT_REQUIRED`/recarimbo resultante. Gatilho de priorização: um caso real em que um wrapper local defasado cause confusão por capacidade "sumida".

## Limites conhecidos do diff de superfície de wrapper (direção wrapper→molde)

- **Importância** — média (limites conhecidos declarados; a maioria é falso-negativo silencioso — sem dano ativo —, mas dois casos [`[Alias]` renomeado e `ParameterSetName`] podem produzir **falso-positivo espúrio**, que é pior porque acusa um wrapper legítimo. Mitigado por nenhum molde atual usar esses padrões: o falso-positivo só dispara se um wrapper local divergir do molde exatamente por essas formas). O check `surface_mismatch`/`INVENTORY_SURFACE_ADVISORY` (helpers `Get-XpzScriptParamSurface`/`Get-XpzWrapperSurfaceFinding` em `scripts/XpzWrapperEngineParamSupport.ps1`, frente **implementada**) compara a superfície {nomes de parâmetro; `Mandatory`; conjunto de valores de cada `[ValidateSet]`} do wrapper local contra o molde `.example.ps1`. O que fica **fora de escopo** por desenho, com a severidade de cada lacuna:
  - `[Alias]` — três modos, todos sem cobertura: (a) renome de parâmetro + alias apontando para o nome do molde, com o param **obrigatório** → **BLOQUEIO espúrio** (`mandatory_param_missing` do nome do molde + `extra_mandatory_added` do nome renomeado, quando na verdade o alias preserva o contrato); (b) mesmo caso com param **opcional** → **ADVISORY espúrio**; (c) alias do molde **removido** no local (o molde `Test-KbSourceSanity.example.ps1` tem `[Alias('Path')]`) → **falso-negativo silencioso** (perda de alias não é vista). Remédio quando surgir caso real: realinhar molde + aliases preservando defaults locais, e/ou ensinar o helper a colher `[Alias]` como nomes equivalentes do mesmo parâmetro.
  - `ParameterSetName` — a superfície não modela parameter-sets; um param obrigatório só em um set é tratado como obrigatório global (IMPL5, determinístico: obrigatório SSE qualquer `[Parameter]` marca `Mandatory=$true`). Divergência de set entre molde e local pode gerar **bloqueio espúrio**. Determinístico, sem heurística.
  - Wrapper em **forma de função/filter** (sem `param()` de topo) — hoje classificado como `no_param_block` (a superfície vem só do `$ast.ParamBlock` de topo, nunca recursivo). Suporte real exigiria detectar a chamada de topo com `$PSBoundParameters`/repasse. Severidade: **falso-negativo/ruído** (advisory ou bloqueio por `no_param_block` conforme a superfície do molde).
  - `DynamicParam` — parâmetros dinâmicos não aparecem no `param()` estático; molde que os use sem `param()` de topo vira zero-superfície → **falso-negativo silencioso**.
  - Drift de **tipo** (`[string]` vs `[int]`) e drift de **default** (valor do `= ...`) — **fora de escopo por desenho** (o default do molde é placeholder como `SharedSkillsRoot`); nenhum sinal. Falso-negativo por construção.
  - `[ValidateSet(IgnoreCase=$false)]` divergente — argumentos nomeados são ignorados; a comparação é sempre `OrdinalIgnoreCase`. Divergência de case-sensitivity → **falso-negativo silencioso**.
  - **Múltiplos** `[ValidateSet]` no mesmo param (AND/interseção, verificado por teste: `[ValidateSet('a','b')][ValidateSet('b','c')]` só aceita `'b'`) e `[ValidateSet]` **não-string** (`[ValidateSet(1,2,3)]`) — tratados como **não-comparáveis** (quietos). Falso-negativo por desenho conservador.
  - **Opt-out de superfície** — não há mecanismo para um wrapper declarar "não me compare por superfície"; a única saída é realinhar ou aceitar o advisory. Se surgir necessidade real (wrapper deliberadamente divergente), avaliar um marcador de opt-out.
- **Maturidade** — ideia (cada lacuna vira frente própria só sob caso real). Direção geral: estender a extração AST por forma, sempre preservando a postura conservadora (na dúvida, quieto), e priorizar primeiro os dois casos de **falso-positivo espúrio** (`[Alias]` obrigatório, `ParameterSetName`) porque acusam wrapper legítimo. Cuidado de contrato idêntico ao da seção acima: `XpzWrapperEngineParamSupport.ps1` e `Test-XpzWrapperInventory.ps1` estão no manifesto de setup — mexer neles dispara `AUDIT_REQUIRED`/recarimbo nas pastas paralelas.

## Atualizar wrappers locais `Update-*KbFromXpz.ps1` em pastas paralelas para o contrato JSON do sync

- **Importância** — média (gap real com workaround). O `Sync-GeneXusXpzToXml.ps1` passou a emitir JSON de máquina no stdout (texto humano no stderr); os wrappers locais clonados em pastas paralelas — "hardcoded em praticamente todas" — ainda foram escritos para a saída textual antiga. Até atualizá-los, o consumo nominal programático do resultado fica comprometido nessas pastas (o `-ReportPath` segue como contorno).
- **Maturidade** — pronta para implementar. O molde `xpz-kb-parallel-setup/examples/Update-KbFromXpz.example.ps1` já foi corrigido nesta frente e serve de referência: consumir o JSON via `ConvertFrom-Json`, rotear todo diagnóstico humano para stderr (`Write-Host`/`Write-Warning`/`Write-Information` vazam para o stdout capturado de processo filho), `.Count`→`[int]` em `FullSnapshotMissing/Extra`, e re-emitir só a linha JSON no stdout.

Derivada da frente do contrato JSON do `Sync-GeneXusXpzToXml.ps1` (ver `CHANGELOG`). A propagação aos clones deve passar pela skill `xpz-kb-parallel-setup`. Sub-ideia relacionada: um **checador de conformidade portátil** ("o wrapper local emite JSON conformante no stdout?") com casa natural na `xpz-kb-parallel-pre-push`, para um agente confirmar a conformidade do clone local após a migração. Caveat de gate: trabalhar dentro de uma pasta paralela aciona `xpz-kb-parallel-setup`.

## Trava contra o agente reduzir o painel de revisão por pares por conta própria (oferecer ≠ decidir)

- **Importância** — média (gap de governança real). A régua (`15-revisao-por-pares.md`/`14-revisao-pre-push-reforcada.md`/`xpz-llm-delegate`) diz "não descartar revisor preferido em silêncio" e que reduzir o painel exige **decisão humana explícita**, mas **não há trava** que impeça o agente de declarar suficiência no **piso** (≥2 famílias) e **recomendar convergência/push** por conta própria. Incidente real (2026-06-20, pré-push reforçada da frente do contrato JSON do sync): o agente rodou só 2 revisores, declarou "piso atingido" e recomendou o push; o usuário corrigiu — o agente pode **oferecer** painel menor, nunca **decidir** reduzi-lo. Parar no piso e recomendar push é justamente o que o guardrail do `14`/`15` proíbe.
- **Maturidade** — ideia (decisões de design em aberto). Direção: regra **positiva** no `15` (composição/régua) e `14` — por padrão o agente despacha a **lista preferida inteira**; painel menor só como **pergunta**, e parar no piso + recomendar convergência/push fica proibido sem decisão humana de reduzir. Avaliar suporte mecânico (ex.: o closeout/`Resolve-LlmDelegatePanelDiversity` sinalizar "preferidos despacháveis não despachados" como bloqueio de recibo, análogo ao que o closeout já faz para estados auditáveis incompletos). A própria correção deve passar por revisão por pares.

Reforça a lição "consultar a lista INTEIRA, não parar no piso" registrada na frente Revisão por Pares formalizada.

## Backup cross-volume no executor de faxina da Fase 2a (`Remove-XpzKbFrenteHygieneFindings.ps1`)

- **Importância** — baixa (limite conhecido declarado, com workaround). O `-Backup` do executor de faxina move-aside **só no mesmo volume** (via `Move-Item` atômico); `-Backup` em outro volume é **recusado** com mensagem clara (erro de contrato). Workaround: apontar `-Backup` para um diretório no mesmo volume da pasta paralela, ou rodar sem backup (a remoção segue para a Lixeira por padrão, com dry-run gravado em plano salvo por `-PlanPath` e `-Apply -JsonPath`; `-Permanente` é explícito).
- **Maturidade** — ideia (decisão de design em aberto). O cross-volume exigiria `copy+delete` **não-atômico**, que reabre superfície real (cópia órfã se o delete falhar após copy; item parcial se copy falhar no meio; rollback) — o painel da v3→v4 recomendou deixar fora do v1 por isso. Direção: se houver demanda, implementar copy+delete com ordem segura (gravar o manifesto só após confirmar a cópia íntegra; deletar a origem só após verificar a cópia; política explícita para cópia órfã), com self-test próprio para colisão/restauração/falha parcial. A correção deve passar por revisão por pares.

Derivada da frente do executor de faxina da Fase 2a (ver `CHANGELOG`).

## Hook PreToolUse positivo (auto-allow) do Claude Code — Fases 3–5

- **Escopo: Claude Code apenas.** Depende do hook `PreToolUse` + `permissionDecision: allow`, recurso que **não existe** em Codex/Cursor/OpenCode — não viaja transversalmente para os outros agentes (só o classificador é agnóstico, mas não há onde plugá-lo hoje). É a ferramenta que o usuário mais usa (Opus 4.8) e onde está o atrito.
- **Importância** — média (pela escala: gap real com workaround manual — clicar o prompt de autorização; sem risco de dano). Prioridade de frente elevada pelo mantenedor (recalibrada em 2026-06-27 e reafirmada em 2026-09-22): o Claude Code é a ferramenta que ele mais usa e recomenda a quem usa as skills XPZ, então reduzir prompts de autorização para comandos read-only compostos que a allowlist literal não expressa beneficia esses usuários, não só o conforto local. O **cérebro viaja** (lógica versionada em `scripts/`), mas o **fio não** (a entrada de hook em `~/.claude/settings.json` é máquina-local).
- **Maturidade** — ideia (quanto ao que resta aberto: ampliar a gramática Bash ou Fase 5 PowerShell, com decisões em aberto; o núcleo Bash está implementado e em teste de uso, com a Fase 4 `enforce` ligada em 2026-09-22). Design **congelado** (v4 do daemon + plano v1) após revisão por pares (3 famílias) + Fase 0. **Passos A–G implementados:** fonte única Bash + self-test adversarial, **daemon `pwsh` persistente** (singleton/pipe/decisão), **cliente NativeAOT** (dispara-e-sai §5(b)), **gate de segurança §8**, e `Install-ClaudeCodePreToolUseSafeAllow.ps1` (deploy + wire `-Wire observe|enforce|off`). A saída §3.1 foi corrigida (**abster = não emitir `permissionDecision`**, verificado no fio real 2026-07-01). A Fase 3 (observe do FIO REAL, 2026-07-01 a 2026-09-22) fechou a latência de concorrência a favor, e a Fase 4 (`enforce`) foi ligada em 2026-09-22. **Pendente:** decisão do teste de uso (b); Fase 5 (PowerShell); G3 (distribuição via `xpz-skills-setup`); opcionais: endurecer o gate §8 contra daemon em segundo plano e auto-faxina de logs. Ver [`claude-code-pretooluse-implementacao-v1-plan.md`](claude-code-pretooluse-implementacao-v1-plan.md) e [`claude-code-pretooluse-daemon-design.md`](claude-code-pretooluse-daemon-design.md); trajetória, decisões e lições do host em [`historico/pretooluse-auto-allow-trajetoria-20260622-20260922.md`](historico/pretooluse-auto-allow-trajetoria-20260622-20260922.md).
- **Latência (medida em 2026-06-22):** o enforce inline era inviável pelo startup do `pwsh`; resolvido pelo daemon. Detalhe em `historico/pretooluse-auto-allow-trajetoria-20260622-20260922.md`.
- **Polaridade negativa descartada** (ver `998-ideias-descartadas-e-porque.md`): este é o oposto útil — auto-aprova em vez de barrar.
- <!-- backend-parity: ignore --> **Paridade documental — para o push FINAL da feature, não os intermediários:** enquanto a feature está **parcial e não-viva** (sem enforce; o wire `observe` é **passivo** — sobe o daemon e mede, mas **sempre abstém**, sem efeito real sobre as decisões do Claude Code), os scripts versionados **não exigem** entrada no `09` nem no `CHANGELOG`. A revisão pré-push reforçada de 2026-06-22 (painel de 5 preferidos, 3 famílias; 3 de 4 vozes — Codex, deepseek, glm — classificaram como follow-up; 1 voz minoritária recomendou bloqueio) confirmou isto. Quando o **enforce** for ligado (a feature passar a ter **efeito real** — o daemon subir em modo `observe` **não** conta, por ser medição passiva), aí sim: inventariar os scripts no `09` e registrar no `CHANGELOG`. `README` trilíngue: **avaliado e dispensado** (infra interna Claude-Code-only, não regra operacional de tipo GeneXus). **Cumprida em 2026-09-22:** com o enforce ligado, ponteiros no `09` e entrada no `CHANGELOG` gravados no mesmo dia; o usuário decidiu não adiar até o fim do teste de uso.
- **Dissidência ainda aberta:** escopo **global** em vez de só-o-repo (deepseek — risco baixo dada a gramática estreita).
- **Limitação conhecida do wire (`-Wire`, verificada empiricamente 2026-07-01):** o merge textual do `settings.json` (`Invoke-PtuWire` em `Install-ClaudeCodePreToolUseSafeAllow.ps1`) reconhece **só** o formato multi-linha canônico do objeto `hooks`/bloco `PreToolUse`; um `PreToolUse` pré-existente em formato compacto/inline faz `Install -Wire` abortar **fail-closed** por «formato inesperado» (nunca corrompe o arquivo). Aceitável hoje (o `settings.json` do Claude Code é multi-linha; a proteção anti-hook-de-terceiro e os demais ramos fail-closed — sem `hooks`, arquivo inexistente, JSON de saída inválido — foram verificados). Robustez a formatos arbitrários = frente futura junto com o G3 (distribuição via `xpz-skills-setup`).
- **Fase 3 (observe):** medida de 2026-07-01 a 09-22; zero ocorrências de `busy`. Detalhe na trajetória.
- **Self-test do daemon VERMELHO (2026-09-05):** resolvido em 2026-09-22. Não era bug: com o `enforce` vivo, o self-test contendia com o gate, e isolado passa verde. Detalhe em `historico/pretooluse-auto-allow-trajetoria-20260622-20260922.md`.
- **Higiene: auto-faxina de logs de deploys temporários (achado da Fase 3, 2026-07-03):** os self-tests que rodam de deploys temporários (StepC/StepD/gate §8) geram `ptu-daemon-<hash>.log`/`ptu-client-<hash>.log` de identidade única em `%LOCALAPPDATA%\ClaudeCodePreToolUseSafeAllow\` que **nunca são limpos**, e já acumularam 324 arquivos órfãos. O self-test/produto deveria remover os logs do deploy temporário no teardown, ou uma rotina de faxina por idade + identidade-morta. Não-crítico (~2 MB) mas cresce a cada self-test; frente futura.
- **Fase 4 (enforce) LIGADA 2026-09-22:** validada ao vivo nas duas direções; o detalhe, o erro de decisão registrado e a paridade estão na trajetória (`historico/pretooluse-auto-allow-trajetoria-20260622-20260922.md`). Pendente: decidir o próximo passo do teste de uso (ampliar a gramática Bash ou Fase 5 PowerShell). Endurecer o gate para tolerar daemon de fundo é nice-to-have, não bloqueador.
- **Achados do teste de uso (2026-09-22):** (a) parte do atrito vem do próprio agente: verificações compostas com `grep`/`sed`/`od`/`cut`, `$'...'` ou `cd` ficam fora da gramática (o hook se abstém) e ainda disparam checagens próprias do Claude Code (`ansi_c_string`, `cd`+git), independentes da allowlist; preferir as ferramentas nativas `Grep`/`Read`/`Glob`. (b) Candidata a frente: **ampliar a gramática Bash** com verbos só-leitura de alto uso (ex.: `grep`, `sed -n`), cada verbo com análise adversarial (`sed -i`/`w`, `grep -f`/`--pre`); pode render mais que a Fase 5. (c) **Em aberto:** não verificado se um `allow` do hook passa por cima dessas checagens próprias do Claude Code.

## Reorganizar a árvore de fontes do produto PreToolUse (daemon auto-allow)

- **Importância** — baixa (cosmético; o produto **instalado** já fica numa pasta só, via o deploy do install — a bagunça é só na **árvore de fontes**). Hoje o produto está espalhado em três lugares sem casa única: 3 docs `claude-code-pretooluse-*.md` na **raiz**; fontes C# em `ptu-native/`; 13 scripts em `scripts/` (pasta *flat* com ~298 scripts do repo), agrupados só pelo **prefixo longo** `ClaudeCodePreToolUseSafeAllow…` no nome — o prefixo gigante é o sintoma da falta de subpasta.
- **Maturidade** — ideia (decisões de design em aberto; **alto risco de execução**). Boa parte do espalhamento é **imposta** pelo formato do monorepo: scripts têm de ficar em `scripts/` (a allowlist e o invocador canônico casam `scripts/X.ps1`; `.ps1` fora de `scripts/` é proibido), C# exige projeto próprio, docs soltos na raiz é o padrão do repo. Mover **agora** é arriscado: design **congelado** (3ª alteração exige painel), **caminhos hard-coded** em vários lugares (gate §8, deploy do install, self-tests, `publish.bat`), e estamos no meio do Passo G. Direção: tratar como **frente dedicada após o Passo G fechar** — avaliar pasta própria (se a allowlist permitir subpasta de scripts), encurtar o prefixo dos nomes, agrupar os docs. A correção deve passar por revisão por pares.

Origem: levantado pelo usuário em 2026-06-30 ao ver o mapa por subpasta durante o Passo G/G2.1; decisão conjunta de **adiar** (opção (a) — seguir o install como está; a árvore de fontes fica para depois).

## Enxugar a allowlist para a forma canônica de invocação dos adapters (resíduo (b2), opcional/local)

- **Importância** — baixa (housekeeping local; **(b1) já eliminou a deriva na origem** documentando a forma canônica, tornando (b2) praticamente opcional). A allowlist do Claude Code (`.claude/settings.json`/`settings.local.json`, **git-ignored**, máquina-local) acumula entradas literais antigas dos adapters; a entrada ampla `Bash(pwsh -NoProfile -File scripts/*)` já cobre a forma canônica, então não há ganho durável em podar — e a poda não viaja para outros agentes/máquinas.
- **Maturidade** — ideia (opcional, a critério do usuário; **não** podar em massa o `settings.local.json`). Escopo restante: apenas o resíduo (b2); as partes **(a)** e **(b1)** estão em `historico/IdeiasImplementadas_202606.md`.
- **NÃO** criar um wrapper guarda-chuva novo só para driblar o matcher: custa inventário (`09`), paridade e manutenção. Princípio: **menos variação > mais scripts**.
- <!-- backend-parity: ignore --> **Relacionada:** a entrada seguinte (migração stdin de `Invoke-Gemini`/`Invoke-Copilot`/`Invoke-Antigravity` + limite de 32KB) segue aberta, dependente de assinatura/acesso funcional para validação empírica.

## <!-- backend-parity: ignore --> Migrar `Invoke-Gemini`/`Invoke-Copilot`/`Invoke-Antigravity` para stdin e/ou guard de tamanho de prompt

- <!-- backend-parity: ignore --> **Importância** — baixa (workaround trivial existe). Os adapters argument-based `Invoke-Gemini.ps1`, `Invoke-Copilot.ps1` e `Invoke-Antigravity.ps1` ainda passam o prompt por **argv**, sujeitos ao **limite ~32KB de linha de comando do Windows** (`Argument list too long`) e ao sintoma não-determinístico `StandardOutputEncoding` em host com stdout não-redirecionado. Workaround atual: invocá-los pela ferramenta Bash (stdout em pipe) com prompt enxuto. **O Antigravity (backend #6, 2026-08-04) é o caso mais sensível dos três:** por injetar contexto próprio grande, é o que mais tende a estourar o teto e ser omitido com `dossier-too-large` na pré-push reforçada.
- <!-- backend-parity: ignore --> **Maturidade** — (b) IMPLEMENTADA 2026-06-22 (estendida ao Antigravity em 2026-08-04); resíduo (a) bloqueado por dependência externa. Direções: (a) **AINDA ABERTO** — quando houver **assinatura/acesso funcional** de Copilot/Antigravity nesta máquina, testar `copilot -p`/`agy -p` lendo stdin e, se aceitarem, migrá-los ao padrão **stdin-based** espelhando o opencode (`Invoke-OpenCode`/`Start-OpenCodeJob`); só assim o teto ~32KB cai de fato para esses dois. O Gemini CLI saiu do residual (a): destino operacional nesta máquina descartado em `998-ideias-descartadas-e-porque.md` (adapter permanece no inventário; validação empírica de stdin não será feita sem assinatura). (b) **guard de tamanho — IMPLEMENTADO** (2026-06-22): `$MaxArgvPromptChars = 30000` fail-closed (heurístico em chars) em `Invoke-Gemini`/`Invoke-Copilot` e, desde 2026-08-04, em `Invoke-Antigravity`; recusa com `BLOCK` claro antes do `Argument list too long`; cobre `-Message` e `-MessagePath`. Migrado ao `historico/IdeiasImplementadas_202606.md`; ver `CHANGELOG`.

## Follow-up: versão-de-contrato confrontável + gate consultivo de lockstep (etapa 2 da auditoria de drift de consumo)

- **Importância** — média (a etapa 1 já fecha o caso atual; isto endurece contra bumps futuros e mecaniza a regra de método).
- **Maturidade** — ideia (versão-de-contrato tem design em aberto; o gate consultivo é direto).

**Já implementado (etapa 1, migrado para `historico/IdeiasImplementadas_202606.md`):** o motivo `INVENTORY_CUSTOMIZED(reason=consumes_legacy_text_stdout)` em `scripts/Test-XpzWrapperInventory.ps1` (heurística texto-vs-molde para `Update-*KbFromXpz.ps1` × `Sync-GeneXusXpzToXml.ps1`) + 8.a.ii / tabela 8.h / regra de `INVENTORY_CUSTOMIZED` por motivo no `SKILL.md` + self-test; e a **regra-doc de lockstep** no `13` (§3 Comparação documental) e no `AGENTS.md` raiz (Revisão pré-push). Origem: relato de agente de pasta paralela após o push do contrato JSON do sync (`e11ffbc`/`ef8530b`, ver [[project_sync_json_contract]]).

**C (etapa 2) — versão-de-contrato confrontável:** amarrar o `SchemaVersion`/`Kind` que o motor `Sync-GeneXusXpzToXml.ps1` carimba a uma noção de versão-de-contrato que a auditoria confronte. Motivo concreto: a heurística textual da etapa 1 é **cega a drift de versão dentro do JSON** — um wrapper que parseia v1 com `ConvertFrom-Json` passa **mesmo** com o motor em `SchemaVersion=2`. Também não detecta migração parcial nem parsers alternativos (`System.Text.Json`). Gatilho de revisão = **próximo bump de contrato** do motor de sync (até lá só há v1 em campo).

**Gate consultivo (opcional) — lockstep mecânico:** um gate no orquestrador da pré-push análogo ao `scripts/Test-PrePushSharedScriptSkillCoverage.ps1`, mas focado em **skill que AUDITA consumidores**: quando o diff toca um motor compartilhado com contrato de saída e existe skill de auditoria de consumidores conhecida não-tocada, avisar. Hoje a regra de lockstep vive só como pergunta-doc (etapa 1); este gate a tornaria mecânica. Ver [[project_xpz_kb_parallel_pre_push]] para o precedente do mecanismo.

**Relacionada:** a frente derivada (lado pasta paralela) "atualizar wrappers locais `Update-*KbFromXpz.ps1`" — corrige os clones reais nas pastas paralelas; esta etapa apenas torna o **gate** mais robusto a versões.

## Rebaixar o warning `envelope-minimo`/`panel-envelope-minimo` de "apto com ressalvas" para informativo no pacote seletivo normal

- **Importância** — baixa (ruído de status, sem dano). Todo pacote seletivo de objeto único gerado sem `--template-package-path` sobe com `status="apto com ressalvas"` por causa do warning `envelope-minimo` (`scripts/New-XpzImportPackage.py:101`; `panel-envelope-minimo` em `:265` para Panel), mesmo sendo o caminho normal e correto. O rótulo "ressalvas" perde sinal: o operador não distingue o caso esperado do caso que realmente merece atenção (pacote misto/complexo).
- **Maturidade** — ideia (decisão de design em aberto). Direção: quando o pacote for pequeno/seletivo e não houver `--template-package-path` comparável disponível, rebaixar `envelope-minimo`/`panel-envelope-minimo` de warning para `information` (ou nível equivalente que **não** dispare `apto com ressalvas`), preservando o aviso real para pacotes mistos/complexos e **sem** enfraquecer o gate de `error :` no log. O status é decidido em `scripts/New-XpzImportPackage.py:414`/`:463` (`apto com ressalvas` sempre que há `warnings`); avaliar mover esses dois avisos para a lista `information` nesses casos, mantendo `warnings` para envelope ausente em pacote que de fato precisaria do template.

Skills consumidoras: `xpz-builder`, `xpz-msbuild-import-export`. Motor: `scripts/New-XpzImportPackage.ps1` / `.py`. Origem: tarefa secundária opcional levantada no prompt de um agente de pasta paralela (2026-06-21), fora do escopo da frente do `.ContainsKey`/OrderedDictionary; registrada aqui para outra sessão cuidar.

## Inverter o gate de placeholder de commit no histórico: de denylist de frases para checagem de forma de hash

- **Importância** — baixa (gate **consultivo**, `severity=warn`, `exit 0` sempre — não bloqueia push; mas é **falso-negativo silencioso de rastreabilidade**: deixa entrada de histórico ser commitada com o campo `Commit:` não preenchido sem avisar). Caso real 2026-06-21 (frente `.ContainsKey`/OrderedDictionary): a entrada migrada para `historico/IdeiasImplementadas_202606.md` foi commitada com `- Commit: a registrar no commit desta frente.` e o gate **passou**; o gap só foi pego pela **fase semântica** da pré-push (grep dirigido por frases de placeholder), não pelo gate mecânico — depois corrigido (commit `e5a2ccb` preencheu `bd2abb8`).
- **Maturidade** — pronta para implementar (direção técnica resolvida; falta executar + self-test).

**Raiz (no código):** `scripts/Test-PrePushHistoryCommitPlaceholder.ps1`, função `Test-IsPlaceholderValue` (`:119`). Hoje um valor de `Commit:`/`PR:` só é considerado placeholder se: (a) vazio/espaços; (b) casar `^<[^>]*>$` (marcador entre angulos); ou (c) casar a **denylist de frases** `$placeholderWordRegex` (`:90`): `este commit|este pr|este pull request|todo|tbd|tba|a preencher|preencher depois`. Qualquer redação livre de "preencho depois" **fora** dessa lista escapa — e em PT há muitas variantes (`a registrar`, `a confirmar`, `pendente`, `do commit desta frente`, `depois`, etc.). É denylist de vocabulário, não verificação de que um `Commit:` válido **tem forma de hash** — gato-e-rato com a linguagem.

**Fix proposto (inverter para allowlist de forma):** considerar **preenchido** apenas o valor que casa a forma de um hash de commit entre crases — ex.: `` `[0-9a-f]{7,40}` `` opcionalmente seguido de `` (`mensagem`) `` —; **qualquer outro** valor (texto livre, vazio, `<...>`, sinônimo novo) vira `warn`, independentemente da redação. Isso elimina o gato-e-rato. Tratar `PR:` por forma análoga (número de PR e/ou URL). Preservar a **exceção legítima** ("hash será preenchido no commit seguinte") pela própria natureza **consultiva** do gate (continua `warn`/`exit 0`; o agente confronta a candidata na fase semântica e confirma "a preencher" ou corrige) — **não** tornar bloqueante.

**Cuidados:** calibrar o regex de hash aceito contra os formatos **reais já usados** em `historico/IdeiasImplementadas_*.md` (varrer antes, para não gerar falso-positivo em entradas legadas corretamente preenchidas — algumas citam `` `hash` `` + `(mensagem)`, conferir variações). Manter `severity=warn` (consultivo); o objetivo é reduzir falso-negativo, não passar a reprovar.

**Validação:** self-test próprio (casos: `` `bd2abb8` `` → pass; `a registrar...`/`a confirmar`/`pendente`/vazio/`<...>` → warn; forma de `PR:` válida/inválida). Arquivos: `scripts/Test-PrePushHistoryCommitPlaceholder.ps1` (+ novo self-test). O orquestrador `scripts/Invoke-PrePushMechanicalChecks.ps1` já consome o gate (chave `historyCommitPlaceholder`); refletir no inventário `09-inventario-e-rastreabilidade-publica.md` e, se a descrição do passo mecânico mudar, no `13-revisao-pre-push.md`. Origem: nota da fase semântica da pré-push 2026-06-21; registrada para outra sessão.

## Validar a propagação do token de self-test no gate de rastreabilidade da pré-push

- **Importância** — baixa (falso-negativo de **gate consultivo**, com backstop). O `scripts/Test-PrePushTraceabilityCoverage.ps1` confere que um script no diff é referenciado no `09` (nome do arquivo + motor), mas **não** valida que o **token** `*_SELFTEST_OK` emitido por um self-test novo foi propagado ao `09`: o `$scriptRiskPattern` (~`:152`) não cobre a família `GENEXUS_*_SELFTEST_OK`, e o bloco de self-tests (~`:183-220`) valida menção a nome/motor, não ao token. Se uma frente futura adicionar self-test com token novo sem registrar o token no `09`, o gate **não avisaria**. **Não** é dano efetivo (`alta`): o backstop é a fase semântica + o painel reforçado (que de fato verificaram a propagação do `GENEXUS_DEPLOY_BIN_CLASSIFICATION_SELFTEST_OK` nesta frente); o gate só deixaria de avisar. Mesmo tipo de ponto cego de gate consultivo do follow-up acima (placeholder de commit).
- **Maturidade** — ideia (design em aberto). Direção: ensinar o gate a, para cada self-test novo/alterado no diff, extrair o(s) token(s) `*_SELFTEST_OK` que ele **emite** (string literal no `.ps1`) e confrontar a presença desse token no `09` (e/ou cobrir a família `GENEXUS_*_SELFTEST_OK` no `$scriptRiskPattern`). Decisões em aberto: como extrair o token de forma robusta (literal vs. interpolado), mapear token→linha do `09`, e manter consultivo (`warn`, sem reprovar). Self-test próprio. Origem: lacuna pré-existente apontada pelo deepseek-v4-pro na pré-push reforçada da frente `.ContainsKey` (2026-06-21); registrada para outra sessão.

## Reavaliar enriquecimento do manifesto de capacidades LLM e preservação de metadados de preferidos

- **Importância** — baixa (não bloqueia o uso atual: o manifesto é dica de oferta, nunca verdade do gate; há workaround manual/sondas vivas por rodada).
- **Maturidade** — ideia com triagem feita (há evidência local para uma parte, mas a frente precisa decidir escopo e risco antes de implementar).

Origem: reavaliação de 2026-07-11 após a pré-push reforçada da frente de fallback auditável da `xpz-llm-delegate`. Um revisor comparou a implementação com o plano temporário `Temp/revisao-por-pares/capability-fallback-plan-20260709-1458/manuscrito-v11.md` e apontou três itens previstos no plano, mas não implementados. Após reavaliação, eles **não foram tratados como essenciais para o push atual**; ficaram como ideias a revisar, porque "plano pediu" não basta para provar vantagem de produto.

Triagem dos itens:

1. **Codex `~/.codex/models_cache.json`** — candidato mais promissor. Nesta máquina existe `models_cache.json` com estrutura limpa (`fetched_at`, `etag`, `client_version`, `models`) e modelos reais listados. Vantagem: enriquecer o manifesto sem rede e sem depender de quota. Risco/decisão: só promover entrada quando o cache provar destino suficiente; não inventar `openai/<modelo>` quando a fonte não comprovar provider. Direção provável: fonte `cache`, confiança `medium`, sanitização agressiva e filtro de modelos ocultos/internos.
2. **`opencode models <provider>` no build do manifesto** — não implementar como default sem novo desenho. É sonda viva, útil em rodada operacional, mas volátil para um manifesto cacheável: pode depender de rede/provider, quota, latência e erro transitório. Direção aceitável: se virar frente, ser opt-in explícito (`probe`/snapshot), falha não fatal, erro resumido/sanitizado e sem quebrar o manifesto inteiro.
3. **Preservar campos desconhecidos no `preferred-reviewers.json`** — não preservar genericamente. A forward compatibility é desejável, mas este arquivo tem contrato de sanitização forte; campos desconhecidos podem carregar token, endpoint, path local, política velha ou semântica futura que o script atual não entende. Direção mais segura se houver caso real: bloquear `schemaVersion` futuro desconhecido e/ou preservar apenas uma whitelist explícita e sanitizada (`metadata`/`notes`), mantendo backup atômico como proteção contra perda irreversível.

Critério para retomar: caso real em que a ausência do cache Codex prejudique a oferta de revisores, ou decisão explícita de criar uma frente de capacidade LLM com probes opt-in. Não bundlar com correções de pré-push; tratar como evolução separada da `xpz-llm-delegate`, com self-tests e paridade no `09`/`SKILL.md` se algum contrato mudar.

## Fazer o manifesto de capacidades respeitar `disabled_providers` do opencode

- **Importância** — baixa (o manifesto é dica de oferta, nunca verdade do gate; o envio real revalida destino e sensibilidade por revisor). Efeito prático: a oferta de revisores pode listar modelos de um provedor que o opencode não roteia, induzindo a escolher um revisor que falharia no despacho.
- **Maturidade** — ideia (decisão de desenho em aberto). `Build-LlmDelegateCapabilityManifest.ps1` enumera todo bloco `provider` de `opencode.json/jsonc` (`enumeration=config`) e ignora `disabled_providers`. Direção: ler `disabled_providers` e omitir — ou marcar com diagnóstico/`hardVeto` — o provedor desabilitado em vez de reportá-lo como `availableInManifest=true`. Precisaria de caso novo em `Test-LlmDelegateCapabilityManifestSelfTest.ps1` e de decisão sobre o que fazer quando um provedor configurado está desabilitado (omitir vs. marcar). Paridade documental no `09`/`SKILL.md` se o shape do manifesto mudar. Distinta do item acima sobre `opencode models <provider>`, que é sonda viva, não leitura de config.
- **Origem** — observação na regeneração do manifesto em 2026-10-02: após atualizar `%LOCALAPPDATA%\xpz-llm-delegate\capabilities.json`, os 4 modelos `atlascloud/*` permaneceram listados como disponíveis ainda que `atlascloud` esteja em `disabled_providers` no `opencode.jsonc`; `rg` não encontra nenhuma leitura de `disabled_providers` em `scripts/`. Não afeta o gate de confidencialidade.

## Estender a detecção de limite de uso/taxa do provider aos adapters de delegação irmãos

- <!-- backend-parity: ignore --> **Importância** — média. Medição de 2026-08-30: faltava o mesmo diagnóstico nos **outros backends**: `Invoke-Gemini` e `Invoke-Copilot`.
- **Limitação consciente da fatia opencode (documentada 2026-08-30):** o log do provider é **global à máquina**; a classificação usa só janela temporal (mtime + timestamp de linha, quando existe), sem sessão/job/PID. Runs concorrentes (incluindo o painel em paralelo) podem cruzar atribuição de 429/cota. Dono da nota: `xpz-llm-delegate/SKILL.md` (bloco HTTP 410 / limite). Evolução possível: correlacionar evidência de log por sessão/job/PID — **não** misturar com a extensão aos adapters irmãos sem desenho próprio.
- <!-- backend-parity: ignore --> **Maturidade** — **parcial** (medição de 2026-08-30). Gemini/Copilot **não tinham assinatura nesta máquina** para reproduzir o caso real. **Não** fechar o item «Contrato de saída ESTRUTURADO dos adapters» (contrato tipado amplo dos adapters restantes), que está dentro da entrada «Detecção de truncamento fora do opencode (paridade dos adapters stdin/JSONL)».

<!-- backend-parity: ignore -->
**Origem:** frente da detecção de 429 no `Invoke-OpenCode` (2026-06-21), nascida de uma pré-push reforçada em que 3 modelos `ollama-cloud` (kimi/minimax/glm) "estouraram timeout" sem causa visível — era a **cota semanal** esgotada da conta ollama-cloud.

## Retry / re-despacho no caminho assíncrono opencode (`Start-`/`Watch-OpenCodeJob`)

- **Importância** — baixa-média. O Achado D (truncagem por `reason` ≠ `stop`) já é classificado no watcher (`result.json` rejeitado, `watcherExitCode=20`). No síncrono, `-MaxAttempts` pode re-disparar `truncated`/`no-completion`. No job, a truncagem **para** no resultado rejeitado: não há segunda tentativa. No painel isso vira `noResponse`/`error` conforme o orquestrador, sem a mitigação rara-de-cauda que o síncrono tem.
- **Maturidade** — ideia. O recorte **não** é copiar `-MaxAttempts` para o watcher. Quem re-dispara, quando, e o que acontece com um `result.json` já promovido são decisões de desenho ainda abertas.
- **Já fechado (não reabrir nesta entrada):** retry síncrono em `Invoke-OpenCode.ps1` (`-MaxAttempts`, `Test-OpenCodeRetrySelfTest.ps1`) — ver `historico/IdeiasImplementadas_202606.md` e a entrada «Variante de prompt read-only…» (RESOLVIDA E MIGRADA). Classificação de limite no watcher — fatia 2026-08-30, não é retry.
- **Ortogonal (não misturar):** «Resposta `stop` porém quase-vazia…» abaixo — veredito `ok` com texto raquítico; `-MaxAttempts` **não** cobre esse caso nem no síncrono.
- **A decidir, se a frente abrir:** (1) o re-despacho vive no `Watch-OpenCodeJob`, no `Start-OpenCodeJob`, ou só no orquestrador/painel depois de `resultAccepted=false`; (2) se o `result.json` da 1ª tentativa já foi promovido, clobber (exit 21) impede overwrite — retry precisa de novo `jobId` ou política explícita; (3) timeout do observador (`-WatchTimeoutSec`) e limite de uso/taxa na janela da tentativa **não** devem re-queimar cota (o síncrono já terminaliza nesses ramos).
- **Não** implementar de passagem numa correção documental. Ponteiro normativo: `xpz-llm-delegate/SKILL.md` (Achado D / «Síncrono-only o retry»).

**Origem:** gap G1 do Claude (semantic-only) na pré-push reforçada de 2026-08-30 (HEAD `a4b7f08`): o `SKILL` apontava follow-up no `999` e a entrada não existia.

## Reclassificar mecanicamente `failureAfterText` do Claude Code no painel

- **Importância** — baixa-média. O campo `failureAfterText` do `<GUID>.result.json` (backend claude-code, 2026-07-25) marca que o job produziu texto **e depois** falhou — tipicamente esgotamento de turno —, ou seja, que o parecer pode estar truncado. No painel, o Claude Code passou a usar `Invoke-ClaudeCodeAsync.ps1` via `Invoke-LlmDelegatePanelDispatch.ps1` (2026-07-29): o sidecar tipado já impede aceitar stdout em timeout, encerramento sem terminal válido ou falha de limpeza sensível. Ainda resta a política de decisão: quando houver texto aceito com evidência residual de truncamento em `failureAfterText`, a decisão sobre aproveitar o parecer continua na reclassificação **pós-hoc humana** do `15` (`responded`→`noResponse`). «Registrado no sidecar/ledger» não é «impedido por política».
- **Maturidade** — ideia, agora reescopada. O consumidor natural continua sendo o orquestrador/closeout da revisão por pares, não o adapter síncrono: a frente de 2026-07-29 já fechou a mudança de transporte do Claude Code no painel e o contrato tipado mínimo. O que falta decidir é se `failureAfterText` deve virar sinal mecânico de `noResponse`, ressalva obrigatória no recibo, ou apenas critério de triagem humana com exposição mais visível.
- **Não** transformar em bloqueio automático sem essa decisão: um parecer com texto parcial ainda pode ser utilizável, e recusá-lo mecanicamente derrubaria respostas legítimas.

**Origem:** revisão pré-push reforçada de 2026-07-25, ao fechar o gap encadeado do caminho assíncrono (ver `historico/IdeiasImplementadas_202607.md`). Apontado na triagem como limite consciente da correção: o campo fecha a perda de evidência, não a decisão.

**Relacionado:** «Detecção de truncamento fora do opencode (paridade dos adapters stdin/JSONL)» abaixo (contrato de saída tipado dos adapters restantes); `scripts/Invoke-ClaudeCodeAsync.ps1`, `scripts/ClaudeCodeCliSupport.ps1`, `scripts/Watch-ClaudeCodeJob.ps1`, `scripts/Invoke-LlmDelegatePanelDispatch.ps1`; `15-revisao-por-pares.md`.

## Paridade mínima de evidência de cota na rota síncrona Claude Code (residual)

- **Importância** — baixa (reflexão futura, não gap ativo). Oriunda do item 5 da frente «Preservar mais evidência quando o `claude` sai `1` sem saída classificável» (implementada em 2026-09-01; ver `historico/IdeiasImplementadas_202609.md`).
- **Maturidade** — ideia; decisão de frente dedicada.
- A rota síncrona (`Invoke-ClaudeCode.ps1`, `--output-format text`) agora extrai sentinelas textuais de spend-limit quando o Claude Code emite a mensagem no stdout/stderr, mas **não** produz o estado estruturado `quota` reservado ao sidecar assíncrono (`Invoke-ClaudeCodeAsync.ps1`, stream-json + circuito). Avaliar se a rota git-capable sync precisa de paridade mínima de evidência de cota (text sentinels e/ou opção stream-json) sem misturar o circuito do painel.
- **Não** é um gap ativo: a melhoria já entregue resolve os três modos de falha de diagnóstico medidos em 2026-08-31.

<!-- backend-parity: ignore -->
**Relacionado:** `xpz-llm-delegate/SKILL.md` (backend Claude Code, rota sync vs async); `historico/IdeiasImplementadas_202609.md`.

## Perfil git-capable opcional para Claude Code CLI na delegação XPZ (painel / pré-push reforçada)

- **Importância** — média (gap real com workaround manual: o adapter síncrono direto **já** funciona fora do painel; dentro do painel, Claude permanece semantic-only e a pré-push reforçada (`14`) não converge se o revisor preferido for esperado como git-capable no despacho paralelo).
- **Maturidade** — ideia (Posição B deliberada e documentada; mudança exige decisões de segurança, não só ligar um flag).

**Estado medido (atualizado 2026-11-04, decisão humana A).** No painel (`Invoke-LlmDelegatePanelDispatch.ps1`), Claude Code CLI entra como **semantic-only por papel** (dossiê / fase semântica / **não** âncora), **não** porque «não tem shell»:

1. `$ContentionKeys['claude-code']` bloqueia `permissionMode`, `tools` e afins no `invokeArgs` (Posição B) — painel **herda** o default do adapter.
2. Default dos adapters: `PermissionMode=plan` e `Tools=Bash,Read,Glob,Grep` (Bash sob `plan`). Consulta restrita = `-Tools Read,Glob,Grep` **fora** do painel.
3. `bypassPermissions` permanece proibido. Bash **≠** sandbox Codex: `permissions.allow` casa **forma** (máquina/projeto), não conteúdo — residual declarado (scripts allowlistados e outras entradas `allow` podem mutar se o modelo for induzido).
4. Gate 2026-11-04: RO (`git` + `Test-*KbSetupFreshness`) OK sob `plan`+Bash na KB teste; escritas sem efeito (modelo frequentemente não emite `tool_use` de escrita sob `plan`). Em `kb-sensitive`, stream some — higiene pós = efeito observado (`git status` antes/depois), não «olho no ledger».

**Ainda aberto:** promover Claude a **âncora git-capable in-panel** (mecânico sob `plan` sem hook contaminante; perfil/`dontAsk`+`default`). Esta frente **não** fecha isso.

**Fora do painel**, git-capable **já funciona** via adapter síncrono direto — medido na mesma sessão:

```powershell
Invoke-ClaudeCode.ps1 -MessagePath <arquivo> -Tools default -PermissionMode dontAsk -TimeoutSec 1800
```

Smoke test retornou `HEAD` correto em ~13 s; a falha no painel foi **modo de invocação**, não incapacidade do CLI.

**Por que não basta «corrigir a chamada» no painel atual.** Relaxar `$ContentionKeys` ou injetar `-Tools default -PermissionMode dontAsk` no despacho **sem frente dedicada** quebraria a Posição B fail-closed: Bash no cwd do repositório ≠ sandbox read-only do Codex; o risco de execução arbitrária precisa ser avaliado antes de qualquer perfil git-capable in-panel.

**Direção de reforma cuidadosa (decisões em aberto).**

1. **Perfil explícito** — ex.: `git-capable-pre-push` ou flag de payload `public` que autorize o modo ampliado só em contextos delimitados (pré-push reforçada? revisão por pares com recibo?).
2. **`$ContentionKeys` e dispatcher** — relaxar ou perfilar as chaves bloqueadas do `claude-code`; injetar `-Tools default -PermissionMode dontAsk` só quando o perfil estiver ativo; manter fail-closed como default.
3. **Transporte** — decidir se git-capable in-panel usa rota assíncrona existente (`Invoke-ClaudeCodeAsync.ps1`) com defaults condicionais, rota síncrona dedicada no dispatcher, ou continua **fora** do painel (workaround documentado).
4. **Paridade doc↔motor** — `xpz-llm-delegate/SKILL.md`, `14-revisao-pre-push-reforcada.md`, `02-regras-operacionais-e-runtime.md`, matriz operacional do `14` (§ *Matriz operacional — capacidade × transporte*).
5. **Testes e revisão de segurança** — self-tests do dispatcher, AST Guard dos 5 mapas, cenário adversarial de Bash no cwd; comparar com contenção já feita no opencode (`reviewer-ro`), no Codex (`read-only`) e no Antigravity (`public-review`: perfil explícito, `--mode plan`, pasta temporária fora de repositórios e recusa de `-Cd`; referência de isolamento do contexto de trabalho, sem constituir sandbox de segurança).

**Workaround vigente (sem implementar esta frente).**

- **Semantic-only no painel:** dossiê + `Invoke-ClaudeCodeAsync.ps1` (como hoje).
- **Git-capable:** `Invoke-ClaudeCode.ps1` **direto**, fora do `Invoke-LlmDelegatePanelDispatch.ps1`, com flags explícitas acima — não contar como voz git-capable do painel na convergência do `14`.

**Não** implementar como hotfix de timeout ou troca de modelo no preferido: o smoke test provou que o CLI responde; o bloqueio é contrato de segurança do painel.

**Relacionado:** «Reclassificar mecanicamente `failureAfterText` do Claude Code no painel» e «Fallback de voz anthropic no painel quando o subagente nativo cai em 529» acima (rotas assíncronas semantic-only); «Registro de backend novo na `xpz-llm-delegate`» (governança de `$ContentionKeys`); `14-revisao-pre-push-reforcada.md` (≥1 git-capable no painel); `xpz-llm-delegate/SKILL.md` (~Posição B, matriz de backends).

**Origem:** dogfooding da pré-push reforçada schema 3 preferidos por orquestrador (2026-08-28): Claude no painel falhou com `plan` + `Read,Glob,Grep`; chamada direta com `-Tools default -PermissionMode dontAsk` confirmou git-capable; usuário concluiu que a contenção é intencional e pediu registro no `999`.

## <!-- backend-parity: ignore --> Modo dossiê compacto para revisores semantic-only / argv-limited (pré-push reforçada)

- **Importância** — média (revisor semantic-only omitido por tamanho do payload impede convergência do painel; workaround hoje é omitir o revisor ou trocar backend — não há modo de transporte enxuto).
- **Maturidade** — ideia (estudar com calma em sessão dedicada **antes** de implementar; decisões de o que manter vs cortar ainda em aberto).

<!-- backend-parity: ignore -->
**Problema medido (dogfooding pré-push reforçada schema 3, 2026-08-28).** `Build-PrePushReviewDossier.ps1` monta Seção A (git bruto) incluindo **`git diff origin/main..HEAD` integral**. Na frente schema 3 (6 commits, diff amplo), o dossiê ficou com **~354k caracteres**. Backends **argv-limited** (Copilot, Gemini, Antigravity — teto ~30k pelo guard do dispatcher) recebem `unavailable` + `reason=dossier-too-large` e **somem do painel**. Medido: Antigravity omitido por esse motivo na rodada de dogfooding.

**O que o semantic-only precisa de fato (hipótese a validar).** Para a fase semântica read-only do `13`, o revisor lê árvore viva + contexto git **resumido** + JSON mecânico rotulado «não verdade» — não necessariamente o diff linha a linha inteiro. Fatos úteis: `HEAD`, intervalo, lista de commits, arquivos tocados, `git diff --stat`, trechos citados sob demanda pelo git-capable, saída de `Invoke-PrePushMechanicalChecks.ps1 -AsJson`.

**Direção candidata (não implementar sem desenho).**

1. **Flag ou perfil** — ex.: `-Compact` / `-DiffMode stat|none|full` em `Build-PrePushReviewDossier.ps1`.
2. **Default conservador** — manter `full` como hoje; compact só quando orquestrador/dispatcher pedir (pré-push reforçada com argv-limited no painel).
3. **Contrato doc** — alinhar `13` («Modo assistido por dossiê»), `14` (omissão por tamanho) e `xpz-llm-delegate/SKILL.md` (stdin-dossier vs argv-limited).
4. **Risco a avaliar** — compact demais pode esconder gap que só aparece no diff; definir o que o git-capable **deve** cobrir vs o que o semantic-only pode opinar sem diff integral.

**Não** implementar como hotfix na sessão de dogfooding: o usuário pediu registro no `999` para estudo posterior.

**Relacionado:** «Perfil git-capable opcional para Claude Code CLI…» acima (mesma rodada); `14-revisao-pre-push-reforcada.md` (omissão `dossier-too-large`); `scripts/Build-PrePushReviewDossier.ps1`; entrada «Centralizar a fonte de verdade…» (eixo `argv-limited` vs `stdin-dossier-capable`).

**Origem:** dogfooding pré-push reforçada schema 3 (2026-08-28): Antigravity omitido com dossiê ~354k > ~30k argv; usuário pediu anotação no `999` para nova sessão antes de implementar.

## Compatibilidade de assinatura do mecânico injetado via `-MechanicalScriptPath` (dossiê pré-push)

- **Importância** — média (Seção B do dossiê falha em repositório consumidor com checker local estreito; semantic-only pode acusar falso impedimento de push por `pushReadiness` ausente, mesmo com git-capable + checker canônico verdes).
- **Maturidade** — ideia (sintoma medido; remédio de desenho em aberto — não misturar com «Modo dossiê compacto» acima).

**Problema medido (2026-08-28, pré-push reforçada no repositório `Genexus-Open-API-Builder`).** `Build-PrePushReviewDossier.ps1` aceita `-MechanicalScriptPath` para apontar o checker do **repo alvo**, mas a invocação hardcoda sempre:

```powershell
& $mechanicalScript -RootPath $resolvedRoot -BaseRef $BaseRef -AsJson
```

Isso casa com `scripts/Invoke-PrePushMechanicalChecks.ps1` **deste** repositório de skills (`-RootPath`/`-BaseRef` existem). O checker local do Open API Builder só declara `-AsJson` (e `-Fetch`); a chamada explode com `A parameter cannot be found that matches parameter name 'RootPath'`, o builder captura a exceção, a Seção B fica `mechanicalStatus=failed` / sem JSON, e o revisor semantic-only (Claude Code) tratou a ausência de `pushReadiness` como **Com impedimento para push** — falso positivo frente ao mecânico canônico já `readyLocal` (orquestrador + Kimi + Codex).

**Não é** o eixo tamanho/`dossier-too-large` (entrada «Modo dossiê compacto»): mesmo com dossiê pequeno, a Seção B continua quebrada se a assinatura do script injetado não aceitar `-RootPath`/`-BaseRef`.

**Direções candidatas (escolher numa sessão; não hotfix sem desenho).**

1. **Builder (skills)** — sondar parâmetros do script mecânico (ou tentar `-AsJson` + `cwd`/`Push-Location` no root) e só passar `-RootPath`/`-BaseRef` quando existirem; self-test com fake checker estreito.
2. **Checker consumidor** — alargar a assinatura local opcionalmente (`-RootPath`/`-BaseRef` no-op ou reais) para casar com o builder atual.
3. **Contorno de orquestrador** — montar Seção B colando o JSON já obtido pela forma canônica do repo alvo; frágil, só sessão.

**Relacionado:** «Modo dossiê compacto…» (mesmo builder, outro eixo); «Matriz git-capable…» em `historico/IdeiasImplementadas_202608.md` (invariante ≥1 git-capable cobre Seção A, mas não impede falso gap na Seção B); `13` («Modo assistido por dossiê»); `scripts/Build-PrePushReviewDossier.ps1` (`-MechanicalScriptPath`).

**Origem:** triagem humana na pré-push reforçada do Open API Builder (gap G4 do Claude semantic-only, 2026-08-28); usuário pediu anotar no `999` após confirmar que as entradas do dia não cobriam o caso.

## Extrair `Find-GitExecutable` compartilhado (hoje uma única cópia, em `Initialize-XpzSkillsRepoGit.ps1`)

- **Importância** — baixa/média (hoje há uma única cópia; se uma segunda surgir e divergir, o veredito de bootstrap e de auditoria pode diferir sem gate mecânico detectar).
- **Maturidade** — ideia (não refatorar na frente corrente; registrar e extrair em sessão dedicada).

**Estado medido em 2026-08-28 (superado; ver o registro de 2026-12-03 em `historico/IdeiasImplementadas_202612.md`):** `Find-GitExecutable` estava **idêntico** em:

1. `scripts/Initialize-XpzSkillsRepoGit.ps1`
2. `Initialize-NexaRepoGit.ps1` (removido em 2026-12-03; sem cópia atual)
3. `scripts/Test-XpzSkillsRegistration.ps1` (cópia removida em 2026-12-03, quando a auditoria deixou de depender de git para bootstrap da `nexa`; sem cópia atual)

Mesmos três caminhos hard-coded (`%ProgramFiles%\Git\cmd`, x86, `%LOCALAPPDATA%\Programs\Git\cmd`). O repositório já tem convenção de suporte compartilhado por dot-source (`*CliSupport.ps1`, `GeneXusObjectTypeCatalogSupport.ps1`, etc.).

**Direção candidata (não implementar agora).** Extrair para um `GitExecutableSupport.ps1` (ou estender suporte existente), dot-source nos consumidores que existirem (hoje só `Initialize-XpzSkillsRepoGit.ps1`), self-test de descoberta com fixture de paths. Avaliar se scoop/choco/portátil devem entrar no fallback — ortogonal à extração.

**Não** misturar com hotfixes de self-test da auditoria nexa (PATH mínimo já tratado à parte).

**Relacionado:** `xpz-skills-setup/SKILL.md`; `scripts/Initialize-XpzSkillsRepoGit.ps1` (única cópia ativa hoje).

**Origem:** gap G2 do Claude (semantic-only) na pré-push reforçada de 2026-08-28 (HEAD `b21c808`); triagem humana pediu anotar no `999` sem refatorar nesta frente.

## Confinar leitura do revisor opencode + liberar em `kb-sensitive`/pasta paralela (eixo de leitura — ADIADO)

- **Importância** — alta (risco de vazamento efetivo de segredo local: arquivos `.env` costumam conter senhas, tokens, chaves de API e strings de conexão; os eixos de execução/escrita e rede por tool já foram fechados, mas a leitura dentro do cwd ainda pode expor segredo ao modelo externo).
- **Maturidade** — pesquisa/ideia para o restante do eixo de leitura. O recorte de conteúdo `.env`/variantes foi implementado e validado em 2026-10-08, com fixtures completos 1.18.33; registro em [histórico mensal](historico/IdeiasImplementadas_202610.md#proteção-mínima-de-conteúdo-env-no-reviewer-ro). Faltam mecanizar cwd-seguro e liberar `kb-sensitive`/pasta paralela; não há isolamento integral.
- **Restrição de desenho:** nunca trocar o catch-all `"*": deny` por lista de negações explícitas; é ele que mantém a contenção quando o CLI ganha ferramentas novas. Medição de 2026-08-16 em `historico/IdeiasImplementadas_202608.md`.
- **Segue ADIADO após o recorte:** (a) mecanizar cwd-seguro — escolher ambiente sem outros segredos não-versionados continua operacional; `read` autoriza caminhos relativos a `instance.worktree`, que pode diferir do cwd. Logs/caches, links/aliases, nomes fora dos padrões (`.env~`/`.env-example`), dados já no prompt/dossiê, instruções automáticas e nomes visíveis seguem residuais. (b) liberar opencode em `kb-sensitive`/pasta paralela — continua `unavailable` no dispatcher; depende da contenção mais ampla e provisão project-local, sem alteração nesta frente.

**Origem:** recorte **adiado** da frente least-privilege do revisor opencode (D-min), congelada por revisão por pares (8 rodadas / 4 famílias). A frente foi implementada em 2026-07-04 (ver `historico/IdeiasImplementadas_202607.md`); o que resta é só o eixo de leitura.

<a id="skill-xpz-llm-delegate-invariante-catch-all-20261203"></a>

## Codificar no `xpz-llm-delegate/SKILL.md` a invariante do catch-all do `reviewer-ro` — 2026-12-03

- **Importância** — média (a contenção do revisor depende hoje só do guard em código; uma mudança futura no guard ou em um adapter pode trocar o catch-all por negações explícitas sem que a skill diga que isso não deve ser feito).
- **Maturidade** — pronta para implementar (a regra e o ponto de inserção no guard estão identificados; falta plano aprovado, revisão do texto e pré-push).

**Origem.** Limpeza do 999 de 2026-12-03: a regra «nunca trocar o catch-all `"*": deny` por lista explícita de negações» aparecia só como nota de contexto, sem texto normativo no `SKILL.md`.

**Escopo.** Acrescentar ao `SKILL.md`, junto da descrição do guard, a invariante de que o último catch-all `* / * / deny` é o que garante a contenção e não deve ser substituído por lista de negações.

**Relacionado.** `xpz-llm-delegate/SKILL.md` (guard que valida o último catch-all); `.opencode/agent/reviewer-ro.md` (`"*": deny`); `opencode-reviewer-ro-least-privilege-design.md`; entrada «Confinar leitura do revisor opencode» acima.

## Declarar o nível de esforço de raciocínio por revisor/harness

- **Importância** — média-alta (afeta a **qualidade** do parecer e a **auditabilidade** do recibo).
- **Maturidade** — parcial avançada (2026-09-28): o harness de painel aplica `reasoningEffort` em Claude Code, Codex e opencode e registra `effortApplied` por revisor; o closeout prefere esse registro. **Pendente:** levantamento de Copilot, Gemini, Antigravity e Grok (hoje `unsupported`) e o subagente nativo.

**Origem:** ressalva levantada em 2026-08-16 ao promover o Codex `gpt-5.6-luna` a rank 1.

## Resposta `stop` porém quase-vazia escapa do veredito e do retry (gate de qualidade/aderência ausente)

- **Importância** — baixa-média (ruído **silencioso** no painel: uma voz pode "responder" sem opinar e ainda contar como revisor válido, enfraquecendo a diversidade sem alarme).
- **Maturidade** — ideia (achado empírico; direção em aberto).
- **Achado (experimento controlado 2026-06-23):** o `Get-OpenCodeCompletionVerdict` (`scripts/OpenCodeStreamSupport.ps1`) classifica como `ok` **qualquer** stream que termine em `reason=stop` **com texto não-vazio** — não há piso de tamanho/substância. Observado: `minimax-m3` terminou `stop` com **414 chars** (vs. ~16k da run cheia do mesmo modelo no mesmo pedido). Como o veredito é `ok`, o `-MaxAttempts` **não** re-tenta (só re-tenta `truncated`/`no-completion`) e, no painel, entra como `responded`. É modo de falha **distinto** do truncamento (lá o turno para no meio em `tool-calls`; aqui "termina" limpo sem dizer nada).
- **Modo adjacente — fabricação de contagem por lacuna no dossiê (medido 2026-08-24):** distinto do parecer raquítico acima (lá o revisor diz **pouco**; aqui ele diz número **errado** com confiança). Na rodada 1 da pré-push reforçada, o `minimax-m3` afirmou que a frente «reduziu o universo de 361 para 8 candidatas, eliminando 353» — números que não correspondiam a medição alguma, e com a causalidade invertida (361 era o total **pós**-mudança). Causa provável: o dossiê mostrava 33 candidatas e o `999` citava 361, sem o `truncatedProseCount=328` que reconcilia os dois — o campo existia no motor e era descartado pelo orquestrador. **Depois** de o campo passar a ser projetado (commit `9c508d8`), o mesmo modelo, no mesmo painel, citou as contagens corretas em duas rodadas seguidas e sem inventar aritmética. Sugere que parte da fabricação numérica é **induzida por lacuna de dado verificável no material**, não só propensão do modelo — e que suprir o dado é mitigação mais barata que qualquer heurística de piso. Não generalizar de um caso: vale como hipótese com uma observação a favor, não como lei.
- **Hoje:** a única rede é o orquestrador reclassificar para `noResponse` **post-hoc** (`15-revisao-por-pares.md`) — manual e fácil de escapar.
- **Direção em aberto:** heurística de piso (ex.: tamanho mínimo, ou razão texto-final vs. narração) ou checagem de aderência pós-stream. **Ortogonal** ao Achado D e ao `-MaxAttempts` — não confundir com truncamento. Cuidado: piso por tamanho pode gerar **falso-positivo** em parecer legitimamente curto (ex.: "sem gaps").

**Origem:** experimento controlado do truncamento das vozes coder (2026-06-23); gap derivado da frente «variante read-only» (migrada ao histórico). Achado e priorizado por **revisão por pares** (5 vozes / 3 famílias: anthropic nativo, openai/Codex gpt-5.5, ollama-cloud deepseek-v4-pro/glm-5.2/kimi-k2.7-code).

## Fallback de voz anthropic no painel quando o subagente nativo cai em 529

- **Importância** — baixa-média (atrito real: bloqueou a 4ª voz do painel por ~15 min). O painel de revisão por pares pode usar o **subagente nativo** (ferramenta Agent/`Task`) com `targetModelKey` próprio (schema 3, `backend=orchestrator-native`) — a família no piso é o Criador dessa chave (tese B), **não** a ferramenta orquestradora nem um modelo “fixado na sessão”. Quando a API do criador escolhido está sobrecarregada, o spawn pode falhar com **HTTP 529 Overloaded** repetido (observado 2026-06-21: `opus-4.8` deu 529 ×4 seguidos), e **não há fallback automático** nesta frente.
- **Maturidade** — pronta para implementar (a rota CLI já existe). Direção: quando o nativo com criador `anthropic` estiver indisponível por 529, o painel pode despachar a voz anthropic por um revisor `backend=claude-code` com `model=claude-opus-4-7`; no painel, essa rota deve usar o contrato assíncrono `scripts/Invoke-ClaudeCodeAsync.ps1` via dispatcher, não o adapter síncrono. É recuperação do **criador `anthropic`** por CLI, independente do spawn nativo — não confundir com “voz da ferramenta corrente”. Formalizar em `15-revisao-por-pares.md` (composição/resiliência) e/ou `xpz-llm-delegate/SKILL.md` (mecanismo). Cuidado: `claude-opus-4-7` casa a chave de destino `anthropic/claude-opus-4-7` (gate por destino inalterado); só recupera a voz anthropic do painel, não substitui diversidade de outros criadores. **Não** implementar o fallback 529 nesta frente de schema 3/cascata. Origem: pré-push reforçada do pacote `.ContainsKey`+429 (2026-06-21); alinhada ao contrato assíncrono do Claude Code no painel em 2026-07-29; premissa alinhada à tese B em 2026-08-27.

## `Test-PrePushNewTokenPropagation`: não sinalizar termo que já existia em `origin/main` (falso-positivo de "introduzido")

- **Importância** — baixa (consultivo, não bloqueia; mas o ruído custa triagem repetida em toda rodada e por revisor). Na reforçada de 2026-06-21, o gate disparou **16 candidatas** do par `KbMetadataPath`/`BuildResultJsonPath` que **todos** os revisores tiveram de triar como justificadas. O glm-5.2 provou que a **premissa do gate é falsa**: `KbMetadataPath` **já existia** em `origin/main` (não foi "introduzido no diff") — o gate casou a **co-ocorrência** do termo no diff, não a introdução.
- **Maturidade** — pronta para implementar. Direção: antes de sinalizar um termo como "novo/introduzido", o `scripts/Test-PrePushNewTokenPropagation.ps1` confronta o termo contra o **`BaseRef`** (`origin/main`): se o token **já aparece** em `origin/main` (fora do diff), não é novo → não gerar candidata. Reduz falso-positivo sem perder a detecção de termos genuinamente novos. Self-test próprio. Manter consultivo (`warn`). Origem: pré-push reforçada do pacote `.ContainsKey`+429 (2026-06-21).

## Robustez do perfil Antigravity `public-review`: cinco riscos residuais

- **Importância** — média para o item (1), baixa-média para os demais. Nenhum bloqueia push; todos vieram de leitura de código, não de incidente observado.
- **Maturidade** — ideia; cada item pede desenho próprio antes de mexer.

1. **`Get-WorkspaceAncestorDiagnostics` sobe até a raiz do drive** (`scripts/Invoke-Antigravity.ps1`). Se **qualquer** ancestral de `%TEMP%` tiver `.git` — home versionado com dotfiles é prática comum —, o backend fica **permanentemente** em `unsafeWorkspace`, e a mensagem não aponta qual ancestral causou a recusa. Modo de falha silencioso e difícil de diagnosticar: o revisor some do painel sem causa legível. É o mais concreto dos cinco.
2. **Kill por PID observado.** Desde 2026-12-25 a limpeza do `finally` guarda PID e hora de criação, só encerra processo em que os dois conferem e ignora filho de PID reaproveitado. Residual: se o processo alheio que herdou o PID também já terminou, não há como distinguir os filhos dele, que ainda podem ser encerrados; e o ramo de timeout encerra por PID logo após a enumeração, com o runner vivo. Janela muito estreita, consequência alta — fechar de vez pede job object.
3. **Polling de `Get-CimInstance Win32_Process` a 10 Hz por até 300 s por revisor**, com o `deadline` avaliado **depois** da enumeração: em painel paralelo é carga não trivial, e o timeout escorrega pelo custo da própria consulta.
4. **`agy --version` virou dependência dura** do recibo sem estar no contrato de descoberta validado por `Test-AntigravityHelpSupportsContract`, que existe justamente para «distinguir o CLI certo». Os três ramos de erro passaram a ter cobertura de self-test, mas o contrato de descoberta não conhece a flag.
5. **Comentários anti-regressão removidos** de `AntigravityCliSupport.ps1` (o porquê de `exhausted` não entrar solto no padrão de cota, e de `\bauth\b` não casar «authentication»). O conhecimento sobrevive no `SKILL.md`, mas quem editar o regex não vê o aviso ao lado dele — que é onde ele protege.

**Origem:** 2ª rodada do painel da pré-push reforçada de 2026-08-24, revisor Claude Code (`anthropic/claude-opus-5`), na seção «riscos de robustez» do parecer. Os três **gaps** da mesma leitura (precedência de cota sobre `reason` do recibo, ramo morto `refusedSensitivity`, cobertura ausente do suporte) foram corrigidos na hora; estes cinco ficaram por decisão humana de não misturar robustez especulativa com correção de defeito confirmado.

## `Test-PrePushNewTokenPropagation`: par por morfema genérico de sufixo (`Path`) cruza contratos distintos

- <!-- backend-parity: ignore --> **Importância** — média (maior que a do falso-positivo de «introduzido» acima, e por mecanismo **diferente**). Os adapters citados a seguir são **amostra dos arquivos afetados**, não enumeração do conjunto de backends. `Test-TokensRelated` aceita o par quando prefixo **ou** sufixo comum tem >= 4 chars. `Path`, `Name`, `List` e afins são sufixos de **tipo**, não raiz de contrato: casam qualquer par de parâmetros que termine igual, ainda que pertençam a contratos sem relação. Medido na pré-push de 2026-08-24 (intervalo do perfil Antigravity `public-review`): dos 3 pares sobreviventes, `ReceiptPath`/`MessagePath` (123 candidatas) e `ScratchPath`/`MessagePath` (122) responderam por **245 das 361** — parâmetros de contratos distintos: os de origem pertencem só ao `Invoke-Antigravity.ps1`, o pareado é comum aos adapters (contrato em `xpz-llm-delegate/SKILL.md`, dono normativo). Dos 24 arquivos com candidata desse par, **13 nem mencionam Antigravity/`agy`** (`Invoke-OpenCode.ps1`, `Invoke-Codex.ps1`, `Invoke-Gemini.ps1`, `Start-ClaudeCodeJob.ps1` e outros): nenhum poderia estar defasado quanto a `-ScratchPath`.
- **Risco real** — não é custo de triagem: o teto de truncamento vale só para `prose`, e a disciplina de classe protege as não-prosa (ver `13-revisao-pre-push.md`, passo 2, dono normativo). É **falso negativo por diluição**: com `truncatedProseCount=328` na mesma medição, uma candidata de prosa legítima tem alta chance de cair entre as truncadas e nunca ser vista. O risco fica confinado à classe `prose` — a de menor valor acionável — justamente porque aquela disciplina já cobre as demais.
- **Maturidade** — ideia (direção clara, calibração em aberto). Direções possíveis: exigir **prefixo** comum (não sufixo), elevar o limiar, ou manter sufixo só quando ele não for sufixo de tipo conhecido (lista curta: `Path`, `Name`, `List`, `Json`, `Sec`). Qualquer calibração precisa ser confrontada contra o exemplo canônico do `13-revisao-pre-push.md` (passo 2), que casa por **prefixo** e é exatamente o que o gate existe para pegar — não pode ser perdido. O self-test já tem fixture desse caso, então a regressão é detectável. Manter consultivo (`warn`).
- **Relação com a entrada anterior** — são eixos **distintos** e independentes: aquela trata de token que **já existia** em `origin/main` (`model`/`mode`, 116 candidatas na mesma medição, com `--model` já presente em `origin/main`); esta trata de token **genuinamente novo** (`ReceiptPath`/`ScratchPath` ausentes em `origin/main`) pareado com token de **outro** conjunto. Corrigir uma não corrige a outra.
- **Estado (2026-11-16)** — **parcialmente tratado, não fechado.** Parâmetros comuns do PowerShell como token antigo (`LiteralPath`, `Verbose`, `WhatIf` etc.) só casam alias que os estende (`InputLiteralPath`); o par `PlanPath`/`LiteralPath` que gerava 497 das 500 candidatas exibidas saiu (self-test `Test-PrePushNewTokenPropagationSelfTest.ps1`). **Continua aberto** o caso de sufixo de tipo entre contratos do projeto (`ReceiptPath`/`MessagePath`, `ReceiptPath`/`ScratchPath`), que não foi calibrado: qualquer restrição nova pode esconder um alias real (ex.: `InputPath`/`Path`, citado no próprio gate) e exige medição antes de mudar.
- **Origem** — fase semântica da pré-push de 2026-08-24, ao explicar o volume de candidatas do intervalo do perfil Antigravity `public-review`. A primeira leitura atribuiu o ruído a tokens genéricos pré-existentes (`Cd`, `Force`, `Recurse`); a inspeção dos pares reais mostrou que esses nem viram par — o filtro de morfema os descarta —, e que o gerador dominante era o sufixo `Path`.

## `Test-PsScriptsParse` e gates de paridade de enumeração: varredura do disco inclui arquivos fora do git

- **Importância** — baixa (nos gates de paridade, só gera aviso falso, sem bloquear; no de sintaxe, só atrapalha se uma cópia em `Temp/` ou `.claude/worktrees/` tiver erro de sintaxe; nesse caso o passo mecânico da pré-push falha sem motivo real).
- **Maturidade** — ideia (falta decidir se o motor passa a depender do Git).

**O que se sabe.** `scripts/Test-PsScriptsParse.ps1` procura os `*.example.ps1` com `Get-ChildItem -Recurse` sobre a raiz, excluindo só `historico/`. Em 2026-12-28, nenhuma cópia tinha erro.

**Direção.** Enumerar por `git ls-files`, em vez de ler o disco. Avaliar antes se molde novo, ainda não rastreado, deve continuar sendo conferido; nesse caso, usar `--cached --others --exclude-standard`, como em `Test-PrePushTraceabilityCoverage.ps1`.

**Gates de paridade de enumeração.** `Test-PrePushGateEnumerationParity` lista do disco os `.md` da raiz; `Test-PrePushBackendEnumerationParity` lista os da raiz e, com recursão, os de `xpz-llm-delegate/`. Em teste de 2026-12-28 num clone, rascunhos não rastreados nesses lugares geraram avisos falsos nos dois. A direção é a mesma: enumerar por `git ls-files`. Os worktrees de `.claude/worktrees/` e as cópias em `Temp/` da raiz não entram nessas varreduras.

**Arquivos soltos em `scripts/`.** `Test-PyScriptsParse.ps1` lista do disco os `.py` de `scripts/`, e `Test-PsScriptsParse.ps1` faz o mesmo com os `.ps1`. Em teste de 2026-12-28 num clone, um arquivo não rastreado com erro de sintaxe nessa pasta reprovou cada um deles. Aqui a leitura do disco pode ser desejável, porque confere o script novo antes do commit; decidir junto com o caso do molde novo.

**Cuidado ao usar `git ls-files`.** Sem `-c core.quotePath=false`, o Git devolve entre aspas e com escapes o caminho que tem acento, e o arquivo some da varredura sem aviso. O teste confirmou isso em `Test-PrePushSharedScriptSkillCoverage`; os outros gates da pré-push que já usam `git ls-files` fazem a chamada do mesmo jeito. Em 2026-12-28, nenhum `.md` versionado tinha caminho com acento.

**Origem.** Eixo vizinho visto em 2026-12-28, ao corrigir o mesmo defeito em `Test-PrePushSharedScriptSkillCoverage.ps1`.

## Maturar a Fase 2b da rotina pré-push de pasta paralela de KB (Fase 2b da skill `xpz-kb-parallel-pre-push`, hoje classificador documental)

**Importância:** média (o sub-caso **destrutivo** tende a `alta` — falso negativo de regressão por dependente não enumerado; hoje mitigado só pelo build)
**Maturidade:** ideia (decisões de runbook em aberto por `decisao-001`; alguns sub-achados abaixo já são "pesquisa feita")

**Origem:** sessão 2026-06-12, a pedido do usuário. Estudo do experimento incubado em `C:\Dev\Prod\Gx_FabricaBrasil\pre-push-routine` (8 experimentos + `decisao-001`) e coleta de dados **read-only (consulta de fora)** contra o push real pendente da KB FabricaBrasil (10 commits, frente "OperacaoItem — Título Intermediário"). O experimento ainda **não** é referenciado em nenhuma skill nem no `09`.

### O experimento existente (resumo)

Rotina pré-push específica para pasta paralela de KB, em 3 fases: **Fase 1 mecânica** (orquestrador `Invoke-FabricaBrasilPrePushPhase1.ps1`, 11 gates G1–G5/K1–K4/K8/K9/K11, exit codes, `-AsJson`, princípio de delegação — K8/K9 consomem gates canônicos), **Fase 2a estrutural** (parcial scriptada: higiene de frente/pacote + checklist de agente) e **Fase 2b regressão** (deliberadamente **não** scriptada — `decisao-001`). Conclusão empírica dos experimentos 005/006: o cheque **autoritativo** de regressão é o **Specify+Build** (`xpz-msbuild-build`), não a análise estática de XML; o estático é triagem barata antes do build.

### O buraco empírico: perfil estrutural-aditivo

Os 8 experimentos só exercitaram mudança em rules `[web]` (003) e em corpo de Procedure (004-piloto). O perfil **Transaction ganhando atributos via FK de subtype** nunca foi coberto. Caso real estudado: `OperacaoItem` ganha 5 atributos via `SubTypeGroup OperacaoItemTituloIntermediario` (FK a `Pessoa`), todos nullable, **zero removidos**.

### Achados coletados (dados)

1. **Eixo 2 incompleto** [pesquisa feita]: `who-uses(Transaction:OperacaoItem)` = **6** (só BC Load/Save + binding WorkWith); `who-uses(Table:OperacaoItem)` = **14** (navegadores `For each`, relação `navigates_explicit_table`). Os experimentos só consultaram a Transaction. Receita correta para mudança estrutural: **`who-uses(Transaction)` ∪ `who-uses(Table)`** — senão os navegadores `For each` somem do relatório. Prova: `procAtualizaLancamentoItens...` navega `for each OperacaoItem` (linha 197) e **consome os atributos novos** (linhas 264–267), mas é invisível no who-uses da Transaction.
2. **who-uses de atributo recém-criado** retorna só auto-declarações estruturais (Table index member + Transaction level attribute), não consumidores — semântica diferente da dependência-de-consumo que os experimentos assumiram.
3. **Sutileza cabeça-detalhe no F1**: `Operacao.xml` é SAME (descartada pelo filtro) mas é a **cabeça** cujo detalhe mudou; carrega 20 dependentes. "Descartar SAME cedo" está certo para o arquivo, mas o analista não pode concluir que a cabeça está fora do escopo.
4. **Roteamento por perfil de risco**: zero atributos removidos ⇒ o eixo `quebrado`-por-referência-órfã é **no-op por construção**; o esforço migra para o eixo de **omissão**. Sinal mecânico: F1 + "algum `<Attribute>` removido no diff?".
5. **Status novo `suspeito-por-omissão`** [pesquisa feita como heurística]: 11 navegadores da Table, **2 tocados, 9 intocados**. Ranqueados por afinidade de nome ao conceito novo, os 2 de topo (`procAtualizaTituloDaTroca`, `procCompensacaoDeTitulos`) validaram-se como candidatos de domínio **real** (ambos manipulam `Titulo`/`TituloFavorecido`/parte do título). Heurística = **sinal, não ruído** (2/2 checados). **Não** confirmados como bugs — confirmar exige intenção de negócio + dev + build. A shortlist sai de graça do cruzamento `who-uses(Table)` × diff git.
6. **Assinatura mecânica da FK-de-subtype aditiva**: `SubTypeGroup` NEW (mapeando subtipos a supertipos de `Pessoa`) + `Table` ganha índice **`Automatic` Duplicate** sobre as colunas FK + Transaction ganha level attributes nullable. Reconhecível por padrão ⇒ um motor futuro baixa o nível de alarme de quebra automaticamente e redireciona atenção à omissão.

### Direção proposta para a "Fase 2b madura"

Para o caso estrutural, a 2b não é um runbook que dá selo de "sem regressão" — é um **classificador de perfil de risco**:

- Consulta de Eixo 2 = `who-uses(Transaction)` ∪ `who-uses(Table)`.
- F1 + "algum atributo removido?" roteia: **removido** → eixo de quebra (build é autoritativo); **nenhum removido** → eixo de omissão.
- Novo status `suspeito-por-omissão` com shortlist de navegadores intocados ranqueada por afinidade.
- Reconhecimento mecânico da FK-de-subtype aditiva para calibrar o alarme.

### Sub-caso destrutivo (caracterizado em 2026-06-12)

O sub-caso **destrutivo** (atributo removido/renomeado, domínio trocado, chave alterada) — onde o eixo de quebra realmente morde — foi caracterizado por sondagem em atributo estabelecido (`OperacaoItemContaId`, sem mudança real; experimento mental sobre estado atual):

- **Índice cego**: `who-uses(Attribute:OperacaoItemContaId)` = **2**, ambos auto-declarações estruturais (Table index member + Transaction level attribute). O extrator **não modela** "objeto X referencia atributo A no `Source`/conditions".
- **Verdade textual**: **119 ocorrências em 25 arquivos** (~21 objetos consumidores reais: DataSelectors, ~15 Procedures de relatório/lançamento, WebPanels, SDTs).
- Para uma remoção, o `who-uses` reportaria **2 (ambos estruturais = "ninguém")** contra **~21 que quebrariam**. Ponto cego catastrófico.
- **Nem `who-uses(Table)` basta**: os consumidores grep incluem `procRelatorioTitulos*`, `dsRelatoriosDeTitulosViaLancamentos`, `sdtTituloParametros` — **nenhum** deles estava nos 14 navegadores da Table.

**Receita de Eixo-2 para o caso destrutivo** (diferente do aditivo): o enumerador confiável é **grep textual do nome do atributo** (estilo D1, com filtro de comentário `//`), **não** `who-uses`; o veredito de quebra é o **build**. Isso fundamenta, por caminho direto, a conclusão dos experimentos 005/006 de que o build é autoritativo: para remoção/rename de atributo, a análise estática via índice **não enumera** sequer o raio de impacto.

**Assimetria aditivo↔destrutivo** (fato de design central): aditivo → eixo de quebra é no-op, `who-uses(Table)` dá superfície útil + shortlist de omissão (sinal); destrutivo → eixo de quebra morde, `who-uses` cego, só grep+build enumeram/julgam. O roteamento "algum `<Attribute>` removido no diff?" (achado 4) é o que separa os dois regimes.

### Experimento real de rename (2026-06-12, KB `wsEducacaoSpTeste`)

Atributo `DistribuidoraNome` → `DistribuidoraNomeTeste` produzido sob medida pelo dev (rename na IDE + sync). Achado: o rename do GeneXus **propaga perfeitamente** para todo código/estrutura antes do export — **zero órfãos** nos ~7 consumidores. As 27 ocorrências do nome antigo que sobraram no acervo são todas legítimas: variável homônima `&DistribuidoraNome` (variável não renomeia com o atributo), nome do objeto `procDistribuidoraNome`, e o arquivo-resíduo de sync. A única referência ao atributo nu (`procDistribuidoraNome:9`, RHS) foi atualizada para o novo nome.

**Conclusões:** (1) rename **não** é destrutivo — sai do regime; o destrutivo real é **remoção** (delete), sem alvo de propagação — é o que a próxima probe deve testar. (2) **Prova empírica de que grep sozinho dá falso alarme**: o grep ingênuo deu 27 ocorrências/8 arquivos (leitura ingênua = "KB quebrada"), mas a classificação precisa deu **zero órfãos** — só parser/build distinguem atributo nu de variável homônima. Valida o build como autoridade e o `references_attribute` do Plano A (que faria essa distinção que o grep não faz).

**Cross-validação pelo full sync do dev (mesmo episódio):** GUID idêntico nos dois arquivos confirma rename (não delete+add); full export limpo (485 objetos, exitCode=0, sem Categoria B). Dois aprendizados: (a) **detectar** o regime destrutivo é barato — o `-FullSnapshot` acusou o nome antigo como `Extra=1` (reconciliação de full export sinaliza rename/remoção de graça; no incremental, `git diff` mostra o arquivo deletado/criado). O difícil não é detectar, é **enumerar consumidores + veredito** (grep ambíguo, build autoritativo). (b) Gap de tooling **identificado na época e já resolvido**: na verdade **não havia limpeza de resíduo nenhuma** — o sync apenas lançava `throw` em `Extra > 0`, deixando o arquivo de nome antigo como resíduo no acervo (a premissa original da ideia, de que existiria limpeza por GUID cobrindo `<Object>` e ignorando `<Attribute>`, foi corrigida na implementação). **Resolvido** pela frente Sync GUID-aware (`Resolve-GuidAwareRenames` em `scripts/Sync-GeneXusXpzToXml.ps1`), que sob `-FullSnapshot` reconcilia o rename pela identidade `guid` cobrindo **`Attribute` e `Object`** desde a introdução (renomeia o arquivo existente em vez de deixar resíduo); ver `CHANGELOG.md` e `xpz-sync/SKILL.md`.

### Experimento real de remoção (2026-06-12, KB `wsEducacaoSpTeste`) — a IDE bloqueia

Tentar deletar o atributo (`DistribuidoraNomeTeste`) na IDE GeneXus 18 retornou: **"Object(s) could not be deleted: Attribute 'DistribuidoraNomeTeste' is referenced at least by Attribute 'EscolaDistribuidoraNome'. (Artech.Layers.BL)"**. A IDE **bloqueia** a deleção de atributo referenciado (fail-fast no primeiro referenciador — aqui, o subtipo). A probe se resolveu sem sync.

**Implicação (fecha o regime destrutivo):** combinado com a probe de rename (a IDE propaga), o GeneXus **previne estruturalmente os dois caminhos** pelos quais uma mudança de atributo orfanaria consumidores: rename → propaga; delete → bloqueado enquanto referenciado. Para deletar, o dev precisa **remover todas as referências antes** — e nesse ponto os consumidores já foram atualizados, então o diff mostra mudança **coordenada**, não órfão silencioso. O regime destrutivo de "referência órfã de atributo chegando ao acervo" é **essencialmente inalcançável** pelo desenvolvimento normal mediado pela IDE — coerente com os 223 commits sem nenhum caso destrutivo (não só raro: estruturalmente impedido).

**Recalibração honesta do Plano A:** isso **enfraquece a motivação destrutiva** do `references_attribute` (o caso que ele enumeraria é o que a IDE previne). O Plano A mantém valor para **troca de domínio** (dois saltos, não bloqueada) e impacto geral / `who-uses(Attribute)` significativo, mas sua **urgência cai** — reavaliar prioridade à luz disto.

**Nuance aberta (última ponta):** o bloqueio aqui foi por referência **estrutural** (subtipo). Se a guarda da IDE também cobre referência **só em código** (`<Source>`, sem subtipo/transação) é o que falta confirmar; mas a direção está clara e a conclusão central se sustenta.

### Sub-caso troca de domínio (caracterizado em 2026-06-12) — consulta de dois saltos

Sonda em `Domain:Aliquota`: `who-uses(Domain:Aliquota)` materializa relações **`based_on_domain`** (Property `idBasedOn`). Com o extrator **13**, a origem deixa de ser só `Attribute` — Procedure/SDT/WebPanel/Transaction/etc. no escopo também entram; Domains diretamente contidos em `PackagedModule` são indexados como alvos por `fullyQualifiedName` (`origin=packaged-module`), sem extrair relações de saída do pacote. `who-uses` conta **linhas de relação**. O salto 2 (cada atributo afetado → quem o consome) **continua** no buraco do caso destrutivo (consumo de atributo no corpo é cego). Receita = `who-uses(Domain)` para o conjunto de atributos/objetos baseados (índice) → por atributo, **grep + build** para consumidores de Attribute.

### Experimento real de troca de tipo (2026-06-12, KB `wsEducacaoSpTeste`) — build OK, reorg não-backward-compatible

Atributo `ContratoNumero` (que é a **PK** da Contrato) trocado de `Numeric(10.0)` → `Character(15)` na IDE.
- **IDE:** aceitou salvar **sem bloquear nem avisar** (assimetria com o delete, que bloqueia).
- **Build:** **SUCCESS, zero erro de cast/compilação** — o GeneXus propagou o novo tipo a todos os consumidores e **auto-gerou conversão de dados** (`ContratoNumero.tostring(10,0)`).
- **Database Impact Analysis:** `nfo0003: reorganization not backward compatible` — `ALTER COLUMN ContratoNumero TYPE CHAR(15)`, **DROP/ADD da PK**, e **cascata para a tabela `GuiaPed`** (FK via subtipo `GuiaPedContrato`).

**Conclusão:** troca de tipo (mesmo em PK) **não é risco de regressão de código** — o GeneXus resolve o código e gera a migração. É **risco de schema/dados**: reorg não-backward-compatible em produção. A autoridade é a **Database Impact Analysis / detecção de reorg**, que o `xpz-msbuild-build` **já porta** via `FailIfReorg` (uma troca de tipo dispara `ReorgDetected=true`). Análise estática de XML e o índice **não enxergam** isto.

**Reavaliação cumulativa (4 probes em `wsEducacaoSpTeste`):** aditivo → triagem estática; rename → IDE propaga (não-evento); delete → IDE bloqueia (prevenido); troca de tipo/chave → build + reorg detection (gate já existe). O **build** (Specify + Impact Analysis + `FailIfReorg`) é a autoridade dos regimes estrutural/tipo/chave. A motivação de **detecção de regressão** do Plano A (`references_attribute`) encolhe a cada probe — resta valor de impacto geral / `who-uses(Attribute)` significativo, não de regressão. **Reavaliar a prioridade do Plano A à luz disto.**

### Caracterização precisa do índice SQLite (refinada em 2026-06-12)

O índice **não é cego em bloco** — a cegueira é **estreita e específica**. Cobre bem: objeto→objeto (`calls_procedure`, `navigates_explicit_table`, `loads/saves_business_component`, `formula_*`, `workwith_*`), casas estruturais do atributo (`has_level_attribute`, `has_index_member_attribute`) e **`idBasedOn`→`Domain` (`based_on_domain`)** em Attribute **e** demais tipos do escopo do extrator 13; Domains de `PackagedModule` entram como alvos consultáveis por FQFN. O **único** buraco material remanescente nesta família é **"objeto X lê/escreve atributo A no `Source`/conditions"** — relação faltante `references_attribute`, não carência ampla de Domain.

**Decisão de design A↔B** (em aberto): (A) **melhorar o índice** adicionando relação `references_attribute` (consumo de atributo no corpo) — fecha de uma vez os saltos-2 do destrutivo **e** do domínio; esforço comparável ao fix `fdb4b3f` (Formula-em-Attribute), que é precedente exato do mesmo tipo de extrator; vs (B) **não mexer no índice** e a rotina rotear por ferramenta (`who-uses` objeto / grep atributo / build veredito). Como o buraco é uma única relação estreita e precedente-corrigível, (A) é mais tratável do que parecia. **Preferência do usuário (2026-06-12): (A)** — baixo custo de manutenção do índice e capacidade de atender mais consultas.

**Quantificação do ruído do grep (caminho B) — sonda em `OperacaoItemContaId`, 2026-06-12:** grep ingênuo = 119 ocorrências / 25 arquivos; com word-boundary cai para 102/24 (~17 falsos positivos por substring, ~14%); ~20 ocorrências são linhas de comentário `//`; ~16 são casas estruturais (Transaction 14, Table 1, SubTypeGroup 1), não consumo. Net ≈ 66 referências de consumo real em ~21 objetos. O caminho B exige **dois filtros** (boundary + comentário) e ainda assim devolve "o nome aparece aqui", não "o atributo é consumido aqui" (não distingue leitura de escrita, código de literal). Uma relação `references_attribute` no índice seria **exata** (como `navigates_explicit_table`/`based_on_domain` já são, com linha + evidência). Conclusão: **(A) é a escolha de engenharia melhor, não só aceitável** — endossada pelo usuário.

**Nota de escopo para o extrator (A) — mapa de formas (sondado em 2026-06-12 sobre `OperacaoItemContaId`):**

| Contexto | Forma da referência | Mecânica de extração |
|---|---|---|
| Procedure / DataSelector / WebPanel | `<Source><![CDATA[ código ]]>` | tokenizar código (já existe para `navigates_explicit_table`) |
| SDT member | `<Item><Property>idBasedOn → Attribute:X</Property>` | XPath estruturado — **reusa máquina do `based_on_domain`** |
| WorkWith coluna | `<attribute attribute="GUID-Nome"/>` | XPath (resolver GUID→nome) |
| WorkWith filtro | `<filterAttribute name="X"/>` | XPath estruturado |
| WorkWith condition | `<condition value="X = &amp;... ">` | XPath + parsear código embutido (XML-escapado) |

Dois aprendizados: (a) parte do extrator **reusa máquina existente** (`idBasedOn` para SDT; tokenizer de Source para código) — custo menor que parecia; cobre **mais que `<Source>`**, mesma lição incremental de `122a171`/`fdb4b3f`. (b) Precisão exige distinguir **atributo nu** de **membro de SDT** (`&sdt.X`) de **variável** (`&X`) de mesmo nome — o que grep não faz e parser faz (reforça (A)).

### Caveat de generalização (para promoção a skill)

Tudo hoje é `FabricaBrasil`-hardcoded (gates K8/K9 delegam a wrappers locais; catálogo de padrões aceitos é específico da KB). O padrão de skill (como `xpz-sync`) é **motor compartilhado em `scripts/` + wrappers locais finos** cujos nomes o README local define; o catálogo de padrões aceitos vira arquivo **por-KB**. Esse é o "passo da promoção" que a `decisao-001`/D1 adiou.

### Sub-casos chave e volume (sondados em 2026-06-12) — confirmam, não abrem regime novo

- **Mudança de chave**: `who-uses(Attribute:OperacaoItemId)` (atributo-chave) = 3, todas estruturais (`has_key_attribute`, `has_index_member_attribute`, `has_level_attribute`). Mesma cegueira de consumo do caso destrutivo + 1 relação estrutural; stakes maiores (rippla a tabelas-filhas via FK e a contratos BC). Regime = **destrutivo amplificado**; build essencial.
- **Procedure com muitos callers**: `who-uses(procParametroDinamicoConteudo)` = **204**, todas `calls_procedure` (relação única). Em volume assim, tabela linear é inviável e não há agregação por `relation_kind` (todas iguais) — revisão manual não escala, **o build é o cheque**. Formato de tabela só importa no regime de **baixo volume** (≤~15-20, onde `Transaction ∪ Table` cabe em sub-tabelas).

### Relação com `decisao-001` (reorientação proposta)

A `decisao-001` adiou o runbook 2b até 2 experimentos (003 Transaction + 004 Procedure >10 callers); 003 existe e o dado de >10 callers agora existe (204 em `procParametroDinamicoConteudo`). Ele **dissolve parcialmente a premissa Q1**: "melhor formato de tabela para 10+ dependentes" importa menos que reconhecer **alto volume = território de build**, baixo volume = território de tabela. O eixo de design central que emergiu desta coleta é **(a)** classificar o regime (aditivo / destrutivo / domínio / chave) + **(b)** melhorar o índice (caminho A, `references_attribute`) — **não** o formato de tabela. Proposta: reorientar o critério de desbloqueio do runbook 2b em torno de (a)+(b).

## Residuais pós-extrator-13 (`idBasedOn`→`Domain` + Domains em `PackagedModule`) — adiados de propósito

- **Importância** — baixa / média (forma escapada: baixa no FabricaBrasil; unificação de módulo: média de manutenção; colisões de FQFN em pacote: baixa, registradas como skips).
- **Maturidade** — ideia (comandos/regex da forma escapada anexáveis; unificação toca `resolve_custom_type_target`/`exo:`).

1. **Forma escapada XML de `idBasedOn`** (ex.: entidades além de `&#xA;` já normalizado): medido 181/0 resolvíveis em FabricaBrasil e 28/0 em `Gx_wsEducacaoSpTeste` — **adiada**; não bloqueia o extrator 13.
2. **Unificação do resolvedor de módulo** com `resolve_custom_type_target` / item SDT / `exo:` — caminhos existentes **não** foram tocados na frente 13; unificar depois sem regressão.
3. **Limitação de homônimos no inventário autoral**: continua havendo um arquivo por nome curto na pasta da KB. Domains importados de módulos distintos coexistem pelo FQFN e `origin`; colisões de FQFN entre pacotes (ou com alvo autoral) preservam o autoral/primeiro candidato e são registradas como skips em metadata. A cobertura de Domains empacotados já está no schema 5; não há pendência de ampliação de schema para esse caso.

## Limpeza de `%TEMP%` nos self-tests KbIntelligence (família)

- **Importância** — baixa (higiene; lixo por run em `%TEMP%`; se `$env:TEMP` apontar para `Temp/` do repo, pode sujar a working tree).
- **Maturidade** — pronta (padrão `try`/`finally` + `Remove-Item -Recurse`).

`Test-KbIntelligenceIdBasedOnDomainSelfTest.ps1` (2026-09-24) limpa `$tempRoot` ao terminar. Os irmãos ainda deixam a árvore GUID em `%TEMP%` sem remover a raiz: `Test-KbIntelligenceAttributeFormulaExtractionSelfTest.ps1`, `Test-KbIntelligenceProcedureCallFormsSelfTest.ps1`, `Test-KbIntelligenceCssClassExtractionSelfTest.ps1`, `Test-KbIntelligenceExternalObjectMethodExtractionSelfTest.ps1`, `Test-KbIntelligenceGeneratedObjectExtractionSelfTest.ps1`, `Test-KbIntelligenceLegacyOrphanSkipSelfTest.ps1`, `Test-KbIntelligenceQueryableGuardSelfTest.ps1`. Alinhar ao tocar cada um, ou em lote de higiene — não é gap funcional do extrator.

<a id="evidence-file-formal-aba-gerada-20261118"></a>

## Pendência — `evidence_file` formal para arestas de aba gerada (KbIntelligence)

- **Importância** — média (a opção B mantém a linha verificável apontando `source_file` para o XML da WorkWith, mas mistura arquivo do objeto de origem e arquivo da evidência; a separação formal evita interpretação errada e prepara schema 6).
- **Maturidade** — ideia (duas opções de desenho — coluna anulável em `evidence` ou tabela própria — ainda sem escolha fechada; o gatilho é o próximo bump de schema ou nova aresta derivada).

**Estado atual (B):** a aresta da aba tem como origem o `WebPanel` gerado (`wcname`) e guarda a linha no XML da WorkWith. Para manter a linha verificável, `evidence.source_file` recebe o XML da WorkWith e as consultas (`who-uses`/`show-evidence`/`impact-basic`/`functional-trace-basic`/`css-class-usage`) leem esse campo. O XML da aba continua em `objects.file_path`/`object-info`.
**O que falta (C):** separar formalmente “arquivo do objeto de origem” de “arquivo da evidência”. Opções: coluna `evidence_file` anulável em `evidence` (schema 6) ou tabela própria de evidência derivada. `source_file` volta a ser o XML do objeto de origem; `evidence_file` aponta o XML onde a linha existe. Atualizar consultas para devolver os dois campos, o gate/schema, os self-tests e a documentação; rebuild completo.
**Critério de aceite:** para `WebPanel:WPExemploOrigemAbaA -> WebPanel:WPExemploDestinoAbaA`, `source_file` = `WebPanel/WPExemploOrigemAbaA.xml`, `evidence_file` = `WorkWithForWeb/WWExemploAbaA.xml`, `line` = 275 (exemplo); para arestas normais, `evidence_file` = `source_file`. Nenhuma escrita direta no SQLite; fluxo oficial de rebuild.
**Gatilho:** próximo bump de schema ou nova aresta derivada que precise de evidência em arquivo diferente do objeto de origem. Até lá, a opção B é a documentada e não deve ser “corrigida” apontando a linha para o XML vazio da aba.

## Plano A — Implementar relação `references_attribute` no índice KbIntelligence

**Importância:** baixa (rebaixada em 2026-06-12 — ver «Reavaliação» abaixo; a motivação de detecção de regressão ficou largamente coberta por IDE+build)
**Maturidade:** tecnicamente pronta para implementar, mas **gatilho reaberto** — decidir se ainda vale, dado que IDE+build cobrem o caso de regressão (ver «Reavaliação»)

**Origem:** diagnóstico da entrada "Maturar a Fase 2b da rotina pré-push..." (2026-06-12). **Ler aquela entrada primeiro** — contém a evidência (índice cego para consumo de atributo no corpo: `who-uses(Attribute:OperacaoItemContaId)` = 2 estruturais vs ~21 consumidores reais; grep como fallback é ~30% ruidoso e impreciso).

**Para o agente da sessão futura:** frente no repositório de skills (`C:\Dev\Knowledge\GeneXus-XPZ-Skills`), motor compartilhado. **Não** precisa setar a pasta paralela; usar a KB FabricaBrasil só como corpus de validação (consulta de fora, read-only).

### Reavaliação após as probes de 2026-06-12 (wsEducacaoSpTeste)

As 4 probes mostraram que a motivação **original** (detecção de regressão) está largamente coberta **a montante**: **delete** de atributo referenciado é **bloqueado pela IDE**; **rename** é **propagado pela IDE**; **troca de tipo/domínio** (mesmo em PK) é pega pela **Database Impact Analysis / `FailIfReorg`** do build. Logo, usar `who-uses(Attribute:X)` para "impacto de remoção/rename/troca-de-domínio" é, na prática, **redundante com IDE+build**. **Valor remanescente** do `references_attribute`: consultas de **impacto geral** (tornar `who-uses(Attribute)` significativo para exploração/triagem) — um nice-to-have, **não** segurança contra regressão. Decidir se vale implementar à luz disto antes de tratar como "pronta".

### Objetivo

Adicionar ao extrator a relação **`references_attribute`** ("objeto X referencia atributo A no corpo/estrutura"). Hoje o índice modela só as casas estruturais do atributo (`has_level_attribute`, `has_key_attribute`, `has_index_member_attribute`) e `based_on_domain` — não o consumo. Isso torna `who-uses(Attribute:X)` cego ao consumo no corpo — útil para **impacto geral**; para **regressão** de remoção/rename/troca-de-domínio, ver «Reavaliação» (IDE+build cobrem).

### Arquivo e âncoras (estado em 2026-10-03)

`scripts/GeneXusKbIntelligenceExtractorSignature.py` (fonte da assinatura) e `scripts/Build-KbIntelligenceIndex.py` (consumidor):
- `EXTRACTOR_SIGNATURE_VERSION` — a constante vive em `scripts/GeneXusKbIntelligenceExtractorSignature.py`; `Build-KbIntelligenceIndex.py` apenas a importa. Ao implementar esta frente, confira a constante e o histórico e escolha um próximo valor ainda não usado, sem fixar a sequência aqui. O bump altera `extractor_signature_version`, e qualquer alteração em arquivo listado em `scripts/kb-intelligence-extractor-files.json` altera o hash SHA-256 da assinatura. O gate canônico `Test-*KbIndexGate.ps1` lê a assinatura via `GeneXusKbIntelligenceExtractorContract.ps1` e bloqueia quando a metadata do índice diverge da assinatura atual (ver `scripts/README-kb-intelligence.md:134-135`); o gate não executa o rebuild, então rode-o explicitamente após editar o extrator.
- Cada `def extract_*` devolve `list[Evidence]` com `relation_kind` e é registrado; espelhar:
  - **Código em `<Source>`**: `extract_source_for_each_explicit_table_evidence` (~728, `navigates_explicit_table`) — reusar o tokenizador de Source/CDATA.
  - **idBasedOn**: `extract_idbasedon_domain_evidence` (`based_on_domain`, regras `attribute_idbasedon_domain` / `object_idbasedon_domain`) + regex `idBasedOn`. O value pode ser `Domain:X` **ou** `Attribute:X` (membro de SDT é `Attribute:OperacaoItemContaId`). **Domain:** já é coberto pelo extrator 13 (incl. sufixo de módulo com conferência de `fullyQualifiedName`); Domains filhos diretos de `PackagedModule` também entram como alvos, sem relações de saída. Valor `Attribute:` **não** gera `based_on_domain` — **estender** para emitir `references_attribute` quando o value for `Attribute:` — quase uma extensão, não código do zero.
  - **WorkWith**: `extract_workwith_condition_evidence` (~1263), `extract_workwith_condition_attribute_evidence` (~1302) — estender/criar para `<attribute attribute="GUID-Nome"/>` (coluna), `<filterAttribute name="X"/>` (filtro), `<condition value="X = &amp;...">` (código XML-escapado).

### Escopo de contextos

Ver a tabela "mapa de formas" na entrada "Maturar a Fase 2b..." (seção "Nota de escopo para o extrator (A)"): Source code (Procedure/DataSelector/WebPanel), SDT idBasedOn, WorkWith coluna/filtro/condition. Cobre **mais que `<Source>`**.

### Precisão exigida

Distinguir **atributo nu** (`OperacaoItemContaId`) de **membro de SDT** (`&sdt.OperacaoItemContaId`) de **variável** (`&OperacaoItemContaId`) de mesmo nome. Só atributo nu (e membro de SDT via idBasedOn) é `references_attribute`. Em `<Source>`, identificador precedido de `&` é variável/SDT-member, não atributo nu — os extratores de Source já fazem essa distinção para navigates/calls; reusar.

### Precedentes (mesma natureza)

`122a171` (Transaction/API/DataSelector em INDEXED_SOURCE_TYPES), `ad69de79` (`WebComponent.Create`), **`fdb4b3f`** (Formula em Attribute — precedente mais próximo: novo extrator + bump de assinatura).

### Validação (caso canônico reproduzível)

Após implementar + rebuild:
- `who-uses(Attribute:OperacaoItemContaId)` deve saltar de **2** para **~21 consumidores** — incluindo `dsRelatoriosDeTitulosViaLancamentos`, `procRelatorioTitulosPor*`, `sdtTituloParametros`, `WorkWithWebOperacaoItem`, `procAtualizaLancamentoItens...` (os mesmos que o grep textual achou e o índice não).
- Conferir que **variável** homônima **não** gera falso positivo.
- O gate canônico **bloqueia** (`BLOCK:`) quando a assinatura do índice diverge do motor, mas **não executa** o rebuild — rodar o rebuild **explicitamente** (`Rebuild-...KbIntelligenceIndex.ps1`) após editar o extrator.

### Decisões fechadas / não fazer

- **Não** usar grep como solução (caminho B descartado).
- `references_attribute` é **aditiva** — não quebrar relações existentes.
- Rodar a rotina pré-push do repo de skills (`13`/`14`) antes de push; paridade doc: `02`, `08`, `09`, `scripts/README-kb-intelligence.md`, `kb-intelligence-guia-metodologico-agente.md` e skills que citam o extrator; entrada no `historico/IdeiasImplementadas_YYYYMM.md` ao mover esta entrada do `999`.

## Exceção "relay auditável" na oferta de 2ª rodada de revisão por pares (otimização do D2)

**Importância:** baixa (é otimização de custo; o caminho seguro já está adotado e cobre a correção)
**Maturidade:** ideia (a decisão de design foi adiar; a mecânica do marcador auditável fica em aberto)

**Origem:** frente dos 4 achados da revisão por pares, decisão D2, 2026-06-19. Ao sintetizar os pareceres do painel, o agente produz uma versão consolidada do manuscrito (vN+1). A régua atual (seção «A régua (genérica)» de `15-revisao-por-pares.md`) trata qualquer vN+1 ainda não revisada como **convergência falsa** — exige re-submissão ao painel. O D2 perguntou qual o gatilho da oferta proativa de 2ª rodada no momento da síntese.

<!-- backend-parity: ignore -->
**Decisão tomada (opção 1, adotada agora):** *qualquer vN+1 autorada ⇒ oferecer 2ª rodada*. Painel: opção 1 (claude-opus + Codex) venceu opção 2 (minimax + autor); Codex desempatou. Motivo: não afrouxa a seção «A régua (genérica)» e não reintroduz julgamento auto-interessado do agente no ponto vulnerável (declarar convergência).

**O que esta frente futura faria (a otimização adiada):** introduzir uma exceção em que uma vN+1 de **mero relay** (só agrupa/numera/marca convergência, sem acrescentar nada) **dispensa** a re-submissão, separando-a de uma **consolidação autoral** (que acrescenta afirmação que nenhum revisor escreveu, reordena divergências ou resolve conflito entre ressalvas). Requisitos para ser segura, **não** atendidos hoje:

- **emendar a seção «A régua (genérica)» de `15-revisao-por-pares.md`** para reconhecer a categoria `relay` (hoje a régua não tem exceção);
- **marcador auditável no recibo** (`vN+1Type=relay|authoredConsolidation`), nunca auto-certificado em silêncio;
- **checklist objetivo** (proposta do minimax) — a vN+1 exige 2ª rodada se QUALQUER for "sim": (1) inclui afirmação que nenhum revisor escreveu textualmente? (2) prioriza/ordena divergências de um modo que não estava no painel? (3) resolve um conflito entre ressalvas? (senão: só estrutura/agrupa = relay → dispensa);
- evidência comparável de que a vN+1 não introduziu afirmação, ordenação, resolução de conflito nem prioridade nova.

**Risco a vigiar se for implementada:** a linha relay-vs-consolidação é fácil de o próprio agente racionalizar a seu favor para pular a rodada custosa — exatamente o autoengano que o método quer evitar. Só vale a pena com o marcador auditável e a emenda da norma juntos.

**Rascunho da emenda à seção «A régua (genérica)»** (para a entrada ser auto-suficiente; texto-semente, a refinar quando a frente abrir):

> *Exceção (relay auditável):* uma vN+1 classificada como `relay` — que **apenas** agrupa, numera ou marca convergência, **sem** introduzir afirmação que nenhum revisor escreveu, reordenação de divergências, resolução de conflito entre ressalvas ou priorização ausente do painel — **dispensa** a re-submissão, desde que o recibo registre `vN+1Type=relay` e a classificação seja auditável pelo checklist abaixo. Qualquer vN+1 que falhe uma das perguntas é `authoredConsolidation` e **exige** re-submissão. Na dúvida, `authoredConsolidation`.

**Checklist objetivo** (a vN+1 exige 2ª rodada se QUALQUER for "sim"): (1) inclui afirmação que nenhum revisor escreveu textualmente? (2) prioriza/ordena divergências de um modo que não estava no painel? (3) resolve um conflito entre ressalvas (escolhe um caminho)? — senão, só estrutura/agrupa = `relay` → dispensa.

**Exemplo do marcador no recibo:**

```json
{ "vN+1Type": "relay", "roundId": "<id>", "checklist": { "newClaim": false, "reordered": false, "resolvedConflict": false }, "classifiedBy": "human" }
```

**Relacionado:** `15-revisao-por-pares.md` (seção «A régua (genérica)»); `scripts/Resolve-LlmDelegatePeerReviewCloseout.ps1` (onde o estado de re-submissão da vN+1 já é mecanizado pelo parâmetro `-VNextState`, com bloqueio `vnext-pending-resubmission`); frente dos 4 achados da revisão por pares.

## Escolha de escopo do painel na revisão por pares (o agente não encolhe o painel sozinho)

**Importância:** média (gap real de metodologia; causou incidente em 2026-06-20 — gap de paridade trilíngue do CHANGELOG quase foi ao push)
**Maturidade:** plano refinado por painel de 6 modelos / 3 famílias (todos «aprovado com ressalvas»); vN+1 consolidada pendente de re-submissão

**Origem:** incidente 2026-06-20. Em pré-push reforçada com `preferred-reviewers.json` de 6 revisores, o agente despachou 2 (piso de 2 famílias), viu «0 gaps até aqui» e PAROU por decisão própria. O usuário mandou consultar os 4 restantes; o único gap real só apareceu no 6º revisor. Parar no piso teria mandado o gap ao push. Causa raiz (catch do minimax): terminação por **convergência intermediária** — 3ª regra implícita que nem o `14`/`15` vedavam.

**O que a frente faria (doc + motor; NÃO é doc-only):**
1. Vedar textualmente a terminação por convergência intermediária: painel só termina em (a) 1º gap *após* o piso atingido, (b) fim do escopo escolhido, (c) falha de comunicação.
2. Usuário decide o escopo: com lista preferida, o agente apresenta composição + opções (inteira / subconjunto / ad-hoc) + custo estimado; recomenda, não decide. Pergunta **depois** dos gates mecânico+semântico e após resolver `ask`/`allow`.
3. Default não-bloqueante = lista inteira (silêncio → inteira, registrado `scopeSource`); nunca cair ao piso.
4. Subconjunto deve manter ≥2 famílias; abaixo disso rebaixa o rótulo para «segunda opinião (N)». Ad-hoc não conta para diversidade nem dispensa o gate de autorização por destino.
5. Dono normativo no `15` (composição do painel); aplicação pré-push no `14`.
6. Recibo/motor `scripts/Resolve-LlmDelegatePeerReviewCloseout.ps1`: campos `scopeDecision`/`scopeSource`/`deviationReason` + enum de estado por preferido (`responded`|`skippedByUserScope`|`skippedByGapStop`|`notReached`|`failedCommunication`|`unavailable`).
7. `defaultScope` opcional em `preferred-reviewers.json` (`full`|`minimumValid`|`manual`) com guarda anti-erosão.
8. Paridade `02`/`08`/`09`/`README`/`xpz-llm-delegate/SKILL.md` + CHANGELOG trilíngue.

**Painel consultado (plano):** Codex (gpt-5.5) + deepseek-v4-pro + kimi-k2.7-code + glm-5.2 + minimax-m3 + síntese Anthropic. RoundId `plan-panel-scope-2026-06-20`; `vNextState=pendingResubmission`.

**Parcialmente implementado (2026-06-20):** a proibição de **enquadrar custo/latência do painel** para reduzi-lo a subconjunto (a faceta de viés de enquadramento) foi gravada como regra no `xpz-llm-delegate/SKILL.md` (reforço do Achado B); o restante do mecanismo de escolha de escopo (apresentar opções e deixar o usuário decidir, default = lista inteira, recibo de escopo) segue **aberto**.

**Relacionado:** `14-revisao-pre-push-reforcada.md`, `15-revisao-por-pares.md`, `scripts/Resolve-LlmDelegatePeerReviewCloseout.ps1`; exceção «relay auditável» acima (otimização distinta da mesma régua); correção do commit `f35bbe5` que motivou.

## Detecção de truncamento fora do opencode (paridade dos adapters stdin/JSONL)

**Importância:** baixa-média (rede de segurança; o vazamento crítico já está fechado). **2026-06-22:** ganhou **consumidor concreto** — o harness `Invoke-LlmDelegatePanelDispatch` (frente A) precisa classificar o resultado de cada revisor sem parsear prosa. Isso move a frente de "rede de segurança" para "há quem consuma", mas a frente A **deliberadamente não bloqueia** nela (ver bullet do contrato estruturado).
**Maturidade:** pesquisa feita (varredura estática concluída; falta teste empírico + eventual código)

**Origem:** frente dos 4 achados da revisão por pares, Achado D / G1-R, 2026-06-20. O D-fix da Fase 1 detecta truncamento (`reason` do `step_finish`) **só no opencode**. A varredura confirmatória dos demais adapters (inspeção **estática** do código em 2026-06-20) concluiu: o **vazamento-do-D** (preâmbulo virar parecer) **não se reproduz** em Codex/Claude Code/Gemini/Copilot — todos entregam a mensagem final canônica (campo terminal nomeado; Copilot por last-wins de stream). O **Antigravity** (backend #6, 2026-08-04) entra na mesma conclusão: entrega a final por campo terminal nomeado (`$json.response`) — ver a varredura por adapter em `xpz-llm-delegate/SKILL.md`. O **Grok** (backend #7, 2026-12-11) entra na mesma conclusão: entrega a final por `$json.result` — ver a varredura por adapter em `xpz-llm-delegate/SKILL.md`. **Mas** nenhum deles detecta **truncamento por limite de tokens** (não há equivalente a `reason=length`) — isso segue verdadeiro.

<!-- backend-parity: ignore -->
**Ressalva (2026-07-25/26), espelhando a do `xpz-llm-delegate/SKILL.md` («Detecção de truncamento (Achado D)»).** A conclusão «não se reproduz em Claude Code — entrega a mensagem final canônica» veio de inspeção **estática** e **não vale para o caminho assíncrono em esgotamento de turno**: medido em `claude 2.1.220`, o job morre sem mensagem final canônica e o texto acumulado até ali sai como `finalText` com `status=completed` — parcial entregue como se fosse completo, que é exatamente o vazamento que a frase nega. Mitigado, **não** eliminado: o `<GUID>.result.json` ganhou `failureAfterText`, que registra a falha ocorrida depois de já haver texto; a decisão sobre aproveitar parecer truncado continua na reclassificação pós-hoc do `15`, e consumir esse campo mecanicamente é entrada própria acima («Consumir `failureAfterText` do job claude-code de forma mecânica»). O corte por **limite de tokens** — o objeto desta entrada — continua sem sinal em qualquer adapter não-opencode.

**O que esta frente futura faria:**

- **Plano de teste empírico** (a varredura foi estática, não ao vivo): injetar resposta longa que force corte por limite em cada adapter não-opencode e verificar se a extração devolve parcial como se fosse completo; definir critério pass/fail e registrar versões das ferramentas.
- **Risco residual do last-wins do Copilot:** se o agente reescrever a resposta e a "última" `assistant.message` não for a final canônica, a extração pode errar. Confirmar empiricamente e, se real, ancorar a extração num sinal mais forte.
- **Eventual paridade de detecção:** se algum adapter expuser sinal de término, aplicar verdito análogo ao `Get-OpenCodeCompletionVerdict`; senão, declarar contrato explícito "sem sinal de completude disponível; risco aceito/mitigado por X".
- **Contrato de saída ESTRUTURADO dos adapters (surfado na frente A, `Invoke-LlmDelegatePanelDispatch`, 2026-06-22; reescopado em 2026-07-29):** o Claude Code do painel já ganhou contrato tipado próprio por `Invoke-ClaudeCodeAsync.ps1` + sidecar (`completed`/`timeout`/`quota`/`unavailable`/`internalError`, `resultAccepted`, `failureAfterText`). Nos adapters restantes, falhas ainda chegam majoritariamente como `BLOCK:` em prosa pt-BR ou por sinais estruturais pobres; mesmo o opencode tem `Get-OpenCodeCompletionVerdict`, mas ainda lança truncagem como string. Um consumidor que precise classificar resultado fora do Claude Code fica entre (a) classificar por exit code + stdout vazio/não-vazio e por sentinelas explícitas de infraestrutura, guardando a prosa **crua** no ledger, ou (b) **parsear a prosa de forma ampla** (frágil). A frente futura: dar status de saída tipado aos adapters restantes (`Invoke-Codex`, `Start-CodexJob`, `Invoke-Gemini`, `Invoke-Copilot`, `Invoke-Antigravity` (backend #6, que também devolve falha como `BLOCK:` em prosa), `Invoke-Grok` e a rota opencode onde ainda faltar), com verdict machine-readable (`ok|empty|timeout|quota|unavailable|error|truncated` ou equivalente) para o harness e outros consumidores. **Decisão vigente:** não generalizar todos os adapters nesta frente; o Claude Code no painel foi fechado como caso prioritário, e a paridade ampla segue aberta.

<!-- backend-parity: ignore -->
**Relacionado:** `xpz-llm-delegate/SKILL.md` (seção «Detecção de truncamento (Achado D)», cobertura por adapter); `scripts/Invoke-Codex.ps1`, `scripts/Invoke-ClaudeCode.ps1`, `scripts/Invoke-Gemini.ps1`, `scripts/Invoke-Copilot.ps1`, `scripts/Invoke-Antigravity.ps1`, `scripts/CopilotCliSupport.ps1`; do caminho assíncrono do Claude Code, `scripts/Watch-ClaudeCodeJob.ps1` e `scripts/ClaudeCodeCliSupport.ps1`; frente dos 4 achados da revisão por pares; frente A (`Invoke-LlmDelegatePanelDispatch`) e `15-revisao-por-pares.md`. Captura durável Codex (2026-08-31) **não** implementa contrato tipado: `captureOutcome=success` ≠ `ok` tipado; distinguir truncamento por tokens vs parcialidade por Kill (timeout com bytes no lastmsg continua `timeout`).

<!-- backend-parity: ignore -->
## Residuais da captura durável Codex (transporte Invoke/Start/Watch)

**Importância:** baixa (operacional; não bloqueia o ganho de bytes duráveis).
**Maturidade:** residual registrado na frente de 2026-08-31.

- NTFS/corrida em `result.json` → exit 21; Move-Item sem `-Force`.
- PID reciclado no CI: identidade &lt; 1000 ms + KeepDays. **Item 13 (fora do CI) cumprido em 2026-08-31** — roteiro `Temp/validate-codex-durable-item13.ps1` com Codex real (`0.151.0-alpha.7.2`): identidade delta &lt; 1 ms, auto-watcher, anexação, 4c, pai morto, dois watchers (21), PID/hora errada (22).
- lastmsg parcial no Watch → `completed` (Achado D futuro).
- Start-CodexJob sem `RetentionMode` (job longo / kb-sensitive): skill+este residual.
- <!-- backend-parity: ignore --> C-shared = Claude async **e** órfão Codex só-stream (indistinguível) — nunca apagar sem marcador exclusivo.
- `verdict.txt` do harness permanece em kb-sensitive (residual de paridade Claude).
- `Kill($true)` + prompt em `invoke-in`: confidencialidade. **Resolvido em 2026-09-04:** o `Invoke-Codex.ps1` passou a usar `Kill($true)` (árvore de processos) com fallback para `Kill()` simples.
- Diretório de captura Codex do painel (`%TEMP%\xpz-llm-panel-codex\<RoundId>\<NN>`, um subdiretório por revisor): nada limpa rodadas anteriores. O `KeepDays` do adapter só varre **dentro** do TempDir que recebe, e esse TempDir muda a cada `RoundId` — então cada rodada (e cada elo `…-fb-*`) deixa um diretório irmão órfão, vazio em `kb-sensitive` e com artefatos em `public`. Mesma classe do item «KeepDays inerte no ledger fresco do painel» acima, em outro diretório. Limpeza entre rodadas é frente própria; hoje a retenção é **diagnóstica e manual**.
- <!-- backend-parity: ignore --> `ContentionKeys['codex']` permanece `@()`: allowlist + splat TempDir bastam; assimetria com claude-code fica aqui.
- KeepDays inerte no ledger fresco do painel (TempDir por rodada).
- `2>&1` no sucesso mistura sentinelas ao stdout agregado (skill avisa).
- `$quotaFailurePattern` ainda pode casar `429` noutro `BLOCK:` **no prefixo** (fora das linhas `XPZ_CODEX_`).
- <!-- backend-parity: ignore --> `result.json` órfão de um Watch Claude apontado ao mesmo TempDir Codex (improvável; defaults são pastas distintas).

**Relacionado:** `xpz-llm-delegate/SKILL.md`; `scripts/Invoke-Codex.ps1`, `Start-CodexJob.ps1`, `Watch-CodexJob.ps1`, `CodexCliSupport.ps1`; Achado D acima.

## Normalizar a caixa do -VNextState no eco do closeout

**Importância:** muito baixa (cosmético; a lógica do gate já está correta)
**Maturidade:** ideia

**Origem:** frente dos 4 achados, revisão do diff (minimax), 2026-06-20. O `ValidateSet` do `-VNextState` em `scripts/Resolve-LlmDelegatePeerReviewCloseout.ps1` é **case-insensitive** (default do PowerShell), então `-VNextState NOTPRODUCED` é aceito. O **gate funciona em qualquer caixa** (o `-eq` do PowerShell também é case-insensitive, então os bloqueios disparam corretamente); o único efeito é o campo `vNextState` no objeto/`receiptAddendum` ecoar a caixa que o chamador passou, em vez da forma canônica.

**O que esta frente faria:** normalizar `$VNextState` para a forma canônica (`notProduced`/`pendingResubmission`/`resubmitted`/`resubmissionDeclinedByHuman`) antes de ecoar/emitir, para um consumidor downstream que faça comparação case-sensitive do JSON não tropeçar. Risco prático hoje ~nulo (o ecossistema é PowerShell, case-insensitive).

**Relacionado:** `scripts/Resolve-LlmDelegatePeerReviewCloseout.ps1`; frente dos 4 achados da revisão por pares.

## Unificar build sob fundação desacoplada (janela vira visualizador plugado)

**Importância:** média
**Maturidade:** pesquisa feita

**Origem:** frente do modo desacoplado de build (`Start-GeneXusKbBuildDetached.ps1`), 2026-06-12. Decisão (b) do usuário: janela visível continua o default; desacoplado é opt-in. Durante a frente, o usuário perguntou se a janela default ganharia proteção contra fechamento acidental — e ela **não** ganha: o paliativo de título/aviso `NÃO FECHAR` em `Watch-GeneXusMsBuildLog.ps1` reduz o acidente humano, mas não impede o fechamento.

### Problema concreto que motiva a ideia

O fluxo de janela visível (default) continua acoplado à console/sessão do agente: fechar a janela ainda derruba wrapper + MSBuild + GeneXus. A frente cobriu o build longo (modo desacoplado opt-in via Tarefa Agendada), mas o default segue tecnicamente frágil para builds curtos.

### Direção técnica proposta

Tornar **todo** build sempre desacoplado por baixo (fundação `Start-GeneXusKbBuildDetached.ps1`), e a janela visível passar a ser apenas um **visualizador** (`Watch-GeneXusMsBuildLog.ps1` lendo `msbuild.stdout.log` + sentinela). Fechar a janela perderia só a visão, nunca o build; reabrir um visualizador reconectaria.

### Por que **não** foi feito agora

Custo: pôr o mecanismo desacoplado (Tarefa Agendada) no caminho mais usado da skill — ainda não comprovado em uso real — arrisca regredir o build comum, hoje confiável; e paga overhead de registro/limpeza de tarefa em todo build, inclusive curtos. Decisão consciente do usuário: introduzir só **depois** que o desacoplado provar valor no uso real, quando deixa de ser código novo no caminho crítico e vira promoção segura.

### Decisões em aberto

- Overhead real da Tarefa Agendada em builds curtos desta skill (medir).
- Fallback quando o registro da tarefa falhar em algum ambiente (voltar à janela acoplada atual?).
- Política/elevação do Task Scheduler no caminho comum.

## Estender o modo desacoplado opt-in ao import real longo

**Importância:** baixa
**Maturidade:** ideia

**Origem:** mesma frente, 2026-06-12. O modo desacoplado foi restrito a `xpz-msbuild-build` (`BuildAll`/`SpecifyGenerate`) por escopo. O import real (`Invoke-GeneXusXpzImport.ps1`) também pode ser longo e tem gate de watcher visível — mais estrito: na **Decisão pós-gates** é obrigatório, sem exceção por justificativa.

### Direção técnica proposta

Avaliar um orquestrador análogo (ou generalizar `Start-GeneXusKbBuildDetached.ps1`) para import real longo, preservando o gate de import — "monitoramento legível obrigatório — janela **ou** sentinela" — sem afrouxar a barragem da Decisão pós-gates.

### Decisões em aberto

- Generalizar o orquestrador existente ou criar um por trilha.
- Como o gate mais estrito da Decisão pós-gates interage com o monitoramento por sentinela.

## Eliminar globalmente o uso de `-AsJson`

**Importância:** média
**Maturidade:** ideia

**Origem:** fechamento da frente de padronização JSON nos wrappers XPZ de pacote, 2026-06-06. A frente já removeu `-AsJson` dos scripts compartilhados de empacotamento, inventário, sanidade e wrappers locais derivados, mas deixou scripts fora dessa frente com contrato humano/JSON próprio.

### Problema concreto que motiva a ideia

O contrato misto `texto humano por padrão` versus `JSON com -AsJson` ainda existe em outros scripts públicos da base. Mesmo que esses scripts não façam parte da frente de empacotamento, a existência de dois padrões mantém risco operacional para agentes:

- tentativa-erro de flag em scripts diferentes;
- parse frágil quando um wrapper espera JSON e outro ainda alterna formato;
- documentação e exemplos precisando explicar exceções;
- chance de wrappers locais em pastas paralelas perpetuarem contratos antigos.

### Ideia de melhoria

Fazer uma frente separada para inventariar todos os `-AsJson` restantes e decidir, script a script, o novo contrato:

1. scripts de motor/automação devem emitir JSON de máquina por padrão no stdout e remover `-AsJson`;
2. scripts que ainda precisem de saída humana devem usar outro contrato explícito, por exemplo `-HumanReadable`, ou ter wrapper humano separado;
3. chamadas internas, exemplos `.example.ps1`, skills e documentos devem ser atualizados juntos;
4. pastas paralelas devem receber wrappers atualizados por `xpz-kb-parallel-setup`, sem promessa de compatibilidade com wrappers locais antigos.

### Decisões em aberto

- Se algum script deve manter saída humana como contrato primário.
- Se `-HumanReadable` vale a complexidade ou se JSON sempre é suficiente.
- Ordem de migração para scripts MSBuild, gates de setup, diagnósticos de runtime e helpers de edição XML.

**Evidência adicional (2026-10-05).** O relato B2/C3 confirmou erros de primeira chamada pela mistura de contratos; ver [Entrada por arquivos no editor cirúrgico e orientação de contratos JSON](historico/IdeiasImplementadas_202610.md#entrada-por-arquivos-no-editor-cirúrgico-e-orientação-de-contratos-json), implementada em 2026-10-11 com exemplos e orientação, sem executar esta migração global. Aceitar `-AsJson` como opção sem efeito nos motores JSON-por-padrão não foi aprovado e contraria a direção aqui registrada.

## LlamaIndex / LangChain + vector store como alternativa ao indice SQLite atual

**Importância:** FALTA AVALIAR
**Maturidade:** FALTA AVALIAR

**Origem:** sugestao recebida em 2026-04-25 para exploracao futura.

### Problema concreto que motiva a ideia

Hoje o usuario GeneXus que trabalha com a pasta paralela via agente e obrigado a informar o nome exato do objeto que quer consultar. O custo de um agente varrer ate 15 mil arquivos XML do acervo em `ObjetosDaKbEmXml` sem um nome preciso e proibitivo — em tokens e em tempo. O indice SQLite mitiga isso com triagem estrutural, mas a busca continua dependendo de nome exato ou tipo conhecido.

O efeito pratico: o usuario que nao lembra o nome do objeto nao consegue explorar a KB de forma fluida; precisa saber o que procura antes de perguntar.

### Framework de orquestracao: LlamaIndex ou LangChain

Ambos resolvem o mesmo problema e suportam os mesmos vector stores (ChromaDB, Redis Stack). A escolha e de preferencia de ecossistema:

- **LlamaIndex**: especializado em indexacao e recuperacao de dados; API mais direta para RAG puro; escolha natural quando o unico objetivo e "indexar e buscar".
- **LangChain**: framework mais abrangente (agentes, chains, memoria, ferramentas, RAG); comunidade maior; util se o mesmo framework ja for usado em outras partes do projeto.

Para o caso especifico de indexar XMLs GeneXus e buscar por intencao funcional, ambos chegam no mesmo resultado.

### O que a camada vetorial resolveria

**Busca por intencao funcional**
Com embeddings vetoriais, uma pergunta como "qual procedure atualiza o saldo de estoque mensal?" localizaria o objeto correto mesmo sem o nome exato. O usuario descreveria o que precisa em linguagem natural e o agente encontraria os candidatos relevantes — invertendo a dependencia atual de nomenclatura precisa.

**Contexto recortado (chunking)**
Cada XML de objeto GeneXus pode ser extenso. Em vez de enviar o XML inteiro ao agente, o framework fatiaria em blocos logicos (`Source`, `Rules`, `Events`). A resposta usaria apenas os trechos realmente relevantes, reduzindo tokens e ruido.

**Custo de busca constante**
O vector store organiza vetores matematicamente. O custo de busca nao degrada com o crescimento do acervo.

### Opcoes de vector store

**ChromaDB**
Proposito unico, simples de instalar, disk-first por padrao. Boa opcao para comecar.

**Redis Stack**
Redis com modulo de busca vetorial (RediSearch / HNSW). Open source e gratuito. Nao tem versao nativa para Windows, mas roda sem custo via WSL2 ou Docker Desktop — ambos gratuitos e funcionais no Windows 11 Pro. Com 32 GB de RAM, o custo de memoria e irrelevante: os 15 mil XMLs da KB grande ocupam 180 MB em disco; os embeddings correspondentes ficam estimados em 200-300 MB de vetores (modelo de 1536 dimensoes, ~2,5 chunks por objeto). Redis tem vantagem em velocidade bruta por ser in-memory, e o LlamaIndex ja o suporta como backend nativo.

### Perguntas a responder antes de decidir

- Qual o custo de geracao dos embeddings para o acervo? Precisa de API externa ou modelo local funciona com qualidade suficiente?
- O ganho de descoberta por intencao compensa a complexidade de manter dois indices (SQLite estrutural + vetorial)?
- Adotar LlamaIndex/LangChain + vector store exigiria reescrever os wrappers locais (`Query-*KbIntelligence.ps1`, gate, etc.) em todas as pastas paralelas?
- O chunking por bloco logico do XML (`Source`, `Rules`, `Events`) e viavel dado o formato dos XMLs GeneXus?

## Baseline conhecido no sanity e na revisao de objeto legado

**Importância:** FALTA AVALIAR
**Maturidade:** FALTA AVALIAR

**Origem:** ideia discutida em 2026-04-29 e adiada para frente separada.

### Problema concreto que motiva a ideia

Hoje a trilha distingue bem `xmlWellFormed`, `sourceSanityStatus` e os gates minimos de `Source`, mas ainda nao expressa de forma curta e operacional a comparacao entre um delta novo e o XML oficial ja aceito do mesmo objeto.

Em objeto legado grande, isso gera ruido de decisao:

- warning antigo do baseline oficial pode ser lido como defeito novo do delta
- piora nova pode passar despercebida sob o argumento de que "o objeto ja era ruim"
- o agente pode misturar sanidade absoluta do XML com comparacao relativa contra o estado oficial anterior

### Ideia de melhoria

Adicionar, em frente separada, uma camada comparativa explicita e distinta do sanity absoluto, com saidas como:

- `same as official baseline`
- `worse than official baseline`
- `better than official baseline`
- `no official baseline compared`

Essa camada nao substituiria `xmlWellFormed`, `sourceSanityStatus` nem os gates metodologicos atuais. Ela serviria para comparar o delta com o baseline oficial quando houver XML oficial comparavel do mesmo objeto.

### Perguntas a responder antes de decidir

- O que exatamente conta como `official baseline` em cada fluxo: XML oficial atual em `ObjetosDaKbEmXml`, ultimo delta aceito, ou outro marco explicitamente documentado?
- A comparacao deve nascer primeiro como regra metodologica de handoff/revisao, ou ja como evolucao automatizada do `Test-GeneXusSourceSanity.ps1`?
- Como impedir que baseline ruim vire permissao implicita para aceitar piora nova?

**Relação com o relato de 2026-10-05.** [Qualidade dos avisos de coerência de Transaction e sanidade de Source](#xpz-relato-20261005-avisos) registra falsos avisos reproduzidos no próprio baseline. Corrigir a leitura de atributo ou o recorte de predicado é frente distinta desta camada comparativa; não concluir que um aviso é correto apenas porque já existe no XML oficial, nem exigir esta camada para corrigir o detector.

## Rename de `kb-source-metadata.md` para `kb-parallel-state.md`

**Importância:** FALTA AVALIAR
**Maturidade:** FALTA AVALIAR

**Origem:** avaliacao de resultado de setup em 2026-05-03.

### Problema concreto que motiva a ideia

O arquivo `kb-source-metadata.md` acumula tres responsabilidades distintas: dados de envelope de importacao (blocos `KMW` e `Source` extraidos do XPZ), timestamps operacionais de materializacao (`last_xpz_materialization_run_at`) e, com a adicao de `last_setup_audit_run_at`, timestamps de auditoria de setup. O nome atual descreve apenas a primeira responsabilidade e induz leitura incorreta da funcao real do arquivo.

Nome proposto: `kb-parallel-state.md` — descreve o estado corrente da pasta paralela como um todo, independente de qual dado especifico estiver armazenado.

### Impacto do rename

Alto. O nome atual esta hardcoded em praticamente todos os wrappers locais de cada pasta paralela (`Update-*KbFromXpz.ps1`, `Get-*KbMetadata.ps1`, `Test-*KbIndexGate.ps1`, `Test-*KbStructure.ps1`) e nos scripts do motor compartilhado (`Sync-GeneXusXpzToXml.ps1`, `Test-XpzKbMetadataWrapper.ps1` e outros). Um rename exige atualizar o motor compartilhado, todos os exemplos sanitizados da skill e cada wrapper local de cada pasta paralela existente.

### O que justificaria implementar agora vs. aguardar

Aguardar ate que haja uma frente de refatoracao maior no motor compartilhado ou nos exemplos sanitizados que justifique o custo de migracao em cascata. Nao implementar de forma isolada so por higiene de nomenclatura.

### Perguntas a responder antes de decidir

- Ha outras renomeclaturas de campo ou arquivo pendentes que pudessem ser agrupadas na mesma frente de migracao para amortizar o custo?
- O rename deve ser feito com compatibilidade retroativa (suporte temporario aos dois nomes) ou como corte limpo?

## Tríade de diagnóstico de schema: WriteDatabaseSchema + WriteKnowledgeBaseSchema + CompareSchemas

**Importância:** FALTA AVALIAR
**Maturidade:** FALTA AVALIAR

**Origem:** avaliação de inventário de tasks MSBuild — domínio Database, 2026-05-06.

### Problema concreto que motiva a ideia

Quando uma KB apresenta reorgs inesperadas, erros de impacto ou comportamento anômalo após migração, o desenvolvedor precisa entender se o banco físico está em sincronia com o modelo definido pela KB. Hoje esse diagnóstico depende da IDE. As três tasks permitem fazer essa análise headless, gerando XMLs comparáveis e um arquivo de diferenças.

### Confirmação técnica

Todas as três confirmadas por reflexão do assembly e documentadas em `3908.html`:

- `WriteDatabaseSchema`: lê o banco físico real (via conexão do Environment) e grava um XML com o schema atual. Parâmetro obrigatório: `File` (String).
- `WriteKnowledgeBaseSchema`: lê o modelo da KB (sem acessar o banco) e grava um XML com o schema esperado. Parâmetros: `File` (obrigatório), `DesignModel` (Boolean — `true` = modelo de design, `false` = modelo alvo, default `false`), `SortByName` (Boolean, default `false`).
- `CompareSchemas`: compara os dois XMLs e grava as diferenças. Parâmetros: `DBFile` (obrigatório), `KBFile` (obrigatório), `DiffFile` (opcional — arquivo de saída das diferenças).

`CompareSchemas` **não exige KB aberta** — opera sobre arquivos já gerados. `WriteDatabaseSchema` e `WriteKnowledgeBaseSchema` exigem KB aberta.

### Distinção operacional importante

`WriteDatabaseSchema` conecta ao banco físico (SQL Server, LocalDB). Pode falhar se a conexão não estiver disponível no contexto headless — risco diferente de `WriteKnowledgeBaseSchema`, que opera apenas sobre o modelo da KB. Implementar os dois de forma independente, não acoplada.

### Enquadramento correto de uso

Não é um gate pré-import. Import trata de objetos GeneXus; o schema do banco é alterado por Reorg. O caso de uso real é diagnóstico de estado: "por que minha reorg falhou?", "o banco está alinhado com o que a KB espera?", "qual o impacto de uma migração recente no schema físico?"

### Perguntas a responder antes de decidir

- Um único script combinado (`Test-GeneXusSchemaSync.ps1`) que executa as três etapas em sequência é melhor do que três scripts separados?
- Onde esse script deve ficar: nova skill `xpz-msbuild-db`, ou adicionado como diagnóstico complementar na `xpz-msbuild-build`?
- `WriteDatabaseSchema` exige que o Environment tenha uma conexão de banco válida e acessível no contexto headless? Isso precisa de teste empírico.
- O `DiffFile` de `CompareSchemas` tem formato legível diretamente, ou exige parsing para ser útil ao usuário?

### Limiar para implementar

Implementar quando houver caso concreto de diagnóstico de drift DB-KB que a IDE não consiga resolver de forma conveniente, ou quando o fluxo de `Invoke-GeneXusDbImpact.ps1` precisar de contexto de schema para interpretar o script de impacto gerado.

## DeleteObject — limpeza headless pós-import

**Importância:** FALTA AVALIAR
**Maturidade:** FALTA AVALIAR

**Origem:** avaliação de prompt externo sobre domínio de Versionamento (Team Development MSBuild), 2026-05-07.

### Problema concreto que motiva a ideia

A skill `xpz-msbuild-import-export` documenta explicitamente no bloco `WWP IMPORT ORDER` que `import_file` não remove objetos antigos automaticamente. A limpeza de Transactions antigas substituídas, SubtypeGroups obsoletos, PatternInstances antigas e Procedures/WebPanels gerados automaticamente é feita hoje de forma manual na IDE.

`DeleteObject` é a task MSBuild oficial que remove objetos da KB. Parâmetros documentados: `Objects` (obrigatório), `IncludeChildren` (true/false, para pastas e módulos), `FailWhenNone` (true/false). Não requer GeneXus Server e não pressupõe estrutura de Team Development.

### Posicionamento

Candidato prioritário entre as tasks do domínio de versionamento. Fecha gap concreto e documentado no fluxo atual da skill, sem exigir nova skill — caberia como extensão de `xpz-msbuild-import-export`.

### Condições antes de implementar

- Verificar empiricamente se `Genexus.MsBuild.Tasks.DeleteObject` está exposta no assembly `Genexus.MsBuild.Tasks.dll` com as propriedades documentadas (`Objects`, `IncludeChildren`, `FailWhenNone`)
- Definir gate de segurança alto: confirmação nominal por objeto (ou lista) + declaração explícita ao usuário de que não há rollback automático
- Avaliar se o usuário fornece a lista de objetos explicitamente ou se há mecanismo auxiliar para derivá-la (por comparação entre estado pré e pós-import)

### Perguntas a responder antes de decidir

- `Objects` aceita lista separada por vírgula no mesmo formato de `Export`/`Import`, ou tem sintaxe própria?
- `IncludeChildren` é seguro como default `false` ou deve ser proibido sem confirmação explícita adicional?
- O gate deve exigir confirmação por objeto individualmente ou basta confirmação da lista completa?

## CreateVersion — snapshot pré-import de baixo risco

**Importância:** FALTA AVALIAR
**Maturidade:** FALTA AVALIAR

**Origem:** avaliação de prompt externo sobre domínio de Versionamento (Team Development MSBuild), 2026-05-07.

### Problema concreto que motiva a ideia

Antes de uma importação de XPZ arriscada, criar uma versão frozen da KB serve como ponto de restauração. `CreateVersion` cria uma versão frozen a partir da versão ativa ou especificada. Parâmetros documentados: `VersionName` (obrigatório), `VersionDescription` (opcional), `Parent` (nome da versão pai; `*Trunk` ou nome da KB para raiz). Operação não-destrutiva: apenas cria, não altera nem remove nada.

A alternativa existente para o mesmo problema — cópia da pasta da KB (LocalDB) ou backup `.bak` via SQL Server — não exige task MSBuild, mas também não deixa rastreabilidade dentro da própria KB.

### Condições antes de implementar

- Verificar empiricamente se `CreateVersion` está exposta no assembly com os parâmetros documentados
- Avaliar se o público-alvo da skill usa estrutura de múltiplas versões — em KB local simples sem Team Development, criar versões frozen antes de cada import pode ser overhead sem benefício claro
- Se o public-alvo não usa versões, documentar `CreateVersion` como capacidade disponível mas não recomendar como passo padrão do fluxo

### Relacionamento com RevertToVersion

`CreateVersion` sozinha é de baixo risco. `RevertToVersion` como par de rollback é avaliada separadamente abaixo e depende de análise de perfil de versões da KB.

### Perguntas a responder antes de decidir

- O público-alvo desta skill usa estrutura de múltiplas versões de desenvolvimento (Team Development) ou KB local com versão única (Root)?
- `CreateVersion` com `Parent=*Trunk` cria versão diretamente de Root sem abrir fluxo de merge?

## RevertToVersion — rollback de snapshot, gate muito restritivo

**Importância:** FALTA AVALIAR
**Maturidade:** FALTA AVALIAR

**Origem:** avaliação de prompt externo sobre domínio de Versionamento (Team Development MSBuild), 2026-05-07.

### Problema concreto que motiva a ideia

Par com `CreateVersion` para o fluxo snapshot+rollback: se o import deu errado, reverter para a versão frozen criada antes. Parâmetro: `VersionName` (obrigatório).

### Risco crítico que bloqueia implementação imediata

A documentação oficial é explícita: `RevertToVersion` **sobrescreve a versão Root com a versão especificada**. Qualquer alteração feita na versão Root após o snapshot é perdida permanentemente. Isso é mais destrutivo que uma importação mal-sucedida.

Consequência para o fluxo XPZ: se o import foi feito diretamente na Root (cenário mais comum em KB local), `RevertToVersion` desfaz o import — mas também desfaz todo e qualquer outro trabalho feito na Root desde o snapshot. Se o import foi feito em versão de teste separada, `RevertToVersion` não desfaz aquela versão de teste — afeta Root.

### Condições antes de implementar

- Dependente de `CreateVersion` estar implementada e em uso real
- Dependente de evidência de que o público-alvo usa múltiplas versões com Root claramente separada do fluxo de trabalho cotidiano
- Gate precisa ser mais restritivo que os gates atuais de importação real: confirmação explícita + listagem das alterações que serão perdidas, se houver mecanismo para derivá-las
- Verificar empiricamente a task no assembly antes de qualquer implementação

### Perguntas a responder antes de decidir

- Há mecanismo headless para listar diferenças entre a versão Root atual e a versão frozen antes de executar o revert?
- O fluxo snapshot+rollback é mais seguro do que a alternativa já documentada (cópia da pasta da KB)?

## RestoreRevision — desfazer cirúrgico por objeto

**Importância:** FALTA AVALIAR
**Maturidade:** FALTA AVALIAR

**Origem:** avaliação de prompt externo sobre domínio de Versionamento (Team Development MSBuild), 2026-05-07.

### Problema concreto que motiva a ideia

`RestoreRevision` restaura um objeto específico para uma revisão específica de sua história. Parâmetros: `Object` (formato `"ObjectType:ObjectName"`), `RevisionId`. Mais cirúrgico que `RevertToVersion`: desfaz apenas o objeto indicado, sem afetar o restante da KB.

### Bloqueio atual

Para usar `RestoreRevision` é necessário saber o `RevisionId` concreto do estado anterior desejado. Não há task headless documentada para listar o histórico de revisões de um objeto. Sem esse mecanismo, o fluxo não é autônomo: o usuário precisaria obter o `RevisionId` manualmente pela IDE antes de invocar o wrapper.

### Condições antes de implementar

- Identificar task ou mecanismo headless que permita listar revisões de um objeto e seus IDs
- Sem esse mecanismo, `RestoreRevision` só seria utilizável como wrapper de conveniência para `RevisionId` já conhecido pelo usuário

### Perguntas a responder antes de decidir

- Existe task headless que liste o histórico de revisões de um objeto GeneXus?
- Se não houver, faz sentido implementar o wrapper mesmo exigindo que o usuário forneça o `RevisionId` explicitamente?

## Leitura da wiki 24612 (Team Development MSBuild Tasks)

**Importância:** FALTA AVALIAR
**Maturidade:** FALTA AVALIAR

**Origem:** avaliação de prompt externo sobre domínio de Versionamento (Team Development MSBuild), 2026-05-07.

### Motivação

A documentação offline instalada do GeneXus 18 indexa as tasks MSBuild em `3908.html`. O agente externo identificou que a wiki oficial tem página dedicada ao domínio Team Development (`id=24612`) com potencialmente mais tasks que as listadas no índice local.

As tasks avaliadas nesta frente (`CreateVersion`, `RevertToVersion`, `MergeVersions`, `RestoreRevision`, `DeleteObject`) foram analisadas com base nas informações disponíveis no prompt externo. A leitura da wiki 24612 pode revelar tasks adicionais, parâmetros não documentados na instalação local ou restrições de uso não identificadas até agora.

### Condições

- Pesquisa de inventário — não bloqueante para as decisões registradas acima
- Útil antes de qualquer implementação concreta de task deste domínio
- Não requer GeneXus Server: a wiki documenta também o uso local das tasks

### O que buscar na wiki 24612

- Tasks não listadas em `3908.html`
- Parâmetros adicionais de `CreateVersion`, `RevertToVersion`, `MergeVersions`, `RestoreRevision` e `DeleteObject`
- Restrições ou pré-condições de uso das tasks em contexto sem GeneXus Server
- Mecanismo de listagem de revisões de objetos (necessário para `RestoreRevision`)

## RestoreModule — pré-requisito de build para KBs com dependências de módulo

**Importância:** FALTA AVALIAR
**Maturidade:** FALTA AVALIAR

**Origem:** avaliação de prompt externo sobre domínio Módulos (MSBuild Tasks), 2026-05-07.
Documentação oficial confirmada em `46830.html` da instalação local. Task registrada em
`Genexus.Tasks.targets` e mapeada para `Genexus.MsBuild.Tasks.dll`.

### Problema concreto que motiva a ideia

A skill `xpz-msbuild-build` não trata o caso em que a KB tem módulos instalados (AWSCore,
AzureCore, etc.) e esses módulos precisam estar restaurados antes de o build ter sucesso. Sem
`RestoreModule`, o build falha com erro de referência não resolvida — mas o erro parece ser
do XPZ importado, não da ausência de módulo. O agente pode diagnosticar incorretamente a causa.

`RestoreModule` sem parâmetro `ModuleName` restaura a implementação de todos os módulos instalados
na KB a partir do cache local (`%USERPROFILE%\.gxmodules\.cache\`). É o equivalente de `npm install`
antes de `npm build`. Não requer GeneXus Server — funciona com o cache já populado pela IDE
ou pela instalação do GeneXus (servidor `Local`).

### Parâmetros documentados

- `ModuleName` (string, opcional): nome do módulo a restaurar. Se omitido, restaura todos.

### O que justificaria implementar agora vs. aguardar

Implementar quando houver KB concreta com módulos instalados no portfólio onde o build headless
falhe por ausência de restauração. O gate de adição ao pipeline da `xpz-msbuild-build` seria:
verificar antes do build se a KB tem módulos instalados e, em caso afirmativo, executar
`RestoreModule` automaticamente como etapa anterior ao `BuildAll`.

### Condições antes de implementar

- Verificar empiricamente se `Genexus.MsBuild.Tasks.RestoreModule` expõe `ModuleName` como
  propriedade pública no assembly desta instalação
- Confirmar que `RestoreModule` sem parâmetro opera sobre módulos referenciados pela KB aberta,
  não sobre o cache global
- Definir se deve ser etapa automática do pipeline ou gate explícito com confirmação do usuário

### Perguntas a responder antes de decidir

- `RestoreModule` sem `ModuleName` já é idempotente (não falha se não há módulos)? Ou exige
  que haja ao menos um módulo instalado?
- O cache `%USERPROFILE%\.gxmodules\.cache\` já existe numa instalação limpa com módulos
  instalados pela IDE? Ou precisa de pré-aquecimento headless?
- Qual o comportamento quando o servidor de origem do módulo não está acessível? `RestoreModule`
  falha ou usa o cache existente?

## InstallModule / UpdateModule / GetModulesServer / AddModulesServer — gestão de dependências headless

**Importância:** FALTA AVALIAR
**Maturidade:** FALTA AVALIAR

**Origem:** avaliação de prompt externo sobre domínio Módulos (MSBuild Tasks), 2026-05-07.
Documentação oficial confirmada em `46830.html` e `45933.html` da instalação local. Tasks
registradas em `Genexus.Tasks.targets`.

### Contexto

Módulos GeneXus não requerem GeneXus Server. Funcionam com três tipos de servidor:

- `Directory` — pasta local no sistema de arquivos (sem servidor de rede)
- `Nexus-Maven` / `Nexus-NuGet` — repositórios Maven ou NuGet genéricos (Nexus OSS)
- Servidores pré-configurados: `Local` (módulos da instalação GeneXus) e `Global Matrix`
  (repositório público da GeneXus, visível na IDE em "Manage Module References")

### O que cada task faz

- `InstallModule(ModuleName, Version?)` — instala módulo do servidor configurado na KB aberta
- `UpdateModule(ModuleName, Version?)` — atualiza módulo instalado para versão especificada
  ou mais recente
- `GetModulesServer` — lista servidores de módulo configurados (saída: `Servers`)
- `AddModulesServer(Type, Name, Source, Preserve?, OverwriteDefinition?, User?, Password?)` —
  registra novo servidor de módulos no ambiente headless

### Relevância para o fluxo de KB paralela

`GetModulesServer` é útil como diagnóstico: antes de um `RestoreModule` ou `InstallModule`,
confirmar quais servidores estão acessíveis no contexto headless. `AddModulesServer` com
`Type="Directory"` pode registrar um servidor local (pasta) sem acesso à rede.

`InstallModule` e `UpdateModule` abrem a possibilidade de um pipeline headless de atualização
de dependências: "instalar ou atualizar este módulo de terceiro na KB sem abrir a IDE".

### O que justificaria implementar agora vs. aguardar

Aguardar até que `RestoreModule` esteja implementado e validado. Só então avaliar se o caso
de uso de instalação/atualização headless de módulos aparece no portfólio. O cenário mais
provável de chegada não é importação de XPZ, mas setup inicial de KB de teste que precisa
das mesmas dependências de módulo que a KB de origem.

### Perguntas a responder antes de decidir

- `InstallModule` com `Version` vazio usa a versão mais recente disponível no servidor ou
  a versão especificada no arquivo de dependências da KB?
- `AddModulesServer` com `Preserve=true` persiste a configuração entre sessões MSBuild ou
  apenas para a sessão corrente?
- Em que arquivo ou estrutura o GeneXus armazena a lista de servidores configurados? É por
  KB ou por instalação?

## GetCategoryObjects — seleção de objetos por categoria para Export/Import

**Importância:** FALTA AVALIAR
**Maturidade:** FALTA AVALIAR

**Origem:** avaliação de prompt externo sobre domínio Outros (MSBuild Tasks), 2026-05-07.
Documentada no índice `3908.html` da instalação oficial.

### Problema concreto que motiva a ideia

Hoje, quando a skill `xpz-msbuild-import-export` faz export ou import com recorte, o
chamador precisa fornecer a lista de objetos explicitamente em `Objects`, `IncludeItems`
ou `ExcludeItems`. Em projetos que usam categorias GeneXus como convenção de organização
("todos os objetos da categoria `Faturamento`", "todos os da categoria `Integrações`"),
o usuário precisa enumerar os nomes manualmente ou extrair a lista de outra forma.

`GetCategoryObjects` retorna a lista de todos os objetos pertencentes a uma categoria.
O fluxo seria: chamar `GetCategoryObjects` com `CategoryName`, capturar a lista
resultante, usá-la diretamente como entrada de `Export` ou `IncludeItems` de `Import`.

### Parâmetros documentados

- `CategoryName` (obrigatório) — nome da categoria GeneXus
- Saída via `<Output TaskParameter="Objects" PropertyName="..."/>` — lista capturável
  em propriedade MSBuild nomeada pelo chamador

### Distinção importante

Categorias GeneXus são agrupamentos organizacionais criados manualmente pelo desenvolvedor
na IDE — diferentes de tipos (`Procedure`, `WebPanel`), módulos e pastas. A task opera
sobre essa classificação visual, não sobre a estrutura interna de tipos.

### Condições antes de implementar

- Verificar empiricamente se `Genexus.MsBuild.Tasks.GetCategoryObjects` está exposta no
  assembly com o parâmetro documentado
- Confirmar que o formato de saída é compatível com `IncludeItems`/`ExcludeItems` de `Import`
  sem transformação intermediária

### Perguntas a responder antes de decidir

- `Genexus.MsBuild.Tasks.GetCategoryObjects` aparece no assembly com `CategoryName`
  como propriedade pública?
- O formato de saída é lista plana de nomes de objeto no mesmo formato que `IncludeItems`
  aceita, ou exige transformação?
- O que a task retorna quando a categoria está vazia ou não existe — falha, lista vazia ou
  `exitCode` diferente?
- "Categoria" aqui corresponde exatamente ao conceito visual da IDE ou a outro agrupamento
  interno do GeneXus?

### Limiar para implementar

Implementar quando houver: (a) reflexão do assembly confirmando a task acessível com os
parâmetros documentados, e (b) caso concreto de projeto que usa categorias como convenção
de organização de objetos, tornando a seleção por categoria mais prática que a lista manual.

## Seleção temporal de objetos salvos para exportação incremental

**Importância:** média
**Maturidade:** ideia (direção identificada; contrato e fontes de leitura ainda exigem validação empírica)
**Plano ativo:** [Exportação incremental e retomada da sincronização XPZ](planos-de-melhoria/exportacao-incremental-e-sincronizacao.md)

**Origem:** necessidade de exportar por MSBuild apenas objetos da KB nativa alterados desde um instante de corte, quando o exportador aceita lista nominal ou tudo. A disponibilidade de `LastUpdate` no SDK Artech foi observada no plugin FBGxBrain; a IDE também permite seleção por objetos modificados após data/hora. Essas evidências não confirmam, por si, toda a semântica nem o fuso da propriedade.

### Problema concreto que motiva a ideia

O exportador MSBuild seletivo aceita uma lista de objetos, mas não oferece seleção temporal. Sem uma fonte confiável dessa lista, o usuário precisa montar nomes manualmente ou exportar tudo. Isso torna oneroso o fluxo incremental baseado em uma janela de alteração.

### Direção técnica proposta

Criar uma capacidade **somente de leitura** que receba um instante de corte e devolva objetos **salvos** com `LastUpdate >= corte`, prontos para conversão ao formato de lista nominal aceito pela exportação MSBuild.

O primeiro contrato não deve alegar distinguir criação de modificação: deve reportar «alterado desde». Criação entra naturalmente apenas se o microteste confirmar que o primeiro salvamento estabelece `LastUpdate` conforme esperado.

Cada item deve devolver, quando disponível: nome, tipo, módulo, GUID e `lastUpdate`. A resposta também deve declarar o corte recebido, a zona/representação temporal observada e limitações conhecidas.

### Alternativas a estudar

1. **DLL dedicada com task MSBuild somente leitura, via SDK Artech** — primeira rota a avaliar, conforme o plano da frente: recebe um corte explícito e lista os objetos salvos com `LastUpdate`, sem depender da IDE aberta. Host e disponibilidade na versão-alvo ainda por confirmar.
2. **Plugin GeneXus/MCP somente leitura, via SDK Artech** — enumerar `model.Objects.GetAll()` e ler `LastUpdate`, se a semântica e a disponibilidade na versão-alvo forem confirmadas.
3. **Script PowerShell ou Python com consultas SQL somente leitura ao banco `GX_KB_*`** — alternativa sem plugin/IDE ativa, condicionada a identificar e validar o esquema interno por versão. Nunca escrever no banco fonte da KB.
4. **Seleção manual na IDE** — referência comportamental e fallback operacional.

As rotas automatizadas devem devolver o mesmo contrato de saída; a escolha não pode ficar implícita no agente.

### Perguntas e gates antes de implementar

- Executar microteste controlado: criar e salvar objeto, medir `LastUpdate`; editar/salvar e confirmar avanço; avaliar rename e objeto não salvo.
- Confirmar precisão, fuso horário e `DateTime.Kind`; aceitar corte RFC 3339 explicitamente e só declarar conversão a UTC após prova.
- Declarar que objetos removidos não aparecem na enumeração de objetos existentes; rename só entra se a operação atualiza `LastUpdate`, até confirmação.
- Validar formato da lista (`Tipo:Nome` ou equivalente) contra o wrapper/exportador MSBuild real, inclusive tipos com nomes de task divergentes.
- Preservar operação somente de leitura: a capacidade seleciona e relata; nunca exporta, importa ou altera KB por conta própria.

### Limiar para implementar

Implementar quando houver uma KB e uma janela real de exportação incremental a automatizar, mais microteste que confirme a semântica operacional de `LastUpdate` na versão-alvo e teste de ponta a ponta que prove que a lista retornada seleciona exatamente os objetos esperados no exportador MSBuild.

### Relacionado

- `xpz-msbuild-import-export/SKILL.md` e `10a-gx-export-task-labels.md`;
- `GetCategoryObjects — seleção de objetos por categoria para Export/Import`, nesta seção;
- `02-regras-operacionais-e-runtime.md` (evidência de seleção temporal pela IDE);
- [Options — Build](https://docs.genexus.com/en/wiki?24030) (dependência de relógio correto em mecanismos de alteração).

---

## CalculateChecksums + AreObjectsEqual — diagnóstico de integridade de objeto pré/pós-operação

**Importância:** FALTA AVALIAR
**Maturidade:** FALTA AVALIAR

**Origem:** avaliação de prompt externo sobre domínio Outros (MSBuild Tasks), 2026-05-07.
Tasks registradas em `Genexus.Tasks.targets`; **sem documentação oficial em `3908.html`**.

### Problema concreto que motiva a ideia

O fluxo de verificação pós-import hoje depende de `importedItems` (lista de o que entrou),
`exitCode` e varredura de stdout/stderr. Nenhum desses verifica se o objeto que entrou
é de fato diferente do que estava antes, nem se o objeto na KB de destino ficou idêntico
ao objeto da KB de origem. Há um gap de evidência objetiva entre "o import foi executado"
e "o objeto mudou da forma esperada".

### O que cada task faz (hipótese — sem documentação oficial confirmada)

`CalculateChecksums` — calcula checksums de um conjunto de objetos da KB. Potencial uso:
registrar o checksum dos objetos antes do import, recalcular depois, comparar para
confirmar quais mudaram e quais permaneceram inalterados.

`AreObjectsEqual` — compara dois objetos e retorna se são idênticos. Potencial uso:
comparar o estado de um objeto na KB de destino com o mesmo objeto na KB de origem,
ou comparar o estado antes e depois de uma operação dentro da mesma KB.

### Distinção entre as duas

São mecanismos complementares mas de granularidade diferente. `CalculateChecksums` opera
sobre um conjunto de objetos em lote; `AreObjectsEqual` opera sobre dois objetos
comparados par a par. Para o fluxo de verificação pós-import, `CalculateChecksums` seria
mais prático: calcula o checksum do conjunto importado antes e depois da operação.

### Risco adicional desta dupla

Diferente das tasks documentadas em `3908.html`, estas duas são registradas apenas em
`Genexus.Tasks.targets` sem documentação offline correspondente. O risco de comportamento
imprevisível ou interface não estável é maior. A investigação começa pela reflexão do
assembly antes de qualquer uso.

### Condições antes de implementar

- Verificar empiricamente se ambas estão expostas no assembly com propriedades acessíveis
- Para `CalculateChecksums`: qual é a granularidade do checksum? Objeto inteiro ou por
  part-type? A saída é capturável via `TaskOutput`/`CaptureOutput`?
- Para `AreObjectsEqual`: os dois objetos são da mesma KB aberta (dois estados) ou de
  duas KBs distintas? Como se passa o segundo objeto para comparação?

### Perguntas a responder antes de decidir

- `CalculateChecksums` e `AreObjectsEqual` aparecem no assembly com propriedades públicas
  acessíveis?
- `CalculateChecksums` opera sobre a KB aberta no contexto headless corrente ou precisa
  de parâmetro de escopo adicional?
- A saída de `CalculateChecksums` é legível e comparável entre duas execuções, ou é
  representação interna não determinística?
- `AreObjectsEqual` compara objetos da mesma KB ou permite comparar entre KBs distintas?
- O resultado de `AreObjectsEqual` é capturável programaticamente ou apenas emitido em
  stdout?

### Limiar para implementar

Implementar quando houver: (a) reflexão do assembly confirmando ambas as tasks acessíveis,
(b) formato de saída de `CalculateChecksums` legível e determinístico, e (c) caso concreto
de verificação pós-import em que a lista de `importedItems` não for evidência suficiente
de que o objeto mudou da forma esperada.

---

## CompressKB — manutenção da KB após importações de grande volume

**Importância:** FALTA AVALIAR
**Maturidade:** FALTA AVALIAR

**Origem:** avaliação de prompt externo sobre domínio Outros (MSBuild Tasks), 2026-05-07.
Arquivo `CompressKB.msbuild` confirmado como presente na instalação oficial do GeneXus 18,
idêntico em todas as instalações inspecionadas (21 linhas).

### Problema concreto que motiva a ideia

Importações de grande volume inserem e atualizam muitos registros no banco interno da KB
(SQL Server ou LocalDB). Com o tempo, o banco pode ficar fragmentado internamente. A operação
`CompressKB` abre a KB com o parâmetro `CompressData='true'` em `OpenKnowledgeBase` e a
fecha — possivelmente acionando compactação ou reorganização interna do banco da KB.

Diferente da reorg do GeneXus (que altera o banco da **aplicação**), `CompressKB` afeta
o banco **interno da KB** — o repositório de objetos, regras e metadados.

### Distinção técnica importante

`CompressData` não é uma task separada — é um parâmetro de `OpenKnowledgeBase`. O arquivo
`CompressKB.msbuild` já é o wrapper pronto entregue pela instalação oficial. A skill não
precisaria gerar um `.msbuild` dinamicamente: apenas invocaria `CompressKB.msbuild` com o
parâmetro `-p:kbLocation=<caminho>`, reusando o arquivo permanente da instalação.

### Condições antes de implementar

- Verificar empiricamente o que `CompressData='true'` faz de fato no banco interno da KB:
  compressão SQL Server (ROW/PAGE), compactação lógica interna do GeneXus ou outro mecanismo
- Verificar se é seguro executar sem confirmação interativa — a operação não importa nem
  exporta objetos, mas altera o banco interno da KB
- Medir o tempo de execução em KBs de médio e grande porte
- Verificar se há efeito colateral ao reabrir a KB na IDE depois da operação

### Perguntas a responder antes de decidir

- O que `CompressData='true'` faz exatamente no banco interno da KB? É seguro executar
  sem confirmação interativa?
- O `CompressKB.msbuild` existente aceita apenas `-p:kbLocation` ou há outros parâmetros?
- Qual o tempo de execução típico em KBs de médio porte (~5.000 objetos)?
- A KB reabre normalmente na IDE após `CompressKB`? Há warning ou efeito colateral observável?
- A operação é idempotente — executar duas vezes seguidas é seguro?

### Limiar para implementar

Implementar quando houver: (a) verificação empírica do efeito real de `CompressData='true'`
confirmando operação segura sem efeito colateral grave, e (b) caso concreto de KB com
degradação de performance pós-import que se beneficiaria da compactação.

## Diagnóstico SQL somente leitura do banco interno da KB para provider/item desconhecido

**Importância:** FALTA AVALIAR
**Maturidade:** FALTA AVALIAR

**Origem:** sugestão recebida de agente externo em 2026-05-10, verificada empiricamente na
mesma sessão contra `GX_KB_wsEducacaoSpTeste`.

**Escopo:** apenas a capacidade operacional de diagnóstico SQL somente leitura; a classificação conceitual já está em `historico/IdeiasImplementadas_202605.md`.

### Problema concreto que motiva a ideia

As skills XPZ operam sobre XPZ/XML exportados, acervo `ObjetosDaKbEmXml` e índice derivado
SQLite (`KbIntelligence`). Nenhuma dessas camadas cobre o banco interno da KB (`GX_KB_*`
no SQL Server ou LocalDB). Metadados de designer de providers como K2BTools são persistidos
diretamente no banco interno em tabelas como `EntityType`, `Entity`, `EntityVersion` e
`EntityVersionComposition` — e, **no caso empírico que motivou esta entrada** (`FormDesigner` /
`FormDesignerPart` e registros de tipo só no SQL), **não** aparecem como objetos comuns no XPZ.

**Ressalva (2026-08-12):** a frase absoluta «nunca aparecem em XPZ» **não** vale para os tipos
`WebPanelDesigner` (GUID `562b39a3-…`) e `SDPanelDesigner` (GUID `a84e76c6-…`), promovidos ao
catálogo compartilhado como objetos **exportáveis** (`inventoryEligible=true`, evidência em XPZ
da KB `siawk603_P14web_GX18_UP15`; ver `01a` e `CHANGELOG`). Continuam distintos de
`FormDesignerPart` e demais parts internos que seguem só no banco. Os GUIDs cruzam com a
investigação SQL abaixo (bloco `EntityVersion` / `EntityVersionName=WebPanelDesigner` e
`SDPanelDesigner`, mesmo `ProviderId` K2B); o cruzamento é bidirecional — SQL e XPZ.

O risco prático é o **falso negativo**: agente busca `FormDesigner`, `K2B Object Designer`
ou o GUID do provider no XPZ/XML, não encontra nada, e conclui prematuramente que não há
resíduo do K2BTools na KB. No caso real (verificado empiricamente), havia resíduo — 36
entidades `FormDesignerPart` e 3 registros de tipo de designer com `ProviderId` do K2BTools
— mas tudo confinado ao banco interno.

O risco inverso também existe: ao encontrar os registros no SQL, o agente se sentir
autorizado a propor deleção. As tabelas envolvem metamodelo, versionamento e composição
interna da KB. Diagnóstico SQL serve para evidência e suporte; nunca para limpeza direta.

### Contexto empírico verificado — KB wsEducacaoSpTeste (2026-05-10)

**Ambiente:**
- KB: `C:\KBs\wsEducacaoSpTeste`
- Banco: `GX_KB_wsEducacaoSpTeste`
- `knowledgebase.connection`: `<ServerInstance>DESKTOPW11AJRS</ServerInstance>`, `<IntegratedSecurity>False</IntegratedSecurity>`, `<HostName>localhost</HostName>`
- String de conexão que funciona empiricamente: `Server=localhost;Database=GX_KB_wsEducacaoSpTeste;Integrated Security=True;Encrypt=False;TrustServerCertificate=True`
- Nota: o arquivo `knowledgebase.connection` registra `IntegratedSecurity=False` (campo GeneXus próprio), mas o SQL Server aceita Windows auth com `Integrated Security=True` normalmente. A leitura direta do campo `IntegratedSecurity` do XML não deve ser usada para montar a string de conexão sem esse ajuste.

**Achados confirmados empiricamente:**

*EntityType — tipos de designer registrados:*
```
EntityTypeId=155  EntityTypeName=WebPanelDesigner  EntityTypeNamespace=K2BTools
EntityTypeId=156  EntityTypeName=SDPanelDesigner   EntityTypeNamespace=K2BTools
EntityTypeId=161  EntityTypeName=FormDesigner      EntityTypeNamespace=''  (vazio)
```
Importante: `FormDesigner` **não** tem `Namespace=K2BTools`. Uma query que filtre por
`Namespace='K2BTools'` **não** encontrará FormDesigner.

*EntityVersion — registros de tipo com ProviderId do K2BTools:*

Três registros em `EntityVersion` com `EntityTypeId=1` (Root), `EntityVersionId=1`:
```
EntityVersionName=WebPanelDesigner  GUID=562b39a3-dde2-4349-9252-e9e69090c53e  ProviderId=be15a055-f4cc-408a-9218-c71184d2bc61
EntityVersionName=SDPanelDesigner   GUID=a84e76c6-ccf5-4b03-a9d2-7c31c3d717e6  ProviderId=be15a055-f4cc-408a-9218-c71184d2bc61
EntityVersionName=FormDesigner      GUID=0b6c8a65-e172-4196-a2b6-abd64ebd96d6  ProviderId=be15a055-f4cc-408a-9218-c71184d2bc61
```
Os três compartilham o mesmo `ProviderId=be15a055` (K2B Object Designer). Esse GUID
`be15a055` é o identificador do provider K2BTools — aparece 3 vezes em
`EntityVersionProperties`.

O GUID `562b39a3` pertence ao **WebPanelDesigner**, não ao FormDesigner. A row em `Entity`
com `EntityGuid=562b39a3` tem `EntityTypeId=1` (Root) e `EntityId=155`. Não é uma entidade
FormDesigner. O detalhe estrutural: `EntityId=155` coincide com o `EntityTypeId` do
WebPanelDesigner — padrão que sugere que tipos de designer se registram como entidades Root
com `EntityId = seu próprio EntityTypeId`. Não documentado oficialmente; observação empírica
desta KB.

*EntityVersion — instâncias FormDesignerPart:*
```
EntityVersion WHERE EntityTypeId=161: 36 registros
  Todos com EntityVersionName='FormDesignerPart'  (não 'FormDesigner')
EntityVersion WHERE EntityVersionName='FormDesigner': 1 registro
  (é o registro de tipo, TypeId=1/Root, não uma instância FormDesigner)
```
Total de ocorrências com algum nome contendo "FormDesigner": 37 (1 + 36), mas são dois
nomes distintos — não 37 registros para o mesmo nome.

*Entity:*
```
Entity WHERE EntityTypeId=161: 36 entidades
  Cada uma com EntityLastVersionId=1
```

*EntityVersionComposition — pais das FormDesignerPart (18 WebPanels distintos, verificados 2026-05-10):*
```
CardPhotoActions, CardPhotoCompact, CardWithSummary, CardWithSummaryVariant1,
DetailPopOver, DetailVariant1, DetailVariant2, DetailWithPhoto,
GenericEntityList, GenericEntityListWithImage, K2BT_SimplePriceList,
NotificationList, PhotoWithTitle, SelectedItem, SelectedItemTag,
StructuredList, StructuredPeopleList, Timeline
```
Cada um aparece com 2 linhas de composição de `FormDesignerPart` (36 linhas totais / 18 pais).
Lista completa, não parcial: query verificada com `COUNT(DISTINCT CompoundEntityId)=18`
e `rows_not_matching_exact_version_join=0`.

Nota: WebPanelDesigner (EntityTypeId=155) e SDPanelDesigner (EntityTypeId=156) não possuem
entradas em `EntityVersionComposition` como componentes nesta KB — apenas FormDesigner (161)
tem linhas de composição. Isso implica que o escopo desta query é completo para
"WebPanels com composição de FormDesignerPart", mas incompleto para audit total de
resíduos K2BTools internos (que exigiria checar outros ângulos além de ComponentEntityTypeId=161).

**Divergências encontradas no relato do agente externo:**
1. `EntityTypeNamespace=K2BTools` atribuído ao FormDesigner (EntityTypeId=161) — **incorreto**; namespace é vazio.
2. `EntityVersion.EntityVersionName='FormDesigner': 37 ocorrências` — **incorreto**; são 1 para 'FormDesigner' e 36 para 'FormDesignerPart'.
3. GUID `562b39a3` associado ao "contexto FormDesigner" — **impreciso**; é o GUID do WebPanelDesigner na EntityVersionProperties; a row em Entity com esse GUID é Root (EntityTypeId=1), não FormDesigner.

Essas imprecisões não invalidam o diagnóstico central, mas afetam queries de busca: uma
query filtrando `Namespace='K2BTools'` não encontraria FormDesigner, gerando novo falso
negativo.

### Tabelas candidatas para diagnóstico

- `EntityType` — tipos de designer; campos úteis: `EntityTypeId`, `EntityTypeName`, `EntityTypeNamespace`
- `Entity` — instâncias; campos úteis: `EntityId`, `EntityGuid`, `EntityTypeId`, `EntityLastVersionId`
- `EntityVersion` — versões e propriedades XML; campos úteis: `EntityVersionId`, `EntityTypeId`, `EntityVersionName`, `EntityVersionProperties`, `EntityVersionTimestamp`
- `EntityVersionComposition` — composição pai-filho; campos úteis: `ComponentEntityTypeId`, `ComponentEntityId`, `CompoundEntityTypeId`, `CompoundEntityId`, `CompoundEntityVersionId`
- `[OBJECT]` — opcional, apenas para tentar correlacionar com objetos GeneXus comuns exportáveis

### Escopo de uso

- Usar apenas quando houver evidência de provider/item desconhecido na abertura/build/export da KB **e** a busca no XPZ/XML não localizar o item
- A consulta SQL é somente leitura; serve para diagnóstico e geração de relatório para suporte, não para correção
- Nunca recomendar remoção direta por SQL de entidades internas da KB

### Cuidados metodológicos para o diagnóstico SQL

Derivados da análise de três imprecisões introduzidas durante a investigação desta KB
(2026-05-10), cada uma com mecanismo de origem distinto:

- **Namespace**: citar o valor de `EntityTypeNamespace` somente com query literal que retorne
  a linha específica (`WHERE EntityTypeId = <id>`). Nunca inferir por proximidade com linhas
  vizinhas da mesma família — tipos de designer da mesma extensão podem ter namespaces
  diferentes entre si.

- **Contagem de EntityVersion**: citar contagem de linhas relacionadas a um nome somente
  com `GROUP BY EntityVersionName`. COUNT sem agrupamento por nome vira narrativa ambígua
  quando o critério de busca casa com nomes distintos (ex.: `FormDesigner` e
  `FormDesignerPart` são dois nomes, não um).

- **GUIDs**: citar GUID somente com a linha exata de origem, a coluna em que apareceu e o
  `EntityVersionName` da linha. GUIDs de providers distintos podem aparecer juntos na mesma
  busca textual; agrupar sem preservar a cardinalidade "tipo → GUID → coluna → linha de
  origem" produz associação incorreta.

### Questões abertas antes de implementar

1. A `xpz-kb-parallel-setup` já lê `knowledgebase.connection`? Se sim, a string de conexão pode ser derivada automaticamente no contexto de setup — esse seria o home natural para a capacidade.
2. O acesso deve ser via script PowerShell com `System.Data.SqlClient` no motor compartilhado, ou apenas documentado como procedimento narrativo para o agente executar inline?
3. O GeneXus documenta oficialmente o esquema `EntityType`/`Entity`/`EntityVersion`? Se não, há risco de quebra em upgrade — essa limitação precisa ficar documentada explicitamente junto com a capacidade.
4. A normalização `Server=localhost` a partir de `<HostName>localhost</HostName>` (e não de `<ServerInstance>`) é confiável em todos os ambientes? Verificar se `HostName` sempre está presente ou se a derivação deve usar `ServerInstance` como fallback.

### Frente de regras conceituais — encerrada em 2026-05-10

A dimensão de **regras de classificação e comunicação** desta ideia foi tratada como frente
separada, registrada em `historico/IdeiasImplementadas_202605.md` e aplicada diretamente nas skills e na base compartilhada:

- `02-regras-operacionais-e-runtime.md` — nova seção "Limite do XPZ/XML frente a providers
  e extensoes GeneXus" com as oito regras operacionais conceituais
- `xpz-reader/SKILL.md` — bullet de classificação de item antes de concluir ausência
- `xpz-index-triage/SKILL.md` — bullet análogo para resultado negativo do índice

O que permanece pendente nesta entrada é apenas a capacidade operacional de **diagnóstico SQL somente leitura** no banco interno da KB, coberta pelo limiar abaixo.

### Limiar para implementar (diagnóstico SQL)

Implementar quando houver: (a) resposta para a questão 1 acima (home no setup ou skill
própria), e (b) caso concreto adicional de warning de provider em KB diferente que confirme
o padrão de busca para além do caso K2BTools verificado aqui.

## Gate de mojibake/UTF-8 por bytes em XML pré-empacotamento

**Importância:** alta
**Maturidade:** ideia

**Origem:** avaliação de prompt externo em 2026-05-11.

### Problema concreto que motiva a ideia

Payloads textuais de objetos GeneXus podem entrar no fluxo de empacotamento com bytes corrompidos por interpretação dupla de encoding (clássico `Ã§` no lugar de `ç`, `Ã£` no lugar de `ã`, `NÃ£o` no lugar de `Não`, `usuÃ¡rio` no lugar de `usuário`). Causas típicas: arquivo salvo em CP1252 e lido como UTF-8, ou o inverso, com a conversão silenciosa em alguma etapa intermediária do fluxo (export da IDE, edição manual, conversão de encoding por ferramenta externa).

Se esse texto entra num `import_file.xml` e é importado pela IDE, o conteúdo fica permanentemente errado na KB de destino — só corrigível por novo import corretivo após localizar todos os pontos contaminados.

Detecção visual em terminal não é confiável: o terminal pode estar mascarando o problema (renderizando bytes incorretos como caracteres certos por configuração de fonte/encoding) ou inventando-o (mostrando lixo onde os bytes estão corretos). A verificação tem de ser **por bytes**, não por render.

### Direção técnica proposta

Wrapper `.ps1` no motor compartilhado, candidato a nome `Test-XmlMojibakeSanity.ps1`:

- entrada: path de arquivo XML, ou pasta + glob recursivo
- algoritmo: ler bytes brutos, procurar sequências características de mojibake UTF-8↔CP1252 (`Ã[\x80-\xBF]`, `Â[\x80-\xBF]` em contexto suspeito, etc.) com lista finita e bem documentada de assinaturas
- saída estruturada: `OK` ou lista de arquivos com ofsets e contexto suspeito
- política de falha: a definir entre bloqueio rígido e alerta

Skills consumidoras:

- `xpz-builder`: gate pré-empacotamento, chamado antes de gerar `import_file.xml`
- `xpz-msbuild-import-export`: gate opcional pré-import, como camada extra de defesa
- wrapper local da pasta paralela pode chamar no fluxo de empacotamento local

A escolha por script (e não por regra textual em SKILL.md) segue a preferência metodológica desta base: comportamento determinístico mora em `.ps1`, regra textual em skill fica reservada para o que exige julgamento de agente.

### Perguntas a responder antes de decidir

- Qual a lista exata de assinaturas de mojibake a detectar? Falso positivo aqui é caro — bloquear pacote legítimo é pior que deixar passar um caso raro.
- O gate **bloqueia** o empacotamento ou apenas **alerta**? Depende de quanto o repositório-alvo admite texto legado com acentuação degradada.
- O escopo cobre apenas `Source` e equivalentes textuais editáveis, ou inclui `Description`, `Documentation` e nomes de identificadores?
- Há caso real recente de mojibake em pacote dentro do portfólio que sirva para calibrar a heurística empiricamente?

### Limiar para implementar

Implementar quando houver: (a) caso real de mojibake detectado em pacote do portfólio para calibrar empiricamente as assinaturas e a política de bloqueio/alerta, e (b) decisão fechada sobre escopo de partes do XML cobertas.

## Gate de dependências GeneXus no empacotamento de delta

**Importância:** baixa (reclassificada pelo mantenedor em 2026-10-11; ver justificativa abaixo)
**Maturidade:** ideia

**Origem:** avaliação de prompt externo em 2026-05-11.

**Reavaliação de prioridade (2026-10-11).** O mantenedor considera que problemas de dependências desse cenário geram erro na importação pelo GeneXus e determinou reduzir a importância para baixa. A proposta permanece como melhoria auxiliar de preparação do pacote, sem prioridade alta de segurança. Os cenários abaixo preservam a motivação original; não demonstram, por si, falha que escape à validação da importação. Esta reclassificação registra a avaliação operacional do mantenedor, sem nova prova de importação nesta sessão.

### Problema concreto que motiva a ideia

Ao gerar um delta XPZ alterando um `Attribute` (ou qualquer objeto referenciado por outros), é tentador empacotar só o objeto modificado. Em GeneXus, porém, esse atributo aparece **estruturalmente embutido** em outros objetos:

- `Transaction` que tem o atributo no seu level
- `SDT` que espelha o atributo (campo de mesmo nome e mesmo tipo)
- `DataProvider` que produz ou lê o atributo
- `WebPanel`/Work With que exibe ou recebe o atributo
- `Procedure` que lê ou escreve o atributo

Se o pacote contém só o atributo e os dependentes ficam de fora:

- a Transaction importada ainda carrega a definição anterior embutida (não há rebuild automático da estrutura do level)
- SDTs continuam com o tipo antigo, gerando type-drift silencioso
- callers compilam contra o shape antigo
- o build pode até passar e a aplicação rodar errada sem erro visível

O extremo oposto também é problema: empacotar tudo que toca o atributo gera pacote inflado e arrasta objetos não relacionados ao delta real, aumentando risco do import.

Hoje a decisão do que entra no pacote é narrativa do agente, sem consulta sistemática à grade real de dependências.

### Direção técnica proposta

Separar duas camadas:

**Camada determinística (`.ps1`):** consulta de dependências. Dado um conjunto de objetos `S`, retornar todos os objetos da KB que referenciam algum objeto de `S`, classificados por tipo de referência (estrutural embutida em level vs uso por chamada em Source vs apenas leitura em Rules, etc.). Dado puro — se o SQLite de `KbIntelligence` já tem a grade de referências, é uma query nova; se não tem, há frente preparatória de extrair essa grade dos XMLs no build do índice.

**Camada de julgamento (regra textual em `xpz-builder`):** dado o resultado da consulta acima, o agente apresenta ao usuário a sugestão de "pacote mínimo coerente". O gate não automatiza a inclusão — força o agente a **declarar explicitamente** quais dependentes está deixando de fora e por quê. Regra mínima textual em `xpz-builder`: "ao empacotar um objeto que tem dependentes, listá-los explicitamente e justificar exclusões".

Handshake entre skills:

- `xpz-builder` é o consumidor (vai empacotar)
- `xpz-index-triage` é o provedor da consulta (já é o lugar natural de "quem chama/referencia quem")
- conecta também com os itens "callers/migração" do mesmo prompt externo (a serem avaliados separadamente)

### Parentesco com a frente de drift de tipagem

Esta entrada e "Drift de tipagem entre Attribute, SDT, DataProvider e callers" (entrada subsequente) são parentes próximas, mas com perguntas distintas:

- esta entrada pergunta **"quem mais precisa entrar no pacote?"**
- a entrada de drift pergunta **"o que está no pacote bate com o que está na KB de destino?"**

Ambas consomem a mesma grade de dependências, mas com semânticas diferentes. Mantidas como entradas separadas porque os limiares de implementação podem divergir; se uma virar frente, a outra deve ser reavaliada na mesma sessão para decidir se entra junto.

### Perguntas a responder antes de decidir

- O SQLite de `KbIntelligence` já registra a grade de referências entre objetos? Se sim, qual a granularidade — só "objeto A referencia objeto B" ou também o tipo de referência (embutida em level, chamada em Source, leitura em Rules)?
- Se a grade não existir no índice atual, qual o custo de extrair durante o build do índice? Há heurística estrutural confiável por tipo de objeto (level de Transaction, structure de SDT, source de Procedure, etc.)?
- O gate deve **bloquear** o empacotamento na ausência de declaração explícita sobre dependentes, ou apenas **exigir manifesto** que o agente liste e justifique?
- Como o gate se comporta quando a KB de destino é diferente da KB de origem (cenário de migração entre KBs)? A grade da KB de origem pode não cobrir referências que existem apenas na destino.

### Limiar para implementar

Implementar quando houver: (a) confirmação empírica de que o SQLite atual cobre (ou pode cobrir com custo aceitável) a grade de referências entre objetos com granularidade suficiente, e (b) caso real recente de empacotamento que deixou dependente importante de fora e contaminou KB de destino, para calibrar a política do gate.

**Relação com o relato de 2026-10-05.** [Procedimento de clonagem e entrega em etapas da mesma frente](#xpz-relato-20261005-criacao) propõe documentar o caminho já disponível com 9-IDO e `-ObjectXmlPaths`, incluindo validações e inventário por etapa. Ordenar objetos do lote não resolve por si só quais dependentes externos devem entrar; esclarecer o procedimento existente não depende de implementar este novo gate.

## Drift de tipagem entre delta empacotado e snapshot oficial

**Importância:** alta
**Maturidade original:** ideia; a implementação parcial atual está resumida na entrada “fases residuais” acima.

**Origem:** avaliação de prompt externo em 2026-05-11.

**Filiação editorial:** esta entrada é o caso prático concreto da camada de comparação proposta de forma abstrata em "Baseline conhecido no sanity e na revisao de objeto legado" (mesma seção 999). Se uma das duas virar frente de implementação, a outra deve ser reavaliada na mesma sessão.

### Problema concreto que motiva a ideia

Cenário típico: o agente recebe pedido para alterar o atributo `Email` e gera um delta XPZ declarando o tipo `Character(60)`. O snapshot oficial em `ObjetosDaKbEmXml` mostra que `Email` na KB atual está como `Numeric(15.0)`. Se o delta é importado, o tipo na KB é sobrescrito silenciosamente. A aplicação rodando depende do tipo atual — registros existentes, callers compilados, banco com coluna no tipo antigo — e quebra em cascata só depois, no build ou em runtime, longe do momento do import.

Causas típicas:

- agente gerou o delta a partir de premissa antiga (snapshot que tinha em contexto não era o snapshot atual)
- source do delta foi redigido com tipo errado por engano de transcrição
- drift interno na própria KB que já existia antes do delta — atributo com um tipo, SDT que deveria espelhar com tipo diferente — detectável só lendo o snapshot

Variações estruturais do mesmo problema:

- Attribute no delta com tipo X, snapshot com tipo Y
- SDT no delta com campo de tipo X, atributo homônimo no snapshot com tipo Y
- DataProvider no delta retornando shape que não bate com SDT consumidor já existente no snapshot
- Procedure no delta com parâmetro de tipo X, callers no snapshot chamando com tipo Y

Na origem desta ideia, `xpz-builder` validava XML bem-formado e sanity absoluto do `Source`, mas não comparava o delta com o snapshot. Hoje há cobertura parcial determinística para `Object/@type` e para a assinatura funcional de `Attribute` por GUID; `Domain` também tem gate estrutural próprio frente-vs-acervo. Permanecem sem cobertura `SDT/Item`, `Variable`, drift entre objetos e assinaturas de parâmetros.

### Direção técnica proposta

Mesmo padrão das outras frentes determinísticas: separar camadas.

**Camada determinística (`.ps1`):** para cada objeto no delta, extrair os tipos relevantes (tipo do Attribute, tipos dos campos do SDT, assinaturas de parâmetros de Procedure, etc.) e comparar contra o mesmo objeto em `ObjetosDaKbEmXml`. Saída estruturada por objeto: `same`, `drifted (tipo X → tipo Y)`, `new (não existe no snapshot)`.

Variante adicional sem delta: passar só o snapshot e detectar **drift interno** entre objetos que deveriam espelhar tipos (Attribute ↔ SDT homônimo, Procedure parameter ↔ caller signature).

**Camada de julgamento (regra textual em `xpz-builder`):** dado o resultado da comparação, o agente apresenta o drift detectado ao usuário com classificação de risco e exige confirmação explícita para drifts não triviais. Classificação proposta:

- drift estrutural em level de Transaction → alto risco
- drift em parâmetro de Procedure com callers existentes → médio risco
- novo objeto (não existe no snapshot) → baixo risco, apenas declarar

### Parentesco com item de dependências GeneXus

Esta entrada e "Gate de dependências GeneXus no empacotamento de delta" consomem a mesma grade de informações estruturais do snapshot, mas com perguntas distintas:

- gate de dependências pergunta "quem mais precisa entrar no pacote?"
- esta entrada pergunta "o que está no pacote bate com o snapshot?"

Mantidas separadas porque os limiares de implementação podem divergir; se uma virar frente, a outra deve ser reavaliada na mesma sessão.

### Perguntas a responder antes de decidir

- A extração de tipo é confiável por leitura estrutural do XML para todos os tipos de objeto envolvidos (Attribute, SDT, DataProvider, Procedure, Transaction level)? Quais part-types do XML carregam essa informação?
- O drift interno detectável só pelo snapshot (Attribute vs SDT homônimo) deve viver em script separado ou na mesma ferramenta de comparação delta-vs-snapshot?
- O gate deve **bloquear** o empacotamento quando houver drift de alto risco, ou apenas **exigir manifesto** que o agente liste e justifique?
- Como a saída se integra com o gate de dependências (1.2)? Drift de tipagem em objeto que tem dependentes não incluídos é cenário composto que precisa de tratamento conjunto.

### Limiar para implementar

Este era o limiar original para implementar a comparação ampla. Os recortes determinísticos de `Object/@type`, `Attribute` e `Domain` autônomo foram autorizados e implementados para testar a proteção contra um erro hipotético de agente (ver [registro do recorte implementado](historico/IdeiasImplementadas_202610.md#proteção-determinística-contra-drift--objecttype-attribute-e-domain)); isso não conclui as fases restantes nem decide se a comparação ampla compartilhará infraestrutura com o gate de dependências (1.2).

## Parsing estruturado de log de build — agrupamento, classificação e resumo de impacto

**Importância:** média
**Maturidade:** ideia

**Origem:** avaliação de prompt externo em 2026-05-11. Fusão dos itens 3.1 (agrupador de causa raiz, P0 no prompt externo), 3.3 (classificador de erro por tipo, P1) e 3.4 (resumo de impacto — causa direta vs cascata, P1) do mesmo prompt. Os três sempre serão discutidos juntos: mesmo insumo (log do MSBuild), mesma técnica (heurísticas sobre mensagens), mesmo consumidor (`xpz-msbuild-build`).

### Problema concreto que motiva a ideia

Quando `Invoke-GeneXusKbBuildAll.ps1` retorna `compilou com erros`, hoje o agente reporta o status e expõe o log bruto. O usuário precisa ler dezenas ou centenas de linhas para identificar a causa real. Em casos típicos de GeneXus, dezenas de erros derivam de **uma única causa raiz** — um atributo com tipo errado pode gerar erros em cascata em todos os SDTs, DataProviders e Procedures que o consomem. Sem agrupamento, o usuário pode gastar tempo investigando um erro derivado em vez da causa.

A skill atual classifica o **resultado da operação** em categorias claras ("compilou com erros", "reorg detectada ou executada", etc.), mas não classifica nem agrupa **os erros individuais dentro do log**.

### Três camadas da mesma frente

**Agrupamento por causa raiz (item 3.1 do prompt externo):** dado um log com N erros, identificar quais são derivados de uma mesma causa estrutural e apresentar apenas a causa raiz com os derivados como "cascata de M erros relacionados".

**Classificação por tipo de causa (item 3.3 do prompt externo):** rotular cada causa raiz por categoria:

- erro de conteúdo — Source GeneXus mal-formado, sintaxe incorreta
- erro de tipagem — drift de tipo detectado em tempo de build
- erro de dependência — objeto chamado/referenciado não existe ou referência quebrada
- erro de encoding — bytes corrompidos detectados em compile
- erro de reorg — banco/schema desalinhado com o modelo

**Resumo de impacto (item 3.4 do prompt externo):** separar objetos que falharam por causa direta dos que falharam por efeito cascata, declarando explicitamente o grafo de impacto.

### Direção técnica proposta

Camada determinística (`.ps1`): parser estruturado do log do MSBuild que extrai erros, normaliza mensagens, identifica grafos de derivação por nome de objeto/atributo, agrupa por causa raiz, classifica por padrão de mensagem. Saída estruturada (JSON) consumível pelo agente.

Camada de julgamento (regra textual em `xpz-msbuild-build`): apresentação ao usuário do parsing estruturado, com formatação que enfatiza causa raiz e oculta derivações repetitivas até que o usuário peça.

### Loop de feedback com gates upstream

A categoria de classificação (1.1 encoding, 1.2 dependência, 1.3 tipagem) mapeia diretamente para os gates upstream propostos em outras entradas desta seção. Um erro classificado como "tipagem" que aparece no build é, em tese, um caso que o gate de drift de tipagem (1.3) deveria ter pego antes. Esse mapeamento fecha um loop de feedback: erro classificado X no build → revisar gate X upstream.

O valor real desse loop só se materializa quando pelo menos um gate upstream estiver implementado e gerando casos de teste reais de "erro que escapou".

### Perguntas a responder antes de decidir

- As mensagens de erro do GeneXus 18 nesta instalação têm formato estável o suficiente para heurística confiável? Em que medida mudam entre minor versions? É necessário um catálogo empírico de mensagens por categoria como pré-requisito.
- Como distinguir erros que vêm de specify do GeneXus, errors de generate, erros de compile (Java/C#) e erros de MSBuild puro? Cada fonte tem padrão próprio.
- Como tratar erros sem objeto identificável (erro de infraestrutura, erro de configuração de ambiente)? Categoria residual "ambiente"?
- Falso negativo (não identificar derivação que existia) é melhor ou pior que falso positivo (agrupar erros não relacionados)? Provavelmente falso negativo é menos ruim — não esconde nada do usuário.
- Quanto do parsing deve viver em script vs ser delegado ao agente? Pattern matching é determinístico; correlação semântica entre erros pode exigir julgamento.

### Limiar para implementar

Implementar quando houver: (a) pelo menos um gate upstream (1.1 mojibake, 1.2 dependências ou 1.3 drift de tipagem) implementado e em uso real, gerando casos concretos de "erro que escapou ao gate" para calibrar o classificador empiricamente; e (b) catálogo empírico de mensagens de erro do GeneXus 18 mapeado por categoria, construído a partir de logs reais de build com erro.

## Manifesto semântico de pacote — saída agregada dos gates de empacotamento

**Importância:** média
**Maturidade:** ideia

**Origem:** avaliação de prompt externo em 2026-05-11.

**Filiação editorial:** esta entrada é a saída agregada das frentes "Gate de mojibake/UTF-8 por bytes em XML pré-empacotamento", "Gate de dependências GeneXus no empacotamento de delta" e "Drift de tipagem entre delta empacotado e snapshot oficial" (todas em 999). Sem pelo menos uma dessas frentes implementada, o manifesto fica oco — o invólucro existe mas as seções "dependências confirmadas/presumidas" e "riscos" não têm conteúdo estruturado para preencher.

### Problema concreto que motiva a ideia

Hoje o agente narra o pacote durante a sessão de empacotamento: o que entrou, o que deliberadamente ficou de fora e por quê, riscos avaliados. Quando a sessão fecha, essa narrativa some. Restam apenas `NomeCurto_GUID_YYYYMMDD_nn.import_file.xml` na pasta de pacotes — opaco para auditoria posterior.

Em frente longa, ou em handoff entre agentes (mesmo entre sessões consecutivas do mesmo agente), perder essa camada custa caro. Outro agente que pegue o mesmo `import_file.xml` daqui a duas semanas precisa reconstruir do zero o raciocínio de inclusão/exclusão. Não há fonte persistente da **intenção** de empacotamento, apenas do resultado.

Diferente do log de import (que registra o que aconteceu no MSBuild), o manifesto mostra o que se pretendia fazer e por quê.

### Conteúdo proposto

Quatro seções derivadas das frentes upstream:

- **objetos alterados** — lista de objetos no pacote (já trivial sem dependência de outra frente)
- **dependências confirmadas** — referenciados pelos objetos alterados que foram **incluídos** no pacote por decisão explícita; alimentada pelo gate de dependências
- **dependências presumidas** — referenciados pelos objetos alterados que foram **deixados de fora** por decisão explícita, com justificativa; alimentada pelo mesmo gate
- **riscos** — alertas detectados pelos gates de mojibake, drift e qualquer outro gate que vier a existir; categorizados por severidade

### Direção técnica proposta

Camada determinística (saída de scripts): cada gate upstream emite resultado estruturado (JSON) que serve como insumo do manifesto.

Camada de julgamento (regra textual em `xpz-builder`): consolidar os resultados estruturados, adicionar a narrativa de inclusão/exclusão deliberada e gerar o manifesto final como artefato persistente no momento do empacotamento.

### Decisões editoriais ainda em aberto

- **Formato:** JSON estruturado (consumível por outro agente), MD legível (consumível por humano), ou ambos? A combinação JSON + MD lado a lado tende a inflar custo de manutenção; um único formato consumível por ambos os públicos seria mais limpo.
- **Posição:** raiz de `PacotesGeradosParaImportacaoNaKbNoGenexus` junto com `import_file.xml`, ou subpasta dedicada? A regra atual exige que a pasta permaneça plana — manifesto na raiz parece natural.
- **Nomenclatura:** `NomeCurto_GUID_YYYYMMDD_nn.manifest.{ext}` segue o padrão atual de prefixo de frente.
- **Versionamento Git:** por default, `PacotesGeradosParaImportacaoNaKbNoGenexus` não é versionada; manifesto pode ser exceção por valor de auditoria, mas isso é decisão de política do repositório, não automatismo do agente.
- **Produtor:** `xpz-builder` é o consumidor natural; manifesto seria saída adicional do mesmo fluxo de empacotamento, não wrapper separado.

### Perguntas a responder antes de decidir

- A camada de "dependências presumidas" exige enumerar **todos** os referenciados não incluídos, ou apenas aqueles que o gate de dependências sinalizou como potencialmente relevantes? A primeira opção é exaustiva mas pode ser ruidosa; a segunda é seletiva mas depende de heurística confiável no gate.
- O manifesto deve ser regenerável a partir do `import_file.xml` sozinho, ou pressupõe acesso ao contexto da sessão de empacotamento? Regenerável tem custo (re-rodar gates contra o snapshot atual), mas dá robustez de auditoria.
- Há valor em manifesto também para a saída do build (causa raiz, classificação, impacto — entrada "Parsing estruturado de log de build")? Ou manifesto é estritamente da fase de empacotamento?

### Limiar para implementar

Implementar quando houver: (a) pelo menos um gate upstream (1.1 mojibake, 1.2 dependências ou 1.3 drift de tipagem) implementado e em uso real, gerando saída estruturada que sirva de conteúdo para uma das seções do manifesto; e (b) decisão editorial fechada sobre formato, posição, nomenclatura e política de versionamento Git.

## Expansão do índice SQLite para fingerprint de call site

**Importância:** média
**Maturidade:** ideia

**Origem:** avaliação de prompt externo em 2026-05-11. Surgiu como evolução adjacente à proposta original "Consulta de migração (Origem → Destino)" — a leitura cosmética foi descartada para 998; o ângulo estrutural sobrevive aqui.

### Problema concreto que motiva a ideia

A consulta `who-uses Procedure:X` no índice atual retorna a lista de objetos que referenciam o alvo — apenas os nomes. Para editar cirurgicamente cada caller (substituir referência antiga por nova, ajustar parâmetros, remover uso obsoleto), o agente precisa abrir o XML de cada caller e localizar o local exato da referência. Em uma migração que afeta 20 ou 30 callers, isso vira leitura manual extensiva mesmo com o índice ajudando a triagem inicial.

O índice já varre todos os XMLs uma vez durante o build (`Build-KbIntelligenceIndex.py`). Agregar **o local** de cada referência no mesmo passo de varredura é custo marginal frente ao trabalho já realizado.

### Direção técnica proposta

Estender o schema do SQLite para registrar, em cada relação de referência entre objetos, metadados de localização:

- `part` — qual part-type do XML contém a referência (Event, Action, Source, Rules, Conditions, Layout, etc.)
- `block` — nome do bloco nominal dentro do part (qual Event, qual Action, etc.) quando aplicável
- `line` — linha aproximada no Source quando aplicável
- `context` — trecho curto do XML em torno da referência, para o agente confirmar antes de editar

Resultado: `who-uses Procedure:X` passa a retornar não só "estes N objetos te referenciam" mas "te referenciam aqui — `WPRelatorio` no Event 'Refresh' linha ~47, `PRecalcular` no Source linha ~12, etc.".

### Por que **não** substitui a frente vetorial em 999

A frente "LlamaIndex / LangChain + vector store como alternativa ao indice SQLite atual" e esta entrada respondem perguntas diferentes:

- **Vetorial:** descoberta semântica por intenção em linguagem natural ("qual procedure atualiza o saldo de estoque mensal?"); ajuda a achar **o quê** quando o nome do objeto é desconhecido
- **Fingerprint no SQLite:** endereçamento estrutural preciso ("onde exatamente cada caller referencia este alvo?"); ajuda a achar **onde** quando os nomes já são conhecidos

São complementares. Implementar uma não dispensa a outra. Custos de implementação são muito diferentes — vetorial exige camada nova completa (embeddings, vector store, novo wrapper); fingerprint é evolução incremental do índice atual.

### Perguntas a responder antes de decidir

- Qual a granularidade de localização que de fato basta para edição cirúrgica? Part + bloco nominal é suficiente, ou precisa linha aproximada e trecho de contexto também?
- O custo de varredura adicional durante o build do índice é aceitável? Validar empiricamente em KB grande (~15k objetos).
- O schema atual do SQLite comporta a expansão sem migração disruptiva? Provavelmente sim (nova tabela de localizações vinculada à tabela de relações), mas precisa confirmação.
- A informação de fingerprint deve ser exposta como capacidade nova no wrapper local (`who-uses-detailed`?), ou enriquecer a saída de `who-uses` existente? Compatibilidade retroativa é uma decisão editorial.
- Como tratar referências em part-types com formato não-linear (Layout XML, Rules, Conditions)? "Linha aproximada" não faz sentido em todos os casos.

### Limiar para implementar

Implementar quando houver: (a) caso real recente de migração em lote (10+ callers) que tenha custado caro por leitura manual de XML após o `who-uses` apontar os nomes; e (b) decisão fechada sobre granularidade do fingerprint (qual nível de localização vale o custo de armazenar e manter).

## Trava anti-regressão do `09` enxuto — gêmeo `09↔dono` (candidato 2)

**Importância:** baixa
**Maturidade:** ideia

**Origem:** fechamento do enxugamento do `09` (2026-06-15). Sobra o candidato 2, mais complexo.

### Problema

O ponteiro curto realocou o risco de drift para `09`↔dono: o token-check do gate passa (tokens nus preservados), mas a referência pode ficar semanticamente errada quando o **dono** muda e o ponteiro do `09` não (ou vice-versa). O `Test-PrePushTraceabilityCoverage.ps1` hoje não cobre essa assimetria.

### Direção

Um "gêmeo" do `Test-PrePushSharedScriptSkillCoverage.ps1` para `09`↔dono: quando o diff altera um dono normativo (skill / `02` / `08` / `13` / catálogo) sem tocar o ponteiro correspondente no `09` (ou vice-versa), avisar como candidata a conferir. `warn`, não bloqueante.

### Dificuldade / limiar

O "dono" no ponteiro é texto livre (`Dono: <skill/doc>`), então mapear ponteiro→dono de forma robusta é o ponto duro (alto risco de falso positivo). Implementar quando aparecer a primeira regressão real de `09`↔dono, ou ao consolidar os gates consultivos da pré-push numa próxima rodada.

## Faceta b — gate "motor novo sem entrada no `09`" (ampliar `PUBLIC_TRACEABILITY_MISSING_SCRIPT`)

**Importância:** baixa
**Maturidade:** pesquisa feita (painel de pares 2026-06-15 mapeou as decisões abertas)

**Origem:** "faceta dependente (b)" da entrada do enxugamento do `09` (migrada ao histórico). Hoje o `Test-PrePushTraceabilityCoverage.ps1` só emite `PUBLIC_TRACEABILITY_MISSING_SCRIPT` quando o diff do script casa um token do `$scriptRiskPattern` (`INVENTORY_*`/`executionEvidence`/etc.); um motor novo que **não** emite esses tokens (ex.: `Set-GeneXusXmlLastUpdate.ps1`) passa batido mesmo ausente do `09`.

### Direção

Para todo `scripts/*.{ps1,py}` tocado no diff cujo basename **não** apareça no texto do `09` → `warn`, **independente** de token de risco (afrouxar a condição `$scriptHasTraceabilityRisk` da regra de basename, reusando o `code=PUBLIC_TRACEABILITY_MISSING_SCRIPT` existente). Consultivo, com teto; self-test no molde do `PUBLIC_TRACEABILITY_VERBOSE_LINE`.

### Decisões abertas (mapeadas pelo painel de pares 2026-06-15)

- **O `09` NÃO é índice nominal completo hoje** (premissa que o painel derrubou). Há ~12-17 `.ps1`/`.py` reais ausentes (`Extract-XpzObject`, `Query-KbIntelligenceIndex`, `Watch-GeneXusMsBuildLog`, `Test-XpzPowerShellRuntime`, `Update-XpzDocSection`, `Show-FileWhitespace`, gates 9-BC/9-IDO/9-PSM/9-WW, `Test-KbIntelligenceQueries.py`…) + ~14 fixtures `kb-intelligence-*.validation*.json`. A faceta b **alarga o contrato** do `09` de "índice de ponteiros das entradas que ele descreve" para "índice nominal completo de `scripts/`": decisão editorial — decidir o que o `09` promete cobrir e **reconciliar os ausentes** (ou documentar a exclusão) ANTES de ligar o gate, e registrar a virada de contrato no `13`/`08`/`02`.
- **`.json`**: excluir as fixtures de validação do escopo (senão toda frente que adiciona um caso de teste a uma bateria dispara falso positivo estrutural). Limitar a `.ps1`/`.py`, ou só catálogos/contratos `.json`.
- **`scripts-maintenance/`**: hoje o gate filtra `^scripts/` mas o `09` indexa `scripts-maintenance/` (entrada coletiva da campanha `exportTaskLabel`). Decidir: ampliar para `scripts(-maintenance)?/` ou remover do `09` a expectativa de indexar `scripts-maintenance/`.
- <!-- backend-parity: ignore --> **`added` vs `added`+`modified`**: Claude recomenda só `added` (tocar um dos ~17 legados ausentes geraria warn); Codex/minimax recomendam `added`+`modified` (tocar um legado ausente é o momento barato de decidir se entra). Tratar `A`/`M`/`R`(destino), nunca `D`.
- **Match por fronteira de token**, não substring: `Foo.ps1` casa dentro de `Test-Foo.ps1`; usar `[regex]::Escape($base)` ancorado por fronteira. Manter a auto-exclusão do próprio gate (`$isTraceabilityDetector`).

### Distinção das outras travas do `09`

- `PUBLIC_TRACEABILITY_VERBOSE_LINE` (**implementada**): entrada existente que **re-incha** ao formato verboso.
- Gêmeo `09↔dono` (**candidato 2, acima**): dono muda e o ponteiro **não acompanha** (drift).
- Faceta b (**esta**): motor **novo nunca entrou** no `09` (lacuna no lado da adição).

### Limiar para implementar

Depois de reconciliar o contrato de cobertura do `09` (decidir e completar/excluir os ~17 ausentes + documentar no `13`/`08`). Só então abrir a frente do gate, com self-test.

## Correção de acentuação pt-BR degradada nos SKILL.md

**Importância:** alta
**Maturidade:** todos os segmentos versionados concluídos em 2026-06-11 — raiz `.md`, `skill-md`, `skill-satelite`, `outros-md`, comentários de `ps1` e `example-ps1` (ver as três subseções «Execução 2026-06-11» ao fim). Resíduo é só intencional (citações dos 3 arquivos do instrumento, conteúdo de string). **Dívidas abertas:** cópula geral `e/é` e textos pt-BR dentro de strings de `.ps1`

**Origem:** avaliação de prompt externo em 2026-05-11 com verificação empírica feita na mesma sessão.

### Problema concreto confirmado empiricamente

Varredura nos 10 SKILL.md do repositório em 2026-05-11 confirmou degradação de acentuação pt-BR generalizada. **Mojibake real (bytes corrompidos `Ã§`/`Ã£`/etc.) não existe** — o agente externo que reportou o problema possivelmente viu renderização errada de UTF-8 válido como CP1252 no terminal dele. O defeito real é de outra natureza: acentos perdidos por degradação a ASCII em palavras pt-BR. Exemplos colhidos diretamente de `xpz-index-triage/SKILL.md`:

- "indice derivado" → `índice derivado`
- **"O indice e artefato derivado"** → `O índice é artefato derivado` (caso clássico apontado pelo usuário — `e` conjunção onde devia ser `é` verbo, mudando completamente o sentido)
- "nao substitui... e nao autoriza conclusao funcional automatica" → `não substitui... e não autoriza conclusão funcional automática`
- "gate e obrigatorio... existencia" → `é obrigatório... existência`

Distribuição por arquivo (palavras inequivocamente acentuadas detectadas por regex restrito; número real é maior — cada `e`/`area`/`referencia` etc. é falso negativo do regex):

| arquivo | hits |
|---|---|
| xpz-kb-parallel-setup | 331 |
| xpz-sync | 99 |
| xpz-index-triage | 98 |
| xpz-msbuild-build | 22 |
| xpz-msbuild-import-export | 17 |
| xpz-builder | 10 |
| xpz-doc-builder | 5 |
| xpz-daemon | 3 |
| xpz-skills-setup | 3 |
| xpz-reader | 2 |
| **total** | **590+** |

> **Nota 2026-06-11 — a tabela acima (2026-05-11) está superada.** Veja a medição fresca abaixo.

### Medição fresca 2026-06-11 (nova baseline; substitui a tabela de 2026-05-11)

Re-medição empírica no estado do commit `e5b3e89`, com detector determinístico versionado (`scripts/Measure-PtBrAccentDegradation.ps1` + `scripts/ptbr-accent-wordlist.json` + self-test). **Não é comparável 1:1** com os 590+ de 2026-05-11: lista curada maior (165 palavras inequívocas), escopo ampliado (todos os `.md` versionados + `.example.ps1` + comentários de `.ps1`) e supressão de código/identificador. É **piso firme** (palavras cuja forma sem acento é sempre erro), não teto. A medição já inclui os próprios arquivos do medidor (contribuição pequena, nos comentários `.ps1`). `numero` foi movido ao teto solto por ser também forma verbal (*eu numero*, de *numerar*), mantendo `numeros` no piso firme — alinhado às exclusões de `referencia`/`publico`/`pagina`. Casos de borda `sao`/`ja`/`numeros` foram avaliados e mantidos no piso firme: a forma sem acento nunca é lexema pt-BR válido (inclusive o topônimo `São` também leva acento).

**Total no trabalho pendente: 7.812 ocorrências inequívocas** (+ 745 ambíguas "teto solto", não confirmadas).

| Segmento | No total? | Arquivos | Com defeito | Inequívocas | Ambíguas (teto) |
|---|---|---|---|---|---|
| skill-md | sim | 11 | 4 | 1412 | 162 |
| skill-satelite | sim | 9 | 1 | 1 | 5 |
| raiz-md | sim | 37 | 32 | 5304 | 459 |
| outros-md | sim | 2 | 2 | 213 | 12 |
| example-ps1 | sim | 25 | 22 | 101 | 6 |
| ps1 (comentários) | sim | 174 | 118 | 781 | 101 |
| historico/ | não (diagnóstico) | 53 | 48 | 1591 | 72 |
| aportes-comunidade | não (diagnóstico) | 0 | 0 | 0 | 0 |

Achados que mudam o enquadramento:

- **O grosso não está nos SKILL.md.** Os `.md` numerados da raiz (base empírica `01*`–`12`) concentram 5.304 ocorrências; os comentários de `.ps1` somam 781. A medição de 2026-05-11 só olhava SKILL.md, por isso subdimensionava o trabalho real.
- **A campanha interrompida corrigiu parte.** Dos 11 SKILL.md, só 4 ainda têm defeito (7 já limpos) — confirma o relato de que a frente foi iniciada e parada no meio.
- **`historico/` (1.591)** fica fora do total: registro imutável, não se corrige (só diagnóstico da dívida histórica preservada).
- **`AportesDaComunidadeParaAvaliacao/`** é git-ignored (não versionado) → fora do universo medido.

O **mapa cirúrgico** (`arquivo:linha:palavra`) é gerado em `work/ptbr-accent-map.{md,json}` (git-ignored, transitório), regenerável a qualquer momento pelo detector; a sessão de correção parte dele.

> **Distinção do `998`:** o `998-ideias-descartadas-e-porque.md` descartou um *gate por-KB sobre payload de objeto* (e-mail/HTML), que dependeria de vocabulário calibrado por KB. Este medidor é outra coisa — *auto-QA das próprias docs do repositório de skills*, corpus único e conhecido, lista curada fixa mais supressão de código —, por isso não reabre aquele descarte.

### Direção técnica proposta

**Correção manual contextual, não substituição cega por regex.** Algumas palavras têm forma válida com ou sem acento:

- `esta` pode ser `está` (verbo) ou `esta` (pronome demonstrativo — válido sem acento)
- `tem` pode ser `tem` (3ª p. singular, válido) ou `têm` (3ª p. plural)
- `vem` pode ser `vem` (3ª p. singular, válido) ou `vêm` (3ª p. plural)
- `e` é a conjunção (válida) ou `é` o verbo
- `so` é forma estrangeira (raramente válida no contexto) ou `só`

Substituição em massa por regex causaria regressões. A correção precisa ser decisão contextual linha a linha.

### Por que é frente própria, dedicada e sequencial

Três motivos para frente separada:

- **Volume**: 590+ hits no regex restrito; número real maior. `xpz-kb-parallel-setup` sozinho concentra 331 — execução não cabe em sessão genérica.
- **Risco de revisão cega**: substituição mecânica gera regressões nas palavras ambíguas listadas acima.
- **Política de edição segura de MD longo**: regra do `AGENTS.md` global exige edições pequenas, locais, ancoradas por seção, com releitura imediata após cada gravação. Aplicar isso em centenas de pontos pede sessão dedicada.

### Plano de execução proposto

> **Nota 2026-06-11:** a medição fresca acima re-prioriza o plano — o grosso está nos `.md` numerados da raiz (5.314) e em comentários de `.ps1` (734), não nos SKILL.md; e 7 dos 11 SKILL.md já estão limpos. Antes de corrigir cada arquivo, rodar o detector (`scripts/Measure-PtBrAccentDegradation.ps1`) para o estado atual e usar o mapa em `work/`.

1. Sessão dedicada para a correção, com escopo declarado: "correção de acentuação pt-BR degradada nos SKILL.md".
2. Atacar um SKILL.md por vez, começando pelos menores (xpz-reader, xpz-daemon, xpz-skills-setup, xpz-doc-builder, xpz-builder) para calibrar a estratégia.
3. Para cada arquivo: ler integralmente, gerar lista de correções propostas, aplicar em edições pequenas e ancoradas por seção, reler trecho alterado após cada gravação.
4. `xpz-kb-parallel-setup` (331 hits) provavelmente exige sessão própria adicional só para ele.
5. Atualizar lista quando concluir cada arquivo; preservar rastreabilidade do progresso.

### Perguntas respondidas em 2026-05-11 (antes de iniciar execução)

- **Há regras editoriais que justifiquem manter alguma palavra sem acento?** Não. Todos os hits são defeitos.
- **O escopo cobre só SKILL.md ou também outros `.md`?** Todos os `.md` do repositório, incluindo `historico/` (~70 arquivos).
- **Os `.example.ps1` com comentários pt-BR entram?** Sim — qualquer `.ps1` com texto em português legível por agente deve ter acentuação correta.

### Regra operacional para palavras ambíguas

Qualquer palavra cujo acento muda o sentido — `e/é`, `esta/está`, `tem/têm`, `vem/vêm`, `so/só`, e análogos — deve ser perguntada ao usuário antes de alterar. Nunca corrigir por inferência mecânica nesses casos.

### Limiar para implementar

**Pronto agora.** Não há gate técnico, não há pesquisa pendente, não há decisão de design em aberto. Falta apenas alocar sessão dedicada com escopo declarado.

### Execução 2026-06-11 (raiz `.md` concluída)

Sessão dedicada executou a correção nos `.md` da raiz, partindo do mapa regenerado pelo detector. Resultado e decisões:

- **Inequívocas:** corrigidas em todos os `.md` da raiz pelo aplicador determinístico versionado `scripts/Repair-PtBrAccentDegradation.ps1` (contraparte do detector; reusa lista, regex e supressão de código; preserva caixa, EOL LF e UTF-8 sem BOM). O total do repositório caiu de 7.812 para 2.535 inequívocas; na raiz, de 5.304 para 0 reais — o resíduo medido na raiz (43) são apenas os exemplos degradados de propósito deste `999` e do `998`.
- **Tokens ambíguos:** `so`→`só` (verificado: nenhum «so» inglês na prosa pt-BR; as duas ocorrências inglesas em `README`/`CHANGELOG` foram excluídas), `numero`→`número` (substantivo) e `esta`→`está` decididos linha a linha (verbo vira `está`; demonstrativo «esta base/família/frente/seção/raiz» permanece). `tem`/`vem` no singular permanecem.
- **`e/é` — molduras de alta precisão** aplicadas por serem determinísticas: `não e`, `qual e`, `(esta|este|esse|essa|isso|isto) e`, `e:`. A **cópula geral** (`<sujeito> e <predicado>`) **não** é coberta: o detector não a mede, a forma colide com a conjunção e o risco de regressão é alto. Fica como **dívida documentada**; só o `02-regras-operacionais-e-runtime.md` recebeu a cópula completa (caso-modelo, com âncoras verificadas a mão).

Endurecimentos do instrumento (detector + lista curada), feitos nesta frente:

- **Demoção de 7 formas verbais** de `entries` para `ambiguousTokens`: `analise`, `calculo`, `especifico`, `especifica`, `pratico`, `pratica`, `modulo` — são substantivo/adjetivo acentuado **e** flexão verbal válida sem acento (mesma natureza do `numero` já demovido antes). Motivador: o aplicador trocou uma forma imperativa («analise o impacto») por «análise» no `AGENTS.md`, revertido. Os plurais (`especificos`/`especificas`/`modulos`) permanecem no piso firme. Há guard no self-test travando a regressão.
- **Consciência de seção pt-BR** no detector e nos aplicadores (`Get-PtBrLineCount`/`Get-PtBrText`): em arquivos trilíngues (PT/ES/EN — `README`, `CHANGELOG`, `CODE_OF_CONDUCT`, `SECURITY`, `CONTRIBUTING`), só a faixa pt-BR (até o primeiro cabeçalho `## Español`/`## English`) é medida e editada. Motivo: várias entradas colidem com **espanhol** válido sem acento (`repositorio`, `usuario`, `criterio`, `experiencia`, `existencia`, `transferencia`); a lista, vetada apenas contra inglês, corrompeu o espanhol antes do fix (revertido e reaplicado só à faixa pt-BR). O self-test ganhou golden multilíngue.

Pendente (frentes separadas, fora do «maior retorno = raiz» desta sessão): `skill-md` (~1.396), comentários de `.ps1` (~786), `outros-md` (~211) e `.example.ps1` (~98). A cópula geral `e/é` permanece como dívida em toda a base.

### Execução 2026-06-11 (continuação: `skill-md`, `skill-satelite`, `outros-md` concluídos)

Sessão seguinte, mesmo dia, partindo do mapa regenerado pelo detector. Resultado e decisões:

- **Inequívocas:** o aplicador determinístico `scripts/Repair-PtBrAccentDegradation.ps1` corrigiu 1.608 ocorrências nos 7 `.md` com defeito (`xpz-kb-parallel-setup/SKILL.md` 1.380, `scripts/README-kb-intelligence.md` 208, `xpz-msbuild-build`/`xpz-msbuild-import-export` 6 cada, `xpz-sync` 4, `scripts-maintenance/README.md` 3, satélite `transaction.md` 1). Total do repositório caiu de 2.549 para 941 inequívocas (o resíduo são `ps1`/`example-ps1` + os 43 exemplos propositais da raiz neste `999` e no `998`).
- **Ambíguas (85, decididas linha a linha com o usuário):** uniformes — `so`→`só` (42; as 2 de `transaction.md` são **inglês** e ficaram), `especifico`→`específico` (12), `especifica`→`específica` (4), `analise`→`análise` (2, ambas substantivo); posicionais — `esta`→`está` (24 casos-cópula, ex.: «está pronta/apto/limpa/disponível/fora do escopo») e `tem`→`têm` (1, plural «motores diferentes têm contratos» em `xpz-kb-parallel-setup/SKILL.md:972`). Preservados: `vem` e `tem` no singular, todos os `esta` demonstrativos («esta skill/seção/regra»), e o `so` inglês de `transaction.md`. Aplicadas por aplicador transitório em `work/` (git-ignored) que reusa boundary, supressão de código e faixa pt-BR do detector; `esta`/`tem` por âncora (linha + predicado), nunca por troca cega.
- **Estado dos segmentos `.md`:** `skill-md`, `skill-satelite` e `outros-md` ficaram com **0 inequívocas e 0 ambíguas-defeito**; o resíduo ambíguo medido nesses segmentos (104+5+3) são demonstrativos/singulares/inglês corretos, não defeito.

Pendente após esta continuação (estado **ao fim da continuação 1**, superado pela continuação 2 abaixo): comentários de `.ps1` (800 inequívocas + 125 ambíguas) e `.example.ps1` (98 + 9). À época, o aplicador `Repair-PtBrAccentDegradation.ps1` ainda rejeitava não-`.md` por construção, e atacar `.ps1` exigiria um aplicador irmão que operasse **apenas** comentários (`#` de linha e `<#…#>` de bloco), reusando a mesma lista/regex e a detecção de comentário do detector — **resolvido na continuação 2** (commit `8633225`), que estendeu o próprio Repair para `.ps1` via tokenizer. A cópula geral `e/é` segue como dívida em toda a base.

### Execução 2026-06-11 (continuação 2: comentários `.ps1` e `.example.ps1` concluídos)

Mesma sessão. Aplicador **tokenizer-based** (tokens `Comment` do PowerShell, offset exato — nunca toca código nem strings; mais seguro que o split-por-`#` do detector). Decisões:

- **Inequívocas:** 802 corrigidas em 138 arquivos (`example-ps1` zerado; `ps1` reduzido). Parse dos 200 scripts: 0 erros; self-test do detector: OK; EOL LF preservado.
- **Ambíguas (68 de 108, decididas linha a linha):** uniformes `so`→`só` (34; 1 `so` **inglês** em `Test-PyScriptsParse.ps1:8` ficou), `módulo` (8), `específico` (3), `cálculo` (2), `número` (2), `prática` (1) — as 4 formas demovidas e `especifico` apareceram **todas** como substantivo/adjetivo nos comentários; posicionais `esta`→`está` (16), `tem`→`têm` (1 em `Start-OpenCodeJob.ps1:66`), `vem`→`vêm` (1 em `Test-XpzGlobalInstructionsSelfTest.ps1:15`). Preservados: `tem`/`vem` singular, `esta` demonstrativo.
- **3 arquivos do próprio instrumento** (`Measure`/`Repair`/`Test-Measure…SelfTest`): tratados à parte por misturarem prosa degradada e **citações ASCII deliberadas**. Corrigida só a prosa clara de `Measure` (27) e `Repair` (15); **preservadas** as citações — 6 palavras-exemplo de colisão com espanhol (`repositorio/usuario/criterio/experiencia/existencia/transferencia`), id de segmento `historico`, token-exemplo `"nao."`, exemplos de caixa `NAO -> NAO`/`Padrao -> Padrao`. O `Test-Measure…SelfTest.ps1` (quase só citações de golden, ex.: `# L1 funcao,nao (2)`) ficou **intacto** — análogo aos 43 resíduos propositais da raiz no `999`/`998`.

Resíduo medido após esta etapa (tudo correto-a-permanecer): `ps1` 66 inequívocas + 52 ambíguas = self-test intacto (~36) + 18 conteúdo de **string** (mensagens/fixtures/doc gerada, falso-positivo do detector pelo `#`) + citações preservadas de Measure/Repair + singular/demonstrativo. **Dívida remanescente:** a cópula geral `e/é` em toda a base, e os textos pt-BR dentro de **strings** de `.ps1` (ex.: mensagens `-Message "...nao..."`, doc gerada por `generate-kb-*`) — fora do escopo "comentários" desta frente.

### Frente derivada — detector de `e/é` por molduras de alta precisão (proposta 2026-06-11)

**Origem:** pergunta do usuário ao fim da frente de acentuação — vale uma ferramenta que um agente rode a qualquer tempo para conferir erros que **mudam o sentido**, em especial `e`↔`é`? O detector `Measure-PtBrAccentDegradation.ps1` já sinaliza `esta/tem/vem/so/numero` + formas verbais (teto solto), mas **não** mede `e/é`: a conjunção «e» é válida e ubíqua, então uma lista simples geraria falso-positivo em massa (motivo documentado na `ptbr-accent-wordlist.json`).

**Ideia:** detector consultivo dedicado que cobre só o **subconjunto determinístico** onde «e» é quase certamente «é» — as **molduras de alta precisão** já validadas a mão na frente da raiz: `não e`→`não é`, `qual e`→`qual é`, `(esta|este|esse|essa|isso|isto) e`→`… é`, `e:` em fim de oração, e análogas a calibrar. Pega o mais perigoso com ruído baixo; **não** cobre a cópula geral `<sujeito> e <predicado>` (essa permanece dívida que exige julgamento humano/LLM). Cobertura **parcial e honesta** por construção.

**Decisões de design em aberto:**
- Ferramenta avulsa (`Measure-`/`Test-` irmão, com self-test e mapa em `work/`) **vs.** gate consultivo integrado ao `Invoke-PrePushMechanicalChecks.ps1`. Se virar gate, exige paridade em `13` (lista de gates do orquestrador), `09` e possivelmente `08`.
- Aplicador opcional (corrigir as molduras) ou só detector (sinalizar para revisão).
- Calibração das molduras contra o corpus real (medir falso-positivo antes de promover a gate — falso-positivo em gate destrói a confiança).

**Por que ficou para frente dedicada (e não no push da acentuação):** a frente de acentuação não usou `e/é` (dívida assumida); construir antes do push invalidaria o painel reforçado já convergido e misturaria escopos. Ferramenta ortogonal → frente própria, idealmente em sessão de contexto limpo. Ver a dívida no parágrafo acima.

## Síntese operacional pós-build — descoberta de URL/hosting da aplicação gerada

**Importância:** média
**Maturidade:** ideia

**Origem:** relato de agente em pasta paralela `C:\Dev\Test\Gx_wsEducacaoSpTeste` em 2026-05-17. Após build bem-sucedido, o agente precisou descobrir manualmente como abrir a aplicação gerada, com caminhos diferentes por generator.

### Problema concreto que motiva a ideia

Build bem-sucedido gera aplicação acessível, mas o caminho para abrir varia por generator/environment e não é exposto pela skill `xpz-msbuild-build`. Casos relatados:

- **NETPostgreSQL / .NET Core**:
  - web dir: `C:\KBs\wsEducacaoSpTeste\NETPostgreSQL155\web`
  - hospedagem: `dotnet GxNetCoreStartup.dll` self-host
  - URL: `http://127.0.0.1:50155`

- **NETFrameworkSQLServer / .NET Framework**:
  - web dir: `C:\KBs\wsEducacaoSpTeste\NETFrameworkSQLServer004\web`
  - hospedagem: IIS
  - virtual directory em `applicationHost.config`: `/wsEducacaoSpTesteNETFrameworkSQLServer`
  - URL: `http://localhost/wsEducacaoSpTesteNETFrameworkSQLServer/wwescola.aspx`

A informação existe no ambiente (estrutura de pastas da KB, `applicationHost.config` do IIS) mas o agente precisa reconstruí-la manualmente.

### Direção de implementação

Etapa complementar ao classificador principal de `xpz-msbuild-build`, **não parte dele**. Sugestão de wrapper novo: `scripts/Get-GeneXusRuntimeLaunchInfo.ps1`, retornando JSON com:

- `activeEnvironment` — nome do environment ativo
- `generatorType` — `dotnet-self-host` ou `iis` ou `unknown`
- `webOutputDirectory` — caminho absoluto do diretório `web` gerado
- `hostingStrategy` — string descritiva
- `probableUrl` — URL provável (para self-host: porta do `appsettings.json`; para IIS: virtual directory + entrypoint padrão)
- `entrypoints` — lista de entrypoints conhecidos no `web` (ex.: `developermenu.html`, `wplogin.aspx`, e qualquer objeto web identificado por triagem)

### Escopo recomendado para primeira versão

Cortar pelo caso mais simples primeiro: **só `dotnet self-host`**. IIS exige ler `applicationHost.config` (caminho pode variar, ACL pode bloquear leitura sem elevação) — superfície grande para uma primeira entrega. Adicionar IIS em segunda iteração, somente se houver caso concreto.

### Decisões em aberto

- Onde reside a porta canônica do self-host: `appsettings.json`, `web.config`, ou arquivo gerado pelo build?
- O wrapper deve invocar o runtime para validar que a URL responde, ou só inferir? (Inferir é mais barato e não acopla a wrapper a estado do host.)
- Integração com `Test-GeneXusRuntimeFreshness.ps1` (que verifica frescor do runtime, não descobre URL): coordenação ou independência?

### Relacionado

- `scripts/Test-GeneXusRuntimeFreshness.ps1` — verifica frescor, não cobre descoberta de URL.
- Skill `xpz-msbuild-build` — classificador de build atual, foco no resultado da compilação, não no acesso à aplicação gerada.

## Sinalização de snapshot paralelo defasado após import real

**Importância:** média
**Maturidade:** ideia

**Origem:** relato de agente em pasta paralela `C:\Dev\Test\Gx_wsEducacaoSpTeste` em 2026-05-17. Após importar `Domain DasNeves` via MSBuild na KB nativa `C:\KBs\wsEducacaoSpTeste`, a pasta paralela (`ObjetosDaKbEmXml/` e índice `KbIntelligence/`) permaneceu refletindo o último XPZ full materializado anterior à importação.

### Problema concreto que motiva a ideia

Import real bem-sucedido muda a KB nativa, mas:

- `ObjetosDaKbEmXml/` na pasta paralela só reflete a mudança após novo export/sync/materialização
- `KbIntelligence/` (índice SQLite) idem
- Triagem por índice continua "cega" para o objeto recém-importado até nova materialização

Isso não é erro do wrapper de import — é uma **lacuna de handoff** entre `xpz-msbuild-import-export` e `xpz-sync`/`xpz-doc-builder`. O risco é o usuário (ou outro agente em sessão seguinte) consultar o índice e concluir erroneamente que o objeto não existe.

### Direção de implementação

Ao concluir `Invoke-GeneXusXpzImport.ps1` com sucesso real (import efetivado), enriquecer o JSON de saída com campos de sinalização:

- `kbNativeChanged: true`
- `parallelSnapshotStale: true`
- `importedItems: ["Domain:DasNeves", ...]` (já planejado pela ideia de pós-processamento resiliente)
- `suggestedNextSyncScope: "importedItems"` (sugere escopo mínimo de re-sync, não sync total)
- `parallelSnapshotPath` e `kbIntelligenceIndexPath` quando inferíveis do `kb-source-metadata.md`

A skill **sinaliza**, não **automatiza**. O re-sync continua sendo responsabilidade explícita de `xpz-sync` invocado em frente separada. Acoplar import a sync aumentaria superfície e blast radius do wrapper de import.

### Critério de aceite

Após import real bem-sucedido na KB nativa, o JSON do wrapper precisa expor de forma máquina-legível que (a) houve mudança efetiva na KB nativa, (b) o snapshot paralelo desta pasta está defasado, (c) quais objetos foram importados. O agente seguinte deve conseguir tomar decisão de re-sync apenas lendo esse JSON, sem inspecionar manualmente a KB nativa.

### Decisões em aberto

- Onde fica a inferência de `parallelSnapshotPath`/`kbIntelligenceIndexPath`: dentro do wrapper de import (leitura de `kb-source-metadata.md`) ou em camada separada?
- Comportamento quando o wrapper rodar **fora** de pasta paralela conhecida (caso de uso direto na KB nativa, sem snapshot paralelo): omitir os campos ou marcar `parallelSnapshotKnown: false`?
- Coordenação com a ideia de pós-processamento resiliente (Problema 2): os dois mexem no contrato de saída do mesmo wrapper, melhor consolidar em uma frente.

### Relacionado

- Skill `xpz-sync` — receptora natural da próxima ação sugerida.
- `kb-source-metadata.md` — fonte canônica para localizar pasta paralela e índice.

## Auditoria de drift de identidade estável da KB

**Importância:** média
**Maturidade:** ideia

**Origem:** revisão crítica pós-fechamento da frente `Resolve-GeneXusKbIdentity` em 2026-05-20. A frente original de preenchimento de metadata vazio foi registrada em `historico/IdeiasImplementadas_202605.md`; esta é uma frente nova, limitada a auditoria de drift quando o metadata já está preenchido.

### Problema concreto

A auditoria atual detecta `kb-source-metadata.md` ausente, campos críticos vazios, GUID inválido e wrapper `Get-*KbMetadata.ps1` incapaz de expor os campos documentados. Isso cobre metadata incompleto ou quebrado.

Ela não prova, porém, que identidade preenchida e sintaticamente válida ainda corresponde à KB nativa local atual. Casos possíveis:

- GUID antigo depois de recriar, mover ou substituir a KB nativa
- `kb-source-metadata.md` copiado de outra pasta paralela
- `username` ou `UNCPath` defasados, com GUID ainda válido
- valores preenchidos manualmente no passado

Nesses casos, `Test-XpzKbMetadataWrapper.ps1` pode retornar `METADATA_WRAPPER_OK`, porque compara o wrapper contra o próprio `kb-source-metadata.md`; `Test-XpzSetupAudit.ps1` propaga essa dimensão, mas não chama `Resolve-GeneXusKbIdentity.ps1` para comparar metadata gravado contra identidade resolvida agora.

### Direção de investigação

Adicionar uma comparação somente leitura de identidade estável ao fluxo de auditoria, sem transformar `Resolve` em fallback ad hoc de `xpz-sync`, `xpz-builder` ou import MSBuild.

Alternativas a avaliar:

- estender `scripts/Test-XpzSetupAudit.ps1` para executar uma comparação read-only quando houver caminho de KB nativa local confiável
- criar gate dedicado, por exemplo `scripts/Test-XpzKbIdentityDrift.ps1`
- reaproveitar `scripts/Update-XpzKbSourceMetadataIdentity.ps1 -WhatIf` se a saída for suficientemente estável e legível para auditoria

### Critério de aceite

Uma pasta com `kb-source-metadata.md` preenchido, wrappers de metadata OK e identidade divergente da KB nativa local deve produzir finding explícito de drift de identidade. A correção automática continua proibida: preenchimento ou sobrescrita de campos deve seguir por frente aprovada de reconciliação via `Update-XpzKbSourceMetadataIdentity.ps1`.

### Relacionado

- `historico/IdeiasImplementadas_202605.md` — caso concluído de preenchimento de metadata a partir da KB nativa quando o XPZ vem com `Source` vazio
- `scripts/Resolve-GeneXusKbIdentity.ps1`
- `scripts/Update-XpzKbSourceMetadataIdentity.ps1`
- `scripts/Test-XpzSetupAudit.ps1`
- `scripts/Test-XpzKbMetadataWrapper.ps1`

## Dry-run com diff unificado padronizado em scripts de escrita XPZ

**Importância:** média
**Maturidade:** ideia

**Origem:** alinhamento com upstream FBgx18MCP v2.0.0→v2.3.6, sessão 2026-05-17. Commits-âncora:

- `00ecd7d feat(worker): standardized dryRun plan with unified diff and impact seam`
- `5331ca1 feat(worker): genexus_edit returns post_state.diff by default`

Anti-duplicata: buscado em 999/998 por `dry.?run|diff unificado|post.?state|WhatIf` em 2026-05-17, sem match. Limitação: código C# do FBgx18MCP não inspecionado nesta sessão — detalhes finos de formato/contrato devem ser confirmados nos commits-âncora antes da implementação.

### Problema concreto que motiva a ideia

Skills que escrevem em disco — `xpz-builder` (gera `import_file.xml`), `xpz-sync` (materializa XMLs a partir de XPZ exportado), `xpz-msbuild-import-export` (consome XPZ na IDE) — hoje executam mutação sem mostrar consistentemente um plano "antes/depois" para o agente. PowerShell tem `-WhatIf` nativo, mas adoção e formato não são padronizados entre wrappers.

No FBgx18MCP, o padrão adotado é: toda escrita devolve `post_state.diff` por padrão, em formato diff unificado. O agente vê o que vai mudar antes de aplicar (ou imediatamente após, com chance de rollback declarado).

### Design em aberto

- **Formato do diff**: texto unificado linha-a-linha (universal, fácil de ler) vs XML diff por part (semântico, mais útil pra XPZ mas exige biblioteca). Escolha provavelmente varia por contexto.
- **Adoção gradual ou universal**: começar por `xpz-builder` (alto risco, escrita de pacote final), depois `xpz-sync`?
- **`post_state` ou `pre_state` + plano**: o MCP devolve `post_state.diff` após a operação real; em PowerShell faz mais sentido oferecer `-DryRun` que devolve o plano sem executar.

### Decisões em aberto

- Qual estrutura de saída adotar? JSON com campo `diff` (string), ou objeto estruturado com `added[]/removed[]/changed[]`?
- Como sinalizar quando o diff é truncado por tamanho (ver ideia "Resposta mínima por padrão" abaixo)?

### Relacionado

- `xpz-builder/SKILL.md`, `xpz-sync/SKILL.md`, `xpz-msbuild-import-export/SKILL.md`
- `02-regras-operacionais-e-runtime.md` (sede natural da regra geral)
- Ideia "Idempotência declarativa" abaixo tem sobreposição: dry-run mostra; idempotência detecta repetição.

## Idempotência declarativa em wrappers de escrita XPZ

**Importância:** média
**Maturidade:** ideia

**Origem:** alinhamento com upstream FBgx18MCP v2.0.0→v2.3.6, sessão 2026-05-17. Commit-âncora:

- `6e266ee feat(gateway): IdempotencyCache + IdempotencyMiddleware on write tools`

Anti-duplicata: buscado em 999/998 por `idempot|colis|hash do payload` em 2026-05-17. Matches encontrados foram restritos a perguntas sobre operações específicas (`RestoreModule`, `CompressKB`), não cobrem a ideia generalizada. Limitação: código C# do FBgx18MCP não inspecionado.

### Problema concreto que motiva a ideia

A regra `Test-XpzPackageCollision.ps1` (já citada em `README.md`) é exatamente um caso particular de idempotência: chave = `NomeCurto_GUID_YYYYMMDD_nn`; em colisão, aborta e sugere próximo `nn` livre. O conceito ainda **não foi promovido a princípio operacional** aplicável a outras escritas (geração de XMLs em `ObjetosGeradosParaImportacaoNaKbNoGenexus`, snapshots de metadados, recriação de pasta paralela).

No FBgx18MCP, `IdempotencyCache` é middleware: toda escrita declara chave por hash do payload; chamada repetida com mesma chave é no-op declarada (não silenciosa).

### Design em aberto

- **Chave canônica por contexto**: pacote = nome+nn; geração de XML = guid+lastUpdate; metadados = hash do conteúdo. Cada escrita declara sua chave.
- **Onde mora o cache**: arquivo `.idempotency.json` na pasta da frente (`NomeCurto_GUID_YYYYMMDD/`)? Tabela no `KbIntelligence/`? Em memória apenas?
- **No-op declarado vs silencioso**: usuário sabe que "rodada repetida foi detectada", não só vê sucesso silencioso.

### Decisões em aberto

- TTL/expiração do cache? Pacotes ficam por tempo indeterminado; chave de geração talvez expire por sessão.
- Como integrar com `-DryRun` (ideia anterior): dry-run também consulta a chave e reporta "essa operação já foi feita"?

### Relacionado

- `Test-XpzPackageCollision.ps1` (caso particular já existente)
- `02-regras-operacionais-e-runtime.md` (sede natural da regra)
- Wrappers candidatos: `Sync-GeneXusXpzToXml.ps1`, `xpz-builder` (geração de pacote)

## Resposta mínima por padrão + `empty_reason` + `suggested_next` em scripts de consulta

**Importância:** média
**Maturidade:** ideia

**Origem:** alinhamento com upstream FBgx18MCP v2.0.0→v2.3.6, sessão 2026-05-17. Commits-âncora:

- `915750b feat(worker): minimal-by-default list shape; verbose=true opt-in`
- `2447965 feat(worker): _meta.suggested_next on list_objects`
- `35d4afc feat(worker): _meta.suggested_next on query/structure/search`
- `545ac74 feat(worker): _meta.aggregates and empty_reason on list responses`

Anti-duplicata: buscado em 999/998 por `empty_reason|suggested_next|resposta m[ií]nima|verbose` em 2026-05-17, sem match. Limitação: código C# do FBgx18MCP não inspecionado.

### Problema concreto que motiva a ideia

Os scripts `-Query` da trilha `KbIntelligence` (em `scripts/`) e a saída de `xpz-index-triage` hoje retornam estruturas razoavelmente verbosas mesmo quando o agente só precisa de uma confirmação curta. Pior: quando o resultado é vazio, **não dizem por quê**, e o agente "chuta" o próximo passo. Isso queima tokens e turnos.

No FBgx18MCP, o contrato adotado é:

- Lista vem **mínima por padrão**; `verbose=true` traz detalhes.
- Quando vazio, devolve `empty_reason` estruturado ("nenhum objeto com tipo X", "filtro Y excluiu N candidatos", etc.).
- Devolve `suggested_next`: próximo passo recomendado em forma executável (ex: `tente Get-XpzObjects -Type WebPanel sem filtro de Family`).

### Design em aberto

- **Onde aplicar primeiro**: `xpz-index-triage` é o candidato natural (vocação de triagem curta). Scripts `-Query` do `KbIntelligence` em segundo.
- **Forma do `suggested_next`**: string com comando literal? Objeto com `command`+`reason`? Lista de alternativas?
- **`empty_reason` taxonômico**: vocabulário fechado (ex: `no-matches`, `filter-too-narrow`, `index-stale`, `kb-not-resolved`) vs string livre.

### Decisões em aberto

- Como conviver com o `-Verbose` nativo do PowerShell? Provável: `verbose=true` como parâmetro próprio do contrato JSON, distinto do `-Verbose` switch.
- Output em PowerShell é "objeto" por natureza; aplicar literalmente "resposta mínima por padrão" exige `Select-Object` por padrão e `-Full` opt-in.

### Relacionado

- `xpz-index-triage/SKILL.md`
- `scripts/README-kb-intelligence.md`
- `02-regras-operacionais-e-runtime.md` (regra geral de contrato de saída)

## Did-you-mean / sugestão por edit-distance em erros de parâmetro de scripts XPZ

**Importância:** baixa
**Maturidade:** ideia

**Origem:** alinhamento com upstream FBgx18MCP v2.0.0→v2.3.6, sessão 2026-05-17. Commit-âncora:

- `8218122 feat(gateway): genexus_whoami MCP tool, edit schema validation with did-you-mean, GeneXus version check`

Anti-duplicata: buscado em 999/998 por `did.?you.?mean|fuzzy|edit.?distance` em 2026-05-17, sem match. Limitação: código C# do FBgx18MCP não inspecionado.

### Problema concreto que motiva a ideia

Scripts PowerShell que recebem `-Type`, `-Family`, `-Name` ou outros enums frequentemente falham com erro genérico ("parâmetro X não é válido") quando o agente passa valor próximo do correto ("Transactioon" em vez de "Transaction"). O agente então gasta turno experimentando variações.

No FBgx18MCP, o validador de schema de `genexus_edit` calcula edit-distance contra valores conhecidos e sugere o termo provável ("did you mean: ...").

### Design em aberto

- **Dicionário-fonte por parâmetro**: enum hardcoded? Lê do índice (`KbIntelligence/` para nomes de objeto)? Mix?
- **Threshold de edit-distance**: 1, 2, ou proporcional ao tamanho?
- **Onde aplicar primeiro**: parâmetros com domínio fechado e pequeno (`-Type`) trazem mais benefício; `-Name` contra catálogo de 15k objetos é caro e talvez fora de escopo.

### Decisões em aberto

- Implementação: helper compartilhado em `scripts/_lib/` ou cópia por script?
- Comportamento: continua erro fatal com sugestão, ou erro recuperável "vou usar X?". Provavelmente erro fatal — não deduzir.

### Relacionado

- Wrappers candidatos: qualquer um que valide enums (build, sync, import-export, triage)

## Pré-push: reduzir dependência de interpretação em `.md` (opções B e C)

**Importância:** média
**Maturidade:** ideia — **reavaliar** após a frente pré-push estabilizada em produção (orquestrador + regra em camadas + satélites) e mais um ciclo de testes com prompt mínimo («executar rotina pré-push»).

**Origem:** conversa em 2026-05-22. Testes com Codex, Claude e Cursor no mesmo intervalo (22 commits): o orquestrador alinhou fatos (git, parse, `PUSH_READINESS`), mas gaps documentais divergiram (1 vs 5) conforme a profundidade da leitura semântica de `.md`. Conclusão: `Invoke-PrePushMechanicalChecks.ps1` resolveu risco **operacional**, não risco **editorial/semântico** completo.

### Modelo vigente (opção A — adotado, não é pendência)

- **Mecânico:** `scripts/Invoke-PrePushMechanicalChecks.ps1` + parse global (`Test-PsScriptsParse.ps1`).
- **Semântico:** agente lê `AGENTS.md` / `08`, busca cruzada, relatório (gaps / flags descartados / não coberto), sem auto-gravação.
- **Humano:** aprova correções e push; segundo agente ou segunda passagem em frentes grandes quando fizer sentido.

Não substituir A por B ou C sem evidência de que o custo de manutenção compensa.

### Opção B — lints mecânicos pontuais (scripts de coerência documental)

Heurísticas em `.ps1` (ex.: `Test-DocContractCoherence.ps1` ou extensão do orquestrador) para casos recorrentes já vistos na pré-push, sem NLP:

- satélite de checklist (`quality-checklist.md`) desalinhado de termos obrigatórios no `SKILL.md` da mesma skill;
- skills que citam `Build-GeneXusImportFileEnvelope.ps1` sem mencionar `-AcervoPath` / `-ModifiedObjectNames` / `-ModifiedObjectGuids` no mesmo arquivo (handoff MSBuild);
- scripts novos em `scripts/` no intervalo ausentes de `09-inventario-e-rastreabilidade-publica.md` (se a política do inventário for mantê-lo atualizado);
- opcional: `README.md` trilíngue citando helper sem parâmetros que `02`/`08` já tornaram obrigatórios (alto risco de falso positivo por ser resumo).

**Prós:** menos variância entre agentes nos mesmos gaps; falha/warning objetivo. **Contras:** cada regra vira dívida de manutenção; falsos positivos; não cobre nuances (ex.: cross-ref WWP em `02`).

### Opção C — contrato machine-readable paralelo ao `.md`

Schema (JSON/YAML) com parâmetros obrigatórios por script, satélites obrigatórios por skill, entradas de inventário — consumido por lint/CI e, no futuro, por agentes.

**Prós:** verificação determinística de contrato. **Contras:** duplicação com prosa em `SKILL.md`/`02`; custo alto de adoção e sincronização; só vale se várias ferramentas consumirem o mesmo schema.

### Gatilho sugerido para reavaliar B ou C

- Repetição do mesmo gap semântico em duas pré-push seguidas **depois** de endurecer `AGENTS.md` (handoff, README, `09`).
- Ou decisão explícita de fechar frente editorial (ex.: `quality-checklist` + `xpz-msbuild-import-export`) e medir se ainda há divergência entre agentes.

### Relacionado

- `scripts/Invoke-PrePushMechanicalChecks.ps1`, `AGENTS.md` (Revisão pré-push), `08-guia-para-agente-gpt.md`
- Gap **fechado** (2026-05-22): `xpz-builder/quality-checklist.md` vs `xpz-builder/SKILL.md` (`lastUpdate` / `-AcervoPath`) — alinhado nos commits `1e17d5d`, `7fa279a` e `46cfe30`; pré-push semântica do mesmo dia não reabriu o item. A heurística da opção B (checklist vs `SKILL.md`) permanece como candidata a lint, não como pendência aberta.

## Ciclo de friction-report datado como motor de evolução das skills XPZ

**Importância:** média
**Maturidade:** ideia

**Origem:** alinhamento com upstream FBgx18MCP v2.0.0→v2.3.6, sessão 2026-05-17. Commits-âncora (mostram o ciclo):

- `0a5214b perf+fix(v2.3.5): preventive perf audit + friction-report 2026-05-14 sweep`
- `5296f75 fix(v2.3.5): second pass on friction-report 2026-05-14 (#2 #3 #4 #5 #11 #14 #15 #16 #17)`
- `0a673b3 fix(worker,gateway): close 8 items from mcp-friction-report-2026-05-13`
- `e10d382 fix(mcp): address 5 friction items from session report`

Anti-duplicata: buscado em 999/998 por `friction|fric[çc][ãa]o|relat[óo]rio de uso` em 2026-05-17, sem match.

### Problema concreto que motiva a ideia

O repo já tem `999-ideias-pendentes.md` (backlog de ideias estruturadas) e `998-ideias-descartadas-e-porque.md` (memória de não-fazer). O que falta é o **artefato datado de fricção observada em uso real** — separado do backlog conceitual. Esse artefato faz a ponte uso real → backlog → fix.

No FBgx18MCP, o padrão é: cada release significativa tem um `mcp-friction-report-YYYY-MM-DD.md` listando itens numerados. Commits posteriores referenciam explicitamente "closes #3 #4 #5 from friction-report-YYYY-MM-DD". Essa rastreabilidade dá ao mantenedor visão de "quanto da fricção observada virou fix".

### Design em aberto

- **Pasta sede**: `historico/friction-reports/`? Raiz com prefixo numérico (ex: `13-friction-reports/`)?
- **Esquema**: itens numerados, severidade (baixa/média/alta/bloqueante), origem (sessão, skill, contexto), estado (aberto/fechado), commit que fechou.
- **Quem captura**: o agente, ao final de sessão complexa, propõe entradas? O usuário, manualmente? Híbrido?
- **Relação com 999**: itens de friction-report viram entradas em 999 quando exigem design, ou ficam só no report quando são fix mecânico?

### Decisões em aberto

- Política de captura: oportunista (quando lembra) vs sistemática (toda sessão fecha com pergunta "houve fricção?").
- Histórico longo: quando arquivar reports antigos.

### Relacionado

- `998-ideias-descartadas-e-porque.md`
- `999-ideias-pendentes.md`
- `historico/` (sede candidata)

## Comandos `doctor` e `whoami` para `xpz-skills-setup`

**Importância:** média
**Maturidade:** ideia

**Origem:** alinhamento com upstream FBgx18MCP v2.0.0→v2.3.6, sessão 2026-05-17. Commits-âncora:

- `c464165 feat(cli): onboarding UX — auto-discovery, whoami, uninstall, kb catalog + docs`
- `8218122 feat(gateway): genexus_whoami MCP tool, edit schema validation with did-you-mean, GeneXus version check`

Anti-duplicata: buscado em 999/998 por `doctor|whoami` em 2026-05-17, sem match. Limitação: código C# do FBgx18MCP não inspecionado.

### Problema concreto que motiva a ideia

A skill `xpz-skills-setup` já audita o registro de skills XPZ cross-tool (Claude/Codex/Cursor/OpenCode) e oferece resolução de gaps. Faltam dois comandos irmãos com utilidade alta:

- **`doctor`**: verifica saúde do ambiente — frescor do índice (`last_index_build_run_at` vs `last_xpz_materialization_run_at`), drift documental local, `GATE_OK` semântico, existência de skills em todas as ferramentas registradas. Devolve relatório taxonômico (`ok/warn/err`).
- **`whoami`**: lista quais skills XPZ estão ativas neste host, em qual ferramenta, apontando para a fonte (caminho do symlink/junction). Útil quando o usuário tem múltiplas instalações ou faz troubleshooting.

### Design em aberto

- **Forma**: scripts `.ps1` em `xpz-skills-setup/`, ou novos verbos da skill?
- **Saída**: JSON estruturado por padrão (consumível por agente) com formatação humana opcional.
- **`doctor` cobertura**: começa enxuto (registro de skills + frescor do índice) e cresce por demanda; tentar cobrir tudo de uma vez é armadilha.

### Decisões em aberto

- Onde ficam os checks individuais? Funções em `xpz-skills-setup/_lib/` agregadas pelo `doctor`?
- Integração com regra do `AGENTS.md` global sobre "auditoria pós-git-pull" — `doctor` é o canal natural.

### Relacionado

- `xpz-skills-setup/SKILL.md` (sede principal)
- Regra "Após git pull" no AGENTS.md global do usuário

## Modo `-Async` + long-poll de status em `xpz-msbuild-build` e `xpz-msbuild-import-export`

**Importância:** baixa
**Maturidade:** ideia

**Origem:** alinhamento com upstream FBgx18MCP v2.0.0→v2.3.6, sessão 2026-05-17. Commits-âncora:

- `6501de2 feat(gateway): async lifecycle build with sync fast-path for short estimates`
- `518169f feat(gateway): long-poll on lifecycle status when wait_seconds is set`
- `51bc64c feat(gateway): BackgroundJobRegistry for async job tracking`
- `ff9c38e feat(gateway): piggyback background_jobs on every response when active`

Anti-duplicata: buscado em 999/998 por `long.?poll|ass[íi]ncron|background.?job` em 2026-05-17, sem match. Limitação: código C# do FBgx18MCP não inspecionado.

### Problema concreto que motiva a ideia

`xpz-msbuild-build` e `xpz-msbuild-import-export` rodam MSBuild que pode tomar minutos em KB grande. Hoje o wrapper é síncrono — o agente fica bloqueado, e timeouts de orquestração (ex: limite de execução de comando do harness) podem abortar prematuramente.

No FBgx18MCP, build longo vira job em background; o canal MCP devolve `job_id` rápido; agente faz `Get-Status -JobId -WaitSeconds N` quando quiser, com fast-path síncrono para builds curtos estimados.

### Design em aberto

- **Heurística de fast-path**: como decidir "build curto"? Por tamanho da KB? Histórico de builds passados? Always-async com poll imediato é mais simples.
- **Sede do registry**: arquivo JSON em `Temp/` com PID + status? Process job nativo do Windows?
- **Política de cleanup**: jobs concluídos ficam por quanto tempo?
- **Cancelamento**: agente pode pedir kill do job? Provavelmente sim, com gate.

### Decisões em aberto

- PowerShell tem `Start-Job` nativo, mas estado vive na sessão. Para sobreviver a fim de sessão, precisa de wrapper baseado em processo + arquivo de estado.
- Como integrar com a regra "operação concluída, pendente de confirmação funcional" do classificador atual.

### Relacionado

- `xpz-msbuild-build/SKILL.md` (sede principal)
- `xpz-msbuild-import-export/SKILL.md`
- `scripts/Invoke-GeneXusKbBuildAll.ps1` e equivalente de import

## Catálogo semântico de operações em `xpz-builder` (alternativa a edição XML livre)

**Importância:** média
**Maturidade:** ideia (primeira operação materializada)

O restante do catálogo (outras operações e tipos) permanece ideia.

Permanecem ideia, neste mesmo helper: âncora por tabela nomeada / inserção como última célula, célula não-folha e reescrita segura de `responsiveSizes` em Responsive preenchido.

### Insumo da `nexa`: piloto de correspondência semântica para propriedades XPZ

**Origem (2026-07-26):** estudo comparativo da skill `nexa`, à época mantida no repositório `genexuslabs/genexus-skills` (hoje inacessível), frente aos catálogos, moldes e gates desta base.

Antes de implementar `Set-XpzTransactionProperty`, avaliar um piloto de correspondência entre o conceito documentado pela `nexa` e sua serialização XPZ empiricamente comprovada. Exemplo inicial: conceito `Business Component` na `nexa` versus propriedade `idISBUSINESSCOMPONENT` no XML XPZ.

O piloto deve registrar, para cada candidata:

- conceito e referência de origem na `nexa`;
- nome efetivo da propriedade no XML XPZ;
- tipo e valores serializados observados;
- evidência XPZ (`confirmado-import`, `confirmado-build`, `confirmado-acervo` ou não comprovado);
- versão GeneXus em que a evidência foi obtida;
- estado da correspondência: confirmada, parcial, contraditória ou ainda não comprovada.

A `nexa` é fonte semântica e lista de candidatas, **não** autoridade de serialização XPZ. Nenhum nome, valor padrão, enumeração ou restrição deve migrar automaticamente de artefatos `.gx`/GeneXus Next para XPZ de GeneXus 18 ou formato legado. A autoridade operacional continua sendo XML comparável, molde sanitizado e evidência real de importação/build desta trilha.

O piloto só deve virar contrato de escrita após provar valor sobre leitura/validação e fechar o mapeamento com evidência suficiente. Também é válido concluir que a correspondência não cabe no catálogo semântico, que outro tipo de objeto é piloto melhor ou que a ideia deve ser descartada.

**Margem de reavaliação:** quem retomar deve reler o estado atual da `nexa` e desta base, verificar se já existe mecanismo equivalente e redesenhar o piloto se necessário; este registro não fixa `Transaction`, o formato da tabela nem `Set-XpzTransactionProperty` como implementação obrigatória.

### Desdobramentos derivados (registrados em 2026-06-09, sem código)

Ao avaliar "outros tipos poderiam ter inserção como o botão", separar duas camadas — a generalização barata (mesmo modelo estrutural) das operações de tipo diferente (cada uma é frente própria):

- **`Add-GeneXusControl` — generalizar o botão para outros controles do mesmo modelo de célula de WebPanel/Panel.** O `Add-GeneXusButton` já resolve a parte difícil: subir ao `<cell>` folha do controle-âncora, validar folha, aplicar a guarda `RESPONSIVE_UNSAFE`, delimitar a célula literal, checar unicidade e aplicar `InsertBefore`/`InsertAfter`. Para inserir um `textblock`, um controle de atributo/variável, uma imagem etc., **só muda o snippet da `<cell>`** — toda a navegação e o fail-closed se reusam. O botão é um caso particular. Desenho provável: extrair a máquina comum (resolução de âncora + validação + patch) e parametrizar o corpo da célula por tipo de controle, mantendo `Add-GeneXusButton` como atalho fino por cima. Custo baixo, alto valor; candidato natural ao próximo passo do catálogo no eixo WebPanel.
- **Expor `InsertBefore` no wrapper geral `Edit-GeneXusXmlSurgical.ps1`.** Hoje o wrapper geral (edição de `Source`/`Rules`/`CDATA` de **qualquer** tipo) só expõe `Replace`/`InsertAfter` por `ValidateSet`, embora o primitivo `Invoke-GeneXusXmlLiteralPatch` já aceite `InsertBefore` (subconjunto intencional documentado em comentário no `Invoke-GeneXusXmlSurgicalEditCore`). Expor `InsertBefore` ali é uma adição pequena e **agnóstica a tipo**, beneficiando todos os tipos de uma vez. Só fazer quando houver caso de uso concreto de "inserir antes de uma âncora literal" fora do botão (evitar superfície especulativa); ao fazer, propagar contrato/doc do wrapper (`.PARAMETER EditMode`, `08`, `xpz-builder/SKILL.md`, exemplo e teste de contrato).
- **Operações semânticas para tipos de modelo diferente (Transaction, Procedure, Grid, SDT).** Já previstas acima neste mesmo verbete (`Add-XpzAttributeToTransaction`, `Set-XpzTransactionProperty`, `Add-XpzVariableToProcedure`). A máquina do botão **não** transfere: níveis/atributos/`Rules` de Transaction, `Source`/`Variables` de Procedure, colunas de Grid têm navegação e invariantes próprios, e um insert ingênuo ali é **mais** arriscado (chaves estrangeiras, subtype groups, ordem de nós) — exigem design de invariantes e fail-closed dedicados, um helper por vez com seu próprio teste. Não derivar do botão por analogia.

### Âncora por tabela nomeada / inserir como última célula (`-TableName`) — para retomar em outra sessão

**Maturidade:** ideia (avaliada em 2026-06-09; sem código). **Onde entraria:** `scripts/Add-GeneXusButton.ps1`, como um terceiro parameter set (ex.: `LastCellOfTable`) ao lado de `After`/`Before`, recebendo `-TableName` em vez de um controle-âncora.

**O que é:** hoje `Add-GeneXusButton` só ancora em **controle folha nomeado** (`-AfterControlName`/`-BeforeControlName`) e insere a nova `<cell>` ao lado da célula desse controle. Falta a forma "insira como **última célula** de uma **tabela nomeada**", em que a âncora é a própria `<table controlName="X">`, não um controle dentro dela. (Citada no relato/avaliação original como "última célula de uma tabela nomeada".)

**Por que NÃO é simétrica ao `-Before`/`-After` (foi o que tornou aqueles baratos):** em `-Before`/`-After` a âncora é um controle **único e determinístico**; o script sobe dele até a `<cell>` folha (`ancestor-or-self::cell[1]`), valida e insere ao lado. Em `-TableName` a âncora é a tabela, e "última célula" é **ambíguo e estrutural**. Três armadilhas concretas:

1. **"Última célula" é ambíguo em tabela com linhas.** A estrutura é `table > row > cell`. Em tabela Flex sem `row` explícito, "última célula" é clara. Mas com várias `<row>`, "última célula" pode significar (a) última célula da última linha, (b) **nova** célula numa nova linha ao final, ou (c) última célula de uma linha específica. Precisa de decisão de contrato explícita antes de codar — `-Before`/`-After` nunca enfrenta isso porque a âncora já é uma célula concreta.
2. **Filhas diretas vs. aninhadas.** "Última `<cell>` filha **direta** da tabela X" exige distinguir `table[@controlName=X]/row/cell` das células de tabelas **aninhadas** dentro dela. Um `LastIndexOf('</cell>')` ingênuo no texto pegaria o fechamento de uma célula aninhada profunda, não o da última célula de topo. Tem que navegar estruturalmente (ex.: `//table[@controlName='X']/row[last()]/cell[last()]`, ou o equivalente quando não há `row`) e só então mapear de volta ao texto literal para o patch — mais frágil que o caminho atual, que ancora num `controlName` único e já validado.
3. **A guarda de Responsive fica mais nervosa.** Inserir "ao final de uma tabela" é exatamente onde mais se mexe no array `responsiveSizes` (a última posição costuma ser a descrita por último nos breakpoints). O fail-closed `RESPONSIVE_UNSAFE` continua valendo, mas o caso de uso "real mais comum" cairia nele quase sempre — ou seja, entregaria **pouco valor** sem a reescrita de breakpoints, que é justamente o que a skill recusa por design. Não acoplar este item à reescrita de `responsiveSizes`.

**Como atacar (esboço, quando houver demanda):** reusar a máquina já existente do helper — guarda `RESPONSIVE_UNSAFE`, validação de folha da célula-alvo, derivação da âncora literal e checagem de unicidade, patch via `Invoke-GeneXusXmlLiteralPatch` (com `InsertAfter` sobre a **última célula** encontrada). O trabalho novo é só: (i) resolver a tabela por `controlName` (incluindo o caso de tabela aninhada com mesmo nome → tratar como `ANCHOR_NOT_UNIQUE`), (ii) localizar estruturalmente a última `<cell>` filha **direta**, (iii) **decidir e documentar** qual semântica de "última" o contrato adota (recomendado começar pelo caso simples: tabela Flex de uma linha, sem `row` explícito, e recusar fail-closed os casos com múltiplas `<row>` até haver decisão — `MULTIROW_AMBIGUOUS` ou similar). Teste de regressão espelhando `Test-GeneXusAddButtonContract.ps1`. Manter o padrão fail-closed: na dúvida estrutural, abortar com código próprio em vez de adivinhar a posição.

**Relacionado:** `scripts/Add-GeneXusButton.ps1` (sede), `scripts/GeneXusXmlSurgicalEditSupport.ps1` (primitivo de patch), `scripts/Test-GeneXusAddButtonContract.ps1` (regressão), `xpz-builder/responsibilities-by-type/webpanel.md` (regra de botão). Ver também, neste mesmo verbete, o desdobramento `Add-GeneXusControl` — se ele for feito antes, esta âncora deve nascer já na máquina generalizada, não só no botão.

**Origem:** alinhamento com upstream FBgx18MCP v2.0.0→v2.3.6, sessão 2026-05-17. Commits-âncora:

- `1efd0c1 feat: wire mode:ops end-to-end through gateway and worker`
- `5659cab feat(worker): SemanticOpsService catalog with attribute, rule, and generic set_property ops`
- `21a67ca feat: JSON-Patch (RFC 6902) edit mode over canonical JSON`

Anti-duplicata: buscado em 999/998 por `cat[áa]logo sem[âa]ntico|semantic.?ops|set_property` em 2026-05-17, sem match. Limitação: código C# do FBgx18MCP não inspecionado.

### Problema concreto que motiva a ideia

`xpz-builder` hoje apoia a materialização de artefatos XPZ a partir de moldes sanitizados (`01e` a `01h`). A geração inclui edição de XML cru, que tem superfície de risco grande: agente pode inserir tag malformada, atributo fora do contrato, ordem errada de elementos.

No FBgx18MCP, a evolução foi: além de edição livre, oferecer um **catálogo de operações estruturais nomeadas** (`set_property`, `add_attribute`, regras específicas por tipo de objeto). Cada operação é auditável, testável e tem schema próprio.

Para `xpz-builder`, isso significaria expor um vocabulário de operações de alto nível (ex: `Add-XpzAttributeToTransaction`, `Set-XpzTransactionProperty`, `Add-XpzVariableToProcedure`) por cima do XML, validadas contra os padrões empíricos já documentados em `01a-catalogo-e-padroes-empiricos.md`.

### Design em aberto

- **Cobertura inicial**: começar pelos tipos mais arriscados de edição cega (`Transaction` em `05-...`, `WebPanel` em `04-...`) e operações mais frequentes.
- **Forma**: cmdlets PowerShell `Verb-XpzNoun` com schema validado, ou um único `Invoke-XpzOp -Op <name> -Args @{}`.
- **Relação com moldes**: operação semântica é "molde paramétrico" — ponte natural entre `xpz-builder/responsibilities-by-type/` e este catálogo.
- **JSON-Patch RFC 6902**: o MCP também oferece edição via JSON-Patch sobre representação canônica. Para PowerShell, JSON-Patch sobre XML transformado tem custo de design alto e provavelmente fica fora do escopo inicial.

### Decisões em aberto

- Que tipos cobrir primeiro?
- Como conviver com edição livre (não eliminar — deixar como fallback para casos que o catálogo não cobre).

### Relacionado

- `xpz-builder/SKILL.md` e `xpz-builder/responsibilities-by-type/`
- `01a-catalogo-e-padroes-empiricos.md` (fonte de validação dos padrões)
- `01e-moldes-sanitizados-core.md` a `01h-moldes-sanitizados-metadados-e-artefatos.md` (insumo)
- [Procedimento de clonagem e entrega em etapas da mesma frente — relato 2026-10-05](#xpz-relato-20261005-criacao): avaliar primeiro exemplo e procedimento conservador; o relato não aprova motor universal de clonagem nem exige implementar este catálogo para documentar a rota existente.

## Reclassificar `queryableByKbIntelligence` de `SmartDevicesApplication` após medição de grafo

**Importância:** média
**Maturidade:** pesquisa feita

**Origem:** prompts externos de pasta paralela (KB com addon Smart Devices Plus, GeneXus 18 U13), 2026-05-30. O tipo `SmartDevicesApplication` já entrou no catálogo upstream (commit `1866c52`); a fixture Evo1 foi descartada (ver `998-ideias-descartadas-e-porque.md`).

### Problema concreto que motiva a ideia

`SmartDevicesApplication` entrou em `scripts/gx-object-type-catalog.json` com `queryableByKbIntelligence=true` por analogia a tipos com `Source` e eventos. `SmartDevicesPlus` (mesmo addon) ficou com `queryableByKbIntelligence=false` porque o motor atual só vê `Properties` — consultas semânticas vazias enganam.

Ainda **não** houve medição empírica de arestas de entrada/saída no índice para `SmartDevicesApplication` (Part dashboard embutido + `Source` com eventos). Se o grafo for zero ou irrelevante, a flag deveria ser `false` e a nota do JSON/`01a`/`scripts/README-kb-intelligence.md` alinhadas — mesmo padrão já aplicado a `SmartDevicesPlus`.

### Ideia de melhoria

Em **qualquer** pasta paralela com objetos `SmartDevicesApplication` materializados (não precisa ser Evo1):

1. rebuild do índice com motor atual;
2. contagem de arestas envolvendo objetos desse tipo (consulta ao SQLite ou script de amostra existente, ex. `scripts/Invoke-ParallelKbEnvelopeScan.ps1` + inspeção de grafo);
3. se grafo zero ou assimétrico sem relações úteis → `queryableByKbIntelligence=false` no catálogo + documentação;
4. se houver arestas reais → manter `true` e registrar evidência breve em `01a` ou `09`.

### Limiar para implementar

Implementar quando houver acesso a uma KB com addon SDP materializada **ou** quando um usuário da base reportar `who-uses`/`impact-basic` enganoso para `SmartDevicesApplication`. Não reabrir fixture Evo1 no código de teste.

## Estender `Compare-GeneXusPanelShape` a WebPanel (equivalência de shape em clone)

**Importância:** baixa-média
**Maturidade:** ideia

**Origem:** decorrência da Frente A (inspetor de shape de WebPanel, sessão 2026-06-08). O relato externo pediu o inspetor, não a comparação; por decisão explícita do usuário, `Compare-GeneXusPanelShape.ps1` permanece Panel-only. Hoje, ao receber WebPanel, o script orienta o usuário ao bloco `webpanel` de `Get-GeneXusObjectSummary.ps1` em vez de comparar.

### Problema concreto que motiva a ideia

`Compare-GeneXusPanelShape.ps1` confronta dois Panels por shape compacto (level/layout, controles, cobertura action/event) para validar equivalência antes de concluir clonagem. Para WebPanel, `xpz-builder/responsibilities-by-type/webpanel.md` já manda validar equivalência em clone (ex.: `fieldSpecifier`), mas não há confronto de shape automatizado análogo. Um `Compare` ciente de WebPanel diffaria `tables`/`tableType`, `controls`, `buttons` e `eventNames` — sinais que o bloco `webpanel` já produz.

### Design em aberto

- **Forma:** estender `Compare-GeneXusPanelShape` para despachar por tipo (Panel vs WebPanel) ou criar `Compare-GeneXusObjectShape` genérico type-aware. O nome atual sugere Panel; um genérico envelheceria melhor.
- **Sinais a confrontar no WebPanel:** `tables` (controlName+tableType+depth), `controls`, `buttons` (forma/event/caption), `eventNames`, `coverage` — reusando o bloco `webpanel` do summary, como o Compare de Panel já reusa o bloco `panel`.
- **`Read-Summary`:** hoje força `ObjectType='Panel'`; um Compare type-aware precisaria resolver o tipo real de cada lado.

### Limiar para implementar

Implementar quando surgir necessidade recorrente concreta de confrontar dois WebPanels por shape (ex.: usuário da base validando clone de WebPanel contra template e pedindo confronto automatizado). Sem essa demanda, manter Panel-only com a orientação atual — não construir superfície especulativa.

### Relacionado

- `scripts/Compare-GeneXusPanelShape.ps1` (sede; hoje Panel-only com orientação para WebPanel)
- `scripts/Get-GeneXusObjectSummary.ps1` (bloco `webpanel` — insumo pronto)
- `xpz-builder/responsibilities-by-type/webpanel.md` (validação de clone)

## Camada 3 — texto livre geral no índice KbIntelligence (captions, SQL/HTML em CDATA)

**Importância:** média
**Maturidade:** ideia (carece de desenho)

**Origem:** desmembrada da frente "Catálogo e rastreabilidade de classes CSS" (implementada e migrada para `historico/IdeiasImplementadas_202606.md` em 2026-06-10). Aquela frente afunilou de propósito uma proposta maior de "full-text geral" (SQLite FTS5) para o que tinha valor barato e imediato: classes CSS (camadas 1 e 2). A camada 3 — texto livre geral — ficou explicitamente **fora** e foi deslocada para esta entrada própria para não sair do radar junto com a entrada-mãe.

### Problema que motivaria a ideia

Há texto útil para triagem que hoje só sai por `rg` no acervo, não pelo índice: `caption`/títulos de controle, fragmentos de SQL e HTML embutidos em `CDATA` (ex.: `<Source>` de procedures, `UserControl` com `<style>`/template). Uma busca por termo literal ("onde aparece este caption?", "qual objeto tem este trecho de SQL?") não tem capacidade equivalente a `who-uses`.

### Por que não foi feita junto

- A classe CSS tinha um alvo nítido e barato (nome literal + onde é usado); texto livre geral é muito mais amplo e ambíguo (o que indexar? como evitar ruído? FTS5 muda o contrato do índice).
- Risco de inchar o índice e o contrato (`schema_version`, assinatura do extrator) sem régua de valor clara.

### O que precisa ser desenhado antes de implementar

- Escopo do que entra (captions? só SQL? HTML? todo CDATA?) e como evitar falso positivo.
- Mecanismo: FTS5 dedicado vs tabela simples de tokens vs reuso de `evidence`.
- Régua empírica de valor num corpus real (ex.: FabricaBrasil) antes de bumpar contrato.
- Não confundir com descoberta semântica por intenção (frente "LlamaIndex / LangChain + vector store") nem com fingerprint de call site.

### Relacionado

- `historico/IdeiasImplementadas_202606.md` (entrada-mãe das classes CSS, camadas 1 e 2)
- `scripts/Build-KbIntelligenceIndex.py`, `scripts/Query-KbIntelligenceIndex.py`

## Diagramas determinísticos focais no `xpz-doc-builder`

**Importância:** baixa-média
**Maturidade:** ideia (escopo inicial delimitado; aguarda demanda empírica)

**Origem:** avaliação do repositório `FBGxBrain` em 2026-07-26. O pipeline de documentação daquele projeto calcula grafos e diagramas a partir do SDK antes de apresentá-los ao LLM. A inspiração válida aqui é o princípio de visualização derivada de fatos determinísticos, não o seu pipeline de LLM/D2.

### Problema concreto que motivaria a ideia

O modo `advanced-docs` do `xpz-doc-builder` já gera matrizes, catálogos, diffs e guias, mas não uma visualização focal das relações que já podem ser extraídas do XML oficial ou do `KbIntelligence`. Em uma triagem humana, a saída textual de `impact-basic`, `who-uses` ou da estrutura de uma `Transaction`/SDT pode exigir leitura cruzada de vários resultados para compreender relações diretas.

### Direção técnica proposta

Adicionar, de forma **opt-in** ao `advanced-docs`, geração de Markdown com bloco Mermaid e artefato de cobertura para um alvo explícito, limitado inicialmente à profundidade 1:

- grafo de impacto direto, somente após o gate de índice aplicável estar OK;
- estrutura de `Transaction` (`Level → Attribute`, chave/FK) e de SDT (`Level → Item`) a partir do XML oficial;
- relações `Attribute → Transaction`/SDT apenas quando houver evidência estrutural explícita, nunca por homonímia.

Cada aresta deve declarar `relationKind`, fonte (`index` ou XML oficial), objeto/caminho de origem e cobertura. Tipo com `queryableByKbIntelligence=false`, índice inválido ou chamada dinâmica não é grafo vazio: deve aparecer como indisponibilidade ou limitação declarada.

### Limites e não fazer

- não gerar grafo da KB inteira, nem UI interativa;
- não usar LLM para criar, completar, reparar ou interpretar o diagrama;
- não usar D2, SVG/PNG ou renderização externa na primeira versão;
- não inferir chamadas dinâmicas, fluxo funcional, nem `Attribute ↔ SDT` por nome parecido;
- o XML oficial e as consultas do índice continuam fontes normativas; o diagrama é visualização derivada.

### Filiação e reavaliação conjunta

Esta entrada pertence à família «evidência de relações da KB». Antes de implementar qualquer frente desta família, reavaliar conjuntamente:

- `Plano A — Implementar relação references_attribute no índice KbIntelligence`;
- `Expansão do índice SQLite para fingerprint de call site`;
- `Camada 3 — texto livre geral no índice KbIntelligence`;
- consultas existentes de impacto e rastreio funcional.

As frentes de índice ampliam a matéria-prima; esta frente só a apresenta e não pode antecipar relações que elas ainda não provam. Uma evolução em qualquer membro deve revisar cobertura, contrato de saída e impacto nos demais.

### Limiar para implementar

Implementar somente após dois pedidos reais de documentação/triagem humana, em KBs distintas, nos quais a saída textual atual não baste para compreender relações diretas, ou após caso concreto de retrabalho causado por relações dispersas. A primeira entrega deve ser um diagrama focal determinístico, com fixtures sanitizadas e asserts de nós, arestas e cobertura.

### Relacionado

- `xpz-doc-builder/SKILL.md` e `scripts/generate-kb-advanced-docs.ps1`;
- `xpz-index-triage/SKILL.md` e `scripts/README-kb-intelligence.md`;
- `scripts/Build-KbIntelligenceIndex.py`, `scripts/Query-KbIntelligenceIndex.py`;
- entradas de `999` citadas em «Filiação e reavaliação conjunta».

## Gate de coerência para `Transaction` `GenerateObject=False` — Fase 2 (nível de pacote)

**Importância:** baixa
**Maturidade:** pesquisa feita (Fase 1 implementada; Fase 2 carece de caso concreto)

### O que falta (Fase 2)

A Fase 1 detecta a contradição **dentro do XML da Transaction** (`GenerateObject=False` + código de tela WWP órfão em Events/Rules). A Fase 2 é a checagem de **nível de pacote**: um batch que carrega `PatternInstance WorkWithPlus*` e/ou derivados (`*WW`, `*WWDS`, `*General`, `*Prompt`, `*View`) cujo pai é uma Transaction `GenerateObject=False`. É outra natureza de análise (correlação cross-objeto no `ExportFile`, não intra-objeto), por isso seria um **script novo** (ex.: `Test-GeneXusPackageWWPCoherence.ps1`), não extensão do gate de coerência.

### Por que adiada

- A Fase 1 já dá `fail` e barra o pacote pelo sinal causal (código órfão), então a Fase 2 é diagnóstico complementar, não bloqueio adicional necessário.
- Sem um caso real onde só a correlação de pacote (sem código órfão na Transaction) quebre o import, a régua de severidade fica `padrao-gx-nao-verificado`.

### Relacionado

- `historico/IdeiasImplementadas_202606.md` (Fase 1 implementada)
- `scripts/Test-GeneXusTransactionCoherence.ps1`, `xpz-builder/wwp-packaging.md`

## Gate `procedural-in-conditions` — estender a outros tipos sem filtro de Conditions

**Importância:** baixa
**Maturidade:** pesquisa feita (Procedure implementado; outros tipos carecem de acervo com evidência)

### O que falta

O gate usa um mapa extensível `objectType → partes-proibidas-não-vazias` (hoje só `Procedure→Conditions`, em `$script:ForbiddenNonEmptyParts`). Outros tipos **sem tela/filtro** poderiam ter a mesma invariante (parte Conditions sempre vazia) — candidato principal: `DataProvider`. **NÃO** estender a `Data Selector`: ele tem Conditions legítima (catch do glm no painel). Adicionar um tipo = uma entrada no mapa, trivial.

### Por que adiada

- Sem evidência empírica (nem de bug, nem de "sempre vazio") para esses tipos — o acervo FabricaBrasil consultado nem tem pasta `DataProvider`.
- Estender sem varrer um acervo que contenha esses tipos arrisca falso positivo. Régua (a mesma usada para Procedure): confirmar o GUID do tipo + 0 ocorrências legítimas de Conditions não-vazia no acervo, antes de habilitar.

### Relacionado

- `historico/IdeiasImplementadas_202606.md` (Procedure implementado, 2026-06-13)
- `scripts/Test-GeneXusSourceSanity.ps1` (mapa `$script:ForbiddenNonEmptyParts`), `scripts/Test-GeneXusSourceSanitySelfTest.ps1`

## Mensagem acionável uniforme de "frente não aberta" nos demais scripts que recebem `-FrontFolder`

**Importância:** baixa (gap de ergonomia/DX; o fluxo real — `Copy-GeneXusAcervoToFront.ps1` e o gate 9-FD `Test-GeneXusFrontAcervoDrift.ps1` — já foi tratado)
**Maturidade:** pesquisa feita (direção resolvida por painel de 4 modelos em 2026-06-13; falta decidir entre duplicação e helper compartilhado)

**Origem:** sessão 2026-06-13, relato externo (agente pulou `New-KbFront`, criou a pasta da frente manualmente e bateu no `throw` opaco do `Copy`). Esta entrada é o resíduo deliberadamente adiado.

### O gap

O mesmo `throw "FrontFolder nao encontrado ou nao e diretorio"` existe em **7 scripts** que recebem `-FrontFolder`. Dois já foram tornados acionáveis (Copy + drift gate). Restam **5 gates downstream**, de baixa probabilidade de serem o primeiro script chamado sem frente aberta (sempre rodam depois do populate/edição):

- `Test-GeneXusWorkWithWebApply.ps1` (9-WW)
- `Test-GeneXusBatchDependencyOrdering.ps1` (9-IDO)
- `Test-GeneXusProcedureSubPattern.ps1` (9-PSM)
- `Test-GeneXusBCDependency.ps1` (9-BC)
- `Test-GeneXusNewWritableTargets.ps1` (9-PNW)

### Decisão a fechar em sessão dedicada

(a) **Duplicar** a frase-sentinela acionável nos 5 gates restantes (≈5 linhas, zero acoplamento novo); ou (b) **extrair um helper compartilhado** (ex.: `Assert-GeneXusFrontFolderExists` em um `*Support.ps1`) consumido pelos 7 — uma única fonte de mensagem, ao custo de uma dependência nova entre scripts.

Painel dividido (2026-06-13): deepseek-v4-pro, glm-5.1 e minimax-m3 inclinaram a **não** padronizar agora (over-engineering para N pequeno; os gates são downstream — minimax sugeriu primeiro medir "quantos realmente podem ser o primeiro chamado" antes de padronizar); o subagente Opus inclinou ao **helper** por consistência e por ter confirmado que o drift gate (já tratado) roda antes do Copy. Régua sugerida: o helper só compensa se a política realmente abraçar os 7; caso contrário, aplicar a frase incrementalmente quando cada gate for tocado.

### Relacionado

- `scripts/Copy-GeneXusAcervoToFront.ps1`, `scripts/Test-GeneXusFrontAcervoDrift.ps1`, `scripts/New-GeneXusXpzFront.ps1`
- `xpz-builder/SKILL.md` (gate 9-FD), `xpz-builder/quality-checklist.md`

## Revisar a memória pessoal do agente por conhecimento que pertence às skills XPZ

**Importância:** média (conhecimento útil preso na memória de um harness/máquina não melhora as skills, que rodam em N harnesses e N máquinas)
**Maturidade:** ideia (varredura e triagem por fazer; alguns itens são claros, outros são mistos local/skill)

**Origem:** 2026-06-19. Este é um repositório de skills feitas para rodar em N harnesses (Claude Code, Codex, Cursor, OpenCode) e N máquinas; a memória pessoal de um agente **não viaja com a skill**. Conhecimento de skill registrado só na memória fica invisível aos demais consumidores e desencontra a fonte de verdade.

**A fazer (sessão dedicada):** varrer a memória pessoal do agente e migrar para a `SKILL.md`/doc/script da skill correspondente todo conhecimento **comportamental / de invocação / de limitação de adapter / de quirk operacional**, deixando na memória apenas o **genuinamente local** (hardware da máquina, preferências do usuário, estado/rastreabilidade de frentes em curso). Triar item a item — alguns são mistos (ex.: hardware local + limitação de adapter na mesma anotação). Regra de fronteira já registrada na memória do agente (`feedback_skill_knowledge_nao_vai_pra_memoria`).

**Nota:** o subconjunto da **`xpz-llm-delegate`** (adapters opencode, composição de painel) está sendo tratado na própria sessão de 2026-06-19 — não esperar esta frente para ele.

**Progresso e dimensão nova (2026-06-23):** uma sessão fez a 1ª passada concreta. Removeu da memória pessoal o conhecimento de skill que **já estava no repo** (frentes fechadas+pushadas cujo registro vive em `historico/`/`CHANGELOG`/`999`; quirks de XML GeneXus da antiga `reference_genexus_xml_quirks.md`, hoje cobertos em `01a/01b/01d/01g/01h`, `02`, `03`, `05b`, `xpz-builder/SKILL`, `transaction.md`, `xpz-reader/SKILL`; lição empírica "`Write-Host`/`Warning`/`Information` vazam pro stdout em processo filho, só `[Console]::Error` escapa", já em `xpz-sync/SKILL.md:272`). `MEMORY.md` caiu de 27,1 KB para 13,3 KB. **Dimensão que esta entrada não previa:** boa parte do que sobrou na memória é **feedback comportamental**, cujo destino correto **não é uma skill** (não é domínio xpz) e sim o **`AGENTS.md` global** (contrato lido por todos os harness). E parte do que parece "feedback" é, na verdade, **metodologia de skill** → vai pro repo (`15-revisao-por-pares`/`SKILL.md`), não pro `AGENTS.md`.

**A fazer (sessão dedicada) — ordem obrigatória: LEVANTAR primeiro, só então deletar da memória** (nunca apagar um feedback que ainda não esteja no destino):

1. **`AGENTS.md` global — propor adição** (barra alta: muda comportamento de todos os agentes; aprovar item a item): `feedback_resposta_enxuta_por_ponto`, `feedback_perguntas_por_texto` (prosa, não AskUserQuestion), `feedback_preexistente_nao_ignora` (triagem em 3), `feedback_verificacao_empirica_relato_externo`, `feedback_frustracao_cronica_investigar_raiz`, `feedback_script_para_deterministico`.
2. **Repo (15/SKILL) — conferir cobertura e completar:** `feedback_painel_inteiro_versao_final` + `feedback_prompt_subagente_verbatim` → `15-revisao-por-pares`; `feedback_opencode_async_validar_conclusao` + `feedback_delegar_via_skill_direto` → `xpz-llm-delegate/SKILL`; `feedback_paridade_02_readme_regra_operacional` + `feedback_busca_semantica_crases_markdown` → já são regra do repo (13/pré-push), só validar.
3. **Deleção limpa (já literais no `AGENTS.md`, redundantes):** `feedback_cherrypick_imediato`, `feedback_git_consulta_sem_prompt`, `feedback_grep_nativo`, `feedback_leitura_arquivo_grande`, `feedback_pre_push_nao_e_pipeline`, `feedback_revisao_pre_push`, `feedback_reconhecer_pasta_paralela`, `feedback_invocacao_canonica_sem_variar`, `feedback_invocacao_script_sem_prompt`, `feedback_ferramentas_nativas_e_atomico`, `feedback_evitar_composto_self_tests`, `feedback_sem_pipe_tail_em_scripts` (confirmar literal antes de cada deleção).
4. **Fica local (não migra):** `feedback_skill_knowledge_nao_vai_pra_memoria` (disciplina da própria memória), `feedback_scripts_repo_sem_prompt`/`feedback_readonly_sem_prompt` (mapeiam `settings.json` allow, não prosa), `feedback_sessao_paralela_mesma_pasta`/`feedback_worktree_*`/`feedback_branch_deletion` (worktree do desktop app, Claude-Code-specific), `feedback_verificacao_propria_sql`, `feedback_git_add_relativo`; e o ambiente de máquina/conta (hook PreToolUse, cota ollama, SqlClient, GPU, permissões de leitura de KB).

**Caveat:** a classificação acima foi feita contra o `AGENTS.md` em contexto de 2026-06-23, possivelmente não exaustivo — reconfirmar cada item contra o `AGENTS.md` atual antes de deletar.

## Tier `primary`/`backup` na lista de revisores preferidos (`preferred-reviewers.json`)

A entrada permanece aqui só pelos resíduos: decisões de escopo do painel (`scopeDecision`/`defaultScope`) e single-flight fora da `fallbackChain`.

- **Importância** — baixa-média (atrito real recorrente, com workaround operacional). Antes do schema v2, o `preferred-reviewers.json` era **lista plana** (`Set-LlmDelegatePreferredReviewers.ps1` gravava `{backend, targetModelKey, invokeArgs}`; `Resolve-LlmDelegatePreferredReviewers.ps1` devolvia a composição sem ordem nem tier). A régua (`15-revisao-por-pares.md` / `xpz-llm-delegate`) manda **despachar a lista preferida inteira**, então adicionar revisores de reserva à lista plana os tornaria **co-iguais** (despachados sempre) — o oposto de "backup". O schema v2 resolveu esse eixo; permanecem pendentes as decisões de escopo e single-flight citadas acima.
- **Maturidade** — parcialmente implementada; resíduos em aberto.

**Direção implementada:** schema v2 com `fallbackChain[]` por titular e ativação só quando o titular fica indisponível/falha. Preserva o invariante **preferência ≠ autorização** (o gate `Resolve-LlmDelegateAuthorization.ps1` segue soberano por destino); a régua passa a significar "titulares + fallbacks ativados dos titulares que falharam", com skips auditáveis para os demais.

**Decisões já fechadas pelo schema v2:** ativa em `quota`/`timeout`/`error`/`unavailable`; `noResponse` é reclassificação pós-hoc do orquestrador, não gatilho primário do dispatcher. Fallback é **por-titular** (`fallbackChain[]`); ativação e skips aparecem no dispatcher/recibo; diversidade e closeout tratam `countsForDiversity=false` e `insufficientDiversityAfterFallback`. **Resíduos em aberto:** política de escopo do painel (`scopeDecision`/`defaultScope`) e single-flight fora da `fallbackChain` com contrato tipado e decisão humana explícita.

**Sub-ideia relacionada (2026-07-11) — exclusão operacional de revisor/modelo problemático:** avaliar uma camada explícita de supressão/denylist de revisores para o resolvedor de painel, sem alterar o catálogo bruto de capacidades. Caso concreto: `nvidia/openai/gpt-oss-120b` apareceu como modelo disponível no snapshot gerado (`capabilities.json`), mas em rodadas recentes de pré-push reforçada falhou tecnicamente com `max_tokens must be at least 1, got -27670` e consumiu tempo sem entregar parecer válido. Ele não estava na lista preferida atual; entrou por composição ad hoc de helper. A decisão provisória foi remover de helpers reutilizáveis, mas **não** apagar manualmente de `capabilities.json`, porque esse arquivo é inventário gerado e a remoção reapareceria no próximo rebuild.

- **Importância** — baixa-média: evita que agentes desperdicem rodada com modelo conhecido como ruim/instável, sem confundir "modelo existe" com "modelo deve ser escolhido".
- **Maturidade** — ideia; precisa desenho antes de implementar.
- **Direção a estudar** — `suppressedReviewers[]`/`excludedModelKeys[]` em artefato de curadoria da máquina, com `targetModelKey`, backend/provedor quando necessário, motivo, data e talvez validade/retentativa. O resolvedor (`Resolve-LlmDelegatePreferredReviewers.ps1`/composição de painel) deveria filtrar ou rebaixar esses candidatos e explicar o skip no recibo. Separar dois conceitos: (1) "não escolher automaticamente/não oferecer como fallback" por baixa qualidade ou falha operacional; (2) veto forte de segurança/autorização, que continua sendo responsabilidade do gate de autorização. Relaciona-se aos resíduos de escopo do painel e single-flight fora da `fallbackChain`.

**Caso concreto que motivou (2026-06-28):** o usuário queria as 4 vozes **NVIDIA** (`nvidia/deepseek-ai/deepseek-v4-pro`, `nvidia/z-ai/glm-5.1`, `nvidia/moonshotai/kimi-k2.6`, `nvidia/minimaxai/minimax-m2.7`) como **backup** das 3 `ollama-cloud` (`deepseek-v4-pro`, `kimi-k2.7-code`, `glm-5.2`), usadas quando o ollama-cloud está em cota. Observado na mesma frente: as NVIDIA de raciocínio (`deepseek-v4-pro`/`glm-5.1`) tendiam a **estourar 280s** (agravado por sessão concorrente) e as coder (`kimi-k2.6`/`minimax-m2.7`) **truncavam por `tool-calls`** — então o backup precisava de **tolerância a falha por voz**, não só troca de provider. O schema v2 cobre esse caso como `fallbackChain[]`.

## Gate scriptado da Face 3 da API (smoke de runtime automatizado) — evolução futura

**Origem:** frente de revisão por pares da feature de criação/alteração de objeto `API` GeneXus (2026-06-28); pedido explícito do usuário. A implementação passa por **revisão por pares + pré-push** como toda mudança de mecanismo da skill. Esta entrada foi desmembrada da frente «Criar/alterar objeto GeneXus do tipo `API` (from-spec, com segurança GAM) nas skills XPZ», concluída em 2026-07-01 (ver `historico/IdeiasImplementadas_202607.md`). Ela resolveu a **Face 3** (prova de runtime do enforcement GAM) por **checklist textual + sub-estado pós-build**, documentado em `xpz-builder/responsibilities-by-type/api-gam-runtime.md`; a automação do smoke é a evolução pendente aqui.

**Ideia:** automatizar o **smoke de 2 fases** (anônimo→401; usuário sem papel→403; com papel→200) + OAuth + reversibilidade num **gate `.ps1`**, em vez do checklist manual. **Não cabe como gate `9-*`** (que é preflight estático pré-import): é um **teste HTTP de runtime pós-deploy**, outra categoria — por isso ficou como evolução futura (decisão D2 da frente original). **Gatilho:** quando houver demanda real de automatizar a prova de enforcement (e uma forma estável de subir/consultar o app headless no fluxo).

## Criação e manutenção de API Objects nas skills XPZ

**Importância** — média (a cobertura anterior foi validada para um perfil específico; ampliar a criação e manutenção pode reduzir trabalho manual, mas a dimensão da lacuna ainda será delimitada).
**Maturidade** — ideia (entrada, perfis de endpoint, segurança e critérios de prova permanecem em aberto).
**Plano ativo:** [Criação e manutenção de API Objects nas skills XPZ](planos-de-melhoria/api-object-xpz.md)

**Origem:** estudo de melhoria solicitado após a frente de criação/alteração de API concluída em 2026-07-01. Este plano não reclassifica aquela entrega como incompleta.

**Próximo passo:** comparar, em leitura somente, as decisões atuais do `Genexus-Open-API-Builder` com os contratos vigentes das skills XPZ; apresentar diferenças e evidências pendentes antes de propor alterações. A automação do smoke GAM permanece uma subfrente distinta, registrada acima.

## `Get-Help` não enxerga o comment-based help da maioria dos scripts (falta linha em branco após `#requires`)

**Complemento em 2026-10-12 — exemplos canônicos corrigidos.** A revisão identificou 24 moldes rastreados `*.example.ps1` ainda com `#requires -Version 7.4` colado ao bloco de ajuda: 22 em `xpz-kb-parallel-setup/examples/`, um em `xpz-builder/examples/` e um em `xpz-kb-parallel-pre-push/examples/`. A separação por linha em branco recuperou sinopse, descrição e parâmetros documentados em todos os 24, confirmados individualmente por `Get-Help -Full` no PowerShell 7.6.6. Dos 26 exemplos rastreados nessas pastas, `Test-KbPowerShellRuntime.example.ps1` já tinha ajuda visível e permaneceu correto; `Notify-TaskComplete.example.ps1` não contém `.SYNOPSIS` e não foi alterado. Parse dos 25 exemplos com ajuda sem erros, código executável e interfaces preservados, UTF-8 sem BOM e LF. Complemento registrado no CHANGELOG trilíngue; nenhuma nova validação de recorrência ou atualização de wrappers já materializados nas pastas paralelas foi executada. O escopo anterior de 250 mais cinco permanece como registro da primeira correção, não como contagem deste complemento.

**Estado em 2026-10-12 — correção implementada; prevenção pendente.** O commit `0358de1` corrigiu 250 arquivos em `scripts/` e cinco em `scripts-maintenance/`, preservando código executável, diretivas, interfaces, UTF-8 sem BOM e LF. Os parágrafos de julho abaixo permanecem como registro histórico, não como inventário atual nem lista de alterações ainda necessárias.

**Medição atual e validação.** Em 2026-10-11, sob PowerShell 7.6.6, foram consultados individualmente por `Get-Help -Full` os 336 arquivos de `scripts/` e cinco de manutenção. Havia 280 e cinco arquivos com `.SYNOPSIS`, respectivamente. Antes da correção, 247 mais cinco tinham diretiva colada ao bloco; dos 32 já separados em `scripts/`, três também falhavam. O único sem diretiva antes da ajuda era `Test-XpzPowerShellRuntime.ps1`. Após a correção, as 285 sinopses e 232 descrições presentes ficaram visíveis. Dos 99 arquivos com `.PARAMETER`, 98 apresentam as descrições documentadas; `CodexCliSupport.ps1` documenta `TempDir` sem declará-lo como parâmetro do script, residual anterior ao commit. Scripts de um único parâmetro e `#Requires` em caixa mista foram incluídos; quantidade de parâmetros retornados não foi usada como substituto de ajuda real. Parse de 367 arquivos PowerShell sem erros; nenhuma execução dos corpos de negócio.

**Exceções confirmadas.** A separação simples recuperou 243 scripts e cinco arquivos de manutenção. Seis arquivos exigiram reformular prosa iniciada por `.NET`, `.msbuild`, `.targets` ou `.class`, que impedia o reconhecimento do bloco: `Invoke-GeneXusKbBuildAll.ps1`, `Invoke-GeneXusKbSpecifyGenerate.ps1`, `Test-GeneXusMsBuildKbConcurrency.ps1`, `GeneXusKbDeployBinSupport.ps1`, `Test-ClaudeCodePtuGenerateBuildPinSelfTest.ps1` e `Test-GeneXusDeployBinJavaCoGateSelfTest.ps1`. Em `GeneXusFileBaseNameNormalizationSupport.ps1`, foi necessário também separar o bloco da primeira função para reconhecê-lo como ajuda do script. A reprodução mínima em 25 cópias/variantes de 11 arquivos confirmou esses comportamentos via `Get-Help`, antes de editar os originais.

**Efeitos indiretos e limites.** A assinatura de setup inclui o conteúdo de arquivos alterados e muda, podendo exigir reauditoria nas pastas paralelas. O gerador de `buildContractPin` também entra no próprio material assinado: numa futura compilação dos componentes PreToolUse, o pin será diferente. A assinatura do extrator KbIntelligence não inclui arquivos alterados nesta frente e permanece intacta. Não houve reauditoria em pasta paralela, compilação, instalação ou teste em outro runtime.

**O que permanece para decisão.** A **proteção contra recorrência** para wrappers de pastas paralelas foi implementada em 2026-10-12 (recorte de prevenção: helper `Get-XpzHelpSurfaceFinding` + rótulo `INVENTORY_HELP_ADVISORY` no inventário; ver [histórico mensal](historico/IdeiasImplementadas_202610.md#prevenção-de-comment-based-help-inconsistente-no-inventário-de-wrappers)). O que permanece aberto é mais estreito: decidir se cria um **gate de recorrência para os `scripts/*.ps1` do próprio repositório** — detectar `#requires`/`#Requires` colado ao `<#` em arquivo com bloco de ajuda —, decisão ainda sem implementação; a orientação de convivência entre diretiva, bloco de ajuda, prosa e primeira função foi acrescentada em `02-regras-operacionais-e-runtime.md` (linha em branco necessária, mas não suficiente). A inconsistência de `TempDir` fica como residual para discussão, sem mudança de interface. Impacto público registrado no `CHANGELOG.md` trilíngue.

**Registro histórico de 2026-07-26:**

- **Importância** — média. Não há risco de dano (nem contaminação de KB, nem perda de trabalho, nem falso negativo em gate) e o contorno é trivial — abrir o arquivo, que é o que todo mundo já faz. O que pesa é a **extensão**: **218 de 248** scripts em `scripts/` com bloco de ajuda real (`.SYNOPSIS`) ficam invisíveis ao `Get-Help`. É **deriva de convenção**, não convenção ausente: 29 arquivos já usam o padrão correto, então o repositório tem as duas formas convivendo e a errada é a maioria — cada script novo tende a nascer quebrado. Já induziu erro factual: em 2026-07-26 uma mensagem de commit justificou documentar parâmetros alegando que `Get-Help` passaria a mostrá-los — não passa.
- **Maturidade** — pronta para implementar. Causa isolada por experimento controlado, correção verificada, e o padrão-alvo já existe no próprio repositório; falta executar e decidir o gate.

**Causa, medida em 2026-07-26.** Não é o `#requires` estar antes do bloco de ajuda — é ele estar **colado** ao bloco. Sem uma linha em branco separando a diretiva do `<#`, o PowerShell descarta o comment-based help inteiro. Contraste entre dois arquivos reais do repositório:

| Arquivo | Cabeçalho | `Get-Help -Full` |
|---|---|---|
| `Start-ClaudeCodeJob.ps1` | `#requires` **colado** ao `<#` | `params=1` (só a sintaxe auto-gerada) |
| `Build-GeneXusImportFileEnvelope.ps1` | `#requires`, linha em branco, `<#` | `params=12` + sinopse real |

Confirmado por injeção: acrescentar **uma linha em branco** numa cópia do primeiro devolve `params=10` e a sinopse real, sem mover a diretiva.

**Levantamento de `scripts/` (auditoria por `Get-Help` real, script a script, não por regex):**

| | |
|---|---|
| Scripts em `scripts/` com bloco de ajuda real (`.SYNOPSIS`) | 248 |
| Com `#requires` colado ao `<#` — **quebrados** | **218** |
| Com linha em branco — já funcionam | 29 |
| Sem `#requires` antes do help — `Test-XpzPowerShellRuntime.ps1`, exceção 5.1 | 1 |
| Dos 89 com `.PARAMETER`, quebrados | 72 |

Ressalva de medição: a auditoria por `Get-Help` contou 14 scripts renderizando parâmetros e a contagem por adjacência prevê 17; a diferença vem do filtro `> 1 parâmetro` usado na auditoria, que descarta scripts de um parâmetro só. Os três casos não foram conferidos individualmente — não muda a conclusão, mas quem retomar deve refazer a contagem antes de tratar 218 como lista definitiva. `scripts-maintenance/` foi conferido separadamente em 2026-07-26: são 5 arquivos com bloco de ajuda real, todos com `#requires` colado ao `<#`; se a frente incluir esse diretório, o alvo total de adjacência quebrada passa de 218 para 223.

**A diretiva fica onde está.** `#requires -Version 7.4` em ponto de entrada público é regra operacional obrigatória (`02-regras-operacionais-e-runtime.md`, seção de regra operacional; `README.md` trilíngue). A correção **não** a move nem a remove: acrescenta uma linha em branco depois dela. Não há trade-off com a proteção de runtime.

**Exceções nominais, já medidas:** o `1` da tabela é `Test-XpzPowerShellRuntime.ps1`, que não tem `#requires` (precisa rodar em 5.1) nem `.PARAMETER` — fica fora por construção. `Invoke-ParallelKbEnvelopeScan.ps1` **não** é exceção sem diretiva: tem `#Requires -Version 7.4` em caixa mista, colado ao `<#`, e portanto pertence ao grupo de adjacência quebrada quando o detector tratar a diretiva sem depender de caixa.

**O que a frente faria:** inserir a linha em branco nos 218 arquivos afetados de `scripts/` e decidir explicitamente se inclui também os 5 de `scripts-maintenance/` (mecânico, um caractere por arquivo); criar **gate de regressão** — detectar `#requires`/`#Requires` imediatamente seguido de `<#` em arquivo com bloco de ajuda é uma regex de uma linha com comparação sem depender de caixa, e os 29 arquivos corretos servem de referência —; e avaliar se a regra do `02`/`README` deve passar a dizer **como** a diretiva convive com o bloco de ajuda, não só que ela deve existir. Sem o gate, a frente vira dívida recorrente.

**Origem:** revisão do commit `83d4c6a` (documentação dos parâmetros do `Start-ClaudeCodeJob.ps1`), 2026-07-26. A verificação da justificativa do commit — «quem chamasse `Get-Help` não encontrava nada» — revelou que continua não encontrando, e que o defeito atinge quase todo o `scripts/`.

**Correção do próprio registro (mesma data).** A primeira versão desta entrada afirmava «89 de 89, zero visíveis» e propunha **reordenar** a diretiva. Estava errada na causa, nos números e na correção: o experimento inicial removia a linha do `#requires` e portanto mudava **duas** variáveis ao mesmo tempo — a diretiva e a adjacência —, atribuindo o efeito à errada. O erro só apareceu porque uma segunda voz estranhou que as duas contagens casassem exatamente e pediu conferência independente; a auditoria por `Get-Help` real mostrou 14 scripts funcionando, o que era incompatível com a causa alegada. Fica como lição de método: contagem por regex não substitui medição do comportamento, e experimento que muda duas variáveis não isola causa nenhuma.

## Divulgação progressiva nos `SKILL.md` extensos

- **Importância** — média (arquivos muito extensos aumentam custo de contexto e tornam mais difícil distinguir regra sempre obrigatória de detalhe condicional; há contorno manual por leitura dirigida e satélites já existentes).
- **Maturidade** — ideia (arquitetura candidata identificada, mas ainda sem medição de perda real de aderência, desenho fechado ou escolha definitiva de skill-piloto).

**Origem (2026-07-26):** estudo comparativo da organização modular da `nexa` — `SKILL.md` como fluxo principal e referências `object-*`, `common-*`, `global-*`, `model-*` e `properties-*` carregadas conforme o caso — frente à estrutura atual das skills XPZ.

### Problema a verificar

Algumas skills XPZ concentram grande volume no arquivo principal, apesar de já haver precedentes internos de satélites:

- `xpz-kb-parallel-setup/SKILL.md`: cerca de 207 KB;
- `xpz-msbuild-import-export/SKILL.md`: cerca de 118 KB;
- `xpz-builder/SKILL.md`: cerca de 108 KB;
- `xpz-msbuild-build/SKILL.md`: cerca de 107 KB.

Tamanho sozinho **não prova defeito**. Regras absolutas, sequência de gates e fronteiras de segurança podem perder aderência se forem deslocadas para arquivos que o agente não carrega. A investigação precisa medir se há custo ou falha concreta antes de tratar modularização como correção.

### Hipótese de melhoria

Avaliar divulgação progressiva: manter no `SKILL.md` um roteador operacional compacto e deslocar apenas conteúdo realmente condicional para referências explicitamente acionadas.

Em um desenho possível, não obrigatório:

- o arquivo principal preserva gatilhos, fronteiras, ordem do workflow, regras `NEVER`/`ABORT` e chamadas obrigatórias;
- satélites concentram detalhes por tipo, variante, gate ou fase;
- cada referência tem gatilho explícito e deve ser lida integralmente quando acionada;
- o checklist final confere que todos os satélites aplicáveis foram carregados.

### Reavaliação obrigatória antes de propor mudança

Esta entrada registra uma direção para estudo, não uma decisão de refatoração. Quem retomar deve:

1. reler a skill candidata e seus satélites no estado atual;
2. medir tamanho, duplicação, referências cruzadas e sinais reais de falha de carregamento/aderência;
3. mapear o que precisa permanecer sempre carregado e o que é genuinamente condicional;
4. comparar alternativas como compactação local, remoção de duplicação, índice roteador ou nenhuma mudança;
5. admitir como resultados válidos escolher outra skill-piloto, manter a estrutura atual ou descartar a ideia.

### Piloto possível, não fixado

`xpz-builder` é candidata inicial porque já possui `responsibilities-by-type/`, `quality-checklist.md` e `wwp-packaging.md`, permitindo testar o desenho com menor invenção estrutural. Isso **não** fixa a `xpz-builder` como primeira implementação: a análise futura pode escolher outra skill ou concluir que o piloto não se justifica.

### Decisões em aberto

- Qual dor empírica justificaria a reorganização: limite de contexto, regra omitida, duplicação ou dificuldade de manutenção?
- Que conteúdo é invariavelmente carregado e não pode sair do `SKILL.md`?
- Como impedir que o roteador e os satélites divirjam?
- Como fazer a migração em recortes pequenos, preservando histórico e evitando reescrita ampla de Markdown?

### Relacionado

- `xpz-builder/SKILL.md`, `xpz-builder/quality-checklist.md`, `xpz-builder/wwp-packaging.md` e `xpz-builder/responsibilities-by-type/`;
- `xpz-kb-parallel-pre-push/SKILL.md` e seus satélites, precedente interno de skill principal enxuta;
- entrada «Pré-push: reduzir dependência de interpretação em `.md` (opções B e C)» neste arquivo, pela preocupação comum com contratos espalhados;
- entrada «Catálogo semântico de operações em `xpz-builder`» neste arquivo, que pode criar novos satélites condicionais.

## Hipótese técnica: `Rows` para `Character` longo em layout `GxMultiForm` (WebPanel)

- **Importância** — baixa/média (conforto de geração de WebPanel). Medido na frente GamAuditoria (KB `FabricaBrasil18`, GX 18 U13, 2026-08-15/17): variável `Character(254)` em WebPanel com layout responsivo (`GxMultiForm`) renderiza como `textarea` de três linhas; `ControlType = Edit` nas propriedades da **variável** não converteu para input de uma linha.
- **Hipótese (não validada)**: a altura pode ser controlada por propriedade de **layout** no controle correspondente dentro do CDATA do `GxMultiForm` (candidata: `Rows=1`), em vez de propriedade da variável.
- **Ressalva obrigatória**: não empacotar objetos com essa propriedade até validação em fixture com `.cs` conferido e renderização visual confirmada. A propriedade `Rows` é candidata, não padrão confirmado; há riscos de nomenclatura/propriedade divergentes entre versões do GeneXus.
- **Rastreabilidade**: medição empírica na frente GamAuditoria (KB `FabricaBrasil18`, GX 18 U13, 2026-08-15/17); síntese documentada em `04-webpanel-familias-e-templates.md` (armadilha sem solução) e em `04b-ucw-gxcontroltype-reference.md` (seção «Hipótese técnica: `Rows` para `Character` longo em `GxMultiForm`»).
- **Frente futura sugerida**: fixture de WebPanel com Character longo testando `Rows=1` no layout + build com `.cs` conferido + renderização; se validado, promover a propriedade a regra operacional no `04b` e registrar o molde no `01e`.

## Ferramental: Diagnóstico de existência ativa de objeto na KB (`Test-GeneXusObjectExists.ps1` / Lacuna de verificação)

- **Importância** — média (segurança operacional e prevenção de erros em ferramentas e automações).
- **Problema identificado (2026-08-17, frente GamAuditoria)**: ausência de método direto e confiável para responder programmaticamente: *"este objeto ainda existe ativamente nesta KB?"*. Três tentativas investigadas falharam:
  1. *Tabelas `Entity` e `EntityVersion` no banco relacional SQL Server da KB (`GX_KB_<NomeDaKB>`)*: guardam histórico completo e registros túmulo de objetos excluídos, inviabilizando a filtragem direta de objetos ativos;
  2. *Tabela `OBJECT` no banco SQL Server da KB*: não contém o inventário ativo dos objetos de modelo da aplicação;
  3. *Arquivo `nav_objs.xml` do MSBuild*: reflete somente o escopo da última geração parcial realizada pelo MSBuild, omitindo objetos não compilados na rodada.
- **Proposta de frente futura**: desenvolvimento de ferramenta dedicada (`scripts/Test-GeneXusObjectExists.ps1`) baseada em introspecção segura do acervo exportado ou catálogo consolidado para verificar a existência e o estado ativo de um objeto antes de disparar automações de import/export/build.

## Três nomes de parâmetro para a mesma pasta do acervo (`-AcervoPath` / `-AcervoFolder` / `-CorpusFolder`)

- **Importância** — média (gap real com workaround trivial: quem chama consulta o `.SYNOPSIS` do script específico. Não há risco de dano — nenhum dos três nomes aceita a pasta errada em silêncio —, mas é atrito recorrente para agente e humano, e cada motor novo precisa escolher um lado sem critério documentado).
- **Maturidade** — ideia (o mapeamento está medido; falta decidir o nome vencedor, a política de alias retroativo e o recorte de quais consumidores migram).

**O que foi medido (2026-09-13, `grep -l` sobre `scripts/*.ps1`).** A pasta `ObjetosDaKbEmXml` é recebida por três nomes distintos, agrupados por família de uso:

| Nome | Arquivos que o citam | Família |
|---|---|---|
| `-AcervoPath` | 7 | empacotamento e drift — `Build-GeneXusImportFileEnvelope.ps1`, `New-XpzImportPackage.ps1`, `Test-GeneXusFrontAcervoDrift.ps1`, `GeneXusObjectTypeDriftSupport.ps1` e self-tests |
| `-AcervoFolder` | 5 | `Copy-GeneXusAcervoToFront.ps1` e self-tests; `New-XpzImportPackage.ps1` e `Test-GeneXusFrontAcervoDrift.ps1` aparecem nas duas listas (aceitam ambos) |
| `-CorpusFolder` | 9 | gates de análise — `Test-GeneXusBatchDependencyOrdering.ps1`, `Test-GeneXusTransactionWritability.ps1`, `Test-GeneXusNewWritableTargets.ps1`, `Test-GeneXusBCDependency.ps1`, `Test-GeneXusProcedureSubPattern.ps1`, `Test-GeneXusWorkWithWebApply.ps1`, `GeneXusTransactionWritabilitySupport.ps1` e paridade KbIntelligence |

As contagens são de **arquivos que mencionam o token**, não de parâmetros exclusivos — os dois motores que aceitam `-AcervoPath` e `-AcervoFolder` contam nas duas linhas.

**Como apareceu.** Revisão por pares do desenho de `Edit-GeneXusXmlBatchMetadata.ps1` (sessão de 2026-09-13). Um revisor apontou que o `-AcervoPath` proposto conflitava com `-CorpusFolder` «já em uso para o mesmo conceito»; a verificação confirmou o conflito e revelou que são **três** nomes, não dois. O desenho novo adotou `-AcervoPath` por pertencer à família de empacotamento/drift (é o nome que o `README.md` documenta para `New-XpzImportPackage.ps1` e `Build-GeneXusImportFileEnvelope.ps1`) e registrou a unificação aqui, em vez de resolvê-la de carona.

**Por que não foi resolvido na frente que o encontrou.** Unificar toca ~21 arquivos entre motores, self-tests e `Test-XpzParameterNamingContract.ps1`, mais a documentação das skills que citam cada nome. É frente própria; puxá-la para dentro de outra frente misturaria um refactor amplo com uma entrega funcional e dificultaria a revisão de ambas.

**Decisões em aberto.**

- Qual nome vence. `-AcervoPath` tem o respaldo do `README.md` e segue o padrão `-*Path` do contrato de nomenclatura; `-CorpusFolder` tem mais arquivos e é o vocabulário dos gates de análise, onde «corpus» descreve melhor o papel de referência somente-leitura.
- Se os nomes perdedores viram **alias permanente** (como `-ObjectNames` é sinônimo aceito de `-ObjectList`) ou se há janela de depreciação. Alias permanente é mais barato e não quebra wrapper local de pasta paralela.
- Se `Test-XpzParameterNamingContract.ps1` passa a travar o nome canônico — hoje ele não cobre este conceito.
- Se wrappers locais em pastas paralelas de KB precisam de passo de migração pela `xpz-kb-parallel-setup`.

**Relacionado.** `998-ideias-descartadas-e-porque.md` (entrada que descartou um orquestrador único de gates) cita justamente `-FrontFolder`+`-CorpusFolder` entre os «contratos heterogêneos» que tornaram aquele orquestrador caro — ou seja, a divergência já cobrou preço antes, num contexto diferente.

## Medir importação com `checksum=""` em KB de ensaio

- **Importância** — média (fecha com evidência uma questão que hoje se sustenta em `n=1`; enquanto não fechada, todo motor que edita XML da frente preserva `checksum` obsoleto e rebaixa o status do relatório por precaução).
- **Maturidade** — ideia (o experimento está desenhado; falta a KB de ensaio e a janela).

**Pergunta a responder.** O GeneXus aceita importar um objeto cujo `checksum` da tag raiz esteja **vazio** (`checksum=""`), e o que ele faz depois — recalcula, ignora ou recusa?

**Por que ela existe.** `Edit-GeneXusXmlBatchMetadata.ps1` preserva o `checksum` como está (intervalo nulo de mutação) e emite o status de máquina `checksumStale`. A única evidência real de que o checksum obsoleto não atrapalha é o caso CTe: 131 objetos importados com checksum desatualizado e importação bem-sucedida. Isso é **um** caminho observado com `n=1`, não uma regra do GeneXus. Zerar o campo troca um caminho medido por um não medido — por isso a recusa de zerar foi mantida (§14 do desenho), com a medição registrada aqui.

**Como medir.** Em KB de ensaio descartável: exportar um objeto, editar só o `checksum` para `""` na cópia da frente, importar, e registrar (a) se a importação passa, (b) qual valor o objeto fica tendo na KB depois, (c) se o `Test-GeneXusImportFileEnvelope.ps1` e o empacotamento aceitam o pacote. Repetir com o checksum **obsoleto** (o caminho de hoje) para ter os dois braços do mesmo experimento.

**Esta entrada NÃO é a entrada da task `CalculateChecksums`.** A entrada existente sobre `CalculateChecksums` / `AreObjectsEqual` (neste mesmo documento, seção sobre tasks MSBuild não documentadas) trata de **outra** pergunta: usar tasks do MSBuild para comparar o estado dos objetos **antes e depois** do import, com granularidade de conjunto. Aqui a pergunta é sobre o **valor do atributo no XML da frente** e o que a importação faz com ele. Um implementador futuro não deve marcar esta obrigação como cumprida pela outra: elas se cruzam no vocabulário («checksum») e divergem no objeto de medição.

**Relacionado.** `edit-genexus-xml-batch-metadata-design.md` §12 e §14; `Edit-GeneXusXmlBatchMetadata.ps1` (aviso `checksumStale` e status de máquina homônimo).

## Expor a composição do `lastUpdate` como função dot-sourceável do motor

- **Importância** — baixa (o workaround em produção funciona, é testado e o custo real medido é pequeno; a ganho é de desenho, não de desempenho).
- **Maturidade** — ideia (a forma da função está esboçada; falta decidir onde ela mora e quem migra).

**De onde vem a obrigação.** A §2.1 de `edit-genexus-xml-batch-metadata-design.md` fecha a discussão do baseline dizendo, literalmente, que expor a composição como função dot-sourceável do motor é «a saída limpa», que aquilo é **frente própria** e que deve ser **registrada em `999`**. Esta é a entrada que faltava.

**O que existe hoje.** `Get-GeneXusXpzLastUpdate.ps1` aceita **um** baseline e calcula `max(UtcNow + margem, baseline + margem)`. A D1 do desenho exige **três** termos (UtcNow, acervo, frente). Como o motor recebe **caminho** e não valor, `Edit-GeneXusXmlBatchMetadata.ps1` resolve quem vence entre acervo e frente, materializa um XML de baseline sintético em `-WorkDir` com a string do vencedor **verbatim** e chama o motor apontando para ele. O motor continua sendo a única fonte da fórmula, do formato e da leitura de `UtcNow` — que era o ponto —, mas o transporte de um valor que o chamador já tem em memória passa por um arquivo em disco.

**Correção da premissa do desenho (medida em 2026-09-14).** A «Nota de custo» da §2.1 afirma que um lote de 131 alvos gera «131 arquivos e **131 invocações de processo**». A segunda metade é **falsa**: `Get-NewGeneXusLastUpdateValueFromEngine` chama o motor com `& $enginePath`, que executa o `.ps1` no **mesmo processo** — PID do chamador idêntico ao PID dentro do script, 20 chamadas em 155 ms (~8 ms cada), ou cerca de 1 segundo para as 131. O que permanece verdadeiro é o custo em **disco**: 131 arquivos de baseline sintético por lote, inventariados e cobertos por `ARTIFACT_PATH_COLLISION`. Ou seja, a frente continua fazendo sentido por **higiene de desenho**, não por desempenho — e quem a pegar não deve herdar do desenho a ideia de que há um gargalo de processo a eliminar.

**Forma provável.** Extrair de `Get-GeneXusXpzLastUpdate.ps1` uma função `Get-GeneXusComposedLastUpdate` em suporte dot-sourceável, recebendo **valores** (zero ou mais baselines já lidos) e devolvendo o carimbo formatado; o script passa a ser um invólucro fino sobre ela, preservando a superfície atual. O chamador em lote deixa de materializar o sintético e passa a compor em memória.

**Decisões em aberto.** Onde a função mora (`GeneXusXmlSurgicalEditSupport.ps1` já é o suporte que hospeda `Get-NewGeneXusLastUpdateValueFromEngine`, mas o dono da fórmula é o motor); se `Get-GeneXusXpzLastUpdate.ps1` passa a aceitar mais de um `-BaselineXmlPath` como caminho alternativo; e quem migra além do motor em lote (`Set-GeneXusXmlLastUpdate.ps1` e `Add-GeneXusButton.ps1` seguem com um baseline só, e não precisam da composição).

**Relacionado.** `edit-genexus-xml-batch-metadata-design.md` §2.1 e a nota aditiva de estado no topo do mesmo documento; `Edit-GeneXusXmlBatchMetadata.ps1` (o baseline sintético é a quarta classe de artefato do `-WorkDir`).

**Distinção funcional (2026-10-05).** [lastUpdate em edições sucessivas e preservação do formato no consumidor](#xpz-relato-20261005-datas) registra o acúmulo da margem pelo próprio arquivo e a hipótese de transformação de formato pelo consumidor. É frente de correção/investigação, não apenas higiene de transporte; não depende desta extração de função e não altera sua importância baixa nem a medição de custo acima.

## Motor cirúrgico — `-LineNumber`/`-ExpectedLineText` e o switch `-NormalizeAnchorEol`

- **Importância** — baixa (a âncora literal cobre os casos reais; a linha simplificaria o chamador, mas o motor já devolve diagnóstico suficiente).
- **Maturidade** — ideia (direção identificada; decisões de design em aberto).

**O que ficou de fora da v6.** A especificação congelada (`edit-genexus-xml-surgical-design.md` §1/§3.8) retirou do escopo da correção dois recursos anteriores: `-LineNumber`/`-ExpectedLineText` e o switch `-NormalizeAnchorEol`.

**Gaps conhecidos do `-LineNumber`.** A resolução de linha do `Search-GeneXusXmlSourceBlock.ps1` distingue `xmlLine` (linha no XML materializado) de `blockLine` (linha dentro do `Source`/`CDATA`) — ver `Search-GeneXusXmlSourceBlock.ps1:211-212`. Um parâmetro de linha no cirúrgico teria de escolher entre as duas e, a cada patch, **reindexar** as linhas posteriores. Sem essa reindexação, uma sequência de edições por linha trabalha sobre coordenadas velhas e grava no lugar errado.

**EOL do Replacement:** decisão fechada em 2026-09-29. Um `Replacement` de quebra divergente passa a ser erro `29 REPLACEMENT_EOL_MISMATCH`, sem switch de exceção. Detalhe em `historico/IdeiasImplementadas_202609.md`. A tensão com `-NormalizeAnchorEol` segue aberta.

**Tensão ainda aberta do switch `-NormalizeAnchorEol`.** O motor segue **não** normalizando EOL por desenho; o irmão em lote recusa EOL misto (`EOL_MIXED`) e payload com CR solto (`PAYLOAD_EOL_INVALID`). Se algum dia entrar um switch de normalização no cirúrgico, ele contradiria a proibição de normalização silenciosa do irmão e teria de decidir entre normalizar o `Replacement`, recusar, ou apenas reportar. (O `-LineNumber`/`-ExpectedLineText` continua aberto no mesmo verbete.)

**Relacionado.** `edit-genexus-xml-surgical-design.md` §1/§3.8; `scripts/Search-GeneXusXmlSourceBlock.ps1`; `edit-genexus-xml-batch-metadata-design.md` §5.0; `scripts/Edit-GeneXusXmlSurgical.ps1`.

**Relação com o relato de 2026-10-05.** [Entrada por arquivos no editor cirúrgico e orientação de contratos JSON](historico/IdeiasImplementadas_202610.md#entrada-por-arquivos-no-editor-cirúrgico-e-orientação-de-contratos-json) foi implementada em 2026-10-11 com `-AnchorPath`/`-ReplacementPath`. Arquivo de entrada não implica normalização: preservar a recusa de quebra divergente e as decisões deste verbete. Coordenadas por linha continuam fora do recorte daquela extensão.

## Modo lote por manifesto para `Source`/`Rules` (análogo ao lote de metadados)

- **Importância** — média (gap real: editar N trechos **distintos** de um `Source` grande hoje volta ao script ad-hoc ou a N chamadas do cirúrgico com reindexação manual entre elas).
- **Maturidade** — ideia (direção ancorada no motor de manifesto existente; decisões de design em aberto).

**O que é.** Um modo lote, dirigido por manifesto, que aplique **N edições textuais distintas** de `Source`/`Rules` na mesma rodada — cada operação com a própria âncora, o próprio `Replacement` e (idealmente) a própria precondição —, com **dry-run cumulativo** (o plano mostra o efeito das edições na ordem) e **apply tudo-ou-nada** com rollback. O caso motivador foi **~30 trocas diferentes, classificadas uma a uma, num único `Source` grande**; um conjunto de arquivos é extensão possível, mas não o núcleo. Não confundir com "o mesmo delta aplicado a muitos XMLs": isso seria o mesmo `Replace` repetido, não o problema que originou a ideia.

**Por que não reusar o manifesto de metadados.** O `Kind=xpz-batch-metadata-manifest` é contrato fechado de `setDocumentation`/`setParent`/`renameDomain`; reusá-lo para conteúdo misturaria vocabulários e quebraria consumidores. Um modo novo precisa de **`Kind`/`SchemaVersion` próprios** (e da própria tabela de códigos).

**Por que a atomicidade/reindexação é o ponto, não a conveniência.** No mesmo arquivo, cada mutação **desloca os intervalos** das seguintes: aplicar as N trocas exige recalcular posições a cada passo (é o que a pós-condição por mutação do cirúrgico já faz para uma chamada) e o dry-run precisa acumular na ordem. Num conjunto de arquivos, exige journal + `.bak` + rollback em ordem inversa, como o irmão de metadados. A classificação prévia — quais das ~30 trocas são de **conteúdo** e quais são de **metadado** — decide o que entra neste manifesto e o que entra no `Kind=xpz-batch-metadata-manifest`.

**Decisões em aberto.** Escopo do delta (só `Replace`? `InsertAfter`?); se a declaração por operação carrega precondição (`expected`) como o irmão; se o modo compõe com o lote de metadados no mesmo manifesto ou em rodada separada; e onde mora o motor (script próprio × ampliar `Edit-GeneXusXmlBatchMetadata.ps1`).

**Relacionado.** `edit-genexus-xml-batch-metadata-design.md`; `scripts/Edit-GeneXusXmlBatchMetadata.ps1`; `scripts/GeneXusXmlBatchMetadataSupport.ps1`; `edit-genexus-xml-surgical-design.md`.

**Evidência adicional (2026-10-05).** O relato B2 acrescenta atrito com strings multilinha e scripts envoltórios por frente; ver [Entrada por arquivos no editor cirúrgico e orientação de contratos JSON](historico/IdeiasImplementadas_202610.md#entrada-por-arquivos-no-editor-cirúrgico-e-orientação-de-contratos-json), implementada em 2026-10-11. A extensão mínima por arquivos não oferece múltiplas edições atômicas; atomicidade, manifesto e reindexação permanecem nesta frente, sem duplicação de implementação.

## JSONC do OpenCode — biblioteca única e migração dos consumidores

- **Importância** — baixa (os motores JSONC atuais têm limites conhecidos — busca de chave cega a comentário; `ConvertFrom-JsoncText` com regex não string-safe —, mas o «bug vivo» da linha 252 **não se reproduziu** no pwsh 7.6.6; ver «Hipótese» abaixo).
- **Maturidade** — desenho pronto (origem: F1-pre do `xpz-mcp-integrations-setup`, retirado daquela frente na v22; texto preservado em `xpz-mcp-integrations-design.md`, **Anexo B.3**); falta conferir o comportamento no pwsh 7.4, reavaliar a motivação, revisar e executar.

**O que é.** Criar uma biblioteca única (`OpenCodeJsoncSupport.ps1`, a criar) com *localizador estrutural* — tokenizador, busca por caminho estrutural, operações sobre spans que nunca recaem em comentário/string, preservação de encoding/BOM/EOL — e migrar os consumidores: `Install-OpenCodeReviewerRoAgent.ps1` (`Find-JsoncMatchingBrace`/`Find-JsoncKeyValueSpan`), `OpenCodeReviewerRoGuard.ps1` (`ConvertFrom-Jsonc`), `Build-LlmDelegateCapabilityManifest.ps1` (`ConvertFrom-JsoncText`, regex não string-safe) e o consumidor `xpz-mcp-integrations-setup` (a v1 reusa o mecanismo existente; a biblioteca única migraria esse consumidor junto).

**Estado do Guard (atualizado 2026-11-13).** O `ConvertFrom-Jsonc` atual **não** é só «remover comentários e delegar ao `ConvertFrom-Json`»: além disso, rejeita chave duplicada/ambígua via `JsonDocument` + `HashSet` (o adaptador MCP mapeia isso para `entrada_quebrada`). O `ConvertFrom-Json` nativo do pwsh 7.6 ainda aceitaria o último valor sem erro — a skill MCP **não** passa só por esse caminho.

**Hipótese — refutada no 7.6 (2026-10-03; trecho histórico).** A suspeita era que a inserção do `reviewer-ro` (`Install-OpenCodeReviewerRoAgent.ps1:235`) deixasse vírgula final rejeitada pela validação (`:252`). Teste: no pwsh 7.6.6, `ConvertFrom-Json` aceita vírgula final (`'{"agent":{"r":{"x":1},},}'` parseia). A observação antiga de que «chave duplicada é aceita sem erro» referia-se ao `ConvertFrom-Json` nativo / comportamento pré-detecção do Guard; **não** descreve o `ConvertFrom-Jsonc` corrente. Falta conferir o 7.4 (mínimo do repositório) para a parte da vírgula final antes de descartar de vez.

**Por que separado.** Melhoria legítima do pacote, mas maior que a integração do Jev; mantê-la como pré-requisito bloqueava a entrega por um defeito anterior e independente.

**Relacionado.** `xpz-mcp-integrations-design.md` (Anexo B.3 e A.3); `xpz-llm-delegate/SKILL.md` (dono-doc dos motores JSONC); histórico da skill implementada em `historico/IdeiasImplementadas_202611.md`.

## Pré-requisito Python — dispatch explícito de `-Operation`

- **Importância** — baixa (as três operações aceitas são mapeadas corretamente hoje; o risco é uma opção futura cair no `else` e receber silenciosamente a mensagem de gravabilidade).
- **Maturidade** — pronta para implementar (o comportamento esperado está definido: dispatch explícito, erro para operação sem mensagem e cobertura do valor padrão).

`Get-GeneXusPythonPrerequisiteErrorMessage` em `scripts/GeneXusPythonPrerequisite.ps1` aceita `index-rebuild`, `extractor-signature` e `transaction-writability`, com `index-rebuild` como padrão. O `else` atual representa implicitamente `transaction-writability`; se uma operação for adicionada ao `ValidateSet` sem ramo próprio, ela herdará a mensagem errada. `Test-GeneXusKbIntelligenceExtractorSignatureSelfTest.ps1` verifica as três opções explícitas, mas não confirma que omitir `-Operation` preserva a mensagem de rebuild.

**Melhoria pendente.** Tornar os três casos explícitos e falhar se uma operação aceita não tiver mensagem mapeada; acrescentar ao self-test a equivalência entre a chamada sem parâmetro e `-Operation 'index-rebuild'`. Não é defeito atual nem bloqueio de uso.

**Relacionado.** `scripts/GeneXusPythonPrerequisite.ps1`; `scripts/Test-GeneXusKbIntelligenceExtractorSignatureSelfTest.ps1`; `scripts/README-kb-intelligence.md`.

## Política de local dos documentos de desenho/plano da raiz (revisão de organização)

- **Importância** — baixa-média (atrito de navegação; não há dano — nenhum desses docs é fonte normativa executável e quase todos são citados por `09`/`CHANGELOG`/scripts, então mexer neles pode quebrar referências).
- **Maturidade** — ideia (decisão parcial em 2026-12-27: planos de melhoria ativos ficam em `planos-de-melhoria/`; planos concluídos, rejeitados ou cancelados vão para `historico/<frente>/`. Continua aberta a classificação individual dos demais documentos de desenho/plano/checklist da raiz).

**Contexto medido (2026-10-12).** A raiz mantém, rastreados no Git, ao menos 10 documentos de desenho/plano/checklist por frente — `claude-code-pretooluse-auto-allow-design.md`, `claude-code-pretooluse-daemon-design.md`, `claude-code-pretooluse-implementacao-v1-plan.md`, `edit-genexus-xml-surgical-design.md`, `edit-genexus-xml-batch-metadata-design.md`, `java-tomcat-fase3-replano.md`, `java-tomcat-fase3-checklist-implementacao.md`, `java-tomcat-paridade-gerador-design.md`, `opencode-reviewer-ro-least-privilege-design.md`, `xpz-mcp-integrations-design.md`, `wrapper-help-surface-deteccao-plan.md` — além de outros sem esse sufixo no nome (`java-tomcat-pos-v1-frentes-futuras.md`, `evidence-catalog-java-tomcat.md`). A maioria é **referenciada** (5–10 refs) pelo `09-inventario-e-rastreabilidade-publica.md` (como «Dono:»), pelo `CHANGELOG.md`, pelo próprio `999` e por scripts; o `README.md` admite explicitamente «documentação operacional complementar de frentes ativas» na raiz. Dois subgrupos destoam por idade/fraca referência: os `java-tomcat-*` (último commit 2026-07) e `xpz-mcp-integrations-design.md` (1 única referência, o `999`). <!-- backend-parity: ignore -->

**Primeira revisão individual:** [`claude-code-pretooluse-auto-allow-design.md`](claude-code-pretooluse-auto-allow-design.md). Separar o contrato de design vigente, o acompanhamento de fases/estado operacional e os registros históricos; mapear os consumidores e as referências de cada parte; então propor se o conteúdo deve ser dividido e o destino de cada parcela. Essa análise, por si só, não autoriza editar ou mover o documento.

**O que revisar.** A regra de planos de melhoria está decidida: frentes abertas ficam em `planos-de-melhoria/`; planos encerrados são arquivados em `historico/<frente>/`, com o contrato normativo permanecendo no dono ativo. Resta classificar os outros documentos listados — designs normativos, checklists, registros de evidência e propostas — **um por vez**, considerando estado, autoridade, referências e destino adequado. Atualizar os ponteiros de `09`/`CHANGELOG` e obter aprovação para cada mudança; nunca mover em lote. A decisão parcial e o ciclo dos planos estão em `AGENTS.md` e `planos-de-melhoria/AGENTS.md`. Motivação de origem: sensação de documento «largado indevidamente» na raiz, não confirmada como abandono (quase todos são referenciados).

**Relacionado.** `README.md` («documentação operacional complementar de frentes ativas»); `09-inventario-e-rastreabilidade-publica.md`; `CHANGELOG.md`; `AGENTS.md`.

## Combo em `Attribute` de `Transaction` — medido (KB de teste, 2026-10-16)

- **Importância** — baixa (registro de um caso medido; não muda a regra operacional).
- **Maturidade** — medido; resta **não medido** o efeito específico na coluna da Selection.

**Medido (KB `wsEducacaoSpTeste`, GX18, 2026-10-16, navegador).**
- `ControlType = Combo Box` num `Attribute` de `Transaction` + `AddItem` no `Event Start`: **lista as opções**, persiste no Insert e **mostra o valor atual no UPD** (não fica vazio). Os ciclos anteriores que davam "vazio" eram artefato de harness (`selectOption` que não commitava); a seleção por teclado confirmou.
- `ControlType` é propriedade do `Attribute` e **propaga a todos os usos**: a chave da própria transação passou a renderizar como combo (vazio sem `AddItem`). **Não medido:** o efeito específico na coluna da Selection.
- `ControlType = Dynamic Combo Box` num `Attribute` de `Transaction` **falha no import**: `A value is required for the property 'ItemDescriptions'`; suprir pelo XML do atributo não resolve (é propriedade do controle/form). No acervo, `Dynamic Combo Box` só aparece em **variáveis de WebPanel** (`ControlItemDescription=att:NN` via `PATTERN_ELEMENT_CUSTOM_PROPERTIES`). **Não** é "Dynamic não funciona"; é limitação no nível de Attribute em Transaction.
- `AddItem("1", …)` em atributo numérico → `spc0023`; `For each <tabela>` no `Event Start` → `src0013` — ambos na tabela atômica do `02`.
- O caso `Edit` + `Prompt` (P-053, 2026-06-20) permanece como **solução para filtro por prompt** — não porque o combo falhe.

**Limite de conclusão.** `Dynamic Combo Box` continua válido (em variável de WebPanel). Não generalizar o comportamento do UPD/timing sem reproduzir no caso concreto; a coluna da Selection não foi medida.

**Relacionado.** `02-regras-operacionais-e-runtime.md` (tabela atômica: `spc0023`, `src0013`, `src0229` e `src0294`).

## Gate de enumeração de backends: unidade lógica que menciona tratamento especial gera falso positivo recorrente (2026-10-17)

- **Importância** — baixa (ruído de revisão, não gap de conteúdo).
- **Maturidade** — heurísticas específicas pendentes; a recorrência do caso motivador já está coberta pela triagem versionada, com decisão registrada em 2026-10-19 no cadastro `scripts/PrePushEnumerationTriage.json`.

**O que é.** `scripts/Test-PrePushBackendEnumerationParity.ps1` (aviso `BACKEND_ENUMERATION_SUBSET`) dispara quando uma unidade lógica de Markdown — por exemplo, um parágrafo ou item de lista — contém menções a 2 ou mais backends sem citar todos os 6. As linhas da unidade são combinadas antes da detecção, então menções em frases diferentes da mesma unidade podem gerar um único candidato. O scanner não distingue uma enumeração de conjunto de uma unidade que apenas trata um caso especial. Caso motivador: a entrada `Invoke-LlmDelegatePanelDispatch.ps1` na seção `### Harness de disparo do painel` de `xpz-llm-delegate/SKILL.md`, cuja unidade cita `claude-code` (tratamento do Claude Code no painel) e `codex` (nome do diretório `xpz-llm-panel-codex`). Sem uma decisão semântica e entrada exata no cadastro versionado, o aviso permanece candidato para veredito em cada rodada.

**Direção proposta.** As duas heurísticas específicas seguem pendentes: (a) reconhecer como exceção o padrão de caminho de diretório por backend (ex.: `xpz-llm-panel-<backend>`); (b) reconhecer unidades que tratam um backend por nome próprio de adapter (ex.: `Invoke-ClaudeCodeAsync.ps1`). Antes de implementar qualquer heurística, medir falso negativo para confirmar que ela não esconde enumerações incompletas. A triagem versionada geral resolve apenas a recorrência após uma decisão semântica registrada; não classifica unidades automaticamente.

**Alternativa descartada por ora.** Marcador `<!-- backend-parity: ignore -->` na linha afetada: o `13` reserva esse marcador para conteúdo fechado, e este trecho é contrato vivo.

**Relacionado.** `scripts/Test-PrePushBackendEnumerationParity.ps1`; `13-revisao-pre-push.md` (uso do marcador e triagem de enumerações); `xpz-llm-delegate/SKILL.md`, seção `### Harness de disparo do painel`, entrada `Invoke-LlmDelegatePanelDispatch.ps1`.

**Adendo — triagem versionada geral (2026-10-18), atualizado em 2026-10-19.** O orquestrador lê `scripts/PrePushEnumerationTriage.json` sob o `RootPath` e projeta candidatos por âncora `(code, file, unitHash)` e conjunto de membros; `live-contract` expira quando o conjunto canônico muda. O cadastro começou vazio, mas recebeu decisões semânticas posteriores em `296e11c`, inclusive a unidade do dispatcher que motivou este item. A reconciliação das 18 candidatas da medição inicial está em `13-revisao-pre-push.md`, «Medição inicial e triagem posterior»; esse total histórico não representa candidatas atuais sem decisão. O cadastro e a varredura completa determinam quais decisões continuam aplicáveis. A avaliação das duas heurísticas específicas segue pendente; não depende de repetir o julgamento das âncoras cuja triagem permanece válida.

## Paralelismo no rebuild do índice SQLite (`Build-KbIntelligenceIndex`)

- **Importância** — média (rebuild sequencial atrasa sync/triagem em KB grande; contorno = esperar o processo single-thread).
- **Maturidade** — pesquisa feita (medição de 2026-10-23 fechou o pool imediato; o resíduo abaixo continua aberto).

**O que é.** Reduzir o tempo de rebuild de `kb-intelligence.sqlite` em `scripts/Build-KbIntelligenceIndex.py`. O pedido original era paralelismo de processador na varredura e na extração. A medição apontou outro gargalo primeiro.

**Medição de 2026-10-23, máquina ociosa, KB de referência grande.** Números de sessão, não benchmark versionado. A passagem fria de inventário gastou cerca de 105 s de relógio e cerca de 10 s de CPU; a segunda passagem, quente, cerca de 5 s. Leituras frias em paralelo não foram medidas, então não há teto de CPU estabelecido para o inventário. `extract_evidence`, antes do casador novo, gastou cerca de 55 s, dos quais cerca de 45 s eram o casamento da alternância gigante de nomes (cerca de 319 mil linhas de Source e cerca de 25 mil acertos). O casador por token e `lower()` fez o mesmo conjunto de acertos em cerca de 1,1 s. A escrita SQLite ficou em cerca de 1,5 s. Os cerca de 21 s atribuídos à gravabilidade são a reconstrução do modelo (Attribute, Table, Transaction e SubTypeGroup) dentro de `write_index`, por `insert_corpus_writability` chamando `build_corpus_writability`, não a escrita. Um pool de 4, 8 e 16 workers sobre o casador antigo baixou `extract_evidence` para cerca de 16 s, 11 s e 8,8 s; 8 workers foi o joelho daquele casador antigo. Depois do casador experimental, `extract_evidence` serial ficou em cerca de 9,8 s. Esse serial novo não se compara com os 11 s do pool antigo.

**Recorte já feito (commit `6368048`).** Quando todos os nomes são identificadores ASCII (`[A-Za-z_][A-Za-z0-9_]*`), o texto passado a `finditer` usa token e `lower()`. Se esse texto contém U+0130, U+0131, U+017F ou U+212A, ele volta inteiro à alternância com `re.IGNORECASE`, compilada na primeira vez. `EXTRACTOR_SIGNATURE_VERSION` permanece `"16"` porque a evidência continua a da alternância já publicada. O hash muda e as pastas paralelas pedem rebuild. Isso não é paralelismo.

**Resíduo explicitamente aberto.** Pool de processos só depois de uma leitura por arquivo que alimente todos os extratores. Paralelizar só `extract_evidence` congelaria releituras do mesmo arquivo. A escrita SQLite permanece serial com a medição atual. Içar `build_corpus_writability` para fora de `write_index` é outra frente, se alguém a abrir. A passagem fria do inventário não está caracterizada como limite de CPU.

**Urgência e retomada.** Não urgente. Registrada em 2026-10-17 a pedido humano. Retomar o pool quando uma leitura única por arquivo existir e a CPU da extração ainda sobrar.

**Arquivos candidatos do resíduo.** `scripts/Build-KbIntelligenceIndex.py`. O wrapper `scripts/Build-KbIntelligenceIndex.ps1` e as skills `xpz-sync` e `xpz-index-triage` só entram se o contrato de invocação mudar.

**Relacionado.** `scripts/README-kb-intelligence.md`; `CHANGELOG.md` (Unreleased, casador de chamada direta, 2026-10-23); entrada «Pré-requisito Python — dispatch explícito de `-Operation`» (mesmo eixo KbIntelligence, frente distinta).

**Adendo — atualização incremental por arquivo alterado (2026-12-30).** Em medição real de sincronização incremental (KB com ~17,7 mil objetos e apenas 2 XMLs alterados), o rebuild completo de `kb-intelligence.sqlite` levou **~137s a ~168s** (63%–70% do tempo total de `3m18s`–`4m25s`), mesmo depois de otimizar a listagem inicial. Ideia para estudo na sessão que cuidar do índice: além de paralelismo/leitura única, avaliar **atualização incremental do SQLite apenas para os arquivos XML efetivamente criados/alterados/removidos** (preservando os invariantes de `extractor_signature`, máscara de `Source`, gravabilidade e consistência referencial com quem usa / quem é usado, com fallback para rebuild completo quando assinatura ou schema mudarem). Não implementar antes de desenhar e provar paridade exata contra rebuild completo.

## Dados vazios GeneXus no PostgreSQL — repensar antes de implementar

- **Importância** — média (consultas de diagnóstico com `NULL` manual geram contagens erradas e levam a conclusões erradas sobre o banco).
- **Maturidade** — ideia (o fato está observado; o local e a forma de documentar estão em aberto).

**O que é.** Nos bancos PostgreSQL de KBs GeneXus, um atributo `Date` "vazio" para o GeneXus costuma ficar gravado como `0001-01-01`, e não como `NULL`. `NULL` aparece só em parte das linhas. O `IsEmpty()` do código GeneXus cobre os dois casos, mas SQL escrito à mão não.

**Caso observado.** Uma contagem de registros "com data preenchida" (`coluna is not null`) apontou 5.470 registros, quando 5.469 eram a data sentinela `0001-01-01` e só um tinha data real. O número errado foi reportado antes de a distribuição ser olhada.

**O que está em aberto antes de implementar.**
- Onde documentar: em `02` (regras operacionais), em `xpz-builder`, em uma seção de diagnóstico de dados ou em outro arquivo. Não é óbvio, e a escolha deve considerar quem consulta.
- Forma da regra de diagnóstico: `coluna is null or coluna = '0001-01-01'`, com a observação de que o valor sentinela pode variar por banco. Confirmar esse ponto antes de escrever como regra.
- Antes de afirmar qualquer contagem baseada em data, olhar a distribuição (nulo, sentinela, data real).
- Não citar nomes de bancos de clientes nem de KBs específicas; o exemplo deve ficar sanitizado.

**Relacionado.** Regras de nulabilidade do GeneXus (`IsEmpty` × `IsNull`, em `DECISOES-ARQUITETURA-DA-KB.md` da pasta paralela); `02` (regras operacionais).

## Gate de envelope e drift aceitam `lastUpdate` fora do formato ISO

- **Importância** — alta: um `lastUpdate` mal formatado pode chegar a uma importação com aparência de pacote apto. O efeito real na importação não foi testado.
- **Maturidade** — ideia (falta decidir a severidade depois de teste em KB de ensaio).

**Contexto.** Registrado em 2026-10-25, na frente de menu lateral (pacote `MenuColetaHead`, rodada 01). Ao regravar o `lastUpdate` a partir de um valor que tinha passado por `ConvertFrom-Json`, o valor virou `DateTime` e foi gravado como `10/25/2026 11:48:14`, em vez de `2026-10-25T11:48:14.0000000Z`. O pacote foi gerado assim e o `Test-GeneXusImportFileEnvelope.ps1` retornou `apto para prosseguir`. O problema foi visto na leitura manual do XML. O pacote não foi importado: foi regenerado e o anterior foi removido.

**Estado observado (leitura do código).**
- `scripts/Test-GeneXusImportFileEnvelope.ps1` não lê `lastUpdate` em nenhum ponto. Não há check de formato.
- `scripts/Test-GeneXusFrontAcervoDrift.ps1`, função que lê o `lastUpdate` (linha ~95): usa `[DateTimeOffset]::TryParse` com `InvariantCulture` e `AssumeUniversal`. Por isso aceita `10/25/2026 11:48:14`. Quando não consegue ler, emite só `warn lastupdate-unparseable` (linha ~868), sem bloquear.

**Efeito.** Um `lastUpdate` mal formatado passa pelo envelope e pelo drift como válido. Não foi testado como o GeneXus trata esse valor. O risco de o objeto ser ignorado na importação (padrão de `lastUpdate` velho descrito em `xpz-msbuild-import-export`) é hipótese, não observação.

**Ideia de solução.**
1. Envelope: validar o `lastUpdate` de todo `<Object>` e `<Attribute>` contra o formato canônico `yyyy-MM-ddTHH:mm:ss.fffffffZ`, com regex estrita. Fora do formato, `não apto para prosseguir`, com motivo nominal (`lastupdate-invalid-format:<tipo>:<nome>`).
2. Drift: trocar o `TryParse` permissivo por `ParseExact` com o formato canônico. Valor não parseável passa a bloquear, em vez de emitir warn.
3. Self-test com duas fixtures: um pacote com `lastUpdate` canônico, que deve passar, e outro com a forma `MM/dd/yyyy HH:mm:ss`, que deve ser bloqueado.
4. Lado do agente: não regravar `lastUpdate` a partir de objeto já convertido por `ConvertFrom-Json`, que converte para `DateTime` sem aviso. Usar o helper de timestamp da base (`Get-GeneXusXpzLastUpdate.ps1`) ou leitura do texto bruto.

**Decisões em aberto.**
- Como o GeneXus importa um `lastUpdate` mal formatado. Testar em KB de ensaio antes de definir a severidade do bloqueio.
- Se o bloqueio fica só no envelope ou também no empacotamento (`New-XpzImportPackage`, gate 9-FD).

**Retomada.** Depois do teste de importação em KB de ensaio. Nenhuma ação automática.

## Allowlist de permissões com curinga antes de opções — higiene local

- **Importância** — alta (gate humano de aprovação pode ser contornado na máquina do operador).
- **Maturidade** — aberta; correção só na configuração local do cliente de agente, sem código novo neste repositório.

**Resumo público.** Em 2026-11-09, durante coleta de dados de uma frente MCP, o cliente avisou regras de allowlist com curinga **antes** de opções (aprovação automática ampla demais). É **configuração local**, não vulnerabilidade deste repositório — não cabe issue pública nem `SECURITY.md`; a correção é auditar/restringir a allowlist no cliente (evitar curingas que atravessem opções ou interpretadores; restringir `Edit` a repositórios nomeados).

**Inventário detalhado de padrões.** Fora deste repositório público (acompanhamento local do mantenedor), para não versionar um mapa de bypass útil a terceiros.

**Relacionado.** Sem vínculo com `xpz-mcp-integrations-setup`; o achado apareceu naquela frente e vale por si.

## Revisor opencode e `PWD` do ambiente — pendências após a correção de 2026-11-14

- **Medir Copilot CLI e Gemini CLI sob `PWD` divergente:** os adapters lançam com `-WorkingDirectory`, mas o CLI pode preferir `PWD`, como o `opencode run` 2.2.7. Repetir o A/B com marcadores sintéticos antes de afirmar contenção desses backends.
- **Pós-check dos caminhos de `tool_use` como defesa independente:** conferir, no stream do `opencode run`, que todo caminho lido fica dentro do diretório validado, sem depender da regra do CLI para escolher o diretório de projeto.

**Origem:** frente de 2026-11-14 (plano v4 congelado após 3 rodadas de revisão por pares); evidência e decisão na nota de 2026-11-14 do D4 em `opencode-reviewer-ro-least-privilege-design.md` e em `xpz-llm-delegate/SKILL.md`, «LIMITE CONHECIDO — `opencode run` usa o `PWD` do ambiente».

## Lançadores de outras skills com `Start-Process -ArgumentList` em array — 2026-11-28

- **Importância** — média (o mesmo defeito de citação da frente de 2026-11-28: valor com espaço vira vários argumentos. Hoje, nesta máquina, os caminhos desses runners não têm espaço, então o dano é latente).
- **Maturidade** — ideia (falta triagem por lançador: os casos listados são `Invoke-Copilot.ps1` (linha 107) e `Invoke-Gemini.ps1` (linha 105), com `$runner` e `$req.FullName` sem citação; `Invoke-GeneXusForAgentsSetupSafe.ps1` (função `Invoke-Gx4aSetup`), que repassa `$args` cru; e `Test-XpzSyncCrossFlowCollisionSelfTest.ps1` (linha 50)). A varredura AST do repositório achou cerca de 45 `Start-Process -ArgumentList` fora dos lançadores MSBuild; muitos usam literais sem espaço ou já citam, então não são todos defeito.
- **Direção.** Usar o helper `ConvertTo-GeneXusProcessArgumentLine` (em `GeneXusMsBuildWatcherSupport.ps1`) onde o valor vem de caminho do usuário, e reaproveitar a guarda AST da frente (`Test-StartGeneXusKbBuildDetachedContract.ps1`) com lista de exceções documentada, para impedir crescimento.
- **Relacionado.** `Start-OpenCodeJob.ps1` já tem `ConvertTo-OpenCodeRunnerQuotedArg` (dobra barras finais, não escapa aspas internas): candidata a consolidação com o helper. Frente de origem: plano v5 de `xpz-msbuild-build`.
- **Triagem ampliada (2026-11-28, após a pré-push da frente de citação).** Além dos casos acima, a busca em `scripts/` achou array cru com valor que pode vir do usuário: `Invoke-Codex.ps1` (linha 242; `$arguments` leva `-C $Cd`, `-p $Profile` e `-m $Model`); `Start-CodexJob.ps1` (linha 146; `$cxArgs` leva `-C $Cd` e `-p $Profile`); `Invoke-LlmDelegatePanelDispatch.ps1` (linha 1703, `$argList` com `-ManuscriptPath`, `-ReviewersJson`, `-TempDir` e os opcionais `-Cd`, `-ParallelKbRoot` etc.; linha 689, `$prepArgList` com `-ManuscriptPath` e `-TempDir`). Não testado em runtime: valor com espaço vira vários argumentos. `Start-OpenCodeJob.ps1` cita os argumentos do runner (linhas 198–205), mas a linha 180 passa `$OpenCodeArgs` cru: triagem pendente. Ainda sem triagem: `Invoke-ClaudeCode.ps1`, `Invoke-ClaudeCodeAsync.ps1` e `Invoke-OpenCode.ps1`.

## Token consultivo para .ps1 fora de lugar (INVENTORY_LOCATION_ADVISORY) — 2026-11-28

- **Importância** — baixa a média (launchers criados em `Temp` da skill ou da pasta paralela, que a prevenção de documentação não cobre).
- **Maturidade** — ideia. Saiu da frente de pasta da rodada (plano v10) por sobre-engenharia: token novo, lista de rótulos, self-test e regra de inventário.
- **Direção.** Aviso consultivo, fora do regex de travamento do setup, que liste `<ParallelKbRoot>\Temp\*.ps1` (não recursivo, sem diferenciar caixa e com as duas barras). Não olhar conteúdo de wrappers em `scripts/`. Antes de implementar, registrar o rótulo na lista de `SKILL.md` do inventário.

## Incluir Copilot e Grok na checagem de instruções globais (passo 9) — 2026-12-03

- **Importância** — baixa. O registro de skills funciona sem isso; a lacuna é só na checagem de instruções globais.
- **Maturidade** — ideia. Dados coletados em 2026-12-03: o changelog do Copilot CLI 1.0.80 cita `AGENTS.md` entre as instruções que expande; existe `~/.copilot/AGENTS.md` neste computador, que só aponta para `~/.codex/AGENTS.md`. Grok: nenhum local de instruções globais verificado no repositório nem em `~/.grok`.
- **Direção.** Copilot: incluir `~/.copilot/AGENTS.md` no contrato de `Test-XpzGlobalInstructions.ps1` e no passo 9 da `xpz-skills-setup`, com regra para a nota que aponta para o Codex. Grok: abrir somente quando houver caminho de instruções confirmado pela documentação oficial. Até lá, o passo 9 declara Grok e Copilot fora da checagem.

## Avaliar viabilidade de `Invoke-GeneXusDbImpact.ps1` e `Invoke-GeneXusDbReorg.ps1` — 2026-12-23

- **Importância** — baixa a média (melhoria operacional opcional; hoje mudanças com reorg seguem pela IDE quando se deseja revisar o SQL antes de aplicar).
- **Maturidade** — ideia (já especificados como `a implementar` em `xpz-msbuild-build/SKILL.md`, seções `Invoke-GeneXusDbImpact.ps1` e `Invoke-GeneXusDbReorg.ps1`, sem nenhum `.ps1` em `scripts/` até o momento; não constam em `998-ideias-descartadas-e-porque.md`).
- **Contexto.** Quando uma alteração exige reorg, o `BuildAll` headless ou para antes da reorg (sem expor o SQL) ou já executa tudo com `-AllowReorg`. Os dois scripts permitiriam gerar/revisar o script de impacto (`ImpactDatabaseOnly`) e aplicar a reorg (`ReorganizeOnly`) sem abrir a IDE.
- **Ordem e cautelas para eventual estudo de viabilidade.**
  - Primeiro `Invoke-GeneXusDbImpact.ps1` validado empiricamente em KB controlada; só depois `Invoke-GeneXusDbReorg.ps1` (com confirmação interativa obrigatória).
  - Não emitir `FromModel`/`Model` sem teste controlado (propriedades vistas por reflexão, sem semântica validada empiricamente).
  - Não confundir com `CheckAndInstallDatabase` (descartada no `998`: ausente no assembly local) nem com `WriteDatabaseSchema` (já registrada neste `999`).
- **Prioridade.** Nenhuma urgência; discutir viabilidade quando houver frente dedicada a `xpz-msbuild-build`.

## Utilitários genéricos de consulta e auditoria de dados em bancos locais (PostgreSQL / MSSQL) — 2026-12-23

- **Importância** — baixa (conveniência para evitar reescrever scripts temporários antes de mudanças de `Domain`/`Attribute`).
- **Maturidade** — ideia (não consta em `998-ideias-descartadas-e-porque.md`; relacionada à entrada existente «Dados vazios GeneXus no PostgreSQL — repensar antes de implementar»).
- **Contexto.** Durante alterações de `Domain`/`Attribute`, agentes às vezes criam scripts temporários em Python/PowerShell para: (a) auditar colunas antes de mudar tipo/tamanho (`MAX(ABS(...))`, contagem de `NULL` vs valor vazio/sentinela); e (b) extrair conteúdo binário/texto armazenado no PostgreSQL sem truncamento (ex.: `encode(..., 'hex')` com conferência `md5`, evitando quebras de linha de `base64`).
- **Fronteira de escopo a discutir.**
  - Consultas amarradas a tabelas ou regras de negócio específicas de uma KB (ex.: varrer tags fiscais ou extrair XMLs de uma tabela própria) devem permanecer na pasta paralela da KB, não neste repositório público.
  - O que pode valer avaliar aqui no futuro é apenas a parte genérica (auditoria agnóstica de coluna em PG/MSSQL e/ou nota operacional sanitizada sobre extração segura sem truncamento).
- **Decisões em aberto antes de qualquer implementação.** Onde documentar/hospedar (doc vs script novo), gestão segura de credenciais (sem senha em repositório ou CLI) e validação em PostgreSQL e MSSQL.
- **Prioridade.** Nenhuma urgência; discutir viabilidade em algum momento.

## Pasta de tipo ausente no acervo: resultado difere com e sem frente — 2026-12-25

- **Importância** — baixa (nenhum caso real conhecido; só aparece quando o acervo não tem a pasta de um dos tipos do modelo).
- **Maturidade** — ideia (comportamento medido em cenário sintético; falta decidir qual dos dois resultados está certo).

Em `scripts/GeneXusWritabilityOperational.py`, um acervo sem a pasta `Attribute`, `Table`, `Transaction` ou `SubTypeGroup` gera `inventory-folder-missing:<Tipo>` e o bloco `New` falha quando a chamada é sem frente. Com frente, a mesma ausência não é acusada e o bloco pode passar. O comportamento vem da sobreposição que criava as quatro pastas e foi mantido de propósito quando a cópia do acervo deixou de existir (2026-12-25).

A decidir: se uma KB sem nenhum `SubTypeGroup` pode legitimamente não ter a pasta, o erro sem frente é rigor demais; se a ausência indica acervo incompleto, o silêncio com frente é falha.

## XML da frente ignorado sem aviso pela verificação de gravabilidade — 2026-12-25

- **Importância** — média (falso `pass` possível nos dois casos; hoje se evita mantendo os XMLs na raiz da pasta da frente, que é a convenção da `xpz-builder`, e o atributo `type` em minúsculas, como o GeneXus grava).
- **Maturidade** — pesquisa feita (os dois casos reproduzidos em cenário sintético; falta gatilho de caso real e, no primeiro, a decisão entre bloquear e ler).

**Caso 1 — XML de modelo fora da raiz e das pastas de tipo.** Em `scripts/GeneXusWritabilityOperational.py`, `_front_model_sources` lê só os `*.xml` da raiz da frente e, recursivamente, os das pastas `Attribute`, `Table`, `Transaction` e `SubTypeGroup`. Um XML de modelo em outra subpasta (ensaiado: `Attributes/` e `Objetos/`) não entra no modelo, sem erro. No ensaio, o atributo da frente vira fórmula: na raiz ou em `Attribute/` o 9-PNW responde `fail`; nas outras duas subpastas responde `pass`. As `Procedure` da mesma frente são encontradas em qualquer subpasta, e o `Build-GeneXusImportFileEnvelope.ps1` empacota os caminhos que recebe, de qualquer pasta. O comportamento é anterior à retirada da cópia do acervo (a versão antiga responde igual).

Direção sugerida: com frente, acusar com erro claro todo XML de atributo ou de objeto de modelo encontrado fora da raiz e das quatro pastas, em vez de passar a lê-lo.

**Caso 2 — `Procedure` escrita com `Type=` (2026-12-26).** A busca de `Procedure` na pasta da frente lê só o atributo `type`, em minúsculas, enquanto `_front_model_sources` aceita qualquer grafia. No ensaio, a frente tem duas `Procedure` e a que grava num atributo transformado em fórmula dá `fail` escrita com `type=` e `pass` escrita com `Type=`, porque fica fora da análise sem aviso. A versão anterior à retirada da cópia do acervo responde igual. `_procedure_source` também lê `type` e `guid` só em minúsculas, mas ali o resultado é um erro explícito. Direção sugerida: ler esses atributos sem distinguir maiúsculas nos dois pontos, como na composição do modelo.

## Link dentro do acervo para XML do próprio acervo deixa a identidade ambígua — 2026-12-26

- **Importância** — baixa (exige link criado à mão dentro do acervo; está declarado como limitação conhecida no `CHANGELOG`).
- **Maturidade** — ideia (apontado em revisão por pares; sem reprodução registrada).

Na verificação de gravabilidade com frente, um link dentro do acervo apontando para um XML do próprio acervo faz a análise de `Transaction` acusar identidade ambígua.

## Decidir o futuro da `xpz-daemon`: pôr em uso ou aposentar — 2026-12-26

- **Importância** — baixa (a sincronização manual pela `xpz-sync` atende; a skill nunca foi posta em uso pelo mantenedor).
- **Maturidade** — ideia (falta revisar a skill e decidir).

**Encaminhamento.** Sessão dedicada, prevista para 2027. Até lá, a skill continua registrada como as demais.

**O que verificar.**

- Se um monitor que dispara a sincronização sozinho ainda faz sentido no fluxo atual, que tem verificações antes e depois da materialização.
- Se a instalação descrita funciona como está; ela ainda não foi testada em uso real.
- O conflito com a regra de scripts do `AGENTS.md`: a skill manda criar um `.ps1` de monitoramento, e a regra exige usar script pronto ou conversar antes de criar outro.

**Decisão esperada.** Corrigir e pôr em uso, ou aposentar, retirando a skill dos documentos e dos vínculos.
