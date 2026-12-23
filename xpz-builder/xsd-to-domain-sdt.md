# XSD to Domain / SDT — Contrato de geração e atualização

Satélite de `xpz-builder/SKILL.md` (satélite **por fluxo**, não por tipo). **Carregar este arquivo sempre que a frente criar ou atualizar `Domain` ou `SDT` a partir de arquivos `.xsd`.**

Se a frente não envolver `.xsd`, ignorar este satélite.

> **Escopo:** o agente **replica o comportamento do Import XSD** pela trilha XPZ/XML para que o usuário não precise usar a IDE. O Import XSD da IDE não é o caminho operacional — é a referência de comportamento.

---

## 1. Tipos de frente

- **Criação a partir de XSD:** objeto novo (`Domain` ou `SDT`).
- **Atualização por pacote XSD novo:** toca somente os membros acrescentados ou alterados pelo XSD (seções 4 e 5); o restante do objeto não é conferido nem "corrigido" (edição cirúrgica do `xpz-builder`).
- **Revisão geral:** somente com pedido explícito do usuário.
- **Reimportação excepcional pela IDE:** se um objeto for reimportado pela IDE, ele passa a contar como objeto novo para efeito de marca e classe (reavaliar e remarcar).

---

## 2. Classificação do objeto

- Classificar o objeto **apenas** com instrução explícita: do usuário, da documentação local (`.md`) da KB, de outra skill ou da marca de origem (seção 8). Sem instrução, **parar e perguntar**.
- Prefixo do nome e pasta (`Object/@parent`) **não** decidem pureza ou classe sozinhos.
- Esta skill não impõe nomes de classe (ex.: `pura`, `trabalho`, `espelho`); a marca de origem registra o nome que a documentação local usa.
- Classe mista ou indefinida → **parar e perguntar**.

---

## 3. Estrutura XSD → SDT

### 3.a Classe pura

O agente replica o comportamento do Import XSD conforme a seção **Prova e evidência (E3)**, inclusive a exceção do schema sem `targetNamespace`.

- Sem `idXmlInclude` nos membros.
- **Pré-requisito obrigatório:** **prova de reprodução** (seção 11.1) para a construção XSD usada. Sem prova de reprodução para a construção → **parar e perguntar**.

### 3.b Demais classes (trabalho / espelho / legado)

Regras fixas apenas para:

- `idXmlName` = nome do elemento no XSD;
- ordem da `sequence` conforme o XSD;
- todos os ramos de `choice` presentes na posição do `choice`, cada um com `idXmlIncludeNotNull` — inclusive ramos que sejam grupos (E7) — quando a classe é a que gera o XML enviado.

> **Atenção:** `idXmlIncludeNotNull` não garante exclusividade do `choice`; o código que preenche o SDT é responsável por garantir no máximo um ramo atribuído; em ramo `sdt:`, até uma simples leitura cria o ramo e o faz sair no XML (seção 6), então o código deve tocar só o ramo escolhido.

O restante da estrutura (grupo como `Level` aninhado ou `sdt:`, `ExternalName`, `soaptype`, coleção, `SdtItemXmlType`) vem do **molde da mesma classe** ou de **mapa declarado na documentação local**.

- `idXmlNamespace` deriva do XSD (schema dono do elemento), nunca copiado de molde de outro schema.
- Sem molde da mesma classe nem mapa declarado na documentação local → **parar e perguntar**.

### 3.c Construções autorizadas e bloqueios

É autorizado apenas o que foi medido em **E3** (classe pura) ou o que existe no molde/mapa da classe (demais classes). Qualquer outra construção XSD → **parar e perguntar**. Exemplos (lista não exaustiva):

- `complexContent` (`extension` / `restriction`)
- `xs:group` / `xs:attributeGroup`
- `xs:all`
- `xs:any` / `xs:anyAttribute`
- `ref` a elemento global
- `substitutionGroup` / `abstract` / `xsi:type`
- `xs:list` / `xs:union`
- `mixed`
- `xs:redefine` / `xs:override`
- tipos recursivos
- `choice` aninhado ou com `maxOccurs > 1`
- `sequence` dentro de `choice`
- `nillable`
- `elementFormDefault="unqualified"`
- `use` / `default` / `fixed` em atributo (`use="required"` implica atribuição obrigatória: tratar como membro obrigatório)
- `key` / `keyref` / `unique`

---

## 4. Tipo de cada membro novo

O XSD diz **"o que"** é o campo; o molde da classe diz **"como"** a KB o representa.

