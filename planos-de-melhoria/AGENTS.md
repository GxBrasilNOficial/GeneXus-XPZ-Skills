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

## Frente de API Object

- Para a frente inicial, comece por [`api-object-xpz.md`](api-object-xpz.md). A coleta desta versão cobriu documentalmente o repositório XPZ, mas não reestudou o estado atual de `Genexus-Open-API-Builder` nem revalidou a KB usada no ensaio de 2026-07.
- O próximo passo é uma comparação somente de leitura do estado atual de `Genexus-Open-API-Builder` com as skills XPZ atuais, seguida de proposta de escopo ao usuário. Não implemente mudanças nem escolha uma KB de teste por inferência a partir das evidências antigas.
- Antes de qualquer ensaio com KB, confirme a KB, versão, environment, setup e efeitos pretendidos conforme as instruções e autorizações vigentes para aquela pasta. A prova antiga de `GET /categories` é referência histórica, não autorização operacional nem prova para outras versões/perfis.
