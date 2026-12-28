# Exportação incremental e retomada da sincronização XPZ

> **Natureza:** plano inicial de trabalho, não normativo. Revalidar premissas e evidências antes da implementação; prevalecem os documentos normativos atuais e os resultados reproduzíveis.

**Estado:** registro inicial para uma sessão dedicada. Última revisão em 2026-12-28. O usuário pediu reunir aqui as rodadas 2 e 3 discutidas. As escolhas de implementação e ensaio continuam abertas; a organização das pastas foi decidida e implementada.

**Objetivo:** permitir que o agente sincronize as alterações salvas na KB desde a última sincronização confirmada. A etapa intermediária é uma exportação incremental com data e hora informadas pelo usuário.

**Próximo passo:** revalidar a base abaixo e conversar com o usuário sobre a KB e a versão do primeiro ensaio, o que entra na seleção e o efeito esperado. Só então completar o plano de testes e implementação. Aplicam-se as regras de autorização do [AGENTS.md desta pasta](AGENTS.md).

## O que já se sabe

- A [base operacional MSBuild](../10-base-operacional-msbuild-headless.md) registra que a IDE tem seleção de objetos modificados após data e hora. Na instalação ensaiada, a propriedade `ExportAtTimestamp` existia na task `Export`, mas a chamada falhou mesmo com uma data aceita pelo MSBuild. A exportação por lista nominal produziu o recorte esperado no ensaio.
- A entrada [Seleção temporal de objetos salvos para exportação incremental](../999-ideias-pendentes.md#seleção-temporal-de-objetos-salvos-para-exportação-incremental) registra a observação de `LastUpdate` no plugin FBGxBrain via SDK Artech. Isso sustenta investigar a API. Ainda faltam a confirmação do host, da semântica do carimbo e da equivalência com a seleção da IDE no GeneXus alvo.
- Em uma exportação real no GeneXus 18, a lista de três pares `Tipo:Nome` separada por vírgula produziu um XPZ com apenas um objeto e retorno zero. A pré-validação consultou um nome concatenado. Com os pares separados por `;`, a pré-validação examinou os três e o inventário confirmou todos no XPZ. O exportador agora converte array e lista por vírgula para `;` antes da pré-validação, da task e do inventário; há self-tests, mas falta repetir a prova com a task `Export` real. A lista selecionada precisa chegar inteira à task e ser comprovada pelo inventário antes da sincronização.
- A [xpz-sync](../xpz-sync/SKILL.md) documenta a entrada de XPZ e o arquivamento após sucesso. O sync oficial inclui a atualização do acervo e do índice KbIntelligence. Falha no índice pode ocorrer depois da materialização dos XMLs e deixa o fluxo incompleto.
- Em 2026-12-27, em uma KB real, o pedido «exporte da KB os domínios» foi atendido com a lista de 51 domínios do índice, cuja base era o sync de 2026-11-03. O pacote trouxe os 51 e o sync confirmou «51 esperados, 51 voltaram». Essa conferência só compara o pacote com a lista pedida: um domínio criado na KB depois daquele sync ficaria fora sem aviso. Não se verificou se havia algum. A seleção feita na própria KB, e não no índice, é o que esta frente precisa entregar para fechar essa lacuna.

## Rodada 2 — Selecionar e exportar com corte informado

A proposta do usuário é uma DLL dedicada a listar objetos, com uma tarefa MSBuild somente de leitura como primeiro caminho a avaliar. A ferramenta recebe um corte explícito e devolve objetos salvos com nome, tipo, módulo, GUID e `LastUpdate`, quando esses dados estiverem disponíveis. A seleção pode então alimentar o exportador existente. O host, o formato da saída e a interface da DLL são escolhas da sessão dedicada. O [catálogo de rótulos da task Export](../10a-gx-export-task-labels.md) orienta a conversão para a lista nominal.

Primeiro, comparar a seleção do protótipo com a seleção da IDE para a mesma janela em uma KB de ensaio autorizada. Medir o que ocorre no primeiro salvamento, após edição e renomeação, em uma alteração ainda em aberto na IDE e nas bordas da janela. Confirmar fuso, precisão e `DateTime.Kind` antes de assumir UTC ou uma regra para empates no corte. A enumeração de objetos existentes deixa de fora os removidos. Se exclusões fizerem parte do objetivo, discutir com o usuário como identificá-las.

A prova desta rodada é uma lista temporal verificável que produz um XPZ real com os itens esperados. Consulta SQL direta a banco `GX_KB_*` exige pedido ou aprovação explícita do usuário na conversa, com banco, finalidade e escopo informados antes, e é somente de leitura; alterar esses bancos por SQL é proibido. Nenhuma DLL foi criada e nenhum ensaio da seleção temporal foi executado nesta sessão.

## Rodada 3 — Retomar do último corte confirmado

A proposta é registrar o corte de uma janela sincronizada com sucesso. A primeira execução precisa de um ponto inicial conhecido. As seguintes partem do último corte confirmado e fixam um limite superior antes da seleção. Depois de selecionar, exportar, conferir o inventário, atualizar o acervo e reconstruir o índice, o fluxo pode gravar o novo corte. Se uma etapa falhar, mantém-se o corte anterior para que a próxima tentativa cubra o mesmo intervalo.

Ainda estão em aberto o local e a chave do registro por KB e versão, o tratamento de janela vazia e de timestamps iguais, salvamentos concorrentes, reexecução após materialização parcial e o efeito de exportações manuais sobre o corte automático. Retomar esses pontos com o usuário depois que a rodada 2 confirmar o comportamento temporal. A data do arquivo XPZ, sozinha, não demonstra a janela de alterações coberta nem o sucesso do índice.

## Pastas de entrada e destino de XPZ consumidos

Decidido e implementado em 2026-12-27: `XpzExportadosParaSincronizacao` é a entrada única, para IDE e MSBuild, e `XpzJaSincronizados` guarda os XPZ já consumidos. O sync arquiva o pacote depois da materialização e do índice. O contrato está na [xpz-sync](../xpz-sync/SKILL.md) (Ciclo do XPZ), a migração na [xpz-kb-parallel-setup](../xpz-kb-parallel-setup/SKILL.md) e a publicação do MSBuild na [xpz-msbuild-import-export](../xpz-msbuild-import-export/SKILL.md).

Provado em KB real em 2026-12-27:

- migração de uma pasta existente, com 10 XPZ preservados;
- export seletivo do MSBuild com `-PublishForSync`, seguido de sync, índice reconstruído e arquivamento com o mesmo SHA-256. Os 51 objetos já estavam iguais ao acervo, então criação e atualização não foram exercitadas.

Provado na mesma KB em 2026-12-28:

- export da IDE com três domínios, seguido de sync: um criado, um atualizado e um já igual ao acervo. O índice passou de 51 para 52 domínios e o pacote foi arquivado com o mesmo SHA-256.

Falta provar em KB real: a retomada após falha e o [monitor de XPZ](../xpz-daemon/SKILL.md).

A rodada 3 pode usar o registro do sync como evidência do pacote consumido, mas ele não guarda a janela temporal.
