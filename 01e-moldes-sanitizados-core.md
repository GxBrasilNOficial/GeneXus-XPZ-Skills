# 01e - Moldes Sanitizados Core

## Papel do documento
empirico e materializavel

## Objetivo
Concentrar moldes sanitizados centrais de tipos core e contratos recorrentes usados na trilha XPZ.

## Moldes sanitizados completos de Procedure e DataProvider

- Evidencia direta: esta base agora contem 2 moldes XML sanitizados completos de `Procedure` e 2 de `DataProvider`.
- Inferencia forte: esse conjunto complementa os moldes já existentes de `WebPanel` e `Transaction`, reduzindo a necessidade de consulta adicional ao acervo bruto para prototipos controlados desses dois tipos.
- Hipotese: para `Procedure` muito densa ou `DataProvider` com saida muito especializada, ainda pode ser necessário buscar molde bruto comparavel adicional.

### Molde sanitizado de Procedure 1 - `PRCExemploMinimo`

- Perfil: `Procedure` mínima, com inventario recorrente de `Part` e quase nenhum conteúdo interno.
- Uso operacional: boa casca para testes de serializacao, stub server-side e verificacao do envelope estrutural do tipo.

```xml
<?xml version="1.0" encoding="utf-8"?>
<Object parentGuid="624fa1ae-7a20-4d68-bc8a-b54254fa3ce7" user="SANITIZED\\USER" versionDate="0001-01-01T00:00:00.0000000" lastUpdate="2025-03-27T22:31:45.0000000Z" checksum="ac868db7f602aeb0f9d9f1c51a919527" fullyQualifiedName="PRCExemploMinimo" moduleGuid="afa47377-41d5-4ae8-9755-6f53150aa361" guid="d6ecd738-8c9a-4361-9a4e-f638fbd98067" name="PRCExemploMinimo" type="84a12160-f59b-4ad7-a683-ea4481ac23e9" description="Procedure Exemplo Minima" parent="PastaExemploProcedure" parentType="00000000-0000-0000-0000-000000000008">
  <Part type="528d1c06-a9c2-420d-bd35-21dca83f12ff">
    <Properties />
  </Part>
  <Part type="c414ed00-8cc4-4f44-8820-4baf93547173">
    <Properties />
  </Part>
  <Part type="9b0a32a3-de6d-4be1-a4dd-1b85d3741534">
    <Properties />
  </Part>
  <Part type="763f0d8b-d8ac-4db4-8dd4-de8979f2b5b9">
    <Properties />
  </Part>
  <Part type="e4c4ade7-53f0-4a56-bdfd-843735b66f47">
    <Properties />
  </Part>
  <Part type="ad3ca970-19d0-44e1-a7b7-db05556e820c">
    <Help>
      <HelpItem>
        <Language>88313f43-5eb2-0000-0028-e8d9f5bf9588-Portuguese</Language>
        <Content />
      </HelpItem>
    </Help>
    <Properties>
      <Property>
        <Name>IsDefault</Name>
        <Value>False</Value>
      </Property>
    </Properties>
  </Part>
  <Part type="babf62c5-0111-49e9-a1c3-cc004d90900a">
    <Properties />
  </Part>
  <Properties>
    <Property>
      <Name>Name</Name>
      <Value>PRCExemploMinimo</Value>
    </Property>
    <Property>
      <Name>IsDefault</Name>
      <Value>False</Value>
    </Property>
  </Properties>
</Object>

```

### Molde sanitizado de Procedure 2 - `PRCExemploParm`

- Perfil: `Procedure` curta com `parm(out:...)` e variável baseada em dominio.
- Uso operacional: boa referencia para clonagem controlada quando o alvo tiver parâmetro simples e variável associada.

```xml
<?xml version="1.0" encoding="utf-8"?>
<Object parentGuid="988004e2-6090-42c3-9603-c073172b75a6" user="SANITIZED\\USER" versionDate="0001-01-01T00:00:00.0000000" lastUpdate="2017-11-30T13:14:40.0000000Z" checksum="f03125659ba83a8972206dfeb9b0dfc8" fullyQualifiedName="PRCExemploParm" moduleGuid="afa47377-41d5-4ae8-9755-6f53150aa361" guid="96caabbb-924a-4d2b-83f9-62e5e192608a" name="PRCExemploParm" type="84a12160-f59b-4ad7-a683-ea4481ac23e9" description="Procedure Exemplo Parm" parent="PastaExemploProcedure" parentType="00000000-0000-0000-0000-000000000008">
  <Part type="528d1c06-a9c2-420d-bd35-21dca83f12ff">
    <Properties />
  </Part>
  <Part type="c414ed00-8cc4-4f44-8820-4baf93547173">
    <Properties />
  </Part>
  <Part type="9b0a32a3-de6d-4be1-a4dd-1b85d3741534">
    <Source><![CDATA[parm(out:&DomainExemploTipoOperacaoA);
]]></Source>
    <Properties>
      <Property>
        <Name>IsDefault</Name>
        <Value>False</Value>
      </Property>
    </Properties>
  </Part>
  <Part type="763f0d8b-d8ac-4db4-8dd4-de8979f2b5b9">
    <Properties />
  </Part>
  <Part type="e4c4ade7-53f0-4a56-bdfd-843735b66f47">
    <Variable Name="DomainExemploTipoOperacaoA">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>DomainExemploTipoOperacaoA</Value>
        </Property>
        <Property>
          <Name>idBasedOn</Name>
          <Value>Domain:DomainExemploTipoOperacaoA</Value>
        </Property>
      </Properties>
    </Variable>
    <Properties>
      <Property>
        <Name>IsDefault</Name>
        <Value>False</Value>
      </Property>
    </Properties>
  </Part>
  <Part type="ad3ca970-19d0-44e1-a7b7-db05556e820c">
    <Help>
      <HelpItem>
        <Language>88313f43-5eb2-0000-0028-e8d9f5bf9588-Portuguese</Language>
        <Content />
      </HelpItem>
    </Help>
    <Properties>
      <Property>
        <Name>IsDefault</Name>
        <Value>False</Value>
      </Property>
    </Properties>
  </Part>
  <Part type="babf62c5-0111-49e9-a1c3-cc004d90900a">
    <Properties />
  </Part>
  <Properties>
    <Property>
      <Name>Name</Name>
      <Value>PRCExemploParm</Value>
    </Property>
    <Property>
      <Name>IsDefault</Name>
      <Value>False</Value>
    </Property>
  </Properties>
</Object>
```

### Recorte sanitizado de Procedure grande - `PRCExemploRelatorioVolumesPendentes`

- Perfil: `Procedure` densa com `if/endif`, `do case/endcase` e comentarios estruturais `//if` já existentes no `Source`.
- Uso operacional: recorte de apoio para o `Gate visual de Source`; preservar os comentarios estruturais humanos ajuda a leitura na IDE e evita piorar legibilidade herdada.
- Evidencia direta: no objeto real examinado na KB, os comentarios `//if` aparecem como apoio de leitura em blocos com aninhamento e fechamento visual relevante.
- Inferencia forte: quando uma edicao local mexe em fechamento de bloco, o foco da revisao deve incluir o trecho afetado e o contorno visual imediato, sem tentar "limpar" comentarios estruturais úteis.
- Inferencia forte: o mesmo recorte serve como apoio para um gate leve de sanidade do `Source`, revisando pares como `If/EndIf` e `Do Case/EndCase` antes do empacotamento.
- Uso operacional: quando um bloco novo for inserido em `Source` grande, preferir sintaxe conservadora e comparar o delta com um bloco semelhante já existente no mesmo objeto antes de aceitar a consolidacao.

```xml
<?xml version="1.0" encoding="utf-8"?>
<Object parentGuid="3fd96d57-5faf-4631-a0d8-af1d7a4fcee1" user="SANITIZED\\USER" versionDate="0001-01-01T00:00:00.0000000" lastUpdate="2026-04-16T18:05:46.0000000Z" checksum="SANITIZEDCHECKSUM" fullyQualifiedName="PRCExemploRelatorioVolumesPendentes" moduleGuid="afa47377-41d5-4ae8-9755-6f53150aa361" guid="SANITIZED-GUID" name="PRCExemploRelatorioVolumesPendentes" type="84a12160-f59b-4ad7-a683-ea4481ac23e9" description="Procedure Exemplo Relatorio Volumes Pendentes" parent="Volume" parentType="00000000-0000-0000-0000-000000000008">
  <Part type="528d1c06-a9c2-420d-bd35-21dca83f12ff">
    <Source><![CDATA[//if &ComSubmit
if &ComSubmit

    procExemploCriaSessaoEmpresa(&EmpresaId, "")
    procExemploCriaSessaoUsuario(&UsuarioId, "")

endif

&AgoraNaEmpresa = procExemploAgora(&EmpresaId)

//if &Finalizando
if not &Finalizando

    //if &ComPrecoDeEntrada or &ComPrecoDeVenda
    if &ComPrecoDeEntrada or &ComPrecoDeVenda
        &Aviso = "Exemplo de bloco com comentario estrutural preservado"
    endif

endif]]></Source>
  </Part>
</Object>
```

### Molde sanitizado de DataProvider 1 - `DPExemploLista`

- Perfil: `DataProvider` simples com saida de colecao declarada no próprio `Source`.
- Uso operacional: boa referencia para saida pequena baseada em estrutura repetida.

```xml
<?xml version="1.0" encoding="utf-8"?>
<Object parentGuid="fbf65a0f-f5fe-40b5-9328-ac966656d448" user="SANITIZED\\USER" versionDate="0001-01-01T00:00:00.0000000" lastUpdate="2009-07-22T19:06:02.0000000Z" checksum="2c78d22a9661e372b2cefb9d31d6018c" fullyQualifiedName="DPExemploLista" moduleGuid="afa47377-41d5-4ae8-9755-6f53150aa361" guid="9fed987b-56be-4e31-9e9f-09f7c9b959c3" name="DPExemploLista" type="2a9e9aba-d2de-4801-ae7f-5e3819222daf" description="DPExemploLista" parent="PastaExemploDP" parentType="00000000-0000-0000-0000-000000000008">
  <Part type="1d8aeb5a-6e98-45a7-92d2-d8de7384e432">
    <Source><![CDATA[SdtExemploLista
{
	SdtExemploListaItem
	{
		RValnum =1
		RValtext = 'RegiaoA'
		RCountry = 'PaisA'
	}
	SdtExemploListaItem
	{
		RValnum =1
		RValtext = 'RegiaoB'
		RCountry = 'PaisB'
	}
	SdtExemploListaItem
	{
		RValnum =1
		RValtext = 'RegiaoC'
		RCountry = 'PaisC'
	}
	SdtExemploListaItem
	{
		RValnum =4
		RValtext = 'RegiaoD'
		RCountry = 'PaisD'
	}
	SdtExemploListaItem
	{
		RValnum =1
		RValtext = 'RegiaoE'
		RCountry = 'PaisE'
	}
	SdtExemploListaItem
	{
		RValnum =2
		RValtext = 'RegiaoF'
		RCountry = 'PaisF'
	}
	SdtExemploListaItem
	{
		RValnum =1
		RValtext = 'RegiaoG'
		RCountry = 'PaisG'
	}
	SdtExemploListaItem
	{
		RValnum =1
		RValtext = 'RegiaoH'
		RCountry = 'PaisH'
	}
	SdtExemploListaItem
	{
		RValnum =1
		RValtext = 'RegiaoI'
		RCountry = 'PaisI'
	}
}
]]></Source>
    <Properties>
      <Property>
        <Name>IsDefault</Name>
        <Value>False</Value>
      </Property>
    </Properties>
  </Part>
  <Part type="9b0a32a3-de6d-4be1-a4dd-1b85d3741534">
    <Properties />
  </Part>
  <Part type="e4c4ade7-53f0-4a56-bdfd-843735b66f47">
    <Properties>
      <Property>
        <Name>IsDefault</Name>
        <Value>False</Value>
      </Property>
    </Properties>
  </Part>
  <Part type="ad3ca970-19d0-44e1-a7b7-db05556e820c">
    <Help>
      <HelpItem>
        <Language>88313f43-5eb2-0000-0028-e8d9f5bf9588-Portuguese</Language>
        <Content />
      </HelpItem>
    </Help>
    <Properties>
      <Property>
        <Name>IsDefault</Name>
        <Value>False</Value>
      </Property>
    </Properties>
  </Part>
  <Part type="babf62c5-0111-49e9-a1c3-cc004d90900a">
    <Properties />
  </Part>
  <Properties>
    <Property>
      <Name>Name</Name>
      <Value>DPExemploLista</Value>
    </Property>
    <Property>
      <Name>OutputSDT</Name>
      <Value>447527b5-9210-4523-898b-5dccb17be60a-SdtExemploLista</Value>
    </Property>
    <Property>
      <Name>IsDefault</Name>
      <Value>False</Value>
    </Property>
  </Properties>
</Object>
```

### Molde sanitizado de DataProvider 2 - `DPExemploParm`

- Perfil: `DataProvider` com `parm(in:...)`, `OutputCollection=True` e composicao textual mais rica no `Source`.
- Uso operacional: boa referencia para `DataProvider` orientado por parâmetros e saida em colecao.

```xml
<?xml version="1.0" encoding="utf-8"?>
<Object parentGuid="79a956f5-e947-44fb-9165-5914625207c6" user="SANITIZED\\USER" versionDate="0001-01-01T00:00:00.0000000" lastUpdate="2019-11-18T18:35:14.0000000Z" checksum="d7d87280290ffc92084066e33abd7c51" fullyQualifiedName="DPExemploParm" moduleGuid="afa47377-41d5-4ae8-9755-6f53150aa361" guid="1ee0e754-a66a-47bf-a7aa-3af9a0da28c0" name="DPExemploParm" type="2a9e9aba-d2de-4801-ae7f-5e3819222daf" description="DataProvider Exemplo Parm" parent="PastaExemploDP" parentType="00000000-0000-0000-0000-000000000008">
  <Part type="1d8aeb5a-6e98-45a7-92d2-d8de7384e432">
    <Source><![CDATA[SdtExemploChaveValor order ContextoAId, ContextoBId, SequenciaExemplo, RegistroId
{
	Chave = RegistroId.ToString()
	
	Valor = "CtxA:" + RegistroEmpresaId.ToString().Trim() + 
	" Chave: " + RegistroId.ToFormattedString() +
	"| Seq:" + SequenciaExemplo.ToString() + 
	" | A:" + procLeftExemplo(PessoaAId.ToString()," ",10) +
	" | B:" + procRightExemplo(PessoaBId.ToString()," ",10) +
	"-" + PessoaBNome.Trim() + " (" + TipoRegistro.EnumerationDescription() + ")"
	
}
]]></Source>
    <Properties>
      <Property>
        <Name>IsDefault</Name>
        <Value>False</Value>
      </Property>
    </Properties>
  </Part>
  <Part type="9b0a32a3-de6d-4be1-a4dd-1b85d3741534">
    <Source><![CDATA[parm(in:ContextoAId, in:ContextoBId);
]]></Source>
    <Properties>
      <Property>
        <Name>IsDefault</Name>
        <Value>False</Value>
      </Property>
    </Properties>
  </Part>
  <Part type="e4c4ade7-53f0-4a56-bdfd-843735b66f47">
    <Properties>
      <Property>
        <Name>IsDefault</Name>
        <Value>False</Value>
      </Property>
    </Properties>
  </Part>
  <Part type="ad3ca970-19d0-44e1-a7b7-db05556e820c">
    <Help>
      <HelpItem>
        <Language>88313f43-5eb2-0000-0028-e8d9f5bf9588-Portuguese</Language>
        <Content />
      </HelpItem>
    </Help>
    <Properties>
      <Property>
        <Name>IsDefault</Name>
        <Value>False</Value>
      </Property>
    </Properties>
  </Part>
  <Part type="babf62c5-0111-49e9-a1c3-cc004d90900a">
    <Properties />
  </Part>
  <Properties>
    <Property>
      <Name>Name</Name>
      <Value>DPExemploParm</Value>
    </Property>
    <Property>
      <Name>OutputSDT</Name>
      <Value>447527b5-9210-4523-898b-5dccb17be60a-SdtExemploChaveValor</Value>
    </Property>
    <Property>
      <Name>OutputCollection</Name>
      <Value>True</Value>
    </Property>
    <Property>
      <Name>IsDefault</Name>
      <Value>False</Value>
    </Property>
  </Properties>
</Object>
```

## Moldes sanitizados completos de Panel e API

- Evidência direta: o acervo usado nesta base contem 7 objetos Panel e 1 objeto API.
- Inferência forte: pela baixa cardinalidade, faz mais sentido documentar moldes completos representativos do que tentar abrir muitas familias finas.
- Inferência forte: os anexos abaixo servem como referencia estrutural documentada para prototipos conservadores, sempre preservando Object/@type, inventario de Part e hierarquia interna.

### Molde sanitizado de Panel 1 - `PanelExemploNaoAutorizado`

- Perfil: Panel mobile enxuto, com PatternPart, layout simples e poucos eventos.
- Uso operacional: boa referencia para Panel de mensagem/entrada curta com estrutura gerada por pattern.