1. Identificar o tipo XSD do membro novo como `QName` (`namespace` + nome local), resolvido contra o XSD.
2. Procurar membro existente com o mesmo `QName` na mesma classe:
   - **(a)** no próprio objeto;
   - **(b)** em outro objeto da classe, pela marca de origem (seção 8), pela convenção da documentação local ou, como último recurso, pelo `soaptype` (`<namespace>.<nome-local>`; ponto inicial = namespace vazio; prefixo `http://www.w3.org/2001/XMLSchema.` = tipo interno) — **somente quando o `QName` `(namespace, nome-local)` for inequívoco** diante de `XSD-ORIGEM/v1`, dos schemas XSD da classe ou da documentação local. Não inferir o `QName` apenas cortando no último `.`: nomes locais com `.` ou namespaces diferentes podem colidir na mesma forma pontuada (ex.: `{urn:exemplo}a.b` vs `{urn:exemplo.a}b` produzem ambos `urn:exemplo.a.b`). Havendo ambiguidade, possível colisão de partição por `.` ou falta de confirmação, **não** copiar representação física pelo `soaptype` e seguir para **(c)** ou **(d)**. `soaptype` com ponto inicial (namespace vazio, ex.: `.TDec1302RTC`) é a forma que o Import XSD grava para tipo de schema sem `targetNamespace` usado dentro desse mesmo schema (E3): ele casa com a marca cujo `arquivo` é esse schema, mesmo que o `namespace` efetivo da marca seja o do includente, e isso **não** é divergência. Qualquer outro desencontro de namespace é ambiguidade: seguir para **(c)** ou **(d)**. O `soaptype` é apenas auxiliar: um rename de `Domain` não o atualiza (ver `02-regras-operacionais-e-runtime.md`, rename na IDE);
   - **(c)** regra explícita na documentação local;
   - **(d)** **parar e perguntar**.
3. Copiar a representação física (`ATTCUSTOMTYPE`, `Length`, `AttMaxLen`, `Decimals`, `soaptype`, `SdtItemXmlType`). `idBasedOn` só entra quando a convenção da classe ligar aquele tipo XSD àquele `Domain`/`Attribute`.
4. Na **classe pura**, o tipo segue **E3**; nas demais classes, **nunca** deduzir o tipo apenas a partir do XSD.

### Tipo XSD ainda inexistente na classe

- **Classe uniforme** (padrão declarado na documentação local) → aplicar; sem declaração → **parar e perguntar**.
- **Classe que tipa por `Domain`** → o agente **propõe** reaproveitar `Domain` equivalente (mesmo tipo base, tamanho, enumeração; ex.: tipo XSD `TDataRTC` reaproveitou o `Domain` de data existente) ou criar `Domain` clonando um `Domain` da mesma classe; o humano **aprova antes de gerar**.
  - `Domain` novo não possui baseline de comparação no gate 9-FD, mas o gate continua barrando colisão de nome/`fullyQualifiedName` na pasta `Domain/` e GUID já existente em `PackagedModule` (homônimo apenas embutido em `PackagedModule` não entra na colisão de nome). O risco restante é de consumidores, SQL/DBMS e Rebuild.
- **Facetas (somente na proposta aprovada):**
  - `enumeration` → `IDEnumDefinedValues`;
  - `maxLength` → `Length`/`AttMaxLen`;
  - `totalDigits`/`fractionDigits` e `minInclusive`/`maxInclusive` numéricos: construção não coberta (seção 3.c) → **perguntar**. Essas facetas não ocorrem nos XSDs fiscais medidos (E9); para tipo base numérico sem faceta, a tabela de E9 vale apenas como **referência observada** (exige prova de reprodução obrigatória na classe pura e confirmação no molde/mapa nas demais classes);
  - `pattern` restringe a escolha do tipo;
  - `pattern`, `min*`/`max*`, `whiteSpace`, `fixed`, `default` sem equivalente direto → registrar na marca (seção 8) ou **perguntar**.

---

## 5. Membro existente afetado pelo XSD novo

