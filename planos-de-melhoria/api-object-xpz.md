# Plano de melhoria — criação e manutenção de API Objects nas skills XPZ

> **Aviso:** este é um plano inicial e não normativo. Antes da implementação, revalidar as premissas e evidências atuais conforme [`AGENTS.md`](AGENTS.md).
>
> **Estado:** proposta inicial para orientar estudo e conversa. Nenhuma ideia abaixo, por estar escrita aqui, autoriza mudança de skill, script, KB, importação, build, teste com efeito colateral ou publicação.
>
> **Referência temporal:** 2026-12-27. Esta versão foi preparada a partir de leitura documental do repositório XPZ. A revisão atual do `Genexus-Open-API-Builder` e a revalidação empírica em KB ainda são etapas futuras.

## Retomada da frente

- **O que esta sessão fez:** releu a evolução recente das skills XPZ e registrou neste plano as evidências, lacunas e linhas candidatas. Não reestudou o estado atual do `Genexus-Open-API-Builder`, não inspecionou uma KB atual e não executou teste, importação ou build.
- **O que já existia:** a frente de 2026-07 criou e comprovou uma listagem `API` → `Procedure` → `SDT`; a documentação correspondente foi registrada como concluída. O histórico em [`IdeiasImplementadas_202607.md`](../historico/IdeiasImplementadas_202607.md) e os moldes atuais são o ponto de partida, não evidência de que todas as versões/perfis atuais estão validados.
- **Próximo passo recomendado:** em uma sessão dedicada, fazer uma comparação somente de leitura do estado atual do `Genexus-Open-API-Builder` com as skills XPZ atuais. Registrar decisão por decisão: fonte e data, se já está coberta no XPZ, diferença encontrada, evidência que falta e proposta. Apresentar o resultado antes de editar qualquer contrato normativo.
- **Depois da comparação:** fechar com o usuário o escopo (criar/manter, formato de entrada, perfis de endpoint e segurança); só então escolher uma KB de teste com versão e environment confirmados. A KB OnlineShopSS e o endpoint `GET /categories` são referências históricas, não uma seleção atual nem autorização para repetir operações.
- **Limite de autorização:** a aprovação desta versão cobre criar e commitar o plano. Ela não autoriza mudanças de skill/script, operações em KB, import, build, testes com efeitos colaterais ou push.

## 1. Propósito e fronteira

Organizar uma frente futura para que as skills XPZ possam criar **e manter** objetos GeneXus do tipo `API` com um fluxo repetível, conservador e validado. A frente deve reaproveitar as decisões que continuarem válidas no `Genexus-Open-API-Builder`, sem presumir que os dois repositórios têm a mesma finalidade ou que decisões anteriores continuam atuais.

A frente anterior de API — criação de uma tríade funcional `API` → `Procedure` → `SDT`, com prova de listagem HTTP — foi registrada como concluída em julho de 2026. Este plano não reclassifica aquela entrega como incompleta: trata de possíveis melhorias e de como revalidá-las antes de incorporá-las.

Este documento pode servir de ponto de retomada entre sessões, mas seu papel principal é preservar o raciocínio do plano. As regras executáveis e os contratos finais devem ser incorporados nos arquivos normativos responsáveis, depois de aprovados e comprovados.

## 2. Base documental conhecida