```xml
<?xml version="1.0" encoding="utf-8"?>
<Object parentGuid="d8c5213a-038e-4c3d-8cad-c4f38c6c10ff" user="SANITIZED" versionDate="0001-01-01T00:00:00.0000000" lastUpdate="2022-08-03T13:19:24.0000000Z" checksum="05f72ad114b0959c3b1154503e4e7ada" fullyQualifiedName="PanelExemploNaoAutorizado" moduleGuid="afa47377-41d5-4ae8-9755-6f53150aa361" guid="0492a00a-5a72-44bb-8fe5-6468b143a1db" name="PanelExemploNaoAutorizado" type="d82625fd-5892-40b0-99c9-5c8559c197fc" description="Nao Autorizado" parent="PastaExemploPanel" parentType="00000000-0000-0000-0000-000000000008">
  <Part type="b4378a97-f9b2-4e05-b2f8-c610de258402">
    <PatternPart type="a51ced48-7bee-0001-ab12-04e9e32123d1">
      <Data Pattern="15cf49b5-fc38-4899-91b5-395d02d79889" Version="17.11.0"><![CDATA[<?xml version="1.0" encoding="utf-16"?>
<instance>
  <notifications />
  <level id="9c3fa622-c8e3-419b-be3f-659de559bbd2" name="Level">
    <detail variables="&lt;Variables&gt;&lt;Variable Id=&quot;9&quot; Name=&quot;Password&quot; Description=&quot;Password&quot;&gt;&lt;Properties&gt;&lt;Property&gt;&lt;Name&gt;Name&lt;/Name&gt;&lt;Value&gt;Password&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;Description&lt;/Name&gt;&lt;Value&gt;Password&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;OBJ_TYPE&lt;/Name&gt;&lt;Value&gt;id_OTYPE_VAR&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;idBasedOn&lt;/Name&gt;&lt;Value&gt;Domain:AuthPassword, SANITIZEDSecurityCommon&lt;/Value&gt;&lt;/Property&gt;&lt;/Properties&gt;&lt;Documentation&gt;&amp;lt;WikiPage&amp;gt;&amp;lt;Modified&amp;gt;0001-01-01T00:00:00&amp;lt;/Modified&amp;gt;&amp;lt;Revision&amp;gt;0&amp;lt;/Revision&amp;gt;&amp;lt;/WikiPage&amp;gt;&lt;/Documentation&gt;&lt;/Variable&gt;&lt;Variable Id=&quot;10&quot; Name=&quot;UserName&quot;&gt;&lt;Properties&gt;&lt;Property&gt;&lt;Name&gt;Name&lt;/Name&gt;&lt;Value&gt;UserName&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;OBJ_TYPE&lt;/Name&gt;&lt;Value&gt;id_OTYPE_VAR&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;idBasedOn&lt;/Name&gt;&lt;Value&gt;Domain:AuthUserIdentification, SANITIZEDSecurityCommon&lt;/Value&gt;&lt;/Property&gt;&lt;/Properties&gt;&lt;Documentation&gt;&amp;lt;WikiPage&amp;gt;&amp;lt;Modified&amp;gt;0001-01-01T00:00:00&amp;lt;/Modified&amp;gt;&amp;lt;Revision&amp;gt;0&amp;lt;/Revision&amp;gt;&amp;lt;/WikiPage&amp;gt;&lt;/Documentation&gt;&lt;/Variable&gt;&lt;Variable Id=&quot;11&quot; Name=&quot;AuthRepository&quot;&gt;&lt;Properties&gt;&lt;Property&gt;&lt;Name&gt;Name&lt;/Name&gt;&lt;Value&gt;AuthRepository&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;OBJ_TYPE&lt;/Name&gt;&lt;Value&gt;id_OTYPE_VAR&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;ATTCUSTOMTYPE&lt;/Name&gt;&lt;Value&gt;exo:AuthRepository, SANITIZEDSecurity&lt;/Value&gt;&lt;/Property&gt;&lt;/Properties&gt;&lt;Documentation&gt;&amp;lt;WikiPage&amp;gt;&amp;lt;Modified&amp;gt;0001-01-01T00:00:00&amp;lt;/Modified&amp;gt;&amp;lt;Revision&amp;gt;0&amp;lt;/Revision&amp;gt;&amp;lt;/WikiPage&amp;gt;&lt;/Documentation&gt;&lt;/Variable&gt;&lt;StandardVariable Id=&quot;4&quot; Name=&quot;Pgmdesc&quot;&gt;&lt;Properties&gt;&lt;Property&gt;&lt;Name&gt;Name&lt;/Name&gt;&lt;Value&gt;Pgmdesc&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;OBJ_TYPE&lt;/Name&gt;&lt;Value&gt;id_OTYPE_VAR&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;IsStandardVariable&lt;/Name&gt;&lt;Value&gt;True&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;ATTCUSTOMTYPE&lt;/Name&gt;&lt;Value&gt;bas:Character&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;Length&lt;/Name&gt;&lt;Value&gt;256&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;AttMaxLen&lt;/Name&gt;&lt;Value&gt;256&lt;/Value&gt;&lt;/Property&gt;&lt;/Properties&gt;&lt;Documentation&gt;&amp;lt;WikiPage&amp;gt;&amp;lt;Modified&amp;gt;0001-01-01T00:00:00&amp;lt;/Modified&amp;gt;&amp;lt;Revision&amp;gt;0&amp;lt;/Revision&amp;gt;&amp;lt;/WikiPage&amp;gt;&lt;/Documentation&gt;&lt;/StandardVariable&gt;&lt;StandardVariable Id=&quot;3&quot; Name=&quot;Pgmname&quot;&gt;&lt;Properties&gt;&lt;Property&gt;&lt;Name&gt;Name&lt;/Name&gt;&lt;Value&gt;Pgmname&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;OBJ_TYPE&lt;/Name&gt;&lt;Value&gt;id_OTYPE_VAR&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;IsStandardVariable&lt;/Name&gt;&lt;Value&gt;True&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;ATTCUSTOMTYPE&lt;/Name&gt;&lt;Value&gt;bas:Character&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;Length&lt;/Name&gt;&lt;Value&gt;128&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;AttMaxLen&lt;/Name&gt;&lt;Value&gt;128&lt;/Value&gt;&lt;/Property&gt;&lt;/Properties&gt;&lt;Documentation&gt;&amp;lt;WikiPage&amp;gt;&amp;lt;Modified&amp;gt;0001-01-01T00:00:00&amp;lt;/Modified&amp;gt;&amp;lt;Revision&amp;gt;0&amp;lt;/Revision&amp;gt;&amp;lt;/WikiPage&amp;gt;&lt;/Documentation&gt;&lt;/StandardVariable&gt;&lt;StandardVariable Id=&quot;2&quot; Name=&quot;Time&quot;&gt;&lt;Properties&gt;&lt;Property&gt;&lt;Name&gt;Name&lt;/Name&gt;&lt;Value&gt;Time&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;OBJ_TYPE&lt;/Name&gt;&lt;Value&gt;id_OTYPE_VAR&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;IsStandardVariable&lt;/Name&gt;&lt;Value&gt;True&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;ATTCUSTOMTYPE&lt;/Name&gt;&lt;Value&gt;bas:Character&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;Length&lt;/Name&gt;&lt;Value&gt;8&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;AttMaxLen&lt;/Name&gt;&lt;Value&gt;8&lt;/Value&gt;&lt;/Property&gt;&lt;/Properties&gt;&lt;Documentation&gt;&amp;lt;WikiPage&amp;gt;&amp;lt;Modified&amp;gt;0001-01-01T00:00:00&amp;lt;/Modified&amp;gt;&amp;lt;Revision&amp;gt;0&amp;lt;/Revision&amp;gt;&amp;lt;/WikiPage&amp;gt;&lt;/Documentation&gt;&lt;/StandardVariable&gt;&lt;StandardVariable Id=&quot;1&quot; Name=&quot;Today&quot;&gt;&lt;Properties&gt;&lt;Property&gt;&lt;Name&gt;Name&lt;/Name&gt;&lt;Value&gt;Today&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;OBJ_TYPE&lt;/Name&gt;&lt;Value&gt;id_OTYPE_VAR&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;IsStandardVariable&lt;/Name&gt;&lt;Value&gt;True&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;ATTCUSTOMTYPE&lt;/Name&gt;&lt;Value&gt;bas:Date&lt;/Value&gt;&lt;/Property&gt;&lt;/Properties&gt;&lt;Documentation&gt;&amp;lt;WikiPage&amp;gt;&amp;lt;Modified&amp;gt;0001-01-01T00:00:00&amp;lt;/Modified&amp;gt;&amp;lt;Revision&amp;gt;0&amp;lt;/Revision&amp;gt;&amp;lt;/WikiPage&amp;gt;&lt;/Documentation&gt;&lt;/StandardVariable&gt;&lt;/Variables&gt;" events="Event Start&#xA;&#x9;&amp;AuthRepository = AuthRepository.Get()&#xA;&#x9;Do Case&#xA;&#x9;Case &amp;AuthRepository.UserIdentification = AuthRepositoryUserIdentifications.Name&#xA;&#x9;&#x9;&amp;UserName.Caption = AuthRepositoryUserIdentifications.EnumerationDescription(AuthRepositoryUserIdentifications.Name)&#xA;&#x9;Case &amp;AuthRepository.UserIdentification = AuthRepositoryUserIdentifications.EMail&#xA;&#x9;&#x9;&amp;UserName.Caption = AuthRepositoryUserIdentifications.EnumerationDescription(AuthRepositoryUserIdentifications.EMail)&#xA;&#x9;Case &amp;AuthRepository.UserIdentification = AuthRepositoryUserIdentifications.NameEmail&#xA;&#x9;&#x9;&amp;UserName.Caption = AuthRepositoryUserIdentifications.EnumerationDescription(AuthRepositoryUserIdentifications.NameEmail)&#xA;&#x9;EndCase&#xA;Endevent&#xA;&#xA;&#xA;Event 'BtnEntrar'&#xA;&#x9;Composite&#xA;&#x9;&#x9;SANITIZED.Common.UI.Progress.ShowWithTitle(&quot;Conectando...&quot;)&#xA;&#x9;&#x9;SANITIZED.SD.Actions.Entrar(&amp;UserName, &amp;Password)&#xA;&#x9;&#x9;SANITIZED.Common.UI.Progress.Hide()&#xA;&#x9;&#x9;Return&#xA;&#x9;EndComposite&#xA;EndEvent&#xA;&#xA;&#xA;Event 'Back'&#xA;&#x9;Return&#xA;Endevent&#xA;">
      <layout id="78852907-2ff5-5ed0-aaf2-079ff7de3e65" Type="View">
        <table id="b32d02f2-0dd3-4ff1-ab64-a3e660c6d75e" controlName="MainTable" columnsStyle="10dip;100%;10dip" responsiveSizes="[]">
          <row id="9c151a94-80d2-46f8-96c6-9116c7daabd3" rowHeight="50dip">
            <cell id="4ca3501c-1d5f-44c0-9a2f-d35dc46d120b" />
            <cell id="a6049a5b-7a80-4dbf-be0e-823046c2135b" hAlign="Center" vAlign="Middle">
              <textblock controlName="TBMsg" caption="Nao autorizado: acesso negado." enabled="False" />
            </cell>
            <cell id="4eb8110b-d034-4ff5-b1e6-52437c4e7d96" />
          </row>
          <row id="d752f865-4ff5-421f-86be-611fe83c74cb" rowHeight="15dip" />
          <row id="fe634880-d9ac-4961-925d-b5af54956e19" rowHeight="pd">
            <cell id="8852d807-ce19-43b1-b14b-9d87331132d6" />
            <cell id="6b999592-fc89-46e3-8f85-e51d86bfb41f">
              <data attribute="&amp;UserName" labelCaption="Name" inviteMessage="" />
            </cell>
          </row>
          <row id="761dbdcc-a547-4dae-9d08-a1cfd3f46eaf" rowHeight="pd">
            <cell id="43d045c0-a1e1-4ddb-ae47-10dbaf4bb4b3" />
            <cell id="32839ce6-9945-47b0-a77f-06af61e9d68b">
              <data attribute="&amp;Password" inviteMessage="" PATTERN_ELEMENT_CUSTOM_PROPERTIES="&lt;Properties&gt;&lt;Property&gt;&lt;Name&gt;idEnableShowPasswordHint&lt;/Name&gt;&lt;Value&gt;True&lt;/Value&gt;&lt;/Property&gt;&lt;/Properties&gt;" />
            </cell>
          </row>
          <row id="f65f348a-0497-412e-8a47-c406ced202cc" rowHeight="15dip" />
          <row id="cd2a293a-0b52-46a4-933a-74e67e355b2e" rowHeight="pd">
            <cell id="9d22a783-969c-4a9a-8254-a92485853853" />
            <cell id="af4ba31d-e944-4544-a51c-ac5f43a4c47d" hAlign="Center" vAlign="Middle">
              <action controlName="BtnEntrar" onClickEvent="'BtnEntrar'" caption="ENTRAR" class="button-primary" />
            </cell>
          </row>
        </table>
      </layout>
    </detail>
  </level>
</instance>]]></Data>
      <Properties>
        <Property>
          <Name>IsDefault</Name>
          <Value>False</Value>
        </Property>
      </Properties>
    </PatternPart>
    <Properties>
      <Property>
        <Name>IsDefault</Name>
        <Value>False</Value>
      </Property>
    </Properties>
  </Part>
  <Part type="babf62c5-0111-49e9-a1c3-cc004d90900a">
    <Properties />
  </Part>
  <Properties>
    <Property>
      <Name>Name</Name>
      <Value>PanelExemploNaoAutorizado</Value>
    </Property>
    <Property>
      <Name>Description</Name>
      <Value>Nao Autorizado</Value>
    </Property>
    <Property>
      <Name>IsDefault</Name>
      <Value>False</Value>
    </Property>
    <Property>
      <Name>AndroidBaseStyle</Name>
      <Value>AndroidBaseStyleDark</Value>
    </Property>
    <Property>
      <Name>CacheEnabled</Name>
      <Value>False</Value>
    </Property>
    <Property>
      <Name>IntegratedSecurityLevel</Name>
      <Value>SecurityNone</Value>
    </Property>
    <Property>
      <Name>IntegratedSecurityPermissionPrefix</Name>
      <Value>PanelExemploNaoAutorizado</Value>
    </Property>
  </Properties>
  <Categories>Panel_Samples-sd</Categories>
</Object>

```

### Molde sanitizado de Panel 2 - `PanelExemploAcesso`

- Perfil: Panel mobile com PatternPart, acoes de autenticacao, ctionBar e fluxo de entrada mais rico.
- Uso operacional: boa referencia para Panel com eventos, acoes e dependencias de pattern mais evidentes.