- **Tipo XSD anterior desconhecido** (ex.: `SDT` de trabalho sem marca de origem e sem `soaptype`): comparar apenas a representação física e **perguntar** antes de alterar o tipo; gravar a marca no primeiro toque.
- **`Domain` existente:** seguir integralmente a matriz do gate 9-FD (contrato em `xpz-builder/SKILL.md`, seção «Domain drift between front and acervo (9-FD)»; motor `scripts/GeneXusDomainDriftSupport.ps1`). Resumo **não exaustivo**:
  - propriedades condicionais e aumento de `Length`/`AttMaxLen` → exigem aprovação exata (`-ApprovedDomainChangesPath`);
  - enumeração (`IDEnumDefinedValues`): valor novo, identificador sem reuso, descrição e ordem → exigem aprovação exata;
  - **bloqueiam sempre:** remoção de valor e troca de valor gravado (o motor reporta ambas como remoção), reuso de identificador, mudança ausente↔vazio da enumeração, enumeração inválida, container ou `Part/@type` novo/trocado, `Description` ambígua ou que mudou de lugar, propriedade fora da lista condicional, redução de tamanho (`Length`/`AttMaxLen`), `ATTCUSTOMTYPE`, `Decimals`, `IsDefault`, `Signed` e `ATT_INITIAL_VALUE`.
  - Mudança que bloqueia sempre → **parar e perguntar**. Alternativas: ajuste pela IDE fora da trilha, ou criar `Domain` novo e repontar consumidores. Repontar consumidores tem três casos distintos:
    1. consumidor `Domain` = mudança condicional (exige aprovação exata);
    2. consumidor `Attribute` = bloqueio na assinatura de tipo de `Attribute` (`front-attribute-type-signature-drift`); apenas o reponteio exato `Domain:X` → `Domain:Y` em `idBasedOn` (com GUID canônico válido não zero) admite autorização explícita em `-ApprovedAttributeChangesPath` (`kind=attribute-drift-approvals`, `schemaVersion=1`, JSON UTF-8 sem BOM; não prova capacidade inteira, tipo físico em SGBD, DDL/reorg, consumidores, import, build ou runtime); demais mudanças estruturais e `idBasedOn` não elegíveis exigem ajuste pela IDE;
    3. item de `SDT` = o 9-FD de empacotamento compara a identidade de `Item`/`LevelInfo` (GUID) com o baseline em `SDT/` do acervo e bloqueia churn sem autorização exata em `-ApprovedSdtItemGuidChurnPath`, mas não valida tipagem/estrutura de membros; compensar com diff textual + validações da seção 11.
- **Membro removido ou renomeado no XSD** → **perguntar**; nunca apagar sozinho.
- **Posição mudou** → **perguntar**; membro novo entra na posição do XSD relativa aos vizinhos.
- **GUID:** objeto novo e `Item`/`LevelInfo` novos recebem GUIDs novos; existentes preservam seus GUIDs.

---

## 6. Omissão no XML (escopo: GeneXus 18, gerador .NET)

- **Propriedade:** no XML `idXmlInclude`; na IDE `XMLNullSerialization` (equivalência inferida, E8).
  - Ausência ou `idXmlIncludeAlways` = `Empty Tag` (inferido pelo nome; o único caso observado no acervo externo não foi medido em runtime);
  - `idXmlIncludeNotNull` = `No Tag`;
  - `Nil Tag` não possui literal XML conhecido nesta base → **perguntar**. (`xsi:nil` também pode surgir de data sem `NotNull`, via `[XmlElement(IsNullable=true)]`, sem `Nil Tag` — não medido em XML real).
- **Semântica (medida em E4/E6; grupos e coleções em «Escopo de tipo»):** com `idXmlIncludeNotNull`, a tag é omitida quando o código não atribuiu valor ao membro; valor atribuído sai no XML, inclusive `0` e texto vazio. **Exceção:** data/hora com `NotNull` é omitida por valor quando vale a data vazia/mínima do GeneXus (`DateTime.MinValue`), atribuída ou não.
- **Membro obrigatório no XSD** (inclusive atributo `use="required"`): deve ser sempre atribuído pelo código; `NotNull` não autoriza omitir dado exigido pelo schema.
- **Escopo de tipo:** vale para qualquer tipo escalar e também para grupos e coleções, com três regras distintas medidas no código gerado (E4):
  - **Grupo `Level` com `idXmlIncludeNotNull` no `LevelInfo` — regra do grupo:** se nenhum item do grupo tiver motivo para aparecer no XML (nenhum foi atribuído), o grupo inteiro não aparece. Basta um item com motivo para aparecer (valor atribuído, inclusive `0` ou texto vazio, ou item sem `idXmlIncludeNotNull`) para o grupo sair, com esse item.
    - **Fonte e decisão:** regra firme por decisão do mantenedor (2026-12-12), com base em mais de uma década gerando XML com SDT (E7), no uso amplo em SDTs que geram XML aceito pelo órgão receptor (E1: 128 grupos com `NotNull`), no smoke de 2026-12-11 (grupo com filho nunca preenchido foi omitido) e no código gerado (E4: o grupo só sai se existir e se algum filho tiver motivo para sair). **Não rebaixar para hipótese nem exigir validação adicional** em revisão. Só reabrir com evidência contrária medida (XML real ou código gerado mostrando grupo sem item com motivo para aparecer sendo emitido).
  - **Grupo como `Item` `sdt:` (SDT separado) com `idXmlIncludeNotNull` — regra diferente:** a tag sai se o objeto existir, **sem** olhar o conteúdo. O GeneXus cria o objeto no primeiro acesso ao membro, inclusive numa simples leitura de um campo dele. Portanto: ramo nunca tocado pelo código não sai; ramo tocado de qualquer forma sai, mesmo sem nenhum filho preenchido. Em `choice` com ramos `sdt:`, o código que preenche o SDT deve tocar **somente** o ramo escolhido.
  - **Coleção com `idXmlIncludeNotNull`:** omitida quando vazia (sai só se existir e tiver ao menos um item).
