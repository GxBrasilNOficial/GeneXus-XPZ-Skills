# Revisão de fechamento de versão da KB

Quando o responsável pedir a revisão de fechamento de uma versão da KB — explicitamente, por pergunta que identifique uma versão em fechamento e peça gaps/erros/regressões/aptidão para publicar, ou por pedido de pré-push que mencione uma versão em fechamento —, ou quando a Fase 1 devolver `closureReview.detected=true`, apresente o relatório da pré-push de pasta paralela e conduza as duas etapas abaixo. A pré-push comum termina no relatório. Cumpra a [precondição de setup](../xpz-kb-parallel-setup/SKILL.md) antes de trabalhar na pasta paralela; se ela já foi cumprida nesta conversa, mesmo antes de um resumo de contexto, bastam as verificações curtas (runtime, frescor e índice). Se o setup bloquear, resolva a precondição antes de iniciar a revisão. Se a Fase 1 da pré-push indicar `blocked`, o push fica proibido e a revisão pode prosseguir como diagnóstico com os insumos válidos.

## Começo e retomada

A primeira passada usa um caderno em disco, mantido por `scripts/Invoke-XpzKbClosurePass.ps1` (na base das skills) em `Temp/xpz-pre-push/fechamento/<passada>/`, dentro da pasta paralela da KB. Ele guarda as mudanças do delta, o estudo de cada uma e o parecer.

```text
pwsh -NoProfile -File <repo-skills>\scripts\Invoke-XpzKbClosurePass.ps1 <comando> -RepoRoot <pasta-paralela> [parâmetros]
```

