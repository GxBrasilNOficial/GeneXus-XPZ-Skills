# AGENTS.md

## Finalidade e autoridade dos documentos

- Esta pasta guarda planos duráveis de melhorias das skills XPZ. Um plano pode orientar investigação e preservar decisões, mas não é contrato normativo nem fonte de verdade incontestável.
- Premissas, inferências e evidências datadas devem ser revalidadas quando a implementação começar, contra os documentos normativos atuais, os repositórios de referência pertinentes, a KB-alvo e testes reproduzíveis. Em caso de conflito, prevalecem as regras normativas aplicáveis e a evidência atual.
- Um plano não autoriza por si só edição de skills ou scripts, mudança em KB, importação, build, operação com efeito colateral, commit ou push. Aplicam-se as aprovações e os limites do `AGENTS.md` da raiz.
- Mantenha explícita a diferença entre decisão aprovada, comportamento medido, regra documental, inferência, hipótese e pergunta em aberto. Não transforme uma possibilidade em compromisso de implementação sem decisão do usuário.
- Quando uma decisão for comprovada e aprovada, promova seu contrato para o documento normativo responsável. Evite deixar a única cópia da regra num plano ou duplicar aqui o contrato operacional.

## Retomada e manutenção

- Antes de trabalhar nesta pasta, leia o `README.md` e o `AGENTS.md` da raiz, este arquivo e o plano específico da frente.
- Ao retomar uma frente, confira o estado atual do Git e releia os documentos normativos relacionados. Não trate referências a versões, KBs, arquivos temporários, commits ou resultados antigos como evidência atual sem conferência.
- Cada plano deve informar estado, data da última revisão e próximo passo concreto; registrar também o que ainda não foi revalidado. Handoff entre sessões é um uso possível, mas não substitui esse estado rastreável.
- Alterações em planos devem ser localizadas, preservar UTF-8 sem BOM e LF e ser revisadas após a gravação. Commit, push e encerramento da frente permanecem decisões distintas.

## Ciclo de vida e encerramento

- Esta pasta contém somente frentes ainda abertas, inclusive as pausadas que mantêm uma próxima ação. Todo plano cuja frente seja concluída, rejeitada ou cancelada deve sair daqui e ser arquivado em `historico/<frente>/`; não o mantenha na pasta ativa só porque seu conteúdo ainda parece útil.
- Antes de arquivar, atualize o próprio plano com estado e data de encerramento, resultado/resolução ou motivo de rejeição/cancelamento, e links para o contrato normativo vigente e os commits materiais da frente, quando existirem. Preserve o percurso útil como histórico, sem duplicar o contrato atual.
- Se a frente originou uma entrada em `999-ideias-pendentes.md`, resolva-a antes de retirá-la: conclusão vai ao arquivo mensal `historico/IdeiasImplementadas_YYYYMM.md`, segundo a política do topo do `999`; rejeição/descarte vai ao `998-ideias-descartadas-e-porque.md`. O registro correspondente no `999` ou `998` complementa o plano arquivado; não o substitui. Inclua a rastreabilidade exigida por `historico/AGENTS.md` quando houver resolução implementada com commit material.
- Cancelar o plano, por si só, não significa rejeitar a ideia. Se ela continuar válida e pendente, mantenha a entrada no `999` com estado atualizado, indicando que não há plano ativo; só rejeição/descarte da ideia vai ao `998`.
- Contratos e regras normativas continuam no documento ativo responsável, mesmo após a conclusão da implementação. Arquive o plano/handoff, não o dono normativo.
- Antes de mover o plano, procure e atualize referências explícitas ao caminho antigo, uma frente por vez; confira especialmente `09-inventario-e-rastreabilidade-publica.md`, `CHANGELOG.md`, `999-ideias-pendentes.md`, scripts e outros documentos da própria frente. Siga também `historico/README.md` e `historico/AGENTS.md` para a organização e o registro mensal.
- A regra de arquivamento se aplica imediatamente aos planos ativos desta pasta. Planos legados já concluídos e mantidos fora dela não devem ser movidos em lote: classifique cada documento e suas referências separadamente antes de propor a mudança.

## Organização e diagramação dos planos

- Use um único título `#`. Logo abaixo, mantenha um bloco inicial curto com a natureza não normativa do plano, o estado, a data da última revisão e o próximo passo concreto. O objetivo pode ficar nesse bloco ou na primeira seção, conforme a clareza; não duplique o mesmo estado em vários lugares.
- Depois do bloco inicial, dê contexto suficiente para a retomada: objetivo e fronteira, o que já foi confirmado e o que continua sem validação. Se houver histórico, ponha a situação atual e a próxima ação primeiro; mantenha apenas o histórico necessário para explicar decisões ou evidências.
- Em planos novos ou ao rever a estrutura, prefira títulos de seção `##` descritivos e sem numeração. Use `###` para subdivisões e não pule níveis. Numere somente fases ou passos cuja ordem seja significativa (por exemplo, rodadas de investigação). Preserve uma organização existente que continue legível; não reestruture um plano apenas para uniformizá-lo.
- Monte o sumário conforme a frente. Quando pertinentes, considere seções para contexto/evidências, propostas ou alternativas, sequência e validação, decisões em aberto e referências; nenhum plano precisa incluir seções que não ajudem o leitor.
- Identifique com clareza decisões aprovadas, comportamento medido, regras documentadas, inferências, hipóteses e perguntas em aberto. Não misture evidência atual e registro histórico como se tivessem o mesmo peso.
- Prefira parágrafos curtos e listas para passos, critérios e pendências. Use tabelas quando uma comparação de campos ou opções ficar realmente mais legível; não transforme narrativa em tabelas extensas. Ligue a fonte junto da afirmação, preferencialmente com caminho relativo e âncora de seção; uma seção final de referências é opcional quando facilitar a consulta.
- Preserve espaçamento Markdown legível, com linhas em branco ao redor de títulos, listas, tabelas e blocos de código. Use blocos de código apenas para exemplos literais necessários, identificando a linguagem quando aplicável. Inclua diagramas ou tabelas somente quando tornarem uma relação ou sequência mais clara que texto curto.

## Frente de API Object

- Para a frente inicial, comece por [`api-object-xpz.md`](api-object-xpz.md). A coleta desta versão cobriu documentalmente o repositório XPZ, mas não reestudou o estado atual de `Genexus-Open-API-Builder` nem revalidou a KB usada no ensaio de 2026-07.
- O próximo passo é uma comparação somente de leitura do estado atual de `Genexus-Open-API-Builder` com as skills XPZ atuais, seguida de proposta de escopo ao usuário. Não implemente mudanças nem escolha uma KB de teste por inferência a partir das evidências antigas.
- Antes de qualquer ensaio com KB, confirme a KB, versão, environment, setup e efeitos pretendidos conforme as instruções e autorizações vigentes para aquela pasta. A prova antiga de `GET /categories` é referência histórica, não autorização operacional nem prova para outras versões/perfis.