- **`EmptyAsNull`:** converte entrada vazia em nulo e **não** controla a omissão da tag no `ToXml()`. O literal no XML é `Yes`; **não** "corrigir" para os rótulos do enum da IDE (`Empty as Null`, etc.).
- **Default para membro novo:** seguir o padrão da classe (pura: nenhum `idXmlInclude`; trabalho: seguir o molde). Não transforma `minOccurs=0` em padrão automático de `NotNull`; sem molde → **perguntar**.

---

## 7. Documentation (`Part type="babf62c5-0111-49e9-a1c3-cc004d90900a"`)

- **Motor em lote:** `scripts/Edit-GeneXusXmlBatchMetadata.ps1`, operação `setDocumentation` (motor `scripts/GeneXusXmlBatchMetadataSupport.ps1`, `Invoke-GeneXusSetDocumentationPatch`):
  - troca o bloco `<InnerHtml>` inteiro (não substitui o `<Part>`: `<Properties>` e demais filhos ficam preservados); insere `<InnerHtml>` quando ausente (exige `<Properties>` ou tag colapsada para ancorar); remove `<InnerHtml>` quando o novo valor é `null`; grava sempre como `CDATA` (texto antes escapado passa a `CDATA`);
  - em objeto existente, `expected.documentation` recebe o texto atual **cru** (conteúdo do `CDATA` sem decodificar, ou texto escapado como está; `null` = sem `InnerHtml`; `""` = vazio); em objeto novo, `expected` é proibido;
  - códigos do motor: `ANCHOR_NOT_FOUND`, `ANCHOR_AMBIGUOUS`, `ATTRIBUTE_INSERTION_ANCHOR_NOT_FOUND`, `PRECONDITION_MISMATCH`, `CDATA_UNSAFE` (`]]>`), `PAYLOAD_EOL_INVALID` (CR solto; LF/CRLF são normalizados para o EOL do arquivo), `DEGRADED_ACCENTS_INTRODUCED` (palavra da wordlist `scripts/ptbr-accent-wordlist.json` no payload novo; a lista é finita), `NOOP`;
  - degradação já existente no texto atual gera apenas aviso, mas o payload novo inteiro é medido: texto humano preservado que contenha palavra da wordlist bloqueia. **Política:** propor ao usuário corrigir a acentuação desse texto (mudança de conteúdo humano, exige aprovação explícita) **ou**, com aprovação explícita, usar `-AllowDegradedAccents` **junto com** `"allowDegradedAccents": true` na operação do manifesto (o motor exige os dois) somente quando a palavra vier do texto humano preservado, **nunca** da marca;
  - rodar sem `-Apply` antes; `checksumStale` é esperado e não equivale a `ok`.
- **9-FD:** para `Domain`, compara atributos da raiz (`name`, `fullyQualifiedName`, `moduleGuid`, `parentGuid`, `description`), `Object/Properties` e `Object/Part/Properties`; `<InnerHtml>` não entra na comparação. Para `SDT`, o 9-FD cobre `lastUpdate` e `Object/@type` e, no empacotamento, compara a identidade de `Item`/`LevelInfo` (GUID) contra o baseline em `SDT/` do acervo via `-ApprovedSdtItemGuidChurnPath`; não há comparação de tipagem estrutural de membros, então compensar com o diff obrigatório do `xpz-builder` e as validações da seção 11.
- **Origem da cópia:** acervo oficial; em rodada sucessiva com edição ainda não importada, a rodada anterior (regra existente); após import + reexport, recopiar do acervo.
- **`IsDefault`:** em objeto existente, preservar o `<Part>` como veio; em `Domain` novo clonado, o `IsDefault` do molde faz parte do molde.
- **Ordem na mesma rodada:** edição cirúrgica de membros, depois `setDocumentation`, depois conferir o `lastUpdate` persistido. Se o primeiro bump vier elevado por baseline futuro, recarimbar com `scripts/Set-GeneXusXmlLastUpdate.ps1` antes de empacotar (tolerância de futuro do envelope).