```xml
<?xml version="1.0" encoding="utf-8"?>
<Object parentGuid="d8c5213a-038e-4c3d-8cad-c4f38c6c10ff" user="SANITIZED" versionDate="0001-01-01T00:00:00.0000000" lastUpdate="2022-08-04T13:50:26.0000000Z" checksum="7bff8a381959f9267b8a4be2f92c03d5" fullyQualifiedName="PanelExemploAcesso" moduleGuid="afa47377-41d5-4ae8-9755-6f53150aa361" guid="865ab616-d866-4c90-9110-d352975022b5" name="PanelExemploAcesso" type="d82625fd-5892-40b0-99c9-5c8559c197fc" description="Acesso" parent="PastaExemploPanel" parentType="00000000-0000-0000-0000-000000000008">
  <Part type="b4378a97-f9b2-4e05-b2f8-c610de258402">
    <PatternPart type="a51ced48-7bee-0001-ab12-04e9e32123d1">
      <Data Pattern="15cf49b5-fc38-4899-91b5-395d02d79889" Version="17.11.0"><![CDATA[<?xml version="1.0" encoding="utf-16"?>
<instance>
  <notifications />
  <level id="45969122-dc02-4641-8055-f127e24fef52" name="Level">
    <detail variables="&lt;Variables&gt;&lt;Variable Id=&quot;13&quot; Name=&quot;AuthRepository&quot;&gt;&lt;Properties&gt;&lt;Property&gt;&lt;Name&gt;Name&lt;/Name&gt;&lt;Value&gt;AuthRepository&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;OBJ_TYPE&lt;/Name&gt;&lt;Value&gt;id_OTYPE_VAR&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;ATTCUSTOMTYPE&lt;/Name&gt;&lt;Value&gt;exo:AuthRepository, SANITIZEDSecurity&lt;/Value&gt;&lt;/Property&gt;&lt;/Properties&gt;&lt;Documentation&gt;&amp;lt;WikiPage&amp;gt;&amp;lt;Modified&amp;gt;0001-01-01T00:00:00&amp;lt;/Modified&amp;gt;&amp;lt;Revision&amp;gt;0&amp;lt;/Revision&amp;gt;&amp;lt;/WikiPage&amp;gt;&lt;/Documentation&gt;&lt;/Variable&gt;&lt;Variable Id=&quot;12&quot; Name=&quot;Password&quot; Description=&quot;Password&quot;&gt;&lt;Properties&gt;&lt;Property&gt;&lt;Name&gt;Name&lt;/Name&gt;&lt;Value&gt;Password&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;Description&lt;/Name&gt;&lt;Value&gt;Password&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;OBJ_TYPE&lt;/Name&gt;&lt;Value&gt;id_OTYPE_VAR&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;idBasedOn&lt;/Name&gt;&lt;Value&gt;Domain:AuthPassword, SANITIZEDSecurityCommon&lt;/Value&gt;&lt;/Property&gt;&lt;/Properties&gt;&lt;Documentation&gt;&amp;lt;WikiPage&amp;gt;&amp;lt;Modified&amp;gt;0001-01-01T00:00:00&amp;lt;/Modified&amp;gt;&amp;lt;Revision&amp;gt;0&amp;lt;/Revision&amp;gt;&amp;lt;/WikiPage&amp;gt;&lt;/Documentation&gt;&lt;/Variable&gt;&lt;Variable Id=&quot;10&quot; Name=&quot;UserName&quot;&gt;&lt;Properties&gt;&lt;Property&gt;&lt;Name&gt;Name&lt;/Name&gt;&lt;Value&gt;UserName&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;OBJ_TYPE&lt;/Name&gt;&lt;Value&gt;id_OTYPE_VAR&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;idBasedOn&lt;/Name&gt;&lt;Value&gt;Domain:AuthUserIdentification, SANITIZEDSecurityCommon&lt;/Value&gt;&lt;/Property&gt;&lt;/Properties&gt;&lt;Documentation&gt;&amp;lt;WikiPage&amp;gt;&amp;lt;Modified&amp;gt;0001-01-01T00:00:00&amp;lt;/Modified&amp;gt;&amp;lt;Revision&amp;gt;0&amp;lt;/Revision&amp;gt;&amp;lt;/WikiPage&amp;gt;&lt;/Documentation&gt;&lt;/Variable&gt;&lt;StandardVariable Id=&quot;4&quot; Name=&quot;Pgmdesc&quot;&gt;&lt;Properties&gt;&lt;Property&gt;&lt;Name&gt;Name&lt;/Name&gt;&lt;Value&gt;Pgmdesc&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;OBJ_TYPE&lt;/Name&gt;&lt;Value&gt;id_OTYPE_VAR&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;IsStandardVariable&lt;/Name&gt;&lt;Value&gt;True&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;ATTCUSTOMTYPE&lt;/Name&gt;&lt;Value&gt;bas:Character&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;Length&lt;/Name&gt;&lt;Value&gt;256&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;AttMaxLen&lt;/Name&gt;&lt;Value&gt;256&lt;/Value&gt;&lt;/Property&gt;&lt;/Properties&gt;&lt;Documentation&gt;&amp;lt;WikiPage&amp;gt;&amp;lt;Modified&amp;gt;0001-01-01T00:00:00&amp;lt;/Modified&amp;gt;&amp;lt;Revision&amp;gt;0&amp;lt;/Revision&amp;gt;&amp;lt;/WikiPage&amp;gt;&lt;/Documentation&gt;&lt;/StandardVariable&gt;&lt;StandardVariable Id=&quot;3&quot; Name=&quot;Pgmname&quot;&gt;&lt;Properties&gt;&lt;Property&gt;&lt;Name&gt;Name&lt;/Name&gt;&lt;Value&gt;Pgmname&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;OBJ_TYPE&lt;/Name&gt;&lt;Value&gt;id_OTYPE_VAR&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;IsStandardVariable&lt;/Name&gt;&lt;Value&gt;True&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;ATTCUSTOMTYPE&lt;/Name&gt;&lt;Value&gt;bas:Character&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;Length&lt;/Name&gt;&lt;Value&gt;128&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;AttMaxLen&lt;/Name&gt;&lt;Value&gt;128&lt;/Value&gt;&lt;/Property&gt;&lt;/Properties&gt;&lt;Documentation&gt;&amp;lt;WikiPage&amp;gt;&amp;lt;Modified&amp;gt;0001-01-01T00:00:00&amp;lt;/Modified&amp;gt;&amp;lt;Revision&amp;gt;0&amp;lt;/Revision&amp;gt;&amp;lt;/WikiPage&amp;gt;&lt;/Documentation&gt;&lt;/StandardVariable&gt;&lt;StandardVariable Id=&quot;2&quot; Name=&quot;Time&quot;&gt;&lt;Properties&gt;&lt;Property&gt;&lt;Name&gt;Name&lt;/Name&gt;&lt;Value&gt;Time&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;OBJ_TYPE&lt;/Name&gt;&lt;Value&gt;id_OTYPE_VAR&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;IsStandardVariable&lt;/Name&gt;&lt;Value&gt;True&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;ATTCUSTOMTYPE&lt;/Name&gt;&lt;Value&gt;bas:Character&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;Length&lt;/Name&gt;&lt;Value&gt;8&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;AttMaxLen&lt;/Name&gt;&lt;Value&gt;8&lt;/Value&gt;&lt;/Property&gt;&lt;/Properties&gt;&lt;Documentation&gt;&amp;lt;WikiPage&amp;gt;&amp;lt;Modified&amp;gt;0001-01-01T00:00:00&amp;lt;/Modified&amp;gt;&amp;lt;Revision&amp;gt;0&amp;lt;/Revision&amp;gt;&amp;lt;/WikiPage&amp;gt;&lt;/Documentation&gt;&lt;/StandardVariable&gt;&lt;StandardVariable Id=&quot;1&quot; Name=&quot;Today&quot;&gt;&lt;Properties&gt;&lt;Property&gt;&lt;Name&gt;Name&lt;/Name&gt;&lt;Value&gt;Today&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;OBJ_TYPE&lt;/Name&gt;&lt;Value&gt;id_OTYPE_VAR&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;IsStandardVariable&lt;/Name&gt;&lt;Value&gt;True&lt;/Value&gt;&lt;/Property&gt;&lt;Property&gt;&lt;Name&gt;ATTCUSTOMTYPE&lt;/Name&gt;&lt;Value&gt;bas:Date&lt;/Value&gt;&lt;/Property&gt;&lt;/Properties&gt;&lt;Documentation&gt;&amp;lt;WikiPage&amp;gt;&amp;lt;Modified&amp;gt;0001-01-01T00:00:00&amp;lt;/Modified&amp;gt;&amp;lt;Revision&amp;gt;0&amp;lt;/Revision&amp;gt;&amp;lt;/WikiPage&amp;gt;&lt;/Documentation&gt;&lt;/StandardVariable&gt;&lt;/Variables&gt;" events="Event Start&#xA;&#x9;&amp;AuthRepository = AuthRepository.Get()&#xA;&#x9;Do Case&#xA;&#x9;Case &amp;AuthRepository.UserIdentification = AuthRepositoryUserIdentifications.Name&#xA;&#x9;&#x9;&amp;UserName.Caption = AuthRepositoryUserIdentifications.EnumerationDescription(AuthRepositoryUserIdentifications.Name)&#xA;&#x9;Case &amp;AuthRepository.UserIdentification = AuthRepositoryUserIdentifications.EMail&#xA;&#x9;&#x9;&amp;UserName.Caption = AuthRepositoryUserIdentifications.EnumerationDescription(AuthRepositoryUserIdentifications.EMail)&#xA;&#x9;Case &amp;AuthRepository.UserIdentification = AuthRepositoryUserIdentifications.NameEmail&#xA;&#x9;&#x9;&amp;UserName.Caption = AuthRepositoryUserIdentifications.EnumerationDescription(AuthRepositoryUserIdentifications.NameEmail)&#xA;&#x9;EndCase&#xA;Endevent&#xA;&#xA;Event 'BtnAcesso'&#xA;&#x9;Composite&#xA;&#x9;&#x9;SANITIZED.Common.UI.Progress.ShowWithTitle(&quot;Conectando...&quot;)&#xA;&#x9;&#x9;SANITIZED.SD.Actions.Autenticar(&amp;UserName, &amp;Password)&#xA;&#x9;&#x9;SANITIZED.Common.UI.Progress.Hide()&#xA;&#x9;&#x9;Return&#xA;&#x9;EndComposite&#xA;EndEvent&#xA;&#xA;&#xA;//Event 'Facebook'&#xA;//&#x9;Composite&#xA;//&#x9;&#x9;&amp;AcessoExternalAdditionalParameters = new()&#xA;//      &amp;AcessoExternalAdditionalParameters.AuthenticationTypeName&#x9;= !&quot;facebook&quot;  //Use only when more than one Facebook authentication type is defined&#xA;//      SANITIZED.SD.Actions.AutenticarExternal(AuthAuthenticationTypes.Facebook, &amp;UserName, &amp;Password, &amp;AcessoExternalAdditionalParameters)&#xA;//      Return&#xA;//&#x9;EndComposite&#xA;//EndEvent&#xA;&#xA;//Event 'Google'&#xA;//&#x9;Composite&#xA;//&#x9;&#x9;&amp;AcessoExternalAdditionalParameters = new()&#xA;//      &amp;AcessoExternalAdditionalParameters.AuthenticationTypeName&#x9;= !&quot;google&quot;  //Use only when more than one Google authentication type is defined&#xA;//      SANITIZED.SD.Actions.AutenticarExternal(AuthAuthenticationTypes.Google, &amp;UserName, &amp;Password, &amp;AcessoExternalAdditionalParameters)&#xA;//&#x9;&#x9;Return&#xA;//&#x9;EndComposite&#xA;//EndEvent&#xA;&#xA;//Event 'Twitter'&#xA;//&#x9;Composite&#xA;//&#x9;&#x9;SANITIZED.SD.Actions.AutenticarExternal(AuthAuthenticationTypes.Twitter, &amp;UserName, &amp;Password)&#xA;//&#x9;&#x9;Return&#xA;//&#x9;EndComposite&#xA;//EndEvent&#xA;&#xA;//Event 'AuthRemote'&#xA;//&#x9;Composite&#xA;//&#x9;&#x9;&amp;AcessoExternalAdditionalParameters = new()&#xA;//&#x9;&#x9;&amp;AcessoExternalAdditionalParameters.Repository&#x9;&#x9;&#x9;&#x9;= &amp;RepositoryGUID&#x9;//Use only when more than one Repository is defined in the Identity Provider (multi-tenant)&#xA;//&#x9;&#x9;&amp;AcessoExternalAdditionalParameters.AuthenticationTypeName&#x9;= !&quot;idp_name&quot;  &#x9;&#x9;//Use only when more than one AuthRemote authentication type is defined&#xA;//      SANITIZED.SD.Actions.AutenticarExternal(AuthAuthenticationTypes.AuthRemote, &amp;UserName, &amp;Password, &amp;AcessoExternalAdditionalParameters)&#xA;//&#x9;&#x9;Return&#xA;//&#x9;EndComposite&#xA;//Endevent&#xA;&#xA;&#xA;&#xA;Event 'Register'&#xA;&#x9;Composite&#xA;&#x9;&#x9;PanelExemploRegistrar()&#xA;&#x9;&#x9;Return&#xA;&#x9;&#x9;If 1=0&#xA;&#x9;&#x9;&#x9;Do 'Dummy'&#xA;&#x9;&#x9;Endif&#xA;&#x9;EndComposite&#xA;EndEvent&#xA;&#xA;&#xA;Sub 'Dummy'&#xA;&#x9;//To include in build references&#xA;&#x9;PanelExemploAtualizar()&#xA;&#x9;PanelExemploAlterarSenha()&#xA;&#x9;PanelExemploNaoAutorizado()&#xA;Endsub&#xA;&#xA;&#xA;" rules="&#xD;&#xA;">
      <layout id="3448c091-227a-50bb-a80a-dfbc08086458" Type="View">
        <table id="ab58fa72-dc00-4426-b898-f29b04c920a8" controlName="MainTable" columnsStyle="10dip;100%;10dip" responsiveSizes="[]">
          <row id="f906596b-4aad-4521-8da4-80aafbabdfbb" rowHeight="50dip" />
          <row id="b020ea6f-2c5c-4a01-9474-913934e181b0" rowHeight="pd">
            <cell id="365aba11-c77f-4c3d-a0a6-eacb08e3dc44" />
            <cell id="2b8f0168-0df7-4de1-bbf8-ffb295d36429">
              <data attribute="&amp;UserName" labelCaption="Name" readonly="False" inviteMessage="" />
            </cell>
            <cell id="da5e96b9-3aff-4aab-b89e-39d7be52ad7a" />
          </row>
          <row id="b99ef45d-712d-4945-85c3-7c017cf00d05" rowHeight="pd">
            <cell id="7b01445f-554a-482d-9363-f71b40761bf4" />
            <cell id="2a9b93b9-c15b-426a-b3e2-3372642b075d">
              <data attribute="&amp;Password" labelCaption="Password" readonly="False" inviteMessage="" PATTERN_ELEMENT_CUSTOM_PROPERTIES="&lt;Properties&gt;&lt;Property&gt;&lt;Name&gt;idEnableShowPasswordHint&lt;/Name&gt;&lt;Value&gt;True&lt;/Value&gt;&lt;/Property&gt;&lt;/Properties&gt;" />
            </cell>
          </row>
          <row id="91340143-cf76-4a5a-9536-2328d1d7c7e4" rowHeight="15dip" />
          <row id="f36e98c0-93a9-4fc7-8b6f-99a81f196b01" rowHeight="pd">
            <cell id="c4da8518-eb92-45c4-8c5f-6169048318a7" />
            <cell id="de0e3236-6940-41b2-9b10-c01b64bb2dbf" hAlign="Center" vAlign="Middle">
              <action controlName="BtnAcesso" onClickEvent="'BtnAcesso'" caption="Acesso" class="button-primary" />
            </cell>
          </row>
        </table>
        <actionBar>
          <item priority="High">
            <action controlName="BtnRegister" onClickEvent="'Register'" />
          </item>
        </actionBar>
      </layout>
    </detail>
  </level>
</instance>]]></Data>
      <Properties>
        <Property>
          <Name>IsDefault</Name>
          <Value>False</Value>
        </Property>
      </Properties>
    </PatternPart>
    <Properties>
      <Property>
        <Name>IsDefault</Name>
        <Value>False</Value>
      </Property>
    </Properties>
  </Part>
  <Part type="babf62c5-0111-49e9-a1c3-cc004d90900a">
    <Properties />
  </Part>
  <Properties>
    <Property>
      <Name>Name</Name>
      <Value>PanelExemploAcesso</Value>
    </Property>
    <Property>
      <Name>Description</Name>
      <Value>Acesso</Value>
    </Property>
    <Property>
      <Name>IsDefault</Name>
      <Value>False</Value>
    </Property>
    <Property>
      <Name>idConnectivitySupport</Name>
      <Value>idOnline</Value>
    </Property>
    <Property>
      <Name>AndroidBaseStyle</Name>
      <Value>AndroidBaseStyleDark</Value>
    </Property>
    <Property>
      <Name>CacheEnabled</Name>
      <Value>False</Value>
    </Property>
    <Property>
      <Name>IntegratedSecurityLevel</Name>
      <Value>SecurityNone</Value>
    </Property>
    <Property>
      <Name>IntegratedSecurityPermissionPrefix</Name>
      <Value>PanelExemploAcesso</Value>
    </Property>
  </Properties>
  <Categories>Panel_Samples-sd</Categories>
</Object>

```

### Molde sanitizado de API 1 - `APIExemploIntegracao`

- Perfil: API com bloco Service, múltiplos RestMethod, eventos .Before/.After e conjunto denso de variáveis.
- Uso operacional: boa referencia para o único caso real de API observado nesta KB, construido de forma manual/local e com servicos REST coordenados por eventos e lógica auxiliar interna.
- Evidência direta: a validação posterior no acervo real confirmou que `API` usa `ATTCUSTOMTYPE` concretos para `EXO` e `SDT`, como `exo:GAMSession, GeneXusSecurity` e `sdt:Messages, GeneXus.Common`.
- Inferência forte: este molde só deve ser materializado quando os `Procedure`, `EXO` e `SDT` referenciados existirem de fato na KB de destino.
- Inferência forte: trocar nomes e código sem revisar os `ATTCUSTOMTYPE` e as dependencias chamadas em `Source` tende a produzir falha semantica, não falha de envelope.

