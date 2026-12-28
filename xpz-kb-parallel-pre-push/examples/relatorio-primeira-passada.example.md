# Relatório de pré-push de pasta paralela — PRIMEIRA PASSADA (molde)

> Molde de relatório da **primeira passada** de uma rodada de pré-push de pasta paralela de KB (estilo do experimento-001). Preencher com a saída real do orquestrador e dos motores. A rodada termina com a entrega do relatório. Com gatilho de fechamento de versão (pedido ou `closureReview.detected=true`), o relatório é o parecer da primeira passada do [roteiro](../fechamento-de-versao.md) e termina com a pergunta literal da seção final deste molde.

## Identificação da rodada

- **Pasta paralela (KB):** `<caminho>`
- **Repositório de skills (motor):** `<caminho>\GeneXus-XPZ-Skills`
- **BaseRef:** `origin/main`  ·  **Range:** `<BaseRef..HEAD>`
- **fetch:** `<ok|skipped|failed>`  ·  **config encontrado:** `<true|false>`
- **commitsAhead:** `<n>`  ·  **commitsBehind:** `<n>`
- **baseSha:** `<hash completo da saída do orquestrador>`  ·  **headSha:** `<hash completo>`
- **closureReview:** `<detected=true|false>`; registros por nome: `<lista ou nenhum>`; patternWarning: `<aviso ou n/a>` (com `true`, ou com pedido de fechamento, este relatório é o parecer da primeira passada do [roteiro](../fechamento-de-versao.md))

## Fase 1 — mecânica (`Invoke-XpzKbParallelPrePushPhase1.ps1`)

**pushReadiness:** `<ready|warn|blocked>` (exit `<0|2|1>`)

| Gate | Status | Mensagem |
|---|---|---|
| G0 fetch/refs | `<...>` | `<...>` |
| G1 commitsBehind | `<...>` | `<...>` |
| G2 branch | `<...>` | `<...>` |
| G3 working tree | `<...>` | `<...>` |
| G4 diff --check | `<...>` | `<...>` |
| G5 parse PS local | `<...>` | `<...>` |
| K1/K2 paths | `<...>` | `<...>` |
| K3/K4 camadas | `<...>` | `<...>` |
| K8 setup | `<...>` | `<estado_operacional_sugerido=...; resolvedBy=...>` |
| K9 índice | `<...>` | `<status/reason; resolvedBy=...>` |
| K11 not-not | `<...>` | `<...>` |

> Se K8/K9 = `block` por wrapper local ausente/ambíguo/defasado → encaminhar à `xpz-kb-parallel-setup` (`atualizar_bootstrap_local`/`corrigir_wrapper_local`).

## Fase 2a — estrutural (`Test-XpzKbFrenteHygiene.ps1`)

- **status:** `<ok|warn>`
- frentes não-conformes: `<lista ou nenhuma>`
- pacotes órfãos: `<lista ou nenhum>`  ·  pacotes não padronizados: `<lista ou nenhum>`
- checklist de agente: `<itens pendentes ou OK>`
- remediação (ação separada, sob decisão humana — **não** é passo da pré-push): via `Remove-XpzKbFrenteHygieneFindings.ps1` (dry-run com `-PlanPath`; depois `-Apply -JsonPath`; Lixeira por padrão); ver `fase2a-estrutural.md`

## Fase 2b — classificação de regime (`Compare-XpzChecksums.ps1` + roteamento)

- F1: SAME `<n>` · DIFF `<n>` · NEW `<n>` · DELETED `<n>` · NO_CHECKSUM `<n>`
- regimes encontrados (não-SAME): `<aditivo data-bearing / aditivo computado / delete / rename / troca de tipo-chave / alto volume / lógica de negócio>`
- itens `suspeito-por-omissão` (triagem, não veredito): `<lista>`
- itens roteados ao build (`xpz-msbuild-build` / `FailIfReorg`): `<lista>`

## Fase 2c — caça a regressão óbvia (triagem de agente, não prova)

> No fechamento de versão, o estudo de cada mudança cumpre este papel: preencher só a linha **triagem**.

- objetos elegíveis (não-SAME com Source relevante): `<n>`  ·  lidos: `<n>`  ·  cobertura: `<total | parcial | N/A | indisponível — F1 unknown>`
- não lidos (cobertura parcial — listar nominalmente): `<lista ou n/a>`
- classificação por objeto: `<aditivo | reescreveu ramo | ruído/lastUpdate | NEW-contrato | DELETED-N/A | NO_CHECKSUM — inspecionar artefato | regime-2b-N/A | estrutural-visual (GxMultiForm/layout)>`
- suspeitas: `<lista ou nenhuma>`  ·  padrões suprimidos pelo catálogo da KB: `<lista>`
- **triagem:** `<nada óbvio | suspeitas | precisa teste manual/caso real | N/A>`

> Triagem, não prova. "Nada óbvio" NÃO é ausência de regressão e NÃO altera `pushReadiness`.
> No regime "lógica de negócio", a autoridade continua sendo o teste funcional (`fase2b`).
> Layout WebPanel (`GxMultiForm`): estrutural-visual; checklist de código via eventos — preferir `Search-GeneXusXmlSourceBlock.ps1 -Block events`.

## Veredito e próximos passos (sem ação automática)

- **Leitura:** `<resumo do que a Fase 1 bloqueou/avisou e o que a 2a/2b/2c classificou/triou>`
- **Push:** `<proibido | permitido sob decisão do usuário | pendente de saneamento>` — derivado **somente** de `pushReadiness` (Fase 1) e decisão do usuário; a Fase 2c **não** libera push.
- **Pendências sugeridas (aguardando autorização):** `<lista>`

> Este relatório é diagnóstico. Nenhuma correção, commit ou push foi feito.

## Fechamento de versão (só quando houver gatilho de fechamento)

- Cobertura conferida pelo caderno (passada `<id>`): `<n mudanças estudadas>` + `<n com impossibilidade concreta>` = `<n total de mudanças do delta>`. Se a soma não fechar, a passada não terminou: continuar com `Next`, sem entregar este parecer.
- Continuação de passada aberta em outra conversa: `<sim, com a resposta do responsável | não>`  ·  estudos importados de outra passada e reconferidos: `<n ou nenhum>`
- Mudanças sem estudo, com a impossibilidade concreta (tamanho, custo e tempo não valem): `<lista ou nenhuma>`
- Mudanças estudadas sem consulta externa: `<lista ou nenhuma>`  ·  arquivos do delta com alteração local no disco: `<lista ou nenhum>`
- Dúvidas não resolvidas dos estudos: `<lista ou nenhuma>`
- Registros de fechamento no delta, só por nome (conteúdo reservado ao confronto; não torna a revisão parcial): `<lista ou nenhum>`
- G4: `<warn reportado com evidência de origem desta sessão; aceite anterior será conferido no confronto>`
- Suspeitas da primeira passada: `<lista ou nenhuma>` (em código, com o caso real ou «caso real não confirmado»)
- Registro da versão em revisão, só pelo nome: `<caminho; existe | não existe>`

> A última linha é a pergunta que o caderno traz. Usar só uma: a primeira, com registro da versão em revisão; a segunda, com registro já consultado na passada de onde vieram os estudos; a terceira, sem registro.

Posso agora consultar o registro anterior e confrontar as decisões com esta primeira passada?

O registro desta versão já foi consultado na passada anterior. Posso agora retomar as decisões dela e confrontá-las com este parecer?

Não há registro anterior desta versão. Posso seguir para as decisões desta primeira passada e, no fim, propor o texto do registro?