---

## 8. Marca: Documentation como canal de informação para agentes

Princípio geral (ver `02-regras-operacionais-e-runtime.md` e ponteiro em `08-guia-para-agente-gpt.md`): a Documentation guarda informação útil que não tem lugar em outra parte do objeto; não repete o XML; é legível por humano, mas a finalidade principal é informar o agente. Primeiro uso: **marca de origem XSD** (cuja gramática v1 tem este satélite como único dono).

### Formato v1 (uma entrada por linha)

```text
XSD-ORIGEM/v1: pacote=<versão-do-pacote>; arquivo=<arquivo.xsd>; namespace=<ns ou vazio>; tipo=<complexType ou simpleType>; classe=<nome-local>
XSD-MEMBRO/v1: membro=<nome>; tipoXsd={<namespace>}<nome-local>; escolha=<texto>
```

- `XSD-ORIGEM/v1`: repetível por arquivo/tipo; para tipos primitivos W3C, usar `arquivo=W3C-XMLSchema`. `arquivo` é o `.xsd` onde o tipo é declarado; `namespace` é o **namespace efetivo do tipo no uso**: quando o arquivo não declara `targetNamespace` e é incluído (`xs:include`) por outro schema, vale o namespace do includente (ex.: `DFeTiposBasicos_v1.00.xsd` incluído pelo leiaute da NF-e → `http://www.portalfiscal.inf.br/nfe`); fica vazio só quando não há includente. O mesmo critério vale para o `{namespace}` de `tipoXsd`.
- `XSD-MEMBRO/v1`: registrar apenas o que não se deduz diretamente do XML (na classe de trabalho, o membro simples não possui `soaptype`, portanto o tipo XSD só existe aqui). `tipoXsd` usa notação Clark (`{<namespace>}<nome-local>`, ou `{}<nome-local>` quando o namespace for vazio), preservando namespace e nome local sem colisão.
- Valores sem `;`, `=` nem `]]>`; texto em UTF-8 com acentuação correta (palavras da wordlist sem acento bloqueiam o motor); os placeholders `<...>` não devem ser copiados literalmente.

### Composição do `InnerHtml`

- Texto humano (se houver) + linhas da marca.
- A frase legada padrão ("Os Soap Types deste SDT estao descritos neste arquivo de schema: X.xsd.") é substituída pela marca **nos objetos tocados**, porque a marca cobre o mesmo conteúdo (inclusive vários arquivos e tipos primitivos W3C). Como essa frase foi gravada por agente e não pelo Import XSD (E5), a substituição não afasta a réplica do comportamento da IDE; além disso, a Documentation fica fora da prova de reprodução (seção 11.1).
- Objetos **não tocados** mantêm a frase legada; o leitor (`xpz-reader`) a reconhece como fonte válida de "SDT vem de X.xsd".
- A composição é responsabilidade do agente (o motor `setDocumentation` não faz merge).

### Regras de leitura e precedência

- **Leitura:** tratar `<P>`, `</P>`, `<br>`, `<div>` como quebra de linha; remover demais tags; decodificar entidades (inclusive `&#59;`, `&#61;`); normalizar espaços nas bordas de chave e valor; aceitar `InnerHtml` em `CDATA` ou escapado; chaves desconhecidas preservadas; linha inválida ignorada com aviso; duplicata idêntica ignorada; duplicata divergente → **perguntar**. A limpeza de HTML vale apenas para ler; nunca regravar o texto limpo sobre HTML existente sem pedido.
- **Onde procurar (ordem de leitura):** frente atual → frente anterior ainda não importada → acervo → `.md` local.
- **Divergência** entre fontes (marca × marca, marca × frase legada, marca × doc local, marca × instrução do usuário): **parar e perguntar**, nunca resolver em silêncio.
- `description` do membro (`Item`) fica para humanos; a `description` da raiz de `Domain` é comparada no 9-FD.
- Marcar somente objetos tocados pela frente.

---

## 9. Entrada/saída