```xml
<?xml version="1.0" encoding="utf-8"?>
<Object parentGuid="74e9b5f3-f6b7-4421-b895-d960d6b1078b" user="SANITIZED\\USER" versionDate="0001-01-01T00:00:00.0000000" lastUpdate="2026-03-12T15:02:57.0000000Z" checksum="2ca44baa29aabb01a13db31a19ad40b3" fullyQualifiedName="APIExemploIntegracao" moduleGuid="afa47377-41d5-4ae8-9755-6f53150aa361" guid="854bf450-73b9-4472-bbcc-24ddcb983022" name="APIExemploIntegracao" type="36e32e2d-023e-4188-95df-d13573bac2e0" description="API Exemplo Integracao" parent="PastaExemploAPI" parentType="00000000-0000-0000-0000-000000000008">
  <Part type="9f577ec2-27f4-4cf4-8ad5-f3f50c9d69b5">
    <Source><![CDATA[Service
{	
	[RestMethod(POST)]
	[Description("Obter a lista de itens conforme parametros.")]
	ObterItens(
		in:&ItemEmpresaId, 
		in:&ItemCodigo, 
		in:&UltimaAlteracaoInicio, 
		in:&ComDFouPedidoOuVmEmpresaId, 
		in:&ComDFouPedidoOuVmDesde, 
		in:&SemDadosFiscaisAdicionais, 
		in:&ItemMarcaId, 
		in:&GrupoDeItemId, 
		out:&ListaSDTExemploItemBasicoA, 
		out:&MensagensRetorno
	)
	=> PRCExemploListaItensA(
		"", 
		&ItemEmpresaId, 
		&ItemTipoExemploA, 
		&ItemCodigo, 
		&UltimaAlteracaoInicio, 
		&ComDFouPedidoOuVmEmpresaId, 
		&ComDFouPedidoOuVmDesde, 
		&SemDadosFiscaisAdicionais, 
		&SemDadosOpcionaisPorEmpresa, 
		&SemIdiomas, 
		&DomainExemploGrupoA, 
		&ItemMarcaId, 
		&ComMarca, 
		&DomainExemploCorteA, 
		&DomainExemploLocalA, 
		&GrupoDeItemId, 
		&ListaSDTExemploItemBasicoA, 
		&MensagensRetorno
	);

	[RestMethod(POST)]
	[Description("Obter a lista de regras conforme parametros.")]
	ObterRegras(
		in:&RegraExemploEmpresaId, 
		in:&RegraExemploId,
		in:&DocumentoExemploEmpresaId,
		in:&DomainExemploTipoOperacaoA,
		in:&UltimaAlteracaoInicio, 
		out:&SDTExemploRegraSelecaoA, 
		out:&MensagensRetorno
	)
	=> PRCExemploRegraSelecaoA(
		&RegraExemploEmpresaId, 
		&RegraExemploId,
		&DocumentoExemploEmpresaId,
		&DomainExemploTipoOperacaoA,
		&UltimaAlteracaoInicio, 
		&SDTExemploRegraSelecaoA, 
		&MensagensRetorno
	);
	
	[RestMethod(POST)]
	[Description("enviar um documento em Base64 para processamento.")]
	EnviarDocumento(
		in:&NomeArquivoExemploA, 
		in:&ConteudoBase64ExemploA,
		in:&DocumentoExemploEmpresaId,
		out:&OperacaoExemploSucessoA, 
		out:&MensagensRetorno
	)
	=> PRCExemploImportaDocumentoBase64A(
		&NomeArquivoExemploA, 
		&ConteudoBase64ExemploA,
		&DocumentoExemploEmpresaId,
		&OperacaoExemploSucessoA, 
		&MensagensRetorno
	);
	
}]]></Source>
    <Properties>
      <Property>
        <Name>IsDefault</Name>
        <Value>False</Value>
      </Property>
    </Properties>
  </Part>
  <Part type="c44bd5ff-f918-415b-98e6-aca44fed84fa">
    <Source><![CDATA[Event ObterItens.Before
	
	&ItemTipoExemploA = DomainExemploTipoA.Item
	
Endevent
Event ObterItens.After
	
	do 'CompletaMensagensRetorno'	
	
Endevent	

Event ObterRegras.Before
	
	&ContextoLoginId = procEmpresaContextoId(&DocumentoExemploEmpresaId)		
	if &ContextoLoginId.IsEmpty()
	
		&ContextoLoginId = &DocumentoExemploEmpresaId
			
	endif	
	
	do 'CompletaLogin'
	
Endevent
Event ObterRegras.After
	
	do 'CompletaMensagensRetorno'	
	
Endevent	


Event EnviarDocumento.Before

	&ContextoLoginId = procEmpresaContextoId(&DocumentoExemploEmpresaId)		
	if &ContextoLoginId.IsEmpty()
	
		&ContextoLoginId = &DocumentoExemploEmpresaId
			
	endif	
	
	do 'CompletaLogin'

Endevent
Event EnviarDocumento.After
	
	if &OperacaoExemploSucessoA
		
		&MensagensRetorno =
		procRemoveUmTipoDeMensagem(&MensagensRetorno, TiposMensagemExemplo.Warning, -1)
		
	endif

	&MensagensRetorno =
	procRemoveUmTipoDeMensagem(&MensagensRetorno, TiposMensagemExemplo.Info, 0)

	do 'CompletaMensagensRetorno'
	
Endevent	
	
	
//Sub 'CompletaMensagensRetorno'
Sub 'CompletaMensagensRetorno'
	
	PRCExemploAgregaMensagensA(&MensagensRetorno, &MensagensInicio)
	
Endsub	

	
//Sub 'CompletaLogin'
Sub 'CompletaLogin'

	&AbortarInicio = false
	
	&AuthSession = AuthSession.Get(&AuthErrors)
	
	&SessionValid = AuthSession.IsValid(&AuthSession, &AuthErrors)
	
	Do Case
		Case &AuthErrors.Count > 0
			
			procAgregaMensagensDeErrosAuth(&MensagensInicio, &AuthErrors)
			
			//procAgregaNovaMensagem(&MensagensInicio, "", TiposMensagemExemplo.Error,
			//"Erro: (Falha na autenticacao) " + &AuthErrors.ToJson())
			//"Erro: Falha na autenticacao. Com " + &AuthErrors.Count.ToString().Trim() + " erros.")
			
			&RestCode = 403  // Forbidden (ou 401 se for "não autenticado")
			&AbortarInicio = true
			
		Case not &SessionValid
			
			procAgregaNovaMensagem(&MensagensInicio,"", TiposMensagemExemplo.Error, 
			'Erro: sessao de autenticacao invalida.')
			
			&RestCode = 403  // Forbidden (ou 401 se for "não autenticado")
			&AbortarInicio = true
			
		Case &ContextoLoginId.IsEmpty()

			procAgregaNovaMensagem(&MensagensInicio,"", TiposMensagemExemplo.Error, 
			'Erro: contexto de login nao definido.')
			
			&RestCode = 403  // Forbidden (ou 401 se for "não autenticado")
			&AbortarInicio = true
		
		Otherwise

			&AuthUser    = &AuthSession.User
			&UserName  = &AuthUser.GetName()
			
			&loginUsuarioId = procUsuarioPorLogin(&UserName.ToString().Trim())
			
			//if &loginUsuarioId.IsEmpty()
			if &loginUsuarioId.IsEmpty()
				
				procAgregaNovaMensagem(&MensagensInicio,"", TiposMensagemExemplo.Error, 
				'Erro: usuario nao identificado para o login ' + &UserName + ".")
	
				&RestCode = 403  // Forbidden (ou 401 se for "não autenticado")
				&AbortarInicio = true
				
			else
				
				procCriaSessaoUsuario(&loginUsuarioId,"")
				
				//if procEmpresaLiberadaProUsuarioExemplo(&ContextoLoginId)
				if procEmpresaLiberadaProUsuarioExemplo(&ContextoLoginId)
					
					procCriaSessaoEmpresa(&ContextoLoginId, "")
					
				else
					
					procAgregaNovaMensagem(&MensagensInicio,"", TiposMensagemExemplo.Error, 
					'Erro: Usuário Id ' + &loginUsuarioId.ToString().Trim() + 
					' sem permissao para a empresa id ' + &ContextoLoginId.ToString().Trim() +
					".")
		
					&RestCode = 403  // Forbidden (ou 401 se for "não autenticado")
					&AbortarInicio = true
					
				endif
				
			endif
		
	Endcase

	//if &AbortarInicio
	if &AbortarInicio
		
		do 'CompletaMensagensRetorno'
		Return
		
	endif

Endsub
]]></Source>
    <Properties>
      <Property>
        <Name>IsDefault</Name>
        <Value>False</Value>
      </Property>
    </Properties>
  </Part>
  <Part type="e4c4ade7-53f0-4a56-bdfd-843735b66f47">
    <Variable Name="AbortarInicio">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>AbortarInicio</Value>
        </Property>
        <Property>
          <Name>ATTCUSTOMTYPE</Name>
          <Value>bas:Boolean</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="ComDFouPedidoOuVmDesde">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>ComDFouPedidoOuVmDesde</Value>
        </Property>
        <Property>
          <Name>idBasedOn</Name>
          <Value>Domain:Data</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="ComDFouPedidoOuVmEmpresaId">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>ComDFouPedidoOuVmEmpresaId</Value>
        </Property>
        <Property>
          <Name>Description</Name>
          <Value>Empresa Id</Value>
        </Property>
        <Property>
          <Name>idBasedOn</Name>
          <Value>Attribute:EmpresaId</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="ComMarca">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>ComMarca</Value>
        </Property>
        <Property>
          <Name>idBasedOn</Name>
          <Value>Domain:SimOuNao</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="ConteudoBase64ExemploA">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>ConteudoBase64ExemploA</Value>
        </Property>
        <Property>
          <Name>ATTCUSTOMTYPE</Name>
          <Value>bas:LongVarChar</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="DomainExemploCorteA">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>DomainExemploCorteA</Value>
        </Property>
        <Property>
          <Name>Description</Name>
          <Value>Corte Tipo</Value>
        </Property>
        <Property>
          <Name>idBasedOn</Name>
          <Value>Attribute:DomainExemploCorteA</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="DocumentoExemploEmpresaId">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>DocumentoExemploEmpresaId</Value>
        </Property>
        <Property>
          <Name>Description</Name>
          <Value>Documento Fiscal Empresa Id</Value>
        </Property>
        <Property>
          <Name>idBasedOn</Name>
          <Value>Attribute:DocumentoExemploEmpresaId</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="loginUsuarioId">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>loginUsuarioId</Value>
        </Property>
        <Property>
          <Name>Description</Name>
          <Value>Usuario Id</Value>
        </Property>
        <Property>
          <Name>idIsAutoDefinedVariable</Name>
          <Value>False</Value>
        </Property>
        <Property>
          <Name>idBasedOn</Name>
          <Value>Attribute:UsuarioId</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="emptyAuthSession">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>emptyAuthSession</Value>
        </Property>
        <Property>
          <Name>ATTCUSTOMTYPE</Name>
          <Value>exo:AuthSession, SanitizedSecurity</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="AuthError">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>AuthError</Value>
        </Property>
        <Property>
          <Name>idIsAutoDefinedVariable</Name>
          <Value>False</Value>
        </Property>
        <Property>
          <Name>ATTCUSTOMTYPE</Name>
          <Value>exo:AuthError, SanitizedSecurity</Value>
        </Property>
        <Property>
          <Name>Length</Name>
          <Value>4</Value>
        </Property>
        <Property>
          <Name>Decimals</Name>
          <Value>0</Value>
        </Property>
        <Property>
          <Name>AttMaxLen</Name>
          <Value>4</Value>
        </Property>
        <Property>
          <Name>AttAvgLen</Name>
          <Value>0</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="AuthErrors">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>AuthErrors</Value>
        </Property>
        <Property>
          <Name>ATTCUSTOMTYPE</Name>
          <Value>exo:AuthError, SanitizedSecurity</Value>
        </Property>
        <Property>
          <Name>AttCollection</Name>
          <Value>True</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="AuthLoginAdditionalParameters">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>AuthLoginAdditionalParameters</Value>
        </Property>
        <Property>
          <Name>ATTCUSTOMTYPE</Name>
          <Value>exo:AuthLoginAdditionalParameters, SanitizedSecurity</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="AuthSession">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>AuthSession</Value>
        </Property>
        <Property>
          <Name>ATTCUSTOMTYPE</Name>
          <Value>exo:AuthSession, SanitizedSecurity</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="AuthUser">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>AuthUser</Value>
        </Property>
        <Property>
          <Name>ATTCUSTOMTYPE</Name>
          <Value>exo:AuthUser, SanitizedSecurity</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="GrupoDeItemId">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>GrupoDeItemId</Value>
        </Property>
        <Property>
          <Name>Description</Name>
          <Value>Grupo De Item Id</Value>
        </Property>
        <Property>
          <Name>idBasedOn</Name>
          <Value>Attribute:GrupoDeItemId</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="DomainExemploGrupoA">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>DomainExemploGrupoA</Value>
        </Property>
        <Property>
          <Name>idBasedOn</Name>
          <Value>Domain:DomainExemploGrupoA</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="MensagensInicio">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>MensagensInicio</Value>
        </Property>
        <Property>
          <Name>ATTCUSTOMTYPE</Name>
          <Value>sdt:Messages, Sanitized.Common</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="ListaSDTExemploItemBasicoA">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>ListaSDTExemploItemBasicoA</Value>
        </Property>
        <Property>
          <Name>ATTCUSTOMTYPE</Name>
          <Value>sdt:sdtItemDadosBasicos</Value>
        </Property>
        <Property>
          <Name>AttCollection</Name>
          <Value>True</Value>
        </Property>
        <Property>
          <Name>idVarServiceExtName</Name>
          <Value>ListaItemDadosBasicos</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="NomeArquivo">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>NomeArquivo</Value>
        </Property>
        <Property>
          <Name>ATTCUSTOMTYPE</Name>
          <Value>bas:VarChar</Value>
        </Property>
        <Property>
          <Name>Length</Name>
          <Value>512</Value>
        </Property>
        <Property>
          <Name>AttMaxLen</Name>
          <Value>512</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="NomeArquivoExemploA">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>NomeArquivoExemploA</Value>
        </Property>
        <Property>
          <Name>idIsAutoDefinedVariable</Name>
          <Value>False</Value>
        </Property>
        <Property>
          <Name>ATTCUSTOMTYPE</Name>
          <Value>bas:VarChar</Value>
        </Property>
        <Property>
          <Name>Length</Name>
          <Value>256</Value>
        </Property>
        <Property>
          <Name>AttMaxLen</Name>
          <Value>256</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="ContextoLoginId">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>ContextoLoginId</Value>
        </Property>
        <Property>
          <Name>Description</Name>
          <Value>Empresa Id</Value>
        </Property>
        <Property>
          <Name>idBasedOn</Name>
          <Value>Attribute:EmpresaId</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="ItemCodigo">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>ItemCodigo</Value>
        </Property>
        <Property>
          <Name>Description</Name>
          <Value>Item Código</Value>
        </Property>
        <Property>
          <Name>idBasedOn</Name>
          <Value>Attribute:ItemCodigo</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="ItemEmpresaId">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>ItemEmpresaId</Value>
        </Property>
        <Property>
          <Name>Description</Name>
          <Value>Item Empresa Id</Value>
        </Property>
        <Property>
          <Name>idBasedOn</Name>
          <Value>Attribute:ItemEmpresaId</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="ItemMarcaId">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>ItemMarcaId</Value>
        </Property>
        <Property>
          <Name>Description</Name>
          <Value>Item Marca Id</Value>
        </Property>
        <Property>
          <Name>idBasedOn</Name>
          <Value>Attribute:ItemMarcaId</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="ItemTipoExemploA">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>ItemTipoExemploA</Value>
        </Property>
        <Property>
          <Name>Description</Name>
          <Value>Item Tipo</Value>
        </Property>
        <Property>
          <Name>idBasedOn</Name>
          <Value>Attribute:ItemTipoExemploA</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="ProgressIndicator_Title">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>ProgressIndicator_Title</Value>
        </Property>
        <Property>
          <Name>ATTCUSTOMTYPE</Name>
          <Value>bas:VarChar</Value>
        </Property>
        <Property>
          <Name>Length</Name>
          <Value>256</Value>
        </Property>
        <Property>
          <Name>AttMaxLen</Name>
          <Value>256</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="MensagensRetorno">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>MensagensRetorno</Value>
        </Property>
        <Property>
          <Name>ATTCUSTOMTYPE</Name>
          <Value>sdt:Messages, Sanitized.Common</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="SDTExemploRegraSelecaoA">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>SDTExemploRegraSelecaoA</Value>
        </Property>
        <Property>
          <Name>idIsAutoDefinedVariable</Name>
          <Value>False</Value>
        </Property>
        <Property>
          <Name>ATTCUSTOMTYPE</Name>
          <Value>sdt:SDTExemploRegraSelecaoA</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="SemDadosFiscaisAdicionais">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>SemDadosFiscaisAdicionais</Value>
        </Property>
        <Property>
          <Name>idBasedOn</Name>
          <Value>Domain:Logico</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="SemDadosOpcionaisPorEmpresa">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>SemDadosOpcionaisPorEmpresa</Value>
        </Property>
        <Property>
          <Name>idBasedOn</Name>
          <Value>Domain:Logico</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="SemIdiomas">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>SemIdiomas</Value>
        </Property>
        <Property>
          <Name>idBasedOn</Name>
          <Value>Domain:Logico</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="SessionValid">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>SessionValid</Value>
        </Property>
        <Property>
          <Name>ATTCUSTOMTYPE</Name>
          <Value>bas:Boolean</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="OperacaoExemploSucessoA">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>OperacaoExemploSucessoA</Value>
        </Property>
        <Property>
          <Name>ATTCUSTOMTYPE</Name>
          <Value>bas:Boolean</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="tipodeconteudo">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>tipodeconteudo</Value>
        </Property>
        <Property>
          <Name>ATTCUSTOMTYPE</Name>
          <Value>bas:VarChar</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="DomainExemploLocalA">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>DomainExemploLocalA</Value>
        </Property>
        <Property>
          <Name>idBasedOn</Name>
          <Value>Domain:DomainExemploLocalA</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="RegraExemploEmpresaId">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>RegraExemploEmpresaId</Value>
        </Property>
        <Property>
          <Name>Description</Name>
          <Value>Regra Empresa Id</Value>
        </Property>
        <Property>
          <Name>idIsAutoDefinedVariable</Name>
          <Value>False</Value>
        </Property>
        <Property>
          <Name>idBasedOn</Name>
          <Value>Attribute:RegraExemploEmpresaId</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="RegraExemploId">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>RegraExemploId</Value>
        </Property>
        <Property>
          <Name>Description</Name>
          <Value>Regra Id</Value>
        </Property>
        <Property>
          <Name>idIsAutoDefinedVariable</Name>
          <Value>False</Value>
        </Property>
        <Property>
          <Name>idBasedOn</Name>
          <Value>Attribute:RegraExemploId</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="UltimaAlteracaoInicio">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>UltimaAlteracaoInicio</Value>
        </Property>
        <Property>
          <Name>idBasedOn</Name>
          <Value>Domain:Data</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="UserLogin">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>UserLogin</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="UserName">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>UserName</Value>
        </Property>
        <Property>
          <Name>idBasedOn</Name>
          <Value>Domain:AuthUserIdentification, SanitizedSecurityCommon</Value>
        </Property>
      </Properties>
    </Variable>
    <Variable Name="DomainExemploTipoOperacaoA">
      <Documentation />
      <Properties>
        <Property>
          <Name>Name</Name>
          <Value>DomainExemploTipoOperacaoA</Value>
        </Property>
        <Property>
          <Name>idIsAutoDefinedVariable</Name>
          <Value>False</Value>
        </Property>
        <Property>
          <Name>idBasedOn</Name>
          <Value>Domain:DomainExemploTipoOperacaoA</Value>
        </Property>
      </Properties>
    </Variable>
    <Properties>
      <Property>
        <Name>IsDefault</Name>
        <Value>False</Value>
      </Property>
    </Properties>
  </Part>
  <Part type="ad3ca970-19d0-44e1-a7b7-db05556e820c">
    <Help>
      <HelpItem>
        <Language>88313f43-5eb2-0000-0028-e8d9f5bf9588-Portuguese</Language>
        <Content />
      </HelpItem>
    </Help>
    <Properties>
      <Property>
        <Name>IsDefault</Name>
        <Value>False</Value>
      </Property>
    </Properties>
  </Part>
  <Part type="babf62c5-0111-49e9-a1c3-cc004d90900a">
    <Properties />
  </Part>
  <Properties>
    <Property>
      <Name>Name</Name>
      <Value>APIExemploIntegracao</Value>
    </Property>
    <Property>
      <Name>GENERATE_OPEN_API</Name>
      <Value>Yes</Value>
    </Property>
    <Property>
      <Name>IsDefault</Name>
      <Value>False</Value>
    </Property>
  </Properties>
</Object>

```

### Molde sanitizado de API 2 - tríade mínima autocontida (`ApiExemploMinima` + `procExemploApiList` + `SdtExemploApiResponse`)

