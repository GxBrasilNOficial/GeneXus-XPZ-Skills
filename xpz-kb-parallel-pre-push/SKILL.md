---
name: xpz-kb-parallel-pre-push
description: Valida a pré-push de uma pasta paralela de KB GeneXus (Fase 1 mecânica, 2a higiene, 2b classificação, 2c triagem de regressão). Inclui revisão de fechamento de versão da KB sob pedido explícito, por pergunta de gap/aptidão de uma versão em fechamento, por pedido de pré-push que mencione versão em fechamento ou por registro de fechamento detectado na Fase 1. A pré-push do repositório de skills segue o documento 13.
---

# xpz-kb-parallel-pre-push

Roda a rotina pré-push de uma **pasta paralela de KB GeneXus**: invoca o orquestrador compartilhado `scripts\Invoke-XpzKbParallelPrePushPhase1.ps1` para consolidar gates mecânicos (G0–G5 + K1–K4/K8/K9/K11) e classificar `pushReadiness` (`ready`/`warn`/`blocked`); em seguida triagem estrutural (Fase 2a), classificação de regime (Fase 2b) e caça a regressão óbvia (Fase 2c — triagem de agente no relatório, não prova e não altera `pushReadiness`). Reporta ao usuário e não publica nada por conta própria.

**Esta skill NÃO é a rotina pré-push do repositório de skills `GeneXus-XPZ-Skills`** — essa é o documento [`13-revisao-pre-push.md`](../13-revisao-pre-push.md) (e o tier reforçado [`14-revisao-pre-push-reforcada.md`](../14-revisao-pre-push-reforcada.md)). Aquela rotina valida o **repositório de skills** antes de publicar; esta valida o estado de uma **pasta paralela de KB** (com `ObjetosDaKbEmXml/`, `KbIntelligence/` etc.) antes de o usuário fazer push dessa KB. São coisas diferentes, com autoridade documental diferente.

> **Resumo rápido (invariantes e mapa):** `unknown` consolida em `pushReadiness=blocked`; nunca liberar push com `pushReadiness` ≠ `ready` sem decisão explícita; nunca editar arquivos nem fazer push entre relatório e aprovação; nunca delegar o veredito de gate. Seções principais: `## WORKFLOW (uma rodada de pré-push de pasta paralela)`, `## SATÉLITES`, `## CONSTRAINTS`.