- Escrever somente na frente de importação (`ObjetosGeradosParaImportacaoNaKbNoGenexus/<Frente>/`), nunca no snapshot oficial (`ObjetosDaKbEmXml`) nem na KB nativa.
- Edição de membros pelo editor cirúrgico (`scripts/Edit-GeneXusXmlSurgical.ps1`); alteração de Documentation pelo motor em lote (`scripts/Edit-GeneXusXmlBatchMetadata.ps1`).
- `lastUpdate` pelo contrato existente: `-NewObjectNotImported` no editor cirúrgico e em `scripts/Set-GeneXusXmlLastUpdate.ps1`; `-NewObjectsNotImported` no lote.
- Encoding UTF-8 sem BOM; preservar EOL.
- Empacotar com `scripts/New-XpzImportPackage.ps1` (envelope, `ObjectsIdentityMapping`, inventário pós-pacote).
- Tratar `parent`, `moduleGuid` e `fullyQualifiedName` do objeto novo pelo molde da classe.
- Este contrato **não** rebaixa o risco de `SDT` («clonagem muito controlada», `03-risco-e-decisao-por-tipo.md`).

---

## 10. Checklist criar × atualizar

Antes de concluir a frente XSD → `Domain`/`SDT`, confirmar:

- [ ] Classe do objeto confirmada por fonte explícita (usuário, doc local, outra skill ou marca); sem classe definida ou mista → parado e perguntado
- [ ] Pré-requisito estrutural atendido: **prova de reprodução** (seção 11.1) para classe pura, ou **molde/mapa da mesma classe** para demais classes
- [ ] Construções XSD verificadas contra a lista autorizada (seção 3.c); qualquer construção não coberta → parado e perguntado
- [ ] Identidade, GUIDs (novos em objeto/Item/LevelInfo novos; preservados nos existentes), `parent`, `moduleGuid` e `fullyQualifiedName` conferidos contra o molde da classe
- [ ] Estrutura e ordem XSD respeitadas (inclusive todos os ramos de `choice` quando aplicável, com `idXmlIncludeNotNull` na classe que gera XML enviado)
- [ ] Tipo de cada membro novo resolvido pela hierarquia da seção 4 (nunca deduzido só do XSD fora da classe pura)
- [ ] Membro existente afetado tratado conforme seção 5 (matriz 9-FD para `Domain`, sem remoção/renomeação automática)
- [ ] Omissão no XML e membro obrigatório tratados conforme seção 6 (`idXmlIncludeNotNull` vs `EmptyAsNull`)
- [ ] Documentation e marca (`XSD-ORIGEM/v1`, `XSD-MEMBRO/v1`) compostas e aplicadas via `setDocumentation` apenas nos objetos tocados (seções 7–8)
- [ ] Gate 9-FD executado e aprovado; impacto em consumidores de `Domain`/`SDT` alterado avaliado e declarado
- [ ] `lastUpdate` final conferido e empacotamento via `New-XpzImportPackage.ps1` concluído
- [ ] Três provas da seção 11 executadas ou declaradas explicitamente como não feitas (exceto a prova de reprodução na classe pura, que é obrigatória)

---

## 11. Validação — três provas separadas

1. **Prova de reprodução (fidelidade ao Import XSD; obrigatória na classe pura):** para cada construção XSD usada, o agente regenera a partir do XSD um `SDT`/`Domain` puro já existente no acervo e compara com o XML do acervo campo a campo. Ficam fora da comparação apenas: `guid` (do objeto e dos `Item`/`LevelInfo`), `lastUpdate`, `checksum`, `user`, `versionDate` e a Documentation. Resultado idêntico libera a construção e prova que aquele objeto é molde intacto. Divergência → a regra ou o molde não servem; **parar e perguntar**. Intactidade não se prova por prefixo, pasta nem pela ausência de `idXmlInclude`; declaração humana registrada é complemento, não substituto.
2. **Aceite da KB:** importação do pacote (quando autorizada) + reexportação + comparação estrutural com a mesma lista de exclusões. Prova que a KB aceitou e como reserializa; **não** prova fidelidade ao Import XSD. Sem importação autorizada: registrar `"aceite não verificado"`.
3. **XML emitido contra o XSD:** quando houver código que preencha o `SDT`, validar amostras contra o `.xsd`, cobrindo por construção usada: cada ramo de `choice`, membro opcional ausente e presente, coleção vazia e preenchida e valores de fronteira relevantes. Sem código: registrar `"não validado contra XSD"`.

Build quando autorizado (trilha `xpz-msbuild-build`).

---

## Prova e evidência

Rótulos conforme `02-regras-operacionais-e-runtime.md` («Níveis de confianca de fonte»):