- Perfil: molde **mínimo autocontido** para criar um objeto `API` from-spec com segurança GAM, complementando o caso denso `APIExemploIntegracao` acima. É a **tríade fechada** `API` → `Procedure` de implementação → `SDT` de response.
- Fronteira de dependência ("autocontido"): a **única** `ATTCUSTOMTYPE` externa é `sdt:SdtExemploApiResponse` (o próprio SDT da tríade). **Não** usa `exo:GAMSession, GeneXusSecurity` (isso é o 4º modo — auth manual via evento; o enforcement GAM real é pela annotation `[SecurityLevel]`) nem `sdt:Messages, GeneXus.Common` (o response carrega `Found/Code/Message` inline).
- Segurança: usa `[SecurityLevel(Authorization)]` (grafia **provada** no parser; `Authorize` é rejeitado). Runtime GAM é pré-condição — ver `xpz-builder/responsibilities-by-type/api-gam-runtime.md`.
- Evidência: forma provada por **import real** (não preview) em GeneXus 18 / KMW 4.0.187794 + GAM 3.15.78. Ordem de import: empacotar a API junto com o Procedure (como abaixo) ou fazer staging do Procedure antes — o import real valida a referência `API => Proc`.
- Corpo do Procedure deliberadamente autocontido (monta um item literal, sem `For each` em Transaction real) para o molde não arrastar dependência de negócio; ao materializar, substituir pela lógica real.
- Sanitização aplicada: `user=SANITIZED\USER`, `checksum` vazio, `guid`/`parentGuid`/`moduleGuid` neutralizados; `type`/`parentType` e os part-type GUIDs são canônicos (identidade de tipo, iguais entre KBs) e **preservados**.

```xml
<?xml version="1.0" encoding="utf-8"?>
<Object parentGuid="55555555-5555-4555-8555-555555555555" user="SANITIZED\\USER" versionDate="0001-01-01T00:00:00.0000000" lastUpdate="2026-01-01T00:00:00.0000000Z" checksum="" fullyQualifiedName="SdtExemploApiResponse" moduleGuid="44444444-4444-4444-8444-444444444444" guid="11111111-1111-4111-8111-111111111111" name="SdtExemploApiResponse" type="447527b5-9210-4523-898b-5dccb17be60a" description="Sdt Exemplo Api Response" parent="PastaExemploApi" parentType="00000000-0000-0000-0000-000000000008">
  <Part type="5c2aa9da-8fc4-4b6b-ae02-8db4fa48976a">
    <Level Name="SdtExemploApiResponse">
      <LevelInfo guid="11111111-1111-4111-8111-111111111112" name="SdtExemploApiResponse" type="a76e9340-bdb9-445d-8f81-cfd4ddd0b0f3" description="Sdt Exemplo Api Response" user="SANITIZED\\USER">
        <Properties><Property><Name>Name</Name><Value>SdtExemploApiResponse</Value></Property><Property><Name>AttCollection</Name><Value>False</Value></Property></Properties>
      </LevelInfo>
      <Item guid="11111111-1111-4111-8111-111111111113" name="Id" type="f76e9340-bdb9-445d-8f81-cfd4ddd0b0f3" description="Id" user="SANITIZED\\USER">
        <Properties><Property><Name>Name</Name><Value>Id</Value></Property><Property><Name>ATTCUSTOMTYPE</Name><Value>bas:Numeric</Value></Property><Property><Name>Length</Name><Value>7</Value></Property><Property><Name>Decimals</Name><Value>0</Value></Property><Property><Name>AttMaxLen</Name><Value>7</Value></Property></Properties>
      </Item>
      <Item guid="11111111-1111-4111-8111-111111111114" name="Nome" type="f76e9340-bdb9-445d-8f81-cfd4ddd0b0f3" description="Nome" user="SANITIZED\\USER">
        <Properties><Property><Name>Name</Name><Value>Nome</Value></Property><Property><Name>ATTCUSTOMTYPE</Name><Value>bas:VarChar</Value></Property><Property><Name>Length</Name><Value>60</Value></Property><Property><Name>Decimals</Name><Value>0</Value></Property><Property><Name>AttMaxLen</Name><Value>60</Value></Property></Properties>
      </Item>
      <Item guid="11111111-1111-4111-8111-111111111115" name="Found" type="f76e9340-bdb9-445d-8f81-cfd4ddd0b0f3" description="Found" user="SANITIZED\\USER">
        <Properties><Property><Name>Name</Name><Value>Found</Value></Property><Property><Name>ATTCUSTOMTYPE</Name><Value>bas:Boolean</Value></Property></Properties>
      </Item>
      <Item guid="11111111-1111-4111-8111-111111111116" name="Code" type="f76e9340-bdb9-445d-8f81-cfd4ddd0b0f3" description="Code" user="SANITIZED\\USER">
        <Properties><Property><Name>Name</Name><Value>Code</Value></Property><Property><Name>ATTCUSTOMTYPE</Name><Value>bas:VarChar</Value></Property><Property><Name>Length</Name><Value>20</Value></Property><Property><Name>Decimals</Name><Value>0</Value></Property><Property><Name>AttMaxLen</Name><Value>20</Value></Property></Properties>
      </Item>
      <Item guid="11111111-1111-4111-8111-111111111117" name="Message" type="f76e9340-bdb9-445d-8f81-cfd4ddd0b0f3" description="Message" user="SANITIZED\\USER">
        <Properties><Property><Name>Name</Name><Value>Message</Value></Property><Property><Name>ATTCUSTOMTYPE</Name><Value>bas:VarChar</Value></Property><Property><Name>Length</Name><Value>200</Value></Property><Property><Name>Decimals</Name><Value>0</Value></Property><Property><Name>AttMaxLen</Name><Value>200</Value></Property></Properties>
      </Item>
    </Level>
    <Properties><Property><Name>IsDefault</Name><Value>False</Value></Property></Properties>
  </Part>
  <Part type="babf62c5-0111-49e9-a1c3-cc004d90900a">
    <Properties />
  </Part>
  <Properties><Property><Name>Name</Name><Value>SdtExemploApiResponse</Value></Property><Property><Name>Description</Name><Value>Sdt Exemplo Api Response</Value></Property><Property><Name>IsDefault</Name><Value>False</Value></Property></Properties>
</Object>
```

```xml
<?xml version="1.0" encoding="utf-8"?>
<Object parentGuid="55555555-5555-4555-8555-555555555555" user="SANITIZED\\USER" versionDate="0001-01-01T00:00:00.0000000" lastUpdate="2026-01-01T00:00:00.0000000Z" checksum="" fullyQualifiedName="procExemploApiList" moduleGuid="44444444-4444-4444-8444-444444444444" guid="22222222-2222-4222-8222-222222222222" name="procExemploApiList" type="84a12160-f59b-4ad7-a683-ea4481ac23e9" description="proc Exemplo Api List" parent="PastaExemploApi" parentType="00000000-0000-0000-0000-000000000008">
  <Part type="528d1c06-a9c2-420d-bd35-21dca83f12ff">
    <Source><![CDATA[&SdtExemploApiResponseCollection.Clear()

&SdtExemploApiResponse = new()
&SdtExemploApiResponse.Id = 1
&SdtExemploApiResponse.Nome = !"Exemplo"
&SdtExemploApiResponse.Found = true
&SdtExemploApiResponse.Code = !"OK"
&SdtExemploApiResponse.Message = !"Registro de exemplo."
&SdtExemploApiResponseCollection.Add(&SdtExemploApiResponse)
]]></Source>
    <Properties><Property><Name>IsDefault</Name><Value>False</Value></Property></Properties>
  </Part>
  <Part type="c414ed00-8cc4-4f44-8820-4baf93547173">
    <Properties />
  </Part>
  <Part type="9b0a32a3-de6d-4be1-a4dd-1b85d3741534">
    <Source><![CDATA[parm(out:&SdtExemploApiResponseCollection);
]]></Source>
    <Properties><Property><Name>IsDefault</Name><Value>False</Value></Property></Properties>
  </Part>
  <Part type="763f0d8b-d8ac-4db4-8dd4-de8979f2b5b9">
    <Properties />
  </Part>
  <Part type="e4c4ade7-53f0-4a56-bdfd-843735b66f47">
    <Variable Name="SdtExemploApiResponse">
      <Documentation />
      <Properties><Property><Name>Name</Name><Value>SdtExemploApiResponse</Value></Property><Property><Name>ATTCUSTOMTYPE</Name><Value>sdt:SdtExemploApiResponse</Value></Property></Properties>
    </Variable>
    <Variable Name="SdtExemploApiResponseCollection">
      <Documentation />
      <Properties><Property><Name>Name</Name><Value>SdtExemploApiResponseCollection</Value></Property><Property><Name>ATTCUSTOMTYPE</Name><Value>sdt:SdtExemploApiResponse</Value></Property><Property><Name>AttCollection</Name><Value>True</Value></Property></Properties>
    </Variable>
    <Properties><Property><Name>IsDefault</Name><Value>False</Value></Property></Properties>
  </Part>
  <Part type="ad3ca970-19d0-44e1-a7b7-db05556e820c">
    <Help>
      <HelpItem>
        <Language>88313f43-5eb2-0000-0028-e8d9f5bf9588-Portuguese</Language>
        <Content />
      </HelpItem>
    </Help>
    <Properties><Property><Name>IsDefault</Name><Value>False</Value></Property></Properties>
  </Part>
  <Part type="babf62c5-0111-49e9-a1c3-cc004d90900a">
    <Properties />
  </Part>
  <Properties><Property><Name>Name</Name><Value>procExemploApiList</Value></Property><Property><Name>Description</Name><Value>proc Exemplo Api List</Value></Property><Property><Name>IsDefault</Name><Value>False</Value></Property></Properties>
</Object>
```

```xml
<?xml version="1.0" encoding="utf-8"?>
<Object parentGuid="55555555-5555-4555-8555-555555555555" user="SANITIZED\\USER" versionDate="0001-01-01T00:00:00.0000000" lastUpdate="2026-01-01T00:00:00.0000000Z" checksum="" fullyQualifiedName="ApiExemploMinima" moduleGuid="44444444-4444-4444-8444-444444444444" guid="33333333-3333-4333-8333-333333333333" name="ApiExemploMinima" type="36e32e2d-023e-4188-95df-d13573bac2e0" description="Api Exemplo Minima" parent="PastaExemploApi" parentType="00000000-0000-0000-0000-000000000008">
  <Part type="9f577ec2-27f4-4cf4-8ad5-f3f50c9d69b5">
    <Source><![CDATA[Service
{
	[SecurityLevel(Authorization)]
	[RestMethod(GET)]
	[RestPath("/itens")]
	List(out:&SdtExemploApiResponseCollection)
	=> procExemploApiList(&SdtExemploApiResponseCollection);
}
]]></Source>
    <Properties><Property><Name>IsDefault</Name><Value>False</Value></Property></Properties>
  </Part>
  <Part type="c44bd5ff-f918-415b-98e6-aca44fed84fa">
    <Source><![CDATA[]]></Source>
    <Properties><Property><Name>IsDefault</Name><Value>False</Value></Property></Properties>
  </Part>
  <Part type="e4c4ade7-53f0-4a56-bdfd-843735b66f47">
    <Variable Name="SdtExemploApiResponseCollection">
      <Documentation />
      <Properties><Property><Name>Name</Name><Value>SdtExemploApiResponseCollection</Value></Property><Property><Name>ATTCUSTOMTYPE</Name><Value>sdt:SdtExemploApiResponse</Value></Property><Property><Name>AttCollection</Name><Value>True</Value></Property></Properties>
    </Variable>
    <Properties><Property><Name>IsDefault</Name><Value>False</Value></Property></Properties>
  </Part>
  <Part type="ad3ca970-19d0-44e1-a7b7-db05556e820c">
    <Help>
      <HelpItem>
        <Language>88313f43-5eb2-0000-0028-e8d9f5bf9588-Portuguese</Language>
        <Content />
      </HelpItem>
    </Help>
    <Properties><Property><Name>IsDefault</Name><Value>False</Value></Property></Properties>
  </Part>
  <Part type="babf62c5-0111-49e9-a1c3-cc004d90900a">
    <Properties />
  </Part>
  <Properties><Property><Name>Name</Name><Value>ApiExemploMinima</Value></Property><Property><Name>Description</Name><Value>Api Exemplo Minima</Value></Property><Property><Name>GENERATE_OPEN_API</Name><Value>Yes</Value></Property><Property><Name>IsDefault</Name><Value>False</Value></Property></Properties>
</Object>
```

#### Variante de listagem funcional pública — evidência OnlineShopSS (2026-07-23)

- Evidência direta: na KB local de teste OnlineShopSS, a tríade `ApiCategory` + `procCategoryApiList` + `SdtCategoryApiResponse` expôs `GET /categories`, importou, buildou, sincronizou para o acervo full e respondeu `HTTP 200` no ambiente servido `OnlineShopSSNETSQLServer` com uma coleção JSON de categorias.
- Delta em relação ao molde mínimo acima: o corpo autocontido da Procedure pode ser substituído por uma navegação real `For each <Transaction>` para preencher o item SDT e adicioná-lo à variável coleção. Essa substituição deixa de ser autocontida: passa a depender da `Transaction`, dos atributos copiados e da KB de destino.
- Contrato de coleção: o SDT de item permanece `AttCollection=False`; as variáveis de saída na API e na Procedure usam `ATTCUSTOMTYPE=sdt:<SdtItem>` com `AttCollection=True`.
- **Convenções de Coleção em SDT na mesma KB**:
  - *Convenção A (Dominante / Recomendada)*: Objeto SDT definido como item estruturado simples (`AttCollection=False`), declarando a coleção na variável (`AttCollection=True` no nó `<Variable>`). A variável referencia o tipo direto `sdt:MeuSdt`.
  - *Convenção B (Coleção no Objeto SDT)*: Objeto SDT marcado com `AttCollection=True` no próprio nó `<Object>`. A variável que referencia esse SDT precisa ser tipada como `sdt:MeuSdt.MeuSdtItem`.
  - *Custo de errar*: Misturar as convenções na mesma KB ou tipar a variável de uma convenção com a sintaxe da outra resulta em incompatibilidade de tipos de coleções e erro de tipagem na compilação do gerador.
- Terminologia: chamar esse perfil de listagem por `For each` sobre a base table/atributos da `Transaction`; não chamar de "via BC" a menos que a Procedure declare uma variável `ATTCUSTOMTYPE=bc:<Transaction>`. No caso OnlineShopSS, a `Transaction` também estava com `idISBUSINESSCOMPONENT=True` e `idIsDynTrn=False`, mas isso é evidência datada de coexistência, não receita universal para inicialização/carga.
- Prova funcional: registrar método, rota, status, payload resumido e ambiente servido. `HTTP 200`, OpenAPI ou `[SecurityLevel]` não provam enforcement GAM; quando segurança estiver em escopo, usar o smoke runtime de `xpz-builder/responsibilities-by-type/api-gam-runtime.md`. OpenAPI gerado pode ser evidência complementar do contrato público observado quando houver arquivo/ambiente/frescor declarados; ver `xpz-builder/responsibilities-by-type/api.md`.

#### Substituição reutilizável do `Source` para listagem por `For each`

Use esta variante quando a KB destino já tiver uma `Transaction` real e atributos compatíveis com o SDT da tríade mínima. O ponto de partida continua sendo a tríade acima; substitua apenas o CDATA do `Source` da `procExemploApiList`, preservando `parm(out:&SdtExemploApiResponseCollection)`, a variável de item `&SdtExemploApiResponse` com `ATTCUSTOMTYPE=sdt:SdtExemploApiResponse` sem `AttCollection=True`, e a variável de saída `&SdtExemploApiResponseCollection` com o mesmo `ATTCUSTOMTYPE` e `AttCollection=True`.

Antes de materializar, conferir no acervo da KB destino:

- a `Transaction` existe e é a base esperada para a listagem;
- cada atributo copiado existe com o nome real da KB destino;
- os tipos e tamanhos dos atributos são compatíveis com os itens do SDT;
- `Found`, `Code` e `Message` continuam coerentes com o contrato escolhido. Na tríade mínima, esses campos vivem no item SDT; se o contrato materializado mover envelope para outro SDT/variável, ajuste o desenho explicitamente.

```genexus
&SdtExemploApiResponseCollection.Clear()

For each <Transaction>
    &SdtExemploApiResponse = new()
    &SdtExemploApiResponse.Id = <TransactionId>
    &SdtExemploApiResponse.Nome = <TransactionNome>
    &SdtExemploApiResponse.Found = true
    &SdtExemploApiResponse.Code = !"OK"
    &SdtExemploApiResponse.Message = !"Registro listado."
    &SdtExemploApiResponseCollection.Add(&SdtExemploApiResponse)
EndFor
```

Os identificadores entre `<...>` são placeholders: troque por nomes reais como `Categoria`, `CategoriaId` e `CategoriaNome` somente depois de confirmar a estrutura da KB destino. A navegação `For each` não torna a implementação "via BC"; a regra de BC só entra quando a Procedure declara variável `ATTCUSTOMTYPE=bc:<Transaction>` ou outro uso explícito via BC. Esta variante também não altera a conclusão de segurança: `HTTP 200` confirma método/rota/payload/ambiente servido, mas não prova enforcement GAM. Se houver YAML OpenAPI gerado, ele pode complementar a evidência do contrato público observado, mas continua distinto de prova de segurança.

## Moldes sanitizados completos de WorkWithForWeb

- Evidência direta: o acervo usado nesta base contem 183 objetos WorkWithForWeb.
- Inferência forte: o tipo mostra forte dependência de Pattern, parent transacional e estrutura declarativa do bloco <Data Pattern=...>.
- Inferência forte: faz sentido documentar pelo menos um molde enxuto e um molde denso para cobrir extremos de uso real sem inventar estrutura.

### Molde sanitizado de WorkWithForWeb 1 - `WorkWithWebGrupoExemplo`

- Perfil: WorkWithForWeb enxuto com uma selecao simples, poucos atributos e uma aba tabular básica.
- Uso operacional: boa referencia para pattern web ligado a transaction simples, com leitura fácil da selecao, filtro e view.