| Comando | O que faz |
|---|---|
| `Status` | Diz se há passada aberta, o que falta e o próximo passo (`nextStep`). Confere se `HEAD` e base ainda são os da passada. |
| `Open -Phase1JsonPath <arquivo>` | Cria a passada a partir da saída JSON da Fase 1, salva em `Temp/`. Informa o tamanho e os avisos. |
| `Next` | Entrega o próximo trecho. Sem gravação, devolve o mesmo. `-Id` reabre uma mudança já estudada; `-View studies`, `notes`, `verdict` ou `suspicions` mostra o que está gravado. |
| `Record -Kind <tipo>` | Grava estudo, notas, texto extraído, parte do parecer, confirmação do confronto ou encerramento. Durante o estudo, já devolve o trecho seguinte: não é preciso chamar `Next` entre um trecho e outro. A confirmação do confronto devolve as seções [Confrontar com o registro anterior](#confrontar-com-o-registro-anterior) e [Registrar as decisões](#registrar-as-decisões); o `Status` as repete enquanto o confronto estiver em andamento. |

- **Resumo de contexto não é sessão nova.** Depois de um resumo, rode `Status` e siga o `nextStep`, sem refazer o que está gravado. O setup já executado continua valendo: rode só as verificações curtas (runtime, frescor e índice), sem reabrir a skill de setup, salvo se uma delas pedir.
- **Quando consultar.** Com pedido de fechamento, rode `Status` depois das verificações curtas de setup e antes da Fase 1. Se foi a Fase 1 que detectou o fechamento, rode `Status` logo depois dela.
- **`Status` com falha.** Se ele devolver erro ou recusa, pare e informe a mensagem ao responsável; não recomece nem leia o delta por fora do caderno.
- **Passada que você não reconhece.** Se a conversa não traz o trabalho da passada aberta, pergunte uma vez ao responsável se continua ou começa outra. Se continuar, grave a resposta com `Record -Kind continue -Text`; o parecer informa a continuação. Para começar outra, rode a Fase 1 e `Open -Replace`.
- **Parada.** Com três `Status` seguidos sem gravação nova (`stop=true`), pare, informe a cobertura e pergunte ao responsável. Se ele mandar continuar, grave com `Record -Kind continue -Text`; a contagem volta a zero.

## Primeira passada no delta

- Rode as Fases 1, 2a e 2b do [fluxo da skill](SKILL.md), abra a passada com `Open` e estude o delta pelo caderno; no fechamento, o estudo cumpre o papel da Fase 2c. Use o fetch padrão do orquestrador e registre o `fetchStatus` e os hashes completos da `BaseRef` e do `HEAD` logo após a Fase 1, a partir dos campos `baseSha` e `headSha` da saída do orquestrador. Se usar `-SkipFetch` por escolha consciente, identifique a referência como local. Se as referências ou os insumos locais relevantes mudarem, ou houver dúvida sobre o estado avaliado, repita as verificações afetadas.
- Sem passada aberta no caderno, o fechamento começa por esta primeira passada, mesmo que o registro já traga passadas ou confrontos anteriores. A existência deles não dispensa a barreira abaixo nem conta como estudo.
- Identifique a versão pelo pedido ou pela convenção da KB. A revisão de fechamento deve cobrir o delta acumulado pendente de publicação em `origin/main..HEAD`, após atualizar a referência remota, mesmo quando o recorte da versão for diferente. Use a base da pré-push nas verificações mecânicas e, na Fase 2b, use no comparador a mesma `BaseRef` e o mesmo acervo da Fase 1, com `-BaseRef` e `-AcervoDirName` quando divergirem dos padrões.
- Antes de iniciar o confronto, verifique por nome, sem abrir conteúdo, se existe o registro da versão em revisão no caminho da convenção da KB (padrão `Revisoes/Revisao-Fechamento-<versaoKB>-Perguntas-e-Respostas.md`). Se não existir, proponha criá-lo com o intervalo e o parecer da primeira passada. O registro da versão anterior é histórico e não substitui o da versão em revisão.
- F1 e K11 selecionam caminhos pelo intervalo Git e leem o conteúdo atual desses arquivos no disco. A Fase 2a também lê o disco. Quando mudanças locais relevantes afetarem uma verificação, vincule seu resultado ao estado local e revalide antes de atribuí-lo ao commit da versão. O caderno lê os commits; alteração local em arquivo do delta é avisada no `Open` e declarada no parecer.
- Para evidência de Build All feito na IDE, identifique a pasta da KB nativa pelos dados da KB e consulte seu `OutputLogs/Build.log` quando disponível. Confira a data, o environment, o resultado e os sinais relevantes de pós-build no log. Relacione a evidência ao estado revisado com o que estiver demonstrado; se a cobertura da mudança permanecer incerta, esclareça com o responsável. A ausência de JSON de build headless não é, por si só, pendência de um build feito pela IDE. Não procure evidência em DLL, `.cs` gerado ou IIS fora do delta.

Se o intervalo pendente incluir mudanças identificadas como pertencentes a uma versão anterior, interrompa o fechamento da versão atual. Apresente ao responsável os commits e os objetos ou arquivos afetados, com o que estiver comprovado sobre o fechamento anterior. Esclareça se essas mudanças já foram revisadas e validadas e aguarde a decisão do responsável sobre como tratá-las antes de continuar.

A primeira passada serve para você formar seu próprio parecer sobre possíveis lacunas, erros e regressões. Ler as conclusões anteriores primeiro pode concentrar sua atenção nos problemas que outros revisores já levantaram e fazer passar despercebido um problema novo.

Até entregar esse parecer, evite que buscas e comandos exibam conteúdo dos registros de fechamento de qualquer versão. Antes de executar uma busca por conteúdo, delimite arquivos ou diretórios que não incluam esses registros; se a ferramenta não permitir excluí-los, pesquise em caminhos explícitos. Em `git diff`, `git show` ou `git log -p`, delimite os caminhos ou exclua os registros do conteúdo exibido. Listagens de nomes, estados e mensagens de commit podem ser usadas para identificar o intervalo. Se uma saída de registro ou outra fonte expuser conclusões anteriores, declare que seu julgamento foi contaminado, identifique a fonte e os assuntos expostos e explique o que você já havia concluído antes da exposição. Memória que a ferramenta carrega sozinha no início da sessão também é fonte: se trouxer decisões da versão em revisão, declare-a no parecer.

O caderno mostra só pelo nome os registros de fechamento e o arquivo novo que o Git aponte como renome de um deles. Deixe a pasta das passadas fora das suas buscas e leia o caderno só pelos comandos. Na dúvida se um arquivo é registro, pergunte ao responsável pelo nome, sem abri-lo; se for, reabra com `Open -Replace -RecordName '<caminho>'`.

**Pasta ignorada pelo Git não faz parte da revisão.** O que está nela não vai no push: não a investigue nem a inclua em buscas. As exceções são o que esta própria revisão gravou e a evidência técnica que um ponto do delta exija, como log de build ou o XPZ de origem; nesse caso, abra só o arquivo necessário. Decisão do responsável se procura em documento versionado.

### Estudar cada mudança

Nenhuma mudança fica sem estudo; a única exceção são os registros de fechamento, que entram só pelo nome e são lidos no confronto. Essa exclusão não torna a revisão parcial. O orçamento e o recorte da Fase 2c não limitam esta passada, e tamanho, custo e tempo não justificam deixar mudança sem estudo.

- **Tamanho:** informe a estimativa dada pelo `Open`, peça que não entre commit na pasta até o fim da revisão, porque ele obriga a abrir outra passada, e siga. É só aviso de esforço; não pede confirmação nem limita a leitura.
- **Trecho:** o `Next` entrega em partes, sem omitir nada. Mudança em código de objeto traz a `Sub`, o `Event` ou o corpo inteiro em que está; arquivo novo e texto extraído, todo o conteúdo, salvo o repetido (item seguinte); nos demais casos, o diff. Isso é ponto de partida: contexto é tudo o que for preciso para entender aquela mudança e o efeito dela, e não se reduz a número de linhas. Busque o que faltar em chamadores, regras, definições ou documentos.
- **Conteúdo repetido:** fora de XML de objeto e de código, o caderno não entrega duas vezes o mesmo conteúdo. Arquivo novo igual a outro, ou versão nova de outro que o Git reconheça, vem com o nome do par e só a diferença; ZIP novo traz só o que não for igual a arquivo do próprio delta. Continua sendo mudança a estudar: diga o que mudou em relação ao par. Se o par não for a versão anterior, abra o arquivo inteiro. Os pares saem no parecer, para o responsável conferir.
- **Códigos:** cada trecho traz um código no início, um no meio e um no fim, e o `Record` pede os três: informe-os em `-Codes`, na ordem, entre aspas e separados por vírgula. Se algum não apareceu, a saída foi cortada: rode `Next`, que repete o trecho em curso. Se a ferramenta cortar a saída e guardá-la inteira em arquivo, leia nele a parte que faltou antes de gravar; buscar só as linhas dos códigos não vale como leitura. Os códigos detectam corte; não provam leitura.
- **Estudo:** grave com `Record -Kind study -InputPath <arquivo.json>`, com `whatChanged` (o que mudou), `why` (por que mudou), `whoIsAffected` (quem é afetado), `whatCouldBreak` (o que poderia quebrar) e `consulted` (o que foi consultado, inclusive busca que não achou nada ou que não funcionou; lista vazia se nada foi consultado). Trecho, nota ou estudo do próprio caderno não é consulta: mudança em código pede olhar fora dele, em quem chama, quem usa, regras e definições; sem isso, ela sai no parecer como estudada sem consulta externa. Salve os arquivos de entrada na pasta da passada. Dúvida que uma verificação ao alcance responde (comparar hash, buscar chamadores, ler o log do build) se resolve na hora; a que sobrar vai em `doubts` e chega ao parecer.
- **Mesmo estudo:** mudanças de mesmo propósito dividem um estudo; nas seguintes, grave com `-SameAs <Id>`. Só vale se o texto do estudo apontado descrever também esta mudança e se as consultas dele valerem para ela: quem usa um atributo não é quem usa o outro. Se faltar algo, complete aquele estudo ou grave um próprio. As que são só data, checksum ou usuário no cabeçalho podem ir todas num só.
- **Mudança longa:** quando ocupa vários trechos, grave notas em cada um (`-Kind notes -Text '<nota>'`, ou `-InputPath` se a nota tiver aspas simples ou várias linhas) e o estudo no último. Depois de um resumo, `Next -View notes -Id <Id>` devolve as notas.
- **Binário:** extraia o texto uma vez, dos arquivos que o `Next` indicar, e grave com `-Kind extraction` (binário modificado leva também `-OldInputPath`, com a versão anterior); o caderno passa a entregá-lo em trechos. Se o binário novo for versão mais nova de outro arquivo do repositório, junte `-PreviousPath <caminho dele>` e `-OldInputPath <texto extraído dele>`, com a mesma ferramenta nos dois: o trecho traz só a diferença. Se quase toda linha sair diferente, o caderno recusa: refaça os dois textos sem o que muda sozinho em cada linha, como endereço de célula ou número de página. Planilha `.xlsx` ou `.xlsm` e PDF com texto o próprio caderno lê: use só `-Kind extraction`, com `-PreviousPath` se for versão nova de outro. Quando o nome do arquivo traz a versão, o caderno já indica a anterior da mesma pasta: compare com ela, e o estudo diz o que mudou entre as duas. No PDF, o que está riscado sai como `[riscado: …]`; isso exige Python 3 com `pdfplumber`, e sem ele o caderno diz como seguir. Extrair não é ler: nome, número de páginas, hash ou nova extração não contam como estudo.
- **Documento de terceiro** (lei, nota técnica, manual): leia para saber o que ele muda e confira se o código e os documentos do projeto que dependem dele estão coerentes. O conteúdo dele não é dúvida para o responsável. Se trouxer algo que o projeto ainda não trata, informe e ligue ao item de pendência do assunto. Só vale o texto em vigor: o riscado não conta. Quando a extração não marcar o riscado, diga no estudo que isso não foi conferido.
- **PDF nunca como imagem:** não converta página de PDF em imagem para ler ou conferir. Custa muito e já fez trocar texto em vigor por riscado. PDF escaneado, sem texto, é caso de perguntar ao responsável antes de usar outro meio.
- **Impossibilidade:** só uma causa concreta justifica mudança sem estudo, como arquivo inacessível ou formato que nenhuma ferramenta da sessão abre. Grave o motivo com `-Kind impossible -Text`; o parecer sai como parcial, com a lista. Se a causa for resolvida depois, retome com `Next -Id` e percorra todos os trechos antes do estudo.
- **Ordem:** o `Next` entrega primeiro objetos e código e, por último, documentos, com pendências e planos no fim. Antes dos documentos, as suspeitas já formadas devem estar gravadas nos estudos. Se um documento expuser conclusões anteriores, declare a contaminação como indicado acima.
- **Leitura do delta só pelo caderno (`Next` e `Record`):** não percorra o delta por fora, com `git diff` longo ou leitura de XML inteiro, nem o releia «para conferir cobertura»; quem confere é o `Status`. Consulta de contexto é livre, inclusive abrir um objeto alterado para entender outra mudança.
- **Subagente:** só com pedido do responsável.

### Fechar o parecer

O parecer só sai com todas as mudanças estudadas ou com impossibilidade concreta declarada. Antes dele, percorra os estudos (`Next -View studies`), reabra o que liga uma mudança a outra (`Next -Id`), regrave o estudo cuja dúvida outra mudança já respondeu e grave o parecer por partes (`Record -Kind verdict-part -Text <título> -InputPath <arquivo>`), à medida que concluir cada cruzamento. Depois de um resumo, continue da última parte gravada. Por fim, repita as Fases 1, 2a e 2b, grave o resultado e conclua com `Record -Kind verdict-final`. O caderno acrescenta a cobertura, as dúvidas e as mudanças estudadas sem consulta externa, para o responsável conferir.

O parecer vale para os hashes dele. Depois de um resumo, rode `Status` e só então o reapresente (`Next -View verdict`); o mesmo `Status` vale antes de abrir o registro. Se só o registro de fechamento mudou, vale a regra do fim deste roteiro.

**Se o código mudou** (`version=codeChanged`: `HEAD` ou base com outro delta fora dos registros de fechamento), refaça a Fase 1 e abra passada nova com `Open -Replace -ImportFrom <passada>`, que aproveita os estudos das mudanças cujo trecho ficou idêntico. Estude primeiro as mudanças novas. Depois o `Next` mostra, numa lista só, o que os commits mudaram e os estudos aproveitados: corrija os que essa mudança afeta (`-Kind study`) e confirme os demais de uma vez, com a justificativa (`-Kind confirm-study -Text`). Não refaça as buscas do que não foi afetado. Se o parecer já tinha saído, a importação depende de autorização do responsável (`-ImportAuthorized`); sem ela, comece do zero.

Entregue ao responsável o parecer da primeira passada, com o intervalo revisado, a cobertura (mudanças estudadas e as que ficaram de fora, com o motivo) e as dúvidas ou suspeitas encontradas. Identifique cada suspeita pela rodada e pelo assunto, porque a numeração pode recomeçar em outra rodada. Se a lista de suspeitas estiver vazia, informe isso. Termine a resposta perguntando: «Posso agora consultar o registro anterior e confrontar as decisões com esta primeira passada?» Aguarde a confirmação antes de abrir as perguntas e respostas. A pergunta só acompanha o parecer, nunca resposta de andamento.

## Confrontar com o registro anterior

A confirmação autoriza abrir o registro, mas não dispensa o estudo do delta. Rode `Status` antes de abri-lo e grave a confirmação com `Record -Kind confront`; depois de um resumo, não repita a pergunta. Se perceber que faltou estudar algo sem impossibilidade concreta, reabra a mudança (`Next -Id`), complete o estudo e corrija o parecer antes de abrir o registro. Se o registro já tiver sido aberto, complete o estudo mesmo assim, corrija o parecer e trate-o como assistido pelo histórico. Não proponha edições enquanto houver essa lacuna.

Depois da confirmação, siga esta ordem:

1. **Comparar.** Leia o registro inteiro e retome cada dúvida da primeira passada. Relacione-a ao registro pelo conteúdo, nunca só pelo número, e veja se a evidência ou decisão anterior responde ao ponto no estado revisado. Se a dúvida tiver mais de um ponto, dê o resultado de cada um: resposta parcial deixa os demais em aberto.
2. **Reconferir.** Antes de levar ao responsável uma dúvida que continua aberta, volte ao fonte ou ao documento. Comparar os trechos não basta: siga cada valor até onde ele é preenchido e veja se a diferença muda o resultado em algum caso real. Se não mudar, descarte a dúvida e diga por quê. O que você mesmo pode verificar, verifique antes de perguntar; não deixe como condição («se for usado…») nem como tarefa para o responsável. A ele só vai o que depende de decisão dele.
3. **Fazer o caminho inverso.** Procure no registro o que ele deixa pendente ou alerta e o seu parecer não trouxe, como decisão tomada cuja execução ainda falta. Informe com o prazo e a consequência, sem pedir de novo a decisão já tomada. Se daí surgir dúvida nova, trate-a como as demais.
4. **Apresentar.** Grave cada dúvida com `Record -Kind suspicion -Text <rodada e assunto> -InputPath <arquivo>`. Mostre o que foi esclarecido, o que foi descartado, o que o registro deixa pendente e o que continua aberto. Termine com uma única pergunta, a da primeira dúvida aberta, com a evidência e a sua recomendação. Não junte a ela outra decisão, ajuste de documento nem a gravação do registro.
5. **Decidir uma por vez.** A cada resposta, regrave a dúvida com o mesmo `-Text`, juntando ao resultado a pergunta e a resposta do responsável, mesmo que ela seja uma pergunta ou correção, e não uma decisão (a gravação substitui a anterior); só então faça a próxima pergunta. Se ele decidir encerrar com uma pendência, a decisão fica junto do item.
6. **Registrar e encerrar.** Sem dúvida aberta, mostre o texto proposto para o registro, com as perguntas, as respostas, as pendências mantidas e o que não foi conferido, e espere o ok antes de gravar. Autorização para um ajuste ou para o commit não vale para o registro. Depois de gravá-lo, ou se o responsável decidir não gravar, encerre a passada com `Record -Kind close -Text <motivo>`. Commit autorizado de outros arquivos fica para depois do encerramento: ele muda o `HEAD`, e o caderno passa a recusar a gravação das dúvidas.

Mantenha explícitas as mudanças do delta que você não examinou: uma decisão ou revisão anterior pode esclarecer a intenção, mas não constitui estudo próprio nem completa sua cobertura. Se não for possível examiná-las, mantenha a revisão como parcial e apresente essa limitação ao responsável.

Uma evidência pode cobrir o ponto indiretamente, desde que esse vínculo seja demonstrado. Distinga a decisão sobre intenção da evidência de build ou de teste funcional que a dúvida também exigir; intenção, por si só, não comprova nenhum dos dois. Informe o cenário coberto pelo teste ou apresente a necessidade de teste que continua aberta, inclusive quando o responsável decidir mantê-la como pendência. Uma contagem igual não comprova que as ocorrências de um aviso sejam as mesmas.

## Decidir sobre whitespace do acervo

Quando o G4 emitir `warn`, confira o `detail[]` na saída JSON. Proponha o aceite específico se os diagnósticos forem exclusivamente de whitespace no fim de linha em XMLs sob `acervoDirName` e houver evidência da origem oficial, como a mesma linha no XML exportado ou no commit de materialização correspondente. Linhas `unparsed` que apenas reproduzem o trecho de um diagnóstico identificado podem ser reconhecidas como contexto. Se sobrar uma linha sem explicação ou houver outro tipo de ocorrência, siga a [triagem normal de G4](fase1-mecanica.md#tabela-de-gates). Isso inclui avisos em XML novo da frente.

Antes do parecer da primeira passada, apenas reporte o `warn` com a evidência de origem levantada na sessão; a conferência de aceite anterior acontece no confronto, porque exige abrir o registro. Registre o aceite explícito do responsável. Em rodada posterior, já no confronto, reaproveite-o sem pedir novo aceite quando sua abrangência cobrir os diagnósticos atuais e houver evidência dessa cobertura; informe o `warn` e o aceite aplicado. Mudança ou igualdade de contagem, sozinha, não demonstra cobertura. Apresente para decisão as ocorrências cuja cobertura pelo aceite anterior não puder ser demonstrada; silêncio não é aceite. Preserve o acervo e o resultado `warn`. Se houver suspeita de alteração funcional, trate-a pelo fluxo oficial da KB.

## Registrar as decisões

Siga a convenção da KB. Na falta dela, proponha `Revisoes/Revisao-Fechamento-<versaoKB>-Perguntas-e-Respostas.md` na pasta paralela, com identificador válido para nome de arquivo. Se o registro da versão em revisão ainda não existir, crie-o antes de registrar as decisões; o registro da versão anterior é histórico e não substitui o da versão atual. Obtenha aprovação para criar a pasta ou gravar o registro. O responsável decide se o arquivo será versionado.

Exemplo de registro:

```markdown
# Revisão de fechamento da KB <versão>

- Relatório da rodada, intervalo e hashes da pré-push
- Escopo efetivamente revisado e exclusões, com a base e a ponta da versão quando distintas
- Perguntas, objetos afetados, respostas e encaminhamentos
- Itens relevantes revisados sem pergunta
- Estado operacional, pendências e decisão sobre a revisão
- Builds e testes confirmados, com ambiente, resultado e estado coberto, se conhecido, e o que não foi feito
```

Se uma decisão ou um encerramento já gravado estiver errado, acrescente uma retificação que identifique o trecho corrigido, sem apagar nem reescrever o original.

O registro aponta para o estado revisado. Enquanto pendente, pode causar `warn` no G3. Se for commitado, entra no diff e erros de whitespace no Markdown podem causar `block` no G4. Quando só o registro mudar, confira o delta documental e revalide a aptidão para push, preservando a referência ao código revisado.

Correções, limpeza da Fase 2a, commit e push exigem autorização explícita própria. O responsável decide sobre o fechamento da revisão e sobre a publicação. O relatório da pré-push registra as condições para publicar.