- **E1–E6:** `Inferência forte — evidência de KB externa inspecionada` (KB real, GeneXus 18, gerador .NET, família NF-e; E1–E5 em estudo somente leitura de 2026-12-11/12 e E6 em smoke de runtime na mesma KB, ver E6; versão/build e objetos de referência registrados na rastreabilidade privada). Exige validação na KB alvo antes de importar.
  - **E1 — `idXmlInclude` no acervo externo:** `<Property><Name>idXmlInclude</Name><Value>idXmlIncludeNotNull</Value></Property>` observado 2522× e `<Value>idXmlIncludeAlways</Value>` 1×, somente em `SDT` (0 em `Domain`), em `<Item>` (2395×) e `<LevelInfo>` (128×), inclusive em `Item` `sdt:` e coleção, e em tipos numérico (312×), booleano (72×) e data (77×). Nenhum literal correspondente a `Nil Tag`.
  - **E2 — `SDT` puro intacto:** zero `idXmlInclude`. Os `NotNull` da família fiscal estavam nos SDTs de trabalho e espelhos, inclusive em membros obrigatórios.
  - **E3 — Comportamento do Import XSD** (cruzamento XSD × XML de SDT puro intacto × C# gerado): `complexType` nomeado e resolvido → `ATTCUSTOMTYPE=sdt:<prefixoPuro><Tipo>` + `soaptype=<ns>.<Tipo>`; `complexType` anônimo → `Level` aninhado (`LevelInfo` com `idXmlName`/`idXmlNamespace`); nome do SDT = `<prefixoPuro>` + nome do tipo, `ExternalName` = nome do tipo (ou elemento raiz em alguns casos), `ExternalNamespace` = namespace efetivo; `idXmlNamespace` = namespace do schema dono do elemento (vazio em atributo); `soaptype`: `http://www.w3.org/2001/XMLSchema.<tipo>` (interno), `<targetNamespace>.<Tipo>` (nomeado) ou `.<Tipo>` (sem `targetNamespace`); `simpleType` nomeado e resolvido → `Domain` `<prefixoPuro><Tipo>` (`bas:Character` 9999; `enumeration` → `IDEnumDefinedValues`; `pattern` perdido); `simpleType` anônimo → `Character` 9999 + tipo base; exceção de schema sem `targetNamespace` (ex.: `DFeTiposBasicos_v1.00.xsd` via `xs:include`): elemento **declarado dentro** de um tipo desse schema e tipado com outro tipo do mesmo schema → `bas:Character` 9999 + `soaptype=.<Tipo>`, sem `Domain` nem `sdt:`, mesmo que o namespace efetivo do elemento seja o do schema includente (ex.: `vBC` e `gDif` num SDT puro de `TCIBS_NFe`); o mesmo tipo referenciado a partir do leiaute (schema com `targetNamespace`) vira `sdt:`/`Domain` normalmente, com `soaptype` no namespace do includente (ex.: membro que referencia `TTribNFe`, declarado em `DFeTiposBasicos_v1.00.xsd`, tem `soaptype=http://www.portalfiscal.inf.br/nfe.TTribNFe`); não há `Domain` puro para tipo usado só dentro desse schema (ex.: `TDec1302RTC`); `choice` → ramos como irmãos sem `idXmlInclude` (perde `minOccurs` do `choice`); `maxOccurs>1` → membro `<elemento>s`, `AttCollection=True`, `idCollectionItemName`, `idXmlName` e `idXmlCollectionItemName` = nome do elemento, `idWRAPPEDCOLLECTION=idXmlCollectionSequence` (coleção de anônimo → `Level` `<elemento>s`); `xs:attribute` → `Item` com `SdtItemXmlType=Attribute`; `simpleContent/extension` → `Item` `Value` (`SdtItemXmlType=Value`) + atributos. Ressalva: vários SDTs puros haviam sido editados após o import.
  - **E4 — C# gerado (.NET):** `NotNull` em numérico/texto → `ShouldSerialize<Prop>()` mede se foi atribuído (flag interna), logo `0` e texto vazio atribuídos saem no XML; data/hora com `NotNull` → omitida por valor (`!= DateTime.MinValue`); membro sem `idXmlInclude` sai sempre; data sem `NotNull` recebe `[XmlElement(IsNullable=true)]`. Grupos e coleções (leitura do `.cs` em 2026-12-12, um SDT de trabalho da NF-e (grupo e coleção) e um SDT espelho de tipos básicos da NF-e (ramos `sdt:`), confirmados num SDT de outro documento fiscal): grupo `Level` com `NotNull` → `ShouldSerialize` = objeto existe **e** `ShouldSerializeSdtJson()` do grupo, que é o "OU" dos filhos (e devolve `true` direto quando algum filho não tem `NotNull`); `Item` `sdt:` com `NotNull` → `ShouldSerialize` = objeto existe, e o getter cria o objeto no primeiro acesso; coleção com `NotNull` → objeto existe **e** `Count > 0`. Gerador Java não medido.
  - **E5 — Documentation:** 139 SDTs e 5 Domains com `InnerHtml`; 27 textos distintos, quase todos com a frase "Os Soap Types deste SDT estao descritos neste arquivo de schema: X.xsd." (gravada por agente em frentes anteriores, não gerada pelo Import XSD).
  - **E6 — Smoke de runtime `ToXml` (2026-12-11):** smoke com import de objetos de teste e execução de `ToXml()` na mesma KB externa de E1–E5 (não é leitura somente; rótulo `Inferência forte — evidência de KB externa inspecionada`, artefatos na rastreabilidade privada). `Character` apenas com `EmptyAsNull=Yes` e nunca atribuído emitiu `<campo />`; com `idXmlIncludeNotNull` e nunca atribuído foi omitido. Grupo (`Level`) com `idXmlIncludeNotNull` no `LevelInfo`, cujo único filho também tinha `idXmlIncludeNotNull` e nunca foi atribuído: o grupo inteiro foi omitido (`smoke-lote2-0.1-omit-vazios.xml`); com o filho preenchido, o grupo saiu com o filho (`smoke-lote2-0.1-omit-preenchidos.xml`). Data (`dPerda`, tipo XSD `TDataRTC`): com `idXmlIncludeNotNull` e nunca atribuída, foi omitida (`smoke-lote2-0.1-estorno-dfe-vazio.xml`); sem `idXmlInclude`, saiu `<dPerda />` (`smoke-lote2-0.1-estorno-nfe-vazio.xml`); preenchida com `2026-12-11`, saiu com o valor nos dois casos. Nos mesmos XMLs, numéricos sem `idXmlInclude` e nunca atribuídos saíram como tag vazia. `EmptyAsNull` apareceu no acervo apenas com o literal `Yes`.
- **E7:** `Relato não rastreado` (mantenedor, corroborado por E4): `NotNull` omite quando não atribuído para qualquer tipo e também para grupos; `0` obrigatório atribuído sai; no SDT que gera XML enviado, todos os ramos de `choice` recebem `NotNull` para evitar tag vazia rejeitada pelo órgão receptor.
- **E8:** `Regra documentada` (catálogo da skill oficial `nexa`, `gx-properties.json`): `XMLNullSerialization` = enum{`Empty Tag`, `No Tag`, `Nil Tag`}; `EmptyAsNull` = enum{`No Nulls`, `Empty as Null`, `Blank as Null`, `Compatible`}; `ExternalName` = "Name used for service parameter when SDT item is exposed". A equivalência `XMLNullSerialization` ↔ `idXmlInclude` é inferência (E1 + E4); a descrição "Omit when empty" diverge do medido em .NET ("omite quando não atribuído"), prevalecendo o medido no escopo .NET.
- **E9:** `Inferência forte — evidência de KB externa inspecionada` (2026-12-12, cruzamento `.xsd` × objeto da KB × `.cs` gerado). Nenhum dos 26 `.xsd` disponíveis (NF-e e Eventos `PL_010i_v1.02`) usa `totalDigits`, `fractionDigits` ou base numérica `xs:`; os "decimais" fiscais são `xs:string` com `pattern` e nenhum `Domain` de documento fiscal da KB é `bas:Numeric`. Em membros de `SDT` com `soaptype=http://www.w3.org/2001/XMLSchema.<tipo>`, o tipo base sem faceta vira `bas:Numeric` com `AttMaxLen` = `Length` e sem `Signed`:

  | Base XSD | GeneXus | Tipo no `.cs` |
  |---|---|---|
  | `byte` / `unsignedByte` | Numeric(2) | `short` |
  | `short` / `unsignedShort` | Numeric(4) | `short` |
  | `int` / `integer` / `unsignedInt` | Numeric(9) | `int` |
  | `long` | Numeric(12) | `long` |
  | `decimal` | Numeric(18,2) | `decimal` |
  | `double` | Numeric(18,7) | `decimal` |
  | `float` | Numeric(10,2) | `decimal` |

  Ressalvas: parte desses `SDT`s pode ter vindo de importação de WSDL, não do Import XSD; os XSDs de origem não estavam disponíveis para confirmar ausência de facetas; membros com `Decimals` diferente ou `Signed=True` pareciam editados à mão e ficaram fora. `Signed` ausente mesmo onde o XSD admite negativo: confirmar no molde da classe antes de gerar.