```xml
<?xml version="1.0" encoding="utf-8"?>
<Object parentGuid="098e2fb8-c338-4e2d-901b-061d18a3ee68" user="SANITIZED\\USER" versionDate="0001-01-01T00:00:00.0000000" lastUpdate="2025-08-06T11:20:21.0000000Z" checksum="2453cba7e236b417113f4c8a3a1e97d3" fullyQualifiedName="WorkWithWebGrupoExemplo" moduleGuid="afa47377-41d5-4ae8-9755-6f53150aa361" guid="7140e146-7d45-07ad-16d5-8b7389584e23" name="WorkWithWebGrupoExemplo" type="78cecefe-be7d-4980-86ce-8d6e91fba04b" description="Work With Web Grupo Exemplo" parent="GrupoExemplo" parentType="1db606f2-af09-4cf9-a3b5-b481519d28f6">
  <Part type="a51ced48-7bee-0001-ab12-04e9e32123d1">
    <Data Pattern="78cecefe-be7d-4980-86ce-8d6e91fba04b" Version="1.0"><![CDATA[<?xml version="1.0" encoding="utf-16"?>
<instance webFormDefaults="Responsive Web Design" updateTransaction="Apply WW Style">
  <transaction transaction="1db606f2-af09-4cf9-a3b5-b481519d28f6-GrupoExemplo" />
  <level id="098e2fb8-c338-4e2d-901b-061d18a3ee68:1" name="GrupoExemplo">
    <descriptionAttribute attribute="adbb33c9-0906-4971-833c-998de27e0676-GrupoExemploDescricao" description="Descricao" />
    <selection description="Grupos de Exemplo" page="&lt;unlimited&gt;">
      <modes />
      <attributes>
        <attribute attribute="adbb33c9-0906-4971-833c-998de27e0676-GrupoExemploEmpresaId" description="Empresa Id" autolink="True" visible="True" />
        <attribute attribute="adbb33c9-0906-4971-833c-998de27e0676-GrupoExemploId" description="Id" autolink="True" visible="True" />
        <attribute attribute="adbb33c9-0906-4971-833c-998de27e0676-GrupoExemploDescricao" description="Descricao" autolink="True" visible="True" />
      </attributes>
      <filter>
        <attributes>
          <filterAttribute name="GrupoExemploDescricao" description="Descricao" default="" />
        </attributes>
        <conditions>
          <condition value="GrupoExemploEmpresaId = procEmpresaGrupoExemplo() or GrupoExemploEmpresaId = procLeContextoSessao()" />
          <condition value="GrupoExemploDescricao.IndexOf(&amp;GrupoExemploDescricao) &gt; 0 when not &amp;GrupoExemploDescricao.IsEmpty()" />
        </conditions>
      </filter>
    </selection>
    <view caption="GrupoExemploDescricao.ToString()" description="Grupo de Exemplo" backToSelection="True" masterPage="&lt;default&gt;">
      <parameters>
        <parameter name="GrupoExemploEmpresaId" null="True" />
        <parameter name="GrupoExemploId" null="True" />
      </parameters>
      <fixedData>
        <attributes>
          <attribute attribute="adbb33c9-0906-4971-833c-998de27e0676-GrupoExemploDescricao" description="Descricao" autolink="True" visible="True" />
        </attributes>
      </fixedData>
      <tabs>
        <tab name="Geral" code="General" description="Grupo de Exemplo" type="Tabular" wcname="GrupoExemploGeneral">
          <attributes>
            <attribute attribute="adbb33c9-0906-4971-833c-998de27e0676-GrupoExemploEmpresaId" description="Emp.Id" autolink="True" visible="True" />
            <attribute attribute="adbb33c9-0906-4971-833c-998de27e0676-GrupoExemploId" description="GrupoExemplo Id" autolink="True" visible="True" />
            <attribute attribute="adbb33c9-0906-4971-833c-998de27e0676-GrupoExemploDescricao" description="Descricao" autolink="True" visible="True" />
          </attributes>
          <actions>
            <action name="Update" />
            <action name="Delete" />
          </actions>
        </tab>
      </tabs>
    </view>
  </level>
</instance>]]></Data>
    <Properties>
      <Property>
        <Name>IsDefault</Name>
        <Value>False</Value>
      </Property>
    </Properties>
  </Part>
  <Part type="babf62c5-0111-49e9-a1c3-cc004d90900a">
    <Properties />
  </Part>
  <Properties>
    <Property>
      <Name>Name</Name>
      <Value>WorkWithWebGrupoExemplo</Value>
    </Property>
    <Property>
      <Name>KBObject</Name>
      <Value>1db606f2-af09-4cf9-a3b5-b481519d28f6-GrupoExemplo</Value>
    </Property>
    <Property>
      <Name>IsDefault</Name>
      <Value>False</Value>
    </Property>
  </Properties>
</Object>

```

### Molde sanitizado de WorkWithForWeb 2 - `WWExemploOperacionalDensoA`

Observação editorial:
- este caso representa uma família densa de `WorkWithForWeb`, com forte contexto transacional e alto volume de nomes de negócio no XML bruto
- a versão pública foi reduzida para um esqueleto estrutural, preservando o que interessa para leitura técnica e geração assistida de XPZ
- o valor técnico do caso está na coexistência de `selection`, `attributes`, `orders`, `filters`, `conditions`, `actions` e propriedades como `Apply` e `Transaction` no pattern

Esqueleto estrutural público:

```xml
<Object guid="aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"
        id="00000000-0000-0000-0000-000000000000"
        moduleGuid="00000000-0000-0000-0000-000000000000"
        name="WWExemploOperacionalDensoA"
        type="78cecefe-be7d-4980-86ce-8d6e91fba04b"
        parent="TRNExemploOperacionalDensoA"
        parentId="00000000-0000-0000-0000-000000000000"
        parentType="d109e56e-cf2a-11d5-b200-000629b4905c"
        description="WWExemploOperacionalDensoA"
        isMain="false"
        folderName="WWExemploOperacionalDensoA">
  <source><![CDATA[]]></source>
  <Part type="a51f55f2-248f-4d9e-b6bd-170c23cbf498">
    <Data Pattern="78cecefe-be7d-4980-86ce-8d6e91fba04b">
      <instance name="WorkWith">
        <web>
          <transaction transaction="00000000-0000-0000-0000-000000000000-TRNExemploOperacionalDensoA" />
          <level name="TRNExemploOperacionalDensoA"
                 description="TRNExemploOperacionalDensoA"
                 order="1"
                 baseTable="TRNExemploOperacionalDensoA"
                 title="TRNExemploOperacionalDensoA">
            <descriptionAttribute>AtributoExemploDescricaoA</descriptionAttribute>
            <selection>
              <levels>
                <level name="TRNExemploOperacionalDensoA">
                  <modes>
                    <mode name="Insert" enabled="True" />
                    <mode name="Update" enabled="True" />
                    <mode name="Delete" enabled="True" />
                    <mode name="Display" enabled="True" />
                  </modes>
                  <attributes>
                    <attribute>AtributoExemploEmpresaId</attribute>
                    <attribute>AtributoExemploSituacao</attribute>
                    <attribute>AtributoExemploDescricaoA</attribute>
                  </attributes>
                  <orders>
                    <order orderType="Ascending">AtributoExemploDescricaoA</order>
                  </orders>
                  <filters>
                    <filterAttribute>Integer(4)</filterAttribute>
                    <filterAttribute>Character(80)</filterAttribute>
                  </filters>
                  <conditions>
                    <condition enabled="True">AtributoExemploEmpresaId = &amp;EmpresaId</condition>
                  </conditions>
                  <actions>
                    <action objectName="PRCExemploAcaoA"
                            type="UserDefined"
                            enabled="True"
                            onlyselected="False" />
                  </actions>
                </level>
              </levels>
            </selection>
          </level>
        </web>
      </instance>
    </Data>
  </Part>
  <Part type="babfa2b2-19a0-4ef1-b5f4-81b7c7be79dc">
    <Source>
      <Properties>
        <Property>
          <Name>Apply</Name>
          <Value>True</Value>
        </Property>
        <Property>
          <Name>Name</Name>
          <Value>WorkWith</Value>
        </Property>
        <Property>
          <Name>Transaction</Name>
          <Value>TRNExemploOperacionalDensoA</Value>
        </Property>
        <Property>
          <Name>IsDefault</Name>
          <Value>False</Value>
        </Property>
      </Properties>
    </Source>
  </Part>
</Object>
```

## Moldes sanitizados de pacote misto de importacao

- Evidência direta: esta trilha validou pelo menos dois perfis de pacote misto com importacao bem-sucedida na IDE do GeneXus.
- Evidência direta: um caso misto com `Attribute` top-level, `Transaction` e `WorkWithForWeb` foi aceito com coexistencia valida entre `Objects`, `Attributes`, `Dependencies` e `ObjectsIdentityMapping`.
- Evidência direta: um caso posterior com `4` `Transaction`, `4` `WorkWithForWeb` e `3` `Procedure` foi aceito com sucesso em `Import File Load`, `Import`, `Updating table information` e `Pattern generation`.
- Inferência forte: pacote misto nao deve ser tratado como um unico shape universal; o formato efetivamente validado depende da composicao de objetos e do molde comparavel exportado pela IDE.
- Referencia privada: os casos completos ficam mapeados em `C:\Dev\Knowledge\GeneXus-XPZ-PrivateMap`, com destaque para um caso embutido comparavel do perfil `Transaction + WorkWithForWeb + Procedure`.

### Molde sanitizado de pacote misto 1 - `XPZExemploTRNWWAtributosA`

- Perfil: pacote de importacao com `Transaction`, `WorkWithForWeb` e `Attribute` top-level no mesmo envelope.
- Uso operacional: boa referencia para frentes em que novos atributos precisam entrar junto da transacao e do pattern web associado.
- Limite metodologico: este caso nao deve ser promovido a molde universal de pacote misto; ele representa apenas um perfil especifico validado nesta trilha.

Leitura tecnica do caso:
- Evidência direta: `Transaction` e `WorkWithForWeb` coexistiram em `<Objects>`.
- Evidência direta: os atributos novos coexistiram em `<Attributes>`.
- Evidência direta: a referencia de `Pattern` do `WorkWithForWeb` esteve presente no bloco `Dependencies`.
- Evidência direta: o pacote passou por `Load`, `Import` e `Pattern generation` com sucesso.

### Molde sanitizado de pacote misto 2 - `XPZExemploTRNWWPRCEmbutidoA`

- Perfil: pacote de importacao embutido com `Transaction`, `WorkWithForWeb` e `Procedure`, sem `Attribute` top-level novo no mesmo envelope.
- Uso operacional: referencia principal para frente mista em que varios objetos existentes sao alterados em paralelo e a IDE aceita o pacote com os objetos completos embutidos em `<Objects>`.

Observacao editorial:
- o caso completo foi exportado e reimportado a partir de composicao real comparavel da IDE
- a versao publica preserva apenas o aprendizado estrutural do envelope
- nomes de negocio, GUIDs reais e mapeamentos privados completos permanecem fora desta base publica

Esqueleto estrutural publico:

```xml
<?xml version="1.0" encoding="utf-8"?>
<ExportFile>
  <KMW>
    <MajorVersion>...</MajorVersion>
    <MinorVersion>...</MinorVersion>
    <Build>...</Build>
  </KMW>
  <Source kb="GUID_VALIDO" username="USUÁRIO" UNCPath="\\SERVIDOR\KB">
    <Version guid="GUID_VALIDO" name="KB" />
  </Source>
  <Objects>
    <Object name="TRNExemploA" type="1db606f2-af09-4cf9-a3b5-b481519d28f6" ...>
      <Part ... />
    </Object>
    <Object name="TRNExemploB" type="1db606f2-af09-4cf9-a3b5-b481519d28f6" ...>
      <Part ... />
    </Object>
    <Object name="WorkWithWebTRNExemploA" type="78cecefe-be7d-4980-86ce-8d6e91fba04b" ...>
      <Part ... />
    </Object>
    <Object name="WorkWithWebTRNExemploB" type="78cecefe-be7d-4980-86ce-8d6e91fba04b" ...>
      <Part ... />
    </Object>
    <Object name="procPlanilhaExemploA" type="84a12160-f59b-4ad7-a683-ea4481ac23e9" ...>
      <Part ... />
    </Object>
  </Objects>
  <Dependencies>
    <Reference Package="..." Type="..." Id="..." />
  </Dependencies>
  <ObjectsIdentityMapping>
    <ObjectIdentity Type="..." Name="..." parent="...">
      <Guid>...</Guid>
    </ObjectIdentity>
  </ObjectsIdentityMapping>
</ExportFile>
```

Leitura tecnica do caso:
- Evidência direta: o `Import File Load` falhou com `Value cannot be null. Parameter name: g` enquanto a frente ainda usava envelope leve por `FilePath`.
- Evidência direta: a mesma frente passou quando foi remontada como pacote embutido, com os objetos completos dentro de `<Objects>`.
- Evidência direta: o caso bem-sucedido reuniu `4` `Transaction`, `4` `WorkWithForWeb` e `3` `Procedure`.
- Evidência direta: o pacote passou por `Load`, `Import`, `Updating table information` e `Pattern generation` dos `WorkWithForWeb`.
- Inferência forte: para este perfil misto, o molde estrutural correto veio do export real comparavel da IDE, e nao de envelope leve hipotetico com `FilePath`.

### Molde sanitizado de SDT 1 - `sdtPeriodoExemplo`

- Perfil: SDT enxuto com um nivel unico e dois itens simples baseados em dominio.
- Uso operacional: boa referencia para SDT pequeno de entrada/saida com campos escalares.

```xml
<?xml version="1.0" encoding="utf-8"?>
<Object parentGuid="aca52e78-bfbb-4177-8884-c10d48d1fff1" user="SANITIZED\\USER" versionDate="0001-01-01T00:00:00.0000000" lastUpdate="2019-05-19T17:55:24.0000000Z" checksum="1c526a33a1f679abfc3a2746ccdeb52b" fullyQualifiedName="sdtPeriodoExemplo" moduleGuid="afa47377-41d5-4ae8-9755-6f53150aa361" guid="f50cac7f-5ce6-42e9-af89-7f4a9ebb7fdf" name="sdtPeriodoExemplo" type="447527b5-9210-4523-898b-5dccb17be60a" description="sdt Periodo Exemplo" parent="PastaExemploSDT" parentType="00000000-0000-0000-0000-000000000008">
  <Part type="5c2aa9da-8fc4-4b6b-ae02-8db4fa48976a">
    <Level Name="sdtPeriodoExemplo">
      <LevelInfo guid="d288f3d0-3834-46af-a65f-5b3fb5308060" name="sdtPeriodoExemplo" type="a76e9340-bdb9-445d-8f81-cfd4ddd0b0f3" description="sdt Periodo Exemplo" user="SANITIZED\\USER">
        <Properties>
          <Property>
            <Name>Name</Name>
            <Value>sdtPeriodoExemplo</Value>
          </Property>
        </Properties>
      </LevelInfo>
      <Item guid="4cedcb11-83cc-4f9b-8367-d93215f5ce1c" name="DataInicial" type="f76e9340-bdb9-445d-8f81-cfd4ddd0b0f3" description="Inicial Data" user="SANITIZED\\USER">
        <Properties>
          <Property>
            <Name>Name</Name>
            <Value>DataInicial</Value>
          </Property>
          <Property>
            <Name>idBasedOn</Name>
            <Value>Domain:Data</Value>
          </Property>
        </Properties>
      </Item>
      <Item guid="093d4eb3-5f4a-44d5-b0c3-2953dae0d8ab" name="DataFinal" type="f76e9340-bdb9-445d-8f81-cfd4ddd0b0f3" description="Final Data" user="SANITIZED\\USER">
        <Properties>
          <Property>
            <Name>Name</Name>
            <Value>DataFinal</Value>
          </Property>
          <Property>
            <Name>idBasedOn</Name>
            <Value>Domain:Data</Value>
          </Property>
        </Properties>
      </Item>
    </Level>
    <Properties>
      <Property>
        <Name>IsDefault</Name>
        <Value>False</Value>
      </Property>
    </Properties>
  </Part>
  <Part type="babf62c5-0111-49e9-a1c3-cc004d90900a">
    <Properties />
  </Part>
  <Properties>
    <Property>
      <Name>Name</Name>
      <Value>sdtPeriodoExemplo</Value>
    </Property>
    <Property>
      <Name>IsDefault</Name>
      <Value>False</Value>
    </Property>
  </Properties>
</Object>
```

### Molde sanitizado de SDT 2 - `sdtAgrupamentoExemplo`

- Perfil: SDT com item composto, colecao e metadata de serializacao externa (ExternalName, ExternalNamespace, idXmlNamespace, soaptype).
- Uso operacional: boa referencia para SDT mais sensivel a integracao, namespace e estrutura hierarquica declarada.