| Área | Estado conhecido | Limite a preservar |
| --- | --- | --- |
| Contrato `API` | [`api.md`](../xpz-builder/responsibilities-by-type/api.md) separa contrato do serviço, contrato de dados, dependências, validação por import real e evidência OpenAPI. | O YAML OpenAPI gerado é evidência complementar do contrato publicado; não é, por si só, fonte para gerar a `API` nem prova de segurança. |
| Moldes | [`01e-moldes-sanitizados-core.md`](../01e-moldes-sanitizados-core.md) tem um molde denso e uma tríade mínima autocontida; também registra a listagem `GET /categories` da OnlineShopSS. | A listagem funcional é um caso medido, não prova de que outros métodos ou formatos de resposta sejam universais. |
| Segurança GAM | [`api-gam-runtime.md`](../xpz-builder/responsibilities-by-type/api-gam-runtime.md) define a pré-condição manual de GAM e o smoke de enforcement. | `SecurityLevel`, build e OpenAPI não bastam para concluir que a autorização está sendo aplicada. Os fatos de runtime ali registrados são datados e precisam ser conferidos para a versão em uso. |
| Procedure e coleção | [`procedure.md`](../xpz-builder/responsibilities-by-type/procedure.md) liga `parm`, variáveis, `ATTCUSTOMTYPE` e `AttCollection`; distingue navegação `For each` do uso de BC. | O formato do payload precisa continuar coerente entre API, Procedure e SDT; não inferir BC apenas porque a Transaction está habilitada como Business Component. |
| Entrega XPZ | [`xpz-msbuild-import-export/SKILL.md`](../xpz-msbuild-import-export/SKILL.md) e [`xpz-msbuild-build/SKILL.md`](../xpz-msbuild-build/SKILL.md) separam exportação, inventário, importação real, build/publicação e confirmação funcional. | Preview não valida todos os requisitos de uma `API`; resultado de build não substitui chamada HTTP ao ambiente servido. |

## 3. Mudanças relacionadas já encontradas na base XPZ

As mudanças abaixo podem fortalecer uma frente de API, mas não constituem, isoladamente, um gerador de API:

1. **Integridade dos tipos e do pacote:** os gates do `xpz-builder` passaram a proteger drift de `Attribute` e `Domain`, e a identidade GUID de `Item`/`LevelInfo` em SDTs modernos durante o empacotamento. O gate de identidade do SDT não compara a assinatura funcional completa dos membros; a compatibilidade de tipos entre SDT, variáveis e parâmetros continua sendo uma área a avaliar para contratos de resposta.
2. **XSD para Domain/SDT:** [`xsd-to-domain-sdt.md`](../xpz-builder/xsd-to-domain-sdt.md) define uma trilha restrita para gerar ou atualizar `Domain`/`SDT` a partir de XSD. Pode ser adjacente quando um contrato XML exigir esses objetos, mas não é um importador de OpenAPI nem cria o objeto `API`.
3. **Observabilidade de importação/build:** os fluxos MSBuild exigem evidência mais explícita de watcher e leitura dos sinais da importação. Isso reduz o risco de declarar um roundtrip válido só porque houve um código de saída aparentemente bem-sucedido.
4. **Rastreio de dependências:** o KbIntelligence reconhece `API` como origem de relações e pode apoiar a localização de chamadas e tipos declarados. É evidência de triagem, não validação completa do contrato HTTP nem substituto da leitura do XML e do inventário do pacote.
5. **Contexto de gravação:** as regras de Transaction distinguem edição web, gravação via BC e gravação direta por Procedure. A implementação da API precisa declarar qual caminho usa antes de depender de rules ou eventos como validação.

## 4. Linhas candidatas de melhoria

Estas linhas são hipóteses de trabalho. Devem ser confirmadas, reduzidas ou descartadas depois da comparação atual com o `Genexus-Open-API-Builder` e da análise do caso de uso desejado.

### 4.1 Revalidar a ponte entre especificação e XML XPZ