> **Resumo de contexto não é sessão nova.** No fechamento de versão, depois de um resumo, rodar `scripts\Invoke-XpzKbClosurePass.ps1 Status -RepoRoot <pasta-paralela>`. Com passada aberta, seguir o `nextStep`, sem refazer setup, Fase 1 nem estudos já gravados. Sem passada aberta, depois do `close`, seguir o passo 7 do [roteiro](fechamento-de-versao.md); não abrir passada nova, salvo pedido de revisão nova. Do setup, só as verificações curtas (runtime, frescor e índice). Ver [Começo e retomada](fechamento-de-versao.md#começo-e-retomada).

---

## GUIDELINE

- Identificar a raiz da **pasta paralela da KB** pelo contexto e rodar o orquestrador compartilhado contra ela; não reimplementar gates à mão. A Fase 1 é sempre o orquestrador; `Test-*KbSetupFreshness` (precondição de setup) e `Test-*KbIndexGate` (K9) não a substituem.
- A saída do orquestrador é **JSON de máquina por padrão**; `pushReadiness` é a leitura principal. `unknown` em qualquer gate **bloqueia** (fail-closed) — nunca tratar `unknown` como "ok".
- A rotina é de **análise e relatório**. Apresentar o diagnóstico ao usuário; não aplicar correções nem fazer push sem autorização explícita depois do relatório.
- Não delegar o veredito de gate a subagente/LLM secundário; o juízo fica com o agente principal.
- Se a pasta paralela ainda não estiver montada, validada ou mapeada, parar e usar `xpz-kb-parallel-setup` antes desta rotina.
- Os gates **K8** (auditoria de setup) e **K9** (gate de índice) consomem **wrappers locais** da pasta paralela por **contrato estruturado** (`-AsJson`). Se K8/K9 bloquearem por wrapper local ausente, ambíguo, defasado (sem repasse de `-AsJson`) ou sem os campos obrigatórios de máscara (`sourceMaskDegraded`/`sourceMaskDegradedWarning`), a correção é via `xpz-kb-parallel-setup` (`atualizar_bootstrap_local` / `corrigir_wrapper_local`) — não editar o wrapper por conta própria nesta skill.
- Os estados-string consumidos de K8 (`estado_operacional_sugerido`) e K9 (`status`/`reason`, além do contrato de máscara `sourceMaskDegraded`/`sourceMaskDegradedWarning`) são **contrato compartilhado** com `xpz-kb-parallel-setup`; renomeá-los ou omiti-los lá quebra esta rotina (ver `fase1-mecanica.md`).

## PATH RESOLUTION

- Este `SKILL.md` fica numa subpasta de skill sob a raiz do repositório de skills; os motores compartilhados ficam em `..\scripts\` relativos a esta pasta.
- Toda referência `../arquivo.md` resolve a partir da pasta deste `SKILL.md`, não do diretório de trabalho corrente.
- O `-RepoRoot` do orquestrador é a raiz da **pasta paralela da KB** (alvo da validação), que normalmente **não** é o repositório de skills onde o motor mora.
- Quando a sessão publicar um caminho desta skill, usar o caminho publicado como autoritativo; não inferir caminho alternativo por heurística.

---

## TRIGGERS

Use esta skill para:
- Validar o estado de uma pasta paralela de KB GeneXus antes de o usuário fazer push dessa KB
- Rodar a Fase 1 mecânica (orquestrador de gates) sobre uma pasta paralela
- Fazer a triagem estrutural (Fase 2a), a classificação de regime (Fase 2b) e a caça a regressão óbvia (Fase 2c, triagem de agente) de um conjunto de mudanças da pasta paralela antes do push
- Interpretar o `pushReadiness` e os gates de uma rodada já executada
- Conduzir a [revisão de fechamento de versão da KB](fechamento-de-versao.md) quando pedida explicitamente, quando a pergunta identificar uma versão em fechamento de pasta paralela de KB e pedir gaps/erros/regressões/aptidão para publicar, quando o pedido de pré-push mencionar uma versão em fechamento (ex.: «rotina pré-push… estamos revisando a versão X, preparando seu fechamento»), ou quando a Fase 1 devolver `closureReview.detected=true` — nesses casos, anunciar e seguir o roteiro, em vez de responder como consulta rápida ou pré-push comum

Ao receber um pedido de fechamento de versão, leia primeiro o roteiro vinculado, por inteiro, antes da Fase 2; citar o roteiro não substitui lê-lo. Rode `Status` do caderno antes da Fase 1 (ou logo depois dela, se foi ela que detectou o fechamento): com passada aberta, siga o próximo passo que ele indicar; sem passada aberta, um pedido novo começa pela primeira passada, mesmo que o registro já traga passadas ou confrontos anteriores. Não use esta regra para retomar depois do `close`: nesse caso vale o passo 7 do roteiro. Identifique a versão pelo pedido e o intervalo pelo Git; se a base da versão estiver ambígua, pergunte ao responsável. Se o registro da versão em revisão não existir, ele é criado uma vez só, no fim das decisões, com o intervalo, o parecer e as respostas; o registro da versão anterior é histórico e não substitui o da versão atual. Entregue o parecer da primeira passada, encerre a resposta e aguarde a confirmação antes de abrir o registro anterior, inclusive seu cabeçalho, ou de tratar as dúvidas quando não houver registro. Se o corpo do registro já tiver sido exibido, informe isso e trate a passada como assistida pelo histórico.

Até entregar esse parecer, delimite buscas e comandos Git para que nenhuma saída exiba conteúdo dos registros de fechamento, inclusive de outras versões. A regra e os procedimentos estão no [roteiro](fechamento-de-versao.md#primeira-passada-no-delta).

Do NOT use esta skill para:
- A rotina pré-push do **repositório de skills** `GeneXus-XPZ-Skills` (use o documento [`13-revisao-pre-push.md`](../13-revisao-pre-push.md) e, opcionalmente, o tier reforçado [`14`](../14-revisao-pre-push-reforcada.md))
- Preparar, validar ou auditar a **estrutura** da pasta paralela e seus wrappers locais (use `xpz-kb-parallel-setup`)
- Sincronizar/conferir XPZ no acervo (use `xpz-sync`)
- Gerar ou empacotar objetos XML (use `xpz-builder`)
- Registrar esta skill nas ferramentas de agente (use `xpz-skills-setup`)

---

## RESPONSABILIDADES

- Distinguir explicitamente **pré-push de pasta paralela de KB** (esta skill) de **pré-push do repositório de skills** (documento 13) — não confundir os dois contextos no relatório.
- Tratar o orquestrador `scripts\Invoke-XpzKbParallelPrePushPhase1.ps1` como motor compartilhado e agnóstico de KB; parametrizar caminhos não-padrão pela config local `kb-parallel-pre-push.config.json` (campos `setupAuditWrapper`/`indexGateWrapper` + bloco `layerTokens`), nunca por edição do motor.
- Ler `pushReadiness` como leitura principal; **`exit 0` ready, `2` warn, `1` blocked**; `unknown` consolida em `blocked`.
- Para os gates **K8/K9**, reconhecer que a resolução do wrapper local tem 4 desfechos (`config` / `config` apontando arquivo inexistente=block / `convention` com exatamente 1 candidato=ok / `none` ou `ambiguous`=block) e encaminhar correção de wrapper à `xpz-kb-parallel-setup`.
- Não declarar push liberado quando `pushReadiness` ≠ `ready`; `warn` exige decisão consciente do usuário, `blocked` proíbe push até saneamento.
- Após a Fase 2b, executar a Fase 2c (caça a regressão óbvia — ver `fase2c-caca-regressao-agente.md`; no fechamento, o estudo de cada mudança cumpre esse papel): triagem de agente no relatório; **não** altera `pushReadiness` e **não** substitui Fase 1, build nem teste funcional.
- Apresentar o relatório da rodada (ver moldes em `examples/`). Quando houver fechamento — por qualquer gatilho do `TRIGGERS` —, seguir o [roteiro de revisão](fechamento-de-versao.md).

---

## WORKFLOW (uma rodada de pré-push de pasta paralela)

1. Confirmar que o alvo é uma **pasta paralela de KB** (não o repositório de skills → nesse caso, usar o documento 13). Se a pasta ainda não estiver montada/validada, parar e usar `xpz-kb-parallel-setup`.
2. Rodar `git fetch origin` direto na pasta paralela; se der certo, a Fase 1 do passo 3 roda com `-SkipFetch`: há ferramenta que libera esse comando quando chamado sozinho e o bloqueia dentro de script. Se ele falhar, informar a mensagem do Git e não tratar a `BaseRef` local como atual; `-SkipFetch` sem fetch só por escolha consciente, declarada no relatório.
3. Se o pedido for de fechamento, rodar antes da Fase 1 o `Status` do caderno (`Invoke-XpzKbClosurePass.ps1`); com passada aberta, seguir o `nextStep` dele em vez deste fluxo. Sem passada aberta, depois do `close`, seguir o passo 7 do [roteiro](fechamento-de-versao.md) em vez deste fluxo, sem abrir passada nova salvo pedido de revisão nova. Sem passada aberta em pedido novo de fechamento, ou em pré-push comum, rodar o orquestrador: `pwsh -File <repo-skills>\scripts\Invoke-XpzKbParallelPrePushPhase1.ps1 -RepoRoot <pasta-paralela> -SkipFetch` (JSON de máquina por padrão; `-AsText` para leitura humana). Aguardar o término da Fase 1 e ler `pushReadiness`, `commitsAhead`, `G0`/`G1` e `closureReview` antes de disparar as Fases 2a e 2b (não executar 2a/2b em paralelo enquanto a Fase 1 estiver em segundo plano). Registrar `baseSha`/`headSha` da saída. Ler `closureReview`: com `detected=true`, ou se o pedido já for de fechamento, seguir o `nextStep` e ler o [roteiro](fechamento-de-versao.md) inteiro antes da Fase 2; salvar a saída JSON em `Temp/` para o `Open` do caderno. Com `closureReview.patternWarning` preenchido, reportar o aviso e propor a correção da config; não tratar `detected=false` como ausência de registro de fechamento: conferir só os nomes dos arquivos na pasta de registros da KB (default `Revisoes/`), sem abrir conteúdo. Nesse caso o `detail` do G4 pode trazer trecho de registro com nome fora do padrão da casa: não o consultar antes dessa conferência e, se algum trecho já tiver sido exibido, declarar a contaminação conforme o roteiro. No fechamento, com `commitsAhead=0` e sem `unknown` em G0 ou G1, não seguir para os passos 6 a 9, mesmo com `ready`: responder conforme «Intervalo sem commits» do [roteiro](fechamento-de-versao.md#primeira-passada-no-delta), cuja pergunta substitui a do passo 9. Avisos e bloqueios da Fase 1 continuam sendo informados (passos 4 e 5), inclusive alterações sem commit e servidor à frente.
4. Ler `pushReadiness`:
   - `ready` (exit 0) → Fase 1 mecânica sem bloqueio; seguir para a triagem 2a/2b/2c.
   - `warn` (exit 2) → há gate warn (ex.: branch≠main, working tree sujo, whitespace só no acervo ou em XML novo/adicionado da frente); reportar e obter decisão consciente do usuário. Para G4, consulte a política de preservação na [Fase 1](fase1-mecanica.md#tabela-de-gates); no fechamento, siga também o [roteiro de aceite](fechamento-de-versao.md#decidir-sobre-whitespace-do-acervo); antes do parecer da primeira passada, reporte o `warn` só com a evidência de origem levantada nesta sessão (commit de materialização, arquivo inalterado) e deixe a conferência do aceite anterior para o confronto, porque ela exige abrir o registro. A triagem 2a/2b/2c ainda pode correr como diagnóstico; não desbloqueia push.
   - `blocked` (exit 1) → há gate `block` **ou** `unknown`; push proibido até saneamento. Diagnosticar cada gate por `fase1-mecanica.md`. A triagem 2a/2b/2c ainda pode correr como diagnóstico; não desbloqueia push.
5. Para gates **K8/K9** em `block`: se a causa for wrapper local ausente/ambíguo/defasado (`resolvedBy` = `none`/`ambiguous`, ou `resolvedBy='config'` apontando arquivo inexistente, ou contrato `-AsJson` não emitido), encaminhar à `xpz-kb-parallel-setup` (`atualizar_bootstrap_local`/`corrigir_wrapper_local`). Não editar o wrapper aqui.
   - Se **K9** bloquear por falha de rebuild/índice e o acervo tiver `Menubar/` com `type="gxlegacy/Menubar"` residual, tratar como migração pós-reclassificação (`01k` / `xpz-sync` / passo 8.g de `xpz-kb-parallel-setup`): re-sync ou limpeza **antes** de insistir no gate. Não é bug do orquestrador.
6. Fase 2a estrutural: rodar `Test-XpzKbFrenteHygiene.ps1` (higiene de frente/pacote) — ver `fase2a-estrutural.md`. A correção dos `warn` (remover frentes não-conformes / pacotes órfãos) é a **forma canônica** via `Remove-XpzKbFrenteHygieneFindings.ps1` (dry-run com `-PlanPath`, depois `-Apply -JsonPath` sob decisão humana; envio à Lixeira por padrão; consome o JSON do motor como fonte de verdade) — **NUNCA** um passo automático desta rotina nem deleção ad-hoc.
7. Fase 2b: classificar o regime das mudanças (`Compare-XpzChecksums` descarta `SAME` como sinal de representação — não prova conteúdo igual; roteamento por regime, build como autoridade) — ver `fase2b-classificador-de-regime.md`. É **classificador**, não selo determinístico.
8. Fase 2c: caça a regressão óbvia (checklist de agente sobre DIFF/NEW com Source relevante; herda roteamento da 2b) — ver `fase2c-caca-regressao-agente.md`. Triagem no relatório; **não** altera `pushReadiness`; **não** prova ausência de regressão. No fechamento, em vez dela, estudar cada mudança do delta pelo caderno (`Invoke-XpzKbClosurePass.ps1`), conforme o roteiro.
9. Apresentar o relatório da rodada (molde em `examples/`, com seção 2c obrigatória). A pré-push comum termina aqui. No fechamento — qualquer gatilho do `TRIGGERS` —, o relatório é o parecer da primeira passada descrito no [roteiro](fechamento-de-versao.md): inclui `baseSha`/`headSha`, as mudanças estudadas, o que ficou de fora e as suspeitas, e a última linha da resposta é exatamente a pergunta que o caderno traz no fim do parecer: «Posso agora consultar o registro anterior e confrontar as decisões com esta primeira passada?»; se o registro já foi consultado na passada de onde vieram os estudos, «O registro desta versão já foi consultado na passada anterior. Posso agora retomar as decisões dela e confrontá-las com este parecer?»; ou, sem registro da versão em revisão, «Não há registro anterior desta versão. Posso seguir para as decisões desta primeira passada e, no fim, propor o texto do registro?». Não substituir essa pergunta por outra, nem por pergunta sobre as suspeitas. Correções e push exigem autorização explícita. Depois das decisões, a revisão só termina com `Record -Kind close` e o pedido de autorização do commit.

---

## SATÉLITES

- [`fase1-mecanica.md`](fase1-mecanica.md) — contrato dos gates G0–G5 + K1–K4/K8/K9/K11 do orquestrador (severidade consolidada, `unknown`⇒`blocked`, exit codes, descoberta de wrapper, parâmetros e tokens de camada).
- [`fase2a-estrutural.md`](fase2a-estrutural.md) — `Test-XpzKbFrenteHygiene` (diagnóstico) + executor de faxina `Remove-XpzKbFrenteHygieneFindings` (correção em dois passos, Lixeira por padrão, fora da pré-push) + checklist de agente; nuance cabeça-detalhe do F1.
- [`fase2b-classificador-de-regime.md`](fase2b-classificador-de-regime.md) — classificador de regime (F1 → roteamento → build como autoridade), catálogo de padrões aceitos por-KB.
- [`fase2c-caca-regressao-agente.md`](fase2c-caca-regressao-agente.md) — caça a regressão óbvia (triagem de agente pós-2b; não prova; não altera `pushReadiness`).
- [`fechamento-de-versao.md`](fechamento-de-versao.md) — roteiro complementar de revisão e registro de decisões da versão da KB, acionado por qualquer gatilho de fechamento do `TRIGGERS`; leitura obrigatória e integral antes da Fase 2.

---

## CONSTRAINTS

- NUNCA tratar esta rotina como a pré-push do repositório de skills; a autoridade daquela é o documento [`13`](../13-revisao-pre-push.md).
- NUNCA tratar `unknown` como aprovação; `unknown` consolida em `pushReadiness=blocked` (fail-closed).
- NUNCA declarar push liberado com `pushReadiness` ≠ `ready` sem decisão explícita do usuário; `blocked` proíbe push.
- NUNCA tratar o resultado da Fase 2c como evidência de ausência de regressão nem como argumento para push: «nada óbvio na triagem» é o limite do que ela afirma, e não altera `pushReadiness`.
- NUNCA editar o orquestrador ou os motores compartilhados para "ajustar" um caso de uma KB; parametrizar pela config local `kb-parallel-pre-push.config.json`.
- NUNCA corrigir wrapper local de K8/K9 a partir desta skill; encaminhar à `xpz-kb-parallel-setup`.
- NUNCA renomear os estados-string consumidos de K8/K9 sem alinhar os dois lados (esta skill e `xpz-kb-parallel-setup`); são contrato compartilhado.
- NUNCA aplicar correções nem fazer push entre o relatório e a autorização explícita do usuário, independentemente do tamanho ou obviedade do gap.
- NUNCA rodar esta rotina numa pasta paralela ainda não montada/validada; usar `xpz-kb-parallel-setup` antes.
- NUNCA delegar o veredito de gate a subagente/LLM secundário.
- NUNCA, no fechamento, abrir conteúdo de registro de fechamento (de qualquer versão) antes de entregar o parecer da primeira passada, nem para conferir aceite de G4; nem percorrer o delta fora do caderno (`Next` e `Record`); nem encerrar esse parecer com pergunta diferente da pergunta literal indicada pelo caderno.
- NUNCA, no fechamento, ler o caderno fora dos comandos `Status`, `Next` e `Record`. Continuam permitidos os arquivos de entrada gravados na pasta da passada, a leitura de saída truncada que a ferramenta salvou em arquivo e os arquivos que o trecho entregue por `Next` ou `Record` mandar extrair ou abrir.