```xml
<?xml version="1.0" encoding="utf-8"?>
<Object parentGuid="5ea9cdc4-1809-4bae-adfa-8e4183dab2f7" user="SANITIZED\\USER" versionDate="0001-01-01T00:00:00.0000000" lastUpdate="2014-10-07T11:36:33.0000000Z" checksum="8da196d5696215a0956129a0223fc22a" fullyQualifiedName="sdtAgrupamentoExemplo" moduleGuid="afa47377-41d5-4ae8-9755-6f53150aa361" guid="da01d928-4061-4b6a-b92f-bc76dddd7397" name="sdtAgrupamentoExemplo" type="447527b5-9210-4523-898b-5dccb17be60a" description="sdt Agrupamento Exemplo" parent="PastaExemploSDT" parentType="00000000-0000-0000-0000-000000000008">
  <Part type="5c2aa9da-8fc4-4b6b-ae02-8db4fa48976a">
    <Level Name="sdtAgrupamentoExemplo">
      <LevelInfo guid="ae2f592a-c84e-4081-b9f0-558ab1a49369" name="sdtAgrupamentoExemplo" type="a76e9340-bdb9-445d-8f81-cfd4ddd0b0f3" description="sdt Agrupamento Exemplo" user="SANITIZED\\USER">
        <Properties>
          <Property>
            <Name>Name</Name>
            <Value>sdtAgrupamentoExemplo</Value>
          </Property>
        </Properties>
      </LevelInfo>
      <Item guid="a8f1c0e4-c0b4-4f7c-afb9-6a120e5cdbe9" name="Grupo" type="f76e9340-bdb9-445d-8f81-cfd4ddd0b0f3" description="Grupo" user="SANITIZED\\USER">
        <Properties>
          <Property>
            <Name>Name</Name>
            <Value>Grupo</Value>
          </Property>
          <Property>
            <Name>ATTCUSTOMTYPE</Name>
            <Value>sdt:PastaExemploSDTServicetGrupo</Value>
          </Property>
          <Property>
            <Name>idXmlName</Name>
            <Value>Grupo</Value>
          </Property>
          <Property>
            <Name>idXmlNamespace</Name>
            <Value>http://example.org/sdt</Value>
          </Property>
          <Property>
            <Name>soaptype</Name>
            <Value>http://example.org/sdt.tGrupo</Value>
          </Property>
        </Properties>
      </Item>
      <Item guid="0d086759-eb3c-47e4-820b-e1665e63d1f4" name="Itens" type="f76e9340-bdb9-445d-8f81-cfd4ddd0b0f3" description="Country Code And Names" user="SANITIZED\\USER">
        <Properties>
          <Property>
            <Name>Name</Name>
            <Value>Itens</Value>
          </Property>
          <Property>
            <Name>ATTCUSTOMTYPE</Name>
            <Value>sdt:PastaExemploSDTServiceItemExemplo</Value>
          </Property>
          <Property>
            <Name>AttCollection</Name>
            <Value>True</Value>
          </Property>
          <Property>
            <Name>idCollectionItemName</Name>
            <Value>ItemExemplo</Value>
          </Property>
          <Property>
            <Name>idXmlName</Name>
            <Value>Itens</Value>
          </Property>
          <Property>
            <Name>idXmlNamespace</Name>
            <Value>http://example.org/sdt</Value>
          </Property>
          <Property>
            <Name>soaptype</Name>
            <Value>http://example.org/sdt.ItemExemplo</Value>
          </Property>
        </Properties>
      </Item>
    </Level>
    <Properties>
      <Property>
        <Name>IsDefault</Name>
        <Value>False</Value>
      </Property>
    </Properties>
  </Part>
  <Part type="babf62c5-0111-49e9-a1c3-cc004d90900a">
    <Properties />
  </Part>
  <Properties>
    <Property>
      <Name>Name</Name>
      <Value>sdtAgrupamentoExemplo</Value>
    </Property>
    <Property>
      <Name>ExternalName</Name>
      <Value>ItemExemploGroupedByGrupo</Value>
    </Property>
    <Property>
      <Name>ExternalNamespace</Name>
      <Value>http://example.org/sdt</Value>
    </Property>
    <Property>
      <Name>IsDefault</Name>
      <Value>False</Value>
    </Property>
  </Properties>
</Object>
```

### Molde sanitizado de SDT 3 - `PrefixoPuroExemploPuro`

- Nível de confiança: `Inferência forte — evidência de KB externa inspecionada` (2026-12-11/12, GeneXus 18, gerador .NET, família NF-e; exige validação na KB alvo antes de importar).
- Perfil: SDT puro (réplica de Import XSD) com `Level` aninhado, referência a outro SDT (`sdt:`), atributo XML (`SdtItemXmlType=Attribute`), `bas:Character` 9999 + `soaptype` e **zero** `idXmlInclude`. Os identificadores `PrefixoPuro*` e `PastaPuraExemplo` são nomes literais sanitizados no lugar do prefixo e da pasta da KB real.
- Uso operacional: referência estrutural para a classe pura no fluxo `xpz-builder/xsd-to-domain-sdt.md`.

```xml
<?xml version="1.0" encoding="utf-8"?>
<Object parentGuid="11111111-1111-4111-8111-111111111101" user="SANITIZED\\USER" versionDate="0001-01-01T00:00:00.0000000" lastUpdate="2026-12-11T12:00:00.0000000Z" checksum="" fullyQualifiedName="PrefixoPuroExemploPuro" moduleGuid="afa47377-41d5-4ae8-9755-6f53150aa361" guid="11111111-1111-4111-8111-111111111102" name="PrefixoPuroExemploPuro" type="447527b5-9210-4523-898b-5dccb17be60a" description="PrefixoPuroExemploPuro" parent="PastaPuraExemplo" parentType="00000000-0000-0000-0000-000000000008">
  <Part type="5c2aa9da-8fc4-4b6b-ae02-8db4fa48976a">
    <Level Name="PrefixoPuroExemploPuro">
      <LevelInfo guid="11111111-1111-4111-8111-111111111103" name="PrefixoPuroExemploPuro" type="a76e9340-bdb9-445d-8f81-cfd4ddd0b0f3" description="PrefixoPuroExemploPuro" user="SANITIZED\\USER">
        <Properties>
          <Property>
            <Name>Name</Name>
            <Value>PrefixoPuroExemploPuro</Value>
          </Property>
        </Properties>
      </LevelInfo>
      <Item guid="11111111-1111-4111-8111-111111111104" name="versao" type="f76e9340-bdb9-445d-8f81-cfd4ddd0b0f3" description="versao" user="SANITIZED\\USER">
        <Properties>
          <Property>
            <Name>Name</Name>
            <Value>versao</Value>
          </Property>
          <Property>
            <Name>ATTCUSTOMTYPE</Name>
            <Value>bas:Character</Value>
          </Property>
          <Property>
            <Name>Length</Name>
            <Value>9999</Value>
          </Property>
          <Property>
            <Name>Decimals</Name>
            <Value>0</Value>
          </Property>
          <Property>
            <Name>AttMaxLen</Name>
            <Value>9999</Value>
          </Property>
          <Property>
            <Name>AttAvgLen</Name>
            <Value>0</Value>
          </Property>
          <Property>
            <Name>idXmlName</Name>
            <Value>versao</Value>
          </Property>
          <Property>
            <Name>idXmlNamespace</Name>
            <Value />
          </Property>
          <Property>
            <Name>SdtItemXmlType</Name>
            <Value>Attribute</Value>
          </Property>
          <Property>
            <Name>soaptype</Name>
            <Value>.TVerNFe</Value>
          </Property>
        </Properties>
      </Item>
      <Level Name="gGrupo">
        <LevelInfo guid="11111111-1111-4111-8111-111111111105" name="gGrupo" type="a76e9340-bdb9-445d-8f81-cfd4ddd0b0f3" description="gGrupo" user="SANITIZED\\USER">
          <Properties>
            <Property>
              <Name>Name</Name>
              <Value>gGrupo</Value>
            </Property>
            <Property>
              <Name>idXmlName</Name>
              <Value>gGrupo</Value>
            </Property>
            <Property>
              <Name>idXmlNamespace</Name>
              <Value>http://www.portalfiscal.inf.br/nfe</Value>
            </Property>
          </Properties>
        </LevelInfo>
        <Item guid="11111111-1111-4111-8111-111111111106" name="vItem" type="f76e9340-bdb9-445d-8f81-cfd4ddd0b0f3" description="vItem" user="SANITIZED\\USER">
          <Properties>
            <Property>
              <Name>Name</Name>
              <Value>vItem</Value>
            </Property>
            <Property>
              <Name>ATTCUSTOMTYPE</Name>
              <Value>bas:Character</Value>
            </Property>
            <Property>
              <Name>Length</Name>
              <Value>9999</Value>
            </Property>
            <Property>
              <Name>Decimals</Name>
              <Value>0</Value>
            </Property>
            <Property>
              <Name>AttMaxLen</Name>
              <Value>9999</Value>
            </Property>
            <Property>
              <Name>AttAvgLen</Name>
              <Value>0</Value>
            </Property>
            <Property>
              <Name>idXmlName</Name>
              <Value>vItem</Value>
            </Property>
            <Property>
              <Name>idXmlNamespace</Name>
              <Value>http://www.portalfiscal.inf.br/nfe</Value>
            </Property>
            <Property>
              <Name>soaptype</Name>
              <Value>.TDec1302RTC</Value>
            </Property>
          </Properties>
        </Item>
      </Level>
      <Item guid="11111111-1111-4111-8111-111111111107" name="TCIBS" type="f76e9340-bdb9-445d-8f81-cfd4ddd0b0f3" description="TCIBS" user="SANITIZED\\USER">
        <Properties>
          <Property>
            <Name>Name</Name>
            <Value>TCIBS</Value>
          </Property>
          <Property>
            <Name>ATTCUSTOMTYPE</Name>
            <Value>sdt:PrefixoPuroTCIBS_NFe</Value>
          </Property>
          <Property>
            <Name>idXmlName</Name>
            <Value>TCIBS</Value>
          </Property>
          <Property>
            <Name>idXmlNamespace</Name>
            <Value>http://www.portalfiscal.inf.br/nfe</Value>
          </Property>
          <Property>
            <Name>soaptype</Name>
            <Value>http://www.portalfiscal.inf.br/nfe.TCIBS_NFe</Value>
          </Property>
        </Properties>
      </Item>
    </Level>
    <Properties>
      <Property>
        <Name>IsDefault</Name>
        <Value>False</Value>
      </Property>
    </Properties>
  </Part>
  <Part type="babf62c5-0111-49e9-a1c3-cc004d90900a">
    <Properties />
  </Part>
  <Properties>
    <Property>
      <Name>Name</Name>
      <Value>PrefixoPuroExemploPuro</Value>
    </Property>
    <Property>
      <Name>ExternalName</Name>
      <Value>ExemploPuro</Value>
    </Property>
    <Property>
      <Name>ExternalNamespace</Name>
      <Value>http://www.portalfiscal.inf.br/nfe</Value>
    </Property>
    <Property>
      <Name>IsDefault</Name>
      <Value>False</Value>
    </Property>
  </Properties>
</Object>
```

### Molde sanitizado de SDT 4 - `PrefixoTrabalhoExemploTrabalho`

- Nível de confiança: `Inferência forte — evidência de KB externa inspecionada` (2026-12-11/12, GeneXus 18, gerador .NET, família NF-e; exige validação na KB alvo antes de importar).
- Perfil: SDT de trabalho que gera XML enviado, com ramos de `choice` como irmãos usando `idXmlInclude=idXmlIncludeNotNull` (inclusive em grupo `sdt:`) e marca de origem XSD em Documentation (`babf62c5-0111-49e9-a1c3-cc004d90900a`). Os identificadores `PrefixoTrabalho*` e `PastaTrabalhoExemplo` são nomes literais sanitizados no lugar do prefixo e da pasta da KB real.
- Uso operacional: referência estrutural para a classe de trabalho no fluxo `xpz-builder/xsd-to-domain-sdt.md`.

```xml
<?xml version="1.0" encoding="utf-8"?>
<Object parentGuid="22222222-2222-4222-8222-222222222201" user="SANITIZED\\USER" versionDate="0001-01-01T00:00:00.0000000" lastUpdate="2026-12-11T12:00:00.0000000Z" checksum="" fullyQualifiedName="PrefixoTrabalhoExemploTrabalho" moduleGuid="afa47377-41d5-4ae8-9755-6f53150aa361" guid="22222222-2222-4222-8222-222222222202" name="PrefixoTrabalhoExemploTrabalho" type="447527b5-9210-4523-898b-5dccb17be60a" description="PrefixoTrabalhoExemploTrabalho" parent="PastaTrabalhoExemplo" parentType="00000000-0000-0000-0000-000000000008">
  <Part type="5c2aa9da-8fc4-4b6b-ae02-8db4fa48976a">
    <Level Name="PrefixoTrabalhoExemploTrabalho">
      <LevelInfo guid="22222222-2222-4222-8222-222222222203" name="PrefixoTrabalhoExemploTrabalho" type="a76e9340-bdb9-445d-8f81-cfd4ddd0b0f3" description="PrefixoTrabalhoExemploTrabalho" user="SANITIZED\\USER">
        <Properties>
          <Property>
            <Name>Name</Name>
            <Value>PrefixoTrabalhoExemploTrabalho</Value>
          </Property>
        </Properties>
      </LevelInfo>
      <Item guid="22222222-2222-4222-8222-222222222204" name="RamoSimples" type="f76e9340-bdb9-445d-8f81-cfd4ddd0b0f3" description="Ramo Simples" user="SANITIZED\\USER">
        <Properties>
          <Property>
            <Name>Name</Name>
            <Value>RamoSimples</Value>
          </Property>
          <Property>
            <Name>idBasedOn</Name>
            <Value>Domain:PrefixoTrabalhoTDec1302RTC</Value>
          </Property>
          <Property>
            <Name>idXmlName</Name>
            <Value>RamoSimples</Value>
          </Property>
          <Property>
            <Name>idXmlNamespace</Name>
            <Value>http://www.portalfiscal.inf.br/nfe</Value>
          </Property>
          <Property>
            <Name>idXmlInclude</Name>
            <Value>idXmlIncludeNotNull</Value>
          </Property>
        </Properties>
      </Item>
      <Item guid="22222222-2222-4222-8222-222222222205" name="RamoGrupo" type="f76e9340-bdb9-445d-8f81-cfd4ddd0b0f3" description="Ramo Grupo" user="SANITIZED\\USER">
        <Properties>
          <Property>
            <Name>Name</Name>
            <Value>RamoGrupo</Value>
          </Property>
          <Property>
            <Name>ATTCUSTOMTYPE</Name>
            <Value>sdt:PrefixoTrabalhoTCIBS</Value>
          </Property>
          <Property>
            <Name>idXmlName</Name>
            <Value>RamoGrupo</Value>
          </Property>
          <Property>
            <Name>idXmlNamespace</Name>
            <Value>http://www.portalfiscal.inf.br/nfe</Value>
          </Property>
          <Property>
            <Name>idXmlInclude</Name>
            <Value>idXmlIncludeNotNull</Value>
          </Property>
          <Property>
            <Name>soaptype</Name>
            <Value>http://www.portalfiscal.inf.br/nfe.TCIBS_NFe</Value>
          </Property>
        </Properties>
      </Item>
    </Level>
    <Properties>
      <Property>
        <Name>IsDefault</Name>
        <Value>False</Value>
      </Property>
    </Properties>
  </Part>
  <Part type="babf62c5-0111-49e9-a1c3-cc004d90900a">
    <InnerHtml><![CDATA[XSD-ORIGEM/v1: pacote=PL_010i_v1.02; arquivo=leiauteNFe_v4.00.xsd; namespace=http://www.portalfiscal.inf.br/nfe; tipo=TCIBS_NFe; classe=trabalho
XSD-MEMBRO/v1: membro=RamoSimples; tipoXsd={http://www.portalfiscal.inf.br/nfe}TDec1302RTC; escolha=ramo de choice com idXmlIncludeNotNull e Domain equivalente da classe]]></InnerHtml>
    <Properties>
      <Property>
        <Name>IsDefault</Name>
        <Value>False</Value>
      </Property>
    </Properties>
  </Part>
  <Properties>
    <Property>
      <Name>Name</Name>
      <Value>PrefixoTrabalhoExemploTrabalho</Value>
    </Property>
    <Property>
      <Name>ExternalName</Name>
      <Value>ExemploTrabalho</Value>
    </Property>
    <Property>
      <Name>ExternalNamespace</Name>
      <Value>http://www.portalfiscal.inf.br/nfe</Value>
    </Property>
    <Property>
      <Name>IsDefault</Name>
      <Value>False</Value>
    </Property>
  </Properties>
</Object>
```

## Moldes sanitizados completos de DataView

### Molde sanitizado de DataView 1 - `dvExemploMultiDbms` (Conjunto Completo: Attribute + Transaction Estrutural + DataView)

- Perfil: `DataView` sobre tabela externa, com as quatro peças obrigatórias (`Attribute` + `Transaction` estrutural associada + `DataView` com `<DataViewStructurePlatform>` multi-DBMS + propriedades `DVAssocTable`/`DVDataStore`), plataforma de estrutura por DBMS dos environments e plataforma de índice só onde o nome físico é estável.
- Origem: KB `FabricaBrasil18`, GX 18 U13, frente GamAuditoria (2026-08-15/17); sanitizado a partir de XPZ exportado pela IDE; validado por import + build com `-FailIfReorg true` nos environments PostgreSQL e SQL Server (`reorgDetected: None`, zero `CREATE`/`ALTER TABLE`).
- Uso operacional: referência para leitura de tabela que **já existe** no banco e não deve ser criada nem alterada pelo GeneXus. Antes de gerar, ver `xpz-builder/responsibilities-by-type/dataview.md` (regra multi-DBMS, delimitação de `NAME` e checklist).

#### Peça 1 — Moldes dos Atributos (`<Attribute>`, raiz top-level para cada coluna)

Para empacotamento em XPZ, cada coluna mapeada no DataView e na Transaction estrutural exige um elemento top-level `<Attribute>` individual no pacote:

1. `ExemploRepId` (chave numérica primária / partição):