- Reestudar no `Genexus-Open-API-Builder` quais entradas, decisões de modelagem e saídas pertencem de fato ao fluxo que se quer espelhar.
- Mapear cada decisão reutilizável para o lugar certo nas skills XPZ: modelo de `API`, Procedure, SDT/Domain, dependências, segurança, empacotamento ou validação.
- Não pressupor que a entrada será necessariamente YAML/OpenAPI. O repositório XPZ hoje descreve o YAML gerado como evidência complementar; transformar uma especificação externa em XML GeneXus seria uma decisão nova, que exige definição de escopo e prova própria.
- **Fronteira atual das tasks MSBuild de OpenAPI:** `GenerateOpenAPI` foi identificada como geradora de um arquivo de especificação a partir de objetos REST GeneXus já existentes, com `Generate OpenAPI Interface = Yes`; a coleta a encontrou no pipeline de deploy, não no build normal. `SpecifyOpenAPI` foi identificada como task de especificação do gerador OpenAPI nesse pipeline, mas seu contrato e comportamento detalhados não foram confirmados. A evidência disponível vem do inventário de tasks GeneXus 18 de 2026-05-06, sem documentação oficial offline completa; revalidar na versão-alvo.
- Essas tasks pertencem ao pipeline de especificação/publicação a partir de APIs GeneXus já existentes; a documentação disponível não mostra que recebam OpenAPI como entrada. Não são, portanto, um caminho comprovado para importar YAML/OpenAPI e criar um `API Object`. Permanecem fora do escopo XPZ por padrão, que trata objetos e sincronização, sem demanda atual demonstrada de publicação OpenAPI headless. Reconsiderar somente se um caso de uso real exigir essa publicação automatizada. Ler um YAML já gerado como evidência complementar do contrato público não reabre, por si só, a decisão. Registro da avaliação anterior: [`998-ideias-descartadas-e-porque.md`](../998-ideias-descartadas-e-porque.md), seções `SpecifyOpenAPI` e `GenerateOpenAPI`.

### 4.2 Delimitar perfis suportados de API

- Manter como ponto de partida os perfis já documentados: tríade mínima autocontida e listagem pública com coleção de SDT.
- Decidir, com evidência, se a frente também deve cobrir consulta de item, filtros/parâmetros, operações de escrita, múltiplos serviços, autenticação e autorização GAM.
- Para cada perfil aceito, documentar contrato de rota/método/assinatura, shape de entrada e saída, delegação à Procedure e dependências necessárias. Não generalizar a partir do único perfil de listagem já testado.

### 4.3 Fechar coerência entre serviço, Procedure e dados

- Fazer a revisão explícita atravessar `Service contract` → `Data contract` → `Calls and dependencies`, sem confundir forma pública com lógica interna.
- Verificar `parm`, variáveis, `ATTCUSTOMTYPE`, `AttCollection`, campos do SDT e o que a Procedure realmente preenche.
- Avaliar uma verificação determinística de assinatura funcional para `SDT/Item` e variáveis/parâmetros. A proteção de GUID de item não demonstra que o tipo, a nulabilidade, a coleção ou a estrutura continuam compatíveis.
- Em coleções, preservar a distinção observada: SDT de item simples e variável de saída declarada como coleção, salvo evidência específica de outro padrão.

### 4.4 Tornar dependências e pacote previsíveis

- Reavaliar a aresta `API → Procedure`: hoje a regra operacional exige Procedure no mesmo pacote ou já existente na KB, enquanto o gate de ordenação de lote não modela essa aresta. Decidir se a importação real continua sendo a autoridade suficiente ou se cabe um pré-gate estático explícito.
- Conferir inventário real do pacote e conciliar `API`, Procedures, SDTs, Domains, Transactions e demais dependências com a intenção da frente. Não inferir conteúdo do pacote pela lista solicitada ao exportador.
- Separar dependências necessárias de extras do export seletivo antes de importar.

### 4.5 Preservar fronteiras da prova funcional e de segurança

- Tratar como provas diferentes: XML/pacote, importação real, build no environment declarado, contrato público observado e resposta HTTP no endereço servido.
- Se segurança GAM estiver no escopo, manter separada a prova de enforcement: anônimo `401`, autenticado sem permissão `403`, autenticado com permissão `200` e, quando possível, revogação seguida de novo teste `403`.
- Avaliar a automação do smoke GAM como frente pós-deploy própria, não como substituto do preflight estático nem como requisito automático para toda API pública.

### 4.6 Definir o papel do KbIntelligence

- Avaliar consultas de dependências para descobrir chamadas e referências tipadas relevantes ao API Object.
- Declarar os limites de cobertura do índice em cada uso. Resultado vazio ou relação ausente não deve virar prova de inexistência quando a forma não for extraída.
- Usar a leitura dos XMLs e o inventário oficial para confirmar qualquer dependência que determine o pacote.

## 5. Sequenciamento sugerido