```xml
<?xml version="1.0" encoding="utf-8"?>
<Attribute parentGuid="00000000-0000-0000-0000-000000000000" user="{DOMINIO\USUARIO}" versionDate="0001-01-01T00:00:00.0000000" lastUpdate="{ISO-UTC}" checksum="" fullyQualifiedName="ExemploRepId" moduleGuid="00000000-0000-0000-0000-000000000000" guid="{GUID-DO-ATRIBUTO-REPID}" name="ExemploRepId" description="Exemplo Rep Id">
      <Part type="ad3ca970-19d0-44e1-a7b7-db05556e820c">
        <Help><HelpItem><Language>{GUID-IDIOMA}-Portuguese</Language><Content /></HelpItem></Help>
        <Properties><Property><Name>IsDefault</Name><Value>False</Value></Property></Properties>
      </Part>
      <Part type="babf62c5-0111-49e9-a1c3-cc004d90900a"><Properties /></Part>
      <Properties><Property><Name>Name</Name><Value>ExemploRepId</Value></Property><Property><Name>Description</Name><Value>Exemplo Rep Id</Value></Property><Property><Name>ContextualTitle</Name><Value>Repositório</Value></Property><Property><Name>ATTCUSTOMTYPE</Name><Value>bas:Numeric</Value></Property><Property><Name>Length</Name><Value>4</Value></Property><Property><Name>AttMaxLen</Name><Value>4</Value></Property><Property><Name>Decimals</Name><Value>0</Value></Property><Property><Name>Signed</Name><Value>False</Value></Property><Property><Name>IsDefault</Name><Value>False</Value></Property></Properties>
    </Attribute>
```

2. `ExemploId` (chave numérica primária / identificador):

```xml
<?xml version="1.0" encoding="utf-8"?>
<Attribute parentGuid="00000000-0000-0000-0000-000000000000" user="{DOMINIO\USUARIO}" versionDate="0001-01-01T00:00:00.0000000" lastUpdate="{ISO-UTC}" checksum="" fullyQualifiedName="ExemploId" moduleGuid="00000000-0000-0000-0000-000000000000" guid="{GUID-DO-ATRIBUTO-ID}" name="ExemploId" description="Exemplo Id">
      <Part type="ad3ca970-19d0-44e1-a7b7-db05556e820c">
        <Help><HelpItem><Language>{GUID-IDIOMA}-Portuguese</Language><Content /></HelpItem></Help>
        <Properties><Property><Name>IsDefault</Name><Value>False</Value></Property></Properties>
      </Part>
      <Part type="babf62c5-0111-49e9-a1c3-cc004d90900a"><Properties /></Part>
      <Properties><Property><Name>Name</Name><Value>ExemploId</Value></Property><Property><Name>Description</Name><Value>Exemplo Id</Value></Property><Property><Name>ContextualTitle</Name><Value>Identificador</Value></Property><Property><Name>ATTCUSTOMTYPE</Name><Value>bas:Numeric</Value></Property><Property><Name>Length</Name><Value>10</Value></Property><Property><Name>AttMaxLen</Name><Value>10</Value></Property><Property><Name>Decimals</Name><Value>0</Value></Property><Property><Name>Signed</Name><Value>False</Value></Property><Property><Name>IsDefault</Name><Value>False</Value></Property></Properties>
    </Attribute>
```

3. `ExemploNome` (descrição textual / VarChar):

```xml
<?xml version="1.0" encoding="utf-8"?>
<Attribute parentGuid="00000000-0000-0000-0000-000000000000" user="{DOMINIO\USUARIO}" versionDate="0001-01-01T00:00:00.0000000" lastUpdate="{ISO-UTC}" checksum="" fullyQualifiedName="ExemploNome" moduleGuid="00000000-0000-0000-0000-000000000000" guid="{GUID-DO-ATRIBUTO-NOME}" name="ExemploNome" description="Exemplo Nome">
      <Part type="ad3ca970-19d0-44e1-a7b7-db05556e820c">
        <Help><HelpItem><Language>{GUID-IDIOMA}-Portuguese</Language><Content /></HelpItem></Help>
        <Properties><Property><Name>IsDefault</Name><Value>False</Value></Property></Properties>
      </Part>
      <Part type="babf62c5-0111-49e9-a1c3-cc004d90900a"><Properties /></Part>
      <Properties><Property><Name>Name</Name><Value>ExemploNome</Value></Property><Property><Name>Description</Name><Value>Exemplo Nome</Value></Property><Property><Name>ContextualTitle</Name><Value>Nome</Value></Property><Property><Name>ATTCUSTOMTYPE</Name><Value>bas:VarChar</Value></Property><Property><Name>Length</Name><Value>250</Value></Property><Property><Name>AttMaxLen</Name><Value>250</Value></Property><Property><Name>IsDefault</Name><Value>False</Value></Property></Properties>
    </Attribute>
```

4. `ExemploCreDate` (data/hora de criação baseada em domínio):

```xml
<?xml version="1.0" encoding="utf-8"?>
<Attribute parentGuid="00000000-0000-0000-0000-000000000000" user="{DOMINIO\USUARIO}" versionDate="0001-01-01T00:00:00.0000000" lastUpdate="{ISO-UTC}" checksum="" fullyQualifiedName="ExemploCreDate" moduleGuid="00000000-0000-0000-0000-000000000000" guid="{GUID-DO-ATRIBUTO-CREDATE}" name="ExemploCreDate" description="Exemplo Cre Date">
      <Part type="ad3ca970-19d0-44e1-a7b7-db05556e820c">
        <Help><HelpItem><Language>{GUID-IDIOMA}-Portuguese</Language><Content /></HelpItem></Help>
        <Properties><Property><Name>IsDefault</Name><Value>False</Value></Property></Properties>
      </Part>
      <Part type="babf62c5-0111-49e9-a1c3-cc004d90900a"><Properties /></Part>
      <Properties><Property><Name>Name</Name><Value>ExemploCreDate</Value></Property><Property><Name>Description</Name><Value>Exemplo Cre Date</Value></Property><Property><Name>ContextualTitle</Name><Value>Criado em</Value></Property><Property><Name>idBasedOn</Name><Value>Domain:{DOMINIO-DE-DATA-HORA}</Value></Property><Property><Name>IsDefault</Name><Value>False</Value></Property></Properties>
    </Attribute>
```

5. `ExemploCreUser` (usuário de criação / VarChar):

```xml
<?xml version="1.0" encoding="utf-8"?>
<Attribute parentGuid="00000000-0000-0000-0000-000000000000" user="{DOMINIO\USUARIO}" versionDate="0001-01-01T00:00:00.0000000" lastUpdate="{ISO-UTC}" checksum="" fullyQualifiedName="ExemploCreUser" moduleGuid="00000000-0000-0000-0000-000000000000" guid="{GUID-DO-ATRIBUTO-CREUSER}" name="ExemploCreUser" description="Exemplo Cre User">
      <Part type="ad3ca970-19d0-44e1-a7b7-db05556e820c">
        <Help><HelpItem><Language>{GUID-IDIOMA}-Portuguese</Language><Content /></HelpItem></Help>
        <Properties><Property><Name>IsDefault</Name><Value>False</Value></Property></Properties>
      </Part>
      <Part type="babf62c5-0111-49e9-a1c3-cc004d90900a"><Properties /></Part>
      <Properties><Property><Name>Name</Name><Value>ExemploCreUser</Value></Property><Property><Name>Description</Name><Value>Exemplo Cre User</Value></Property><Property><Name>ContextualTitle</Name><Value>Criado por</Value></Property><Property><Name>ATTCUSTOMTYPE</Name><Value>bas:VarChar</Value></Property><Property><Name>Length</Name><Value>100</Value></Property><Property><Name>AttMaxLen</Name><Value>100</Value></Property><Property><Name>IsDefault</Name><Value>False</Value></Property></Properties>
    </Attribute>
```

> **Notas de Atributos**:
> - `parentGuid` e `moduleGuid` ficam zerados (`00000000-0000-0000-0000-000000000000`) porque `Attribute` não mora em pasta;
> - `ContextualTitle` é o rótulo exibido em grades/formulários;
> - Datas/timestamps devem sempre usar `idBasedOn` com domínio apropriado;
> - Numéricos usam `ATTCUSTOMTYPE=bas:Numeric`, `Length`, `AttMaxLen`, `Decimals=0` e `Signed=False`.

#### Peça 2 — Molde de Transaction Estrutural (Associação e Tabela no Modelo)

```xml
<?xml version="1.0" encoding="utf-8"?>
<Object parentGuid="{GUID-DA-PASTA}" user="{DOMINIO\USUARIO}" versionDate="0001-01-01T00:00:00.0000000" lastUpdate="{ISO-UTC}" checksum="" fullyQualifiedName="Exemplo" moduleGuid="{GUID-DO-MODULO-RAIZ}" guid="{GUID-DO-OBJETO-TRANSACTION}" name="Exemplo" type="1db606f2-af09-4cf9-a3b5-b481519d28f6" description="Exemplo (estrutura do DataView dvExemploMultiDbms)" parent="{NOME-DA-PASTA}" parentType="00000000-0000-0000-0000-000000000008">
      <Part type="264be5fb-1b28-4b25-a598-6ca900dd059f">
        <Level Name="Exemplo" Type="Exemplo" Description="Exemplo (estrutura do DataView dvExemploMultiDbms)" Guid="{MESMO-GUID-DO-OBJETO-TRANSACTION}">
          <Properties />
          <Attribute key="True" guid="{GUID-DO-ATRIBUTO-REPID}">ExemploRepId</Attribute>
          <Attribute key="True" guid="{GUID-DO-ATRIBUTO-ID}">ExemploId</Attribute>
          <Attribute key="False" guid="{GUID-DO-ATRIBUTO-NOME}" isNullable="True">ExemploNome</Attribute>
          <Attribute key="False" guid="{GUID-DO-ATRIBUTO-CREDATE}" isNullable="True">ExemploCreDate</Attribute>
          <Attribute key="False" guid="{GUID-DO-ATRIBUTO-CREUSER}" isNullable="True">ExemploCreUser</Attribute>
        </Level>
        <Properties><Property><Name>IsDefault</Name><Value>False</Value></Property></Properties>
      </Part>
      <Part type="d24a58ad-57ba-41b7-9e6e-eaca3543c778">
        <Properties><Property><Name>IsDefault</Name><Value>True</Value></Property><Property><Name>Defaults</Name><Value>gx:TrnDefaultWebForm.dkt</Value></Property></Properties>
      </Part>
      <Part type="4c28dfb9-f83b-46f0-9cf3-f7e090b525d5">
        <Properties><Property><Name>IsDefault</Name><Value>True</Value></Property><Property><Name>Defaults</Name><Value>gx:TrnDefaultWinForm.dkt</Value></Property></Properties>
      </Part>
      <Part type="9b0a32a3-de6d-4be1-a4dd-1b85d3741534">
        <Source><![CDATA[]]></Source>
        <Properties><Property><Name>IsDefault</Name><Value>False</Value></Property></Properties>
      </Part>
      <Part type="c44bd5ff-f918-415b-98e6-aca44fed84fa">
        <Source><![CDATA[]]></Source>
        <Properties><Property><Name>IsDefault</Name><Value>False</Value></Property></Properties>
      </Part>
      <Part type="e4c4ade7-53f0-4a56-bdfd-843735b66f47">
        <Properties><Property><Name>IsDefault</Name><Value>False</Value></Property></Properties>
      </Part>
      <Part type="ad3ca970-19d0-44e1-a7b7-db05556e820c">
        <Help>
          <HelpItem>
            <Language>{GUID-IDIOMA}-Portuguese</Language>
            <Content />
          </HelpItem>
        </Help>
        <Properties><Property><Name>IsDefault</Name><Value>False</Value></Property></Properties>
      </Part>
      <Part type="babf62c5-0111-49e9-a1c3-cc004d90900a">
        <Properties />
      </Part>
      <Properties><Property><Name>Name</Name><Value>Exemplo</Value></Property><Property><Name>Description</Name><Value>Exemplo (estrutura do DataView dvExemploMultiDbms)</Value></Property><Property><Name>IntegratedSecurityPermissionPrefix</Name><Value>Exemplo</Value></Property><Property><Name>IsDefault</Name><Value>False</Value></Property></Properties>
    </Object>
```

> **Notas sobre a Transaction estrutural**:
> - Rules (`9b0a32a3` (GUID)), Events (`c44bd5ff` (GUID)) e Variables (`e4c4ade7` (GUID)) ficam **vazios** (CDATA vazio); Web/Win Forms usam defaults (`IsDefault=True`);
> - O `Guid` da tag `<Level>` repete o mesmo GUID do objeto Transaction;
> - A descrição declarando a finalidade (`"Exemplo (estrutura do DataView dvExemploMultiDbms)"`) documenta a dependência e evita exclusão acidental;
> - Todos os atributos não-chave usam `isNullable="True"`;
> - A Transaction materializa uma Table no modelo GeneXus que **não** gera tabela física no banco, porque o DataView a associa como externa via `DVAssocTable` (`reorgDetected: None`);
> - No `<Level>`, a tag `<Attribute key="..." guid="...">` usa o **GUID individual de cada objeto Attribute**; a propriedade `DVAssocTable` do DataView, por sua vez, usa o **GUID constante do tipo Attribute** (`adbb33c9-0906-4971-833c-998de27e0676`) concatenado por hífen com o **nome** do atributo (ver `xpz-builder/responsibilities-by-type/dataview.md:22`).

#### Peça 3 — Molde de DataView (`<Object type="19abc6ff-2cd2-0000-0006-6d172bc2333b">`)

```xml
<?xml version="1.0" encoding="utf-8"?>
<Object parentGuid="{GUID-DA-PASTA}" user="{DOMINIO\USUARIO}" versionDate="0001-01-01T00:00:00.0000000"
        lastUpdate="{ISO-UTC}" checksum="" fullyQualifiedName="dvExemploMultiDbms"
        moduleGuid="{GUID-DO-MODULO-RAIZ}" guid="{GUID-DO-OBJETO-DATAVIEW}" name="dvExemploMultiDbms"
        type="19abc6ff-2cd2-0000-0006-6d172bc2333b" description="dv Exemplo Multi Dbms"
        parent="{NOME-DA-PASTA}" parentType="00000000-0000-0000-0000-000000000008">
      <Part type="19abc6ff-2cd2-1000-0006-6d172bc2333b">
        <Attributes>
          <DataViewAttribute InternalName="ExemploRepId"   ExternalName="repid" />
          <DataViewAttribute InternalName="ExemploId"      ExternalName="exemploid" />
          <DataViewAttribute InternalName="ExemploNome"    ExternalName="exemplonome" />
          <DataViewAttribute InternalName="ExemploCreDate" ExternalName="credate" />
          <DataViewAttribute InternalName="ExemploCreUser" ExternalName="creuser" />
        </Attributes>
        <Platforms>
          <!-- um bloco por DBMS presente nos environments da KB -->
          <DataViewStructurePlatform Dbms="15">
            <PlatformProperties>
              <Properties><Property><Name>NAME</Name><Value>exemplo</Value></Property><Property><Name>SCHEMA</Name><Value>meuschema</Value></Property></Properties>
            </PlatformProperties>
          </DataViewStructurePlatform>
          <DataViewStructurePlatform Dbms="12">
            <PlatformProperties>
              <Properties><Property><Name>NAME</Name><Value>Exemplo</Value></Property><Property><Name>SCHEMA</Name><Value>meuschema</Value></Property></Properties>
            </PlatformProperties>
          </DataViewStructurePlatform>
        </Platforms>
        <Properties><Property><Name>IsDefault</Name><Value>False</Value></Property></Properties>
      </Part>
      <Part type="7706bd3b-212a-1000-0006-8aaeb59068b9">
        <Indexes>
          <Object Type="Unique" parentGuid="{GUID-DO-MODULO-RAIZ}" user="{DOMINIO\USUARIO}"
                  versionDate="0001-01-01T00:00:00.0000000" lastUpdate="{ISO-UTC}" checksum=""
                  fullyQualifiedName="IdvExemploPK" moduleGuid="{GUID-DO-MODULO-RAIZ}" guid="{GUID-NOVO}"
                  name="IdvExemploPK" type="fc1b76c4-95c5-0000-0101-44f9543121bd" description="Idv Exemplo PK">
            <Platforms>
              <!-- declarar só onde o nome do índice é estável entre instalações -->
              <DataViewIndexesPlatform Dbms="15">
                <PlatformProperties>
                  <Properties><Property><Name>NAME</Name><Value>exemplo_pkey</Value></Property><Property><Name>SCHEMA</Name><Value>meuschema</Value></Property></Properties>
                </PlatformProperties>
              </DataViewIndexesPlatform>
            </Platforms>
            <Part type="fe47b55c-ea2a-1000-0101-5b38901e24f7">
              <Members>
                <Member Order="Ascending">ExemploRepId</Member>
                <Member Order="Ascending">ExemploId</Member>
              </Members>
              <Properties />
            </Part>
            <Properties><Property><Name>Name</Name><Value>IdvExemploPK</Value></Property></Properties>
          </Object>
        </Indexes>
        <Properties><Property><Name>IsDefault</Name><Value>False</Value></Property></Properties>
      </Part>
      <Part type="babf62c5-0111-49e9-a1c3-cc004d90900a">
        <Properties />
      </Part>
      <Properties><Property><Name>Name</Name><Value>dvExemploMultiDbms</Value></Property><Property><Name>DVAssocTable</Name><Value>adbb33c9-0906-4971-833c-998de27e0676-ExemploRepId;adbb33c9-0906-4971-833c-998de27e0676-ExemploId</Value></Property><Property><Name>DVDataStore</Name><Value>{NOME-DO-DATASTORE}</Value></Property><Property><Name>IsDefault</Name><Value>False</Value></Property></Properties>
    </Object>
```

### Anti-molde - `dvExemploSingleDbmsMissingPlatform`

- Perfil: **não gerar** — igual ao `dvExemploMultiDbms` com **um único** `<DataViewStructurePlatform>` (apenas `Dbms="15"`, PostgreSQL), numa KB que também tem environment SQL Server.
- Consequência medida: no environment sem bloco de plataforma, a `Transaction` volta a ser tabela comum do modelo e a análise de impacto pede `CREATE TABLE <schema>.<NomeDaTransaction> (...)` — inclusive em instalação de cliente, em produção. Depois de acrescentar o bloco `Dbms="12"`, os dois environments fecharam com `reorgDetected: None` e zero `CREATE`/`ALTER TABLE`.
- Uso operacional: referência de diagnóstico; se um DataView gerado ou recebido tiver menos blocos do que o número de DBMS dos environments da KB, a correção é completar os blocos antes de empacotar.