1. **Atualizar a coleta documental:** comparar o estado atual do `Genexus-Open-API-Builder` com os contratos XPZ atuais, apontando origem e data de cada decisão. Conferir também as ideias já registradas e não repetir pesquisa que já tenha resposta.
2. **Renovar a evidência empírica:** confirmar versões, gerador, ambiente e disponibilidade de uma KB de teste pequena. Repetir apenas os cenários cujo resultado possa ter mudado ou que ainda não tenham evidência suficiente.
3. **Fechar o escopo com o usuário:** decidir criação versus manutenção, formatos de entrada, perfis de endpoint, segurança incluída ou separada e quais ações serão automatizadas. Até aqui, somente leitura e proposta.
4. **Desenhar alterações localizadas:** escolher documentos normativos, moldes, verificações e testes afetados; registrar riscos, limites e critérios de aceitação. Separar alterações documentais de novos motores/scripts.
5. **Implementar após aprovação específica:** editar um recorte de cada vez, respeitar os contratos existentes e atualizar documentos relacionados. Qualquer criação de script novo exige a conversa e aprovação próprias previstas no `AGENTS.md`.
6. **Validar em KB de teste:** conferir pacote/inventário, importação real, build no environment correto e chamada HTTP. Não declarar segurança sem o smoke GAM correspondente.
7. **Fechar a frente:** registrar resultados e cobertura não testada nos documentos normativos/histórico apropriados; commit, push e limpeza continuam decisões separadas, salvo autorização explícita.

## 6. Critérios de aceitação a propor

- Um agente consegue seguir o contrato para criar e atualizar ao menos um perfil de `API` expressamente suportado, sem completar estrutura por analogia não documentada.
- A composição `API`/Procedure/SDT e as dependências de dados são coerentes e verificadas no pacote real.
- Um import real demonstra aceitação pela KB; preview não é apresentado como validação equivalente.
- Build e teste HTTP registram environment, método, rota, status e resumo do payload. A resposta coincide com o contrato declarado.
- Se GAM estiver no escopo, a conclusão de segurança depende da prova de enforcement, não apenas do build, da anotação ou do YAML.
- Cada afirmação geral fica identificada como regra, evidência de KB/versão específica, inferência ou hipótese; lacunas de cobertura permanecem visíveis.

## 7. Decisões ainda abertas

1. Qual é o insumo de criação pretendido: especificação OpenAPI, descrição funcional, XML XPZ de referência ou combinação deles?
2. A frente deve cobrir somente APIs novas ou também manutenção de APIs existentes?
3. Quais perfis de endpoint entram primeiro além do `GET` de coleção já medido?
4. A integração deve gerar XML diretamente, sugerir um delta para aprovação ou somente orientar a materialização de moldes?
5. Segurança GAM e seu teste automatizado pertencem a esta frente ou a uma evolução separada?
6. Qual KB e versão serão a referência atual para repetir os testes, considerando que as evidências de 2026-07 podem estar defasadas?

## 8. Referências iniciais

- [`xpz-builder/responsibilities-by-type/api.md`](../xpz-builder/responsibilities-by-type/api.md)
- [`xpz-builder/responsibilities-by-type/api-gam-runtime.md`](../xpz-builder/responsibilities-by-type/api-gam-runtime.md)
- [`xpz-builder/responsibilities-by-type/procedure.md`](../xpz-builder/responsibilities-by-type/procedure.md)
- [`xpz-builder/SKILL.md`](../xpz-builder/SKILL.md)
- [`xpz-builder/quality-checklist.md`](../xpz-builder/quality-checklist.md)
- [`xpz-builder/xsd-to-domain-sdt.md`](../xpz-builder/xsd-to-domain-sdt.md)
- [`xpz-msbuild-import-export/SKILL.md`](../xpz-msbuild-import-export/SKILL.md)
- [`xpz-msbuild-build/SKILL.md`](../xpz-msbuild-build/SKILL.md)
- [`scripts/README-kb-intelligence.md`](../scripts/README-kb-intelligence.md)
- [`01e-moldes-sanitizados-core.md`](../01e-moldes-sanitizados-core.md)
- [`historico/IdeiasImplementadas_202607.md`](../historico/IdeiasImplementadas_202607.md) — registro da frente API anterior, concluída em julho de 2026.
