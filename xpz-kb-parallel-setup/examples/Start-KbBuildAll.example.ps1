#requires -Version 7.4

<#
.SYNOPSIS
Wrapper local sanitizado para o build completo (BuildAll) de uma pasta paralela de KB.

.DESCRIPTION
Repassa ao motor compartilhado Invoke-GeneXusKbBuildAll.ps1 sempre com -ParallelKbRoot e expõe
todos os parâmetros públicos do motor. Os arquivos da rodada (buildall.msbuild, logs do MSBuild e
probe) e uma cópia do resultado JSON ficam em <ParallelKbRoot>\Temp\xpz-msbuild-build\, quaisquer
que sejam -WorkingDirectory e -LogPath. -WorkingDirectory é outra pasta: por padrão,
<ParallelKbRoot>\Temp\xpz-build-<data-hora>-<id>\, que recebe só o resultado JSON (build-all.log).

Forma de chamada. A única forma suportada é um processo dedicado:
  agente ou sem terminal: pwsh -NoProfile -NonInteractive -File <wrapper> ...
  pessoa no terminal:     pwsh -NoProfile -File <wrapper> ...
Chamar o wrapper com & dentro de uma sessão persistente não é suportado: defaults da sessão,
como $PSDefaultParameterValues, podem injetar -AllowReorg ou -ConfirmReorg, e o watcher ficaria
preso ao PID da sessão.

Política. O wrapper não decide nada: reorg, rebuild amplo, opções caras, watcher e deploy são
validados pelo motor, e o código de saída do motor é devolvido sem alteração. Nenhum -Confirm* é
preenchido automaticamente; cada um exige confirmação humana prévia e só muda o canal dela.

Monitoramento. -StartWatcher exige -MonitorLogPath; sem ele, o motor bloqueia com exit 46 e
causeId watcher-sem-monitor-log. -MonitorLogPath pode ser usado sozinho.

Deploy. O gate de publicação só atua com -PostImportDeployValidation ou -StrictDeployBinCheck e
metadata válida; publicação desatualizada ou não verificável sai com exit 49. Com
deployment_hosting_kind ausente ou inválido, o motor pula o gate e não falha por isso.

Modo desacoplado (build que sobrevive ao fechamento da sessão) não passa por este wrapper: é a
trilha própria de Start-GeneXusKbBuildDetached.ps1.

Se a raiz paralela não existir, estiver sob Program Files (x86) ou apontar para arquivo, o
motor bloqueia com exit 46 e causeId parallel-kb-root-invalid, sem criar pasta.

.PARAMETER KbPath
Caminho da KB nativa a ser buildada.

.PARAMETER ParallelKbRoot
Raiz desta pasta paralela (a que contém ObjetosDaKbEmXml). Obrigatória; precisa existir.

.PARAMETER WorkingDirectory
Opcional. Pasta criada e registrada para esta execução; não define onde ficam os arquivos do MSBuild.
Padrão: <ParallelKbRoot>\Temp\xpz-build-<data-hora>-<id>.

.PARAMETER LogPath
Opcional. Arquivo de resultado JSON. Padrão: <WorkingDirectory>\build-all.log.

.PARAMETER EnvironmentName
Opcional. Environment de deploy. Sem ele, em KB com mais de um environment, o motor usa
deployment_environment_name do metadado e bloqueia se esse campo estiver vazio.

.PARAMETER KbMetadataPath
Opcional. Metadado alternativo. Sem ele, o motor lê kb-source-metadata.md da pasta paralela.

.PARAMETER SharedSkillsRoot
Raiz local do repositório GeneXus-XPZ-Skills. Ajuste ao caminho da máquina. Não é repassado ao motor.

.PARAMETER GeneXusDir
Opcional. Instalação do GeneXus. Sem ele, o motor usa o fallback do probe.

.PARAMETER MsBuildPath
Opcional. Caminho do MSBuild.exe. Sem ele, o motor usa o fallback do probe.

.PARAMETER VersionName
Opcional. Versão da KB a posicionar antes do build.

.PARAMETER ForceRebuild
true regenera TODOS os objetos da KB (Rebuild All da IDE). Padrão: false. Exige -AllowWideRebuild.

.PARAMETER CompileMains
true compila também os objetos Main. Padrão: false. Exige -AllowCostlyBuildOptions.

.PARAMETER DetailedNavigation
true executa navegação detalhada. Padrão: false. Exige -AllowCostlyBuildOptions.

.PARAMETER Configuration
Opcional. Release, Debug ou Performance Test. Sem ele, a configuração ativa da KB é mantida.

.PARAMETER FailIfReorg
true bloqueia o build se houver reorganização pendente, sem executá-la. Padrão: true. O valor false
só é aceito pelo motor com -AllowReorg.

.PARAMETER DoNotExecuteReorg
Repassado ao motor, mas sem efeito prático: é ignorado com -FailIfReorg true, e -AllowReorg o força
para false. Não serve para gerar o script de reorganização sem executá-lo. Padrão: false.

.PARAMETER AllowReorg
Autoriza a reorganização do banco. Depois da confirmação, o motor usa false para -FailIfReorg e
-DoNotExecuteReorg, mesmo que outro valor tenha sido informado. Sem -ConfirmReorg, o motor pergunta
no terminal.

.PARAMETER ConfirmReorg
Dispensa a pergunta no terminal de -AllowReorg. Só usar depois da confirmação da pessoa responsável.

.PARAMETER AllowWideRebuild
Autoriza -ForceRebuild true. Sem -ConfirmWideRebuild, o motor pede no terminal a frase exata:
    entendo que isto pode regerar a KB inteira e aceito o custo

.PARAMETER ConfirmWideRebuild
Dispensa a frase no terminal de -AllowWideRebuild. Só usar depois de a pessoa responsável dar a
frase exata.

.PARAMETER AllowCostlyBuildOptions
Autoriza -CompileMains true ou -DetailedNavigation true. Sem -ConfirmCostlyBuildOptions, o motor
pede no terminal a frase exata, sem acento em "opcoes":
    entendo que estas opcoes podem ampliar muito o custo do build e aceito executar

.PARAMETER ConfirmCostlyBuildOptions
Dispensa a frase no terminal de -AllowCostlyBuildOptions. Só usar depois de a pessoa responsável
dar a frase exata.

.PARAMETER TimeoutSeconds
Segundos máximos de espera pelo MSBuild. Padrão: 0 (sem limite).

.PARAMETER MonitorLogPath
Opcional. Log do monitor de progresso. Obrigatório com -StartWatcher.

.PARAMETER StartWatcher
Abre o monitor de progresso em janela própria antes do MSBuild. Se o monitor não abrir, o build
continua e o resultado traz um aviso.

.PARAMETER WatcherIntervalSeconds
Intervalo de leitura do monitor, de 1 a 60 segundos. Padrão: 5.

.PARAMETER WatcherSilenceThresholdSeconds
Segundos sem linha nova até o monitor avisar silêncio, de 30 a 3600. Padrão: 120.

.PARAMETER VerboseLog
Amplia o detalhamento do log sem alterar o resultado.

.PARAMETER PostImportDeployValidation
Ativa o gate de publicação do environment de deploy depois de uma importação.

.PARAMETER SkipDeployBinCheck
Pula a verificação de publicação feita depois do build. Prevalece sobre -PostImportDeployValidation
e -StrictDeployBinCheck. Não impede os eventos de publicação configurados no environment.

.PARAMETER StrictDeployBinCheck
Ativa o gate de publicação mesmo fora do fluxo de importação.

.EXAMPLE
pwsh -NoProfile -NonInteractive -File .\Start-KbBuildAll.ps1 -KbPath 'C:\KBs\MinhaKB' -ParallelKbRoot 'C:\Dev\Prod\MinhaKB' -EnvironmentName 'NETPostgreSQL' -StartWatcher -MonitorLogPath 'C:\Dev\Prod\MinhaKB\Temp\build-monitor.log'

.EXAMPLE
pwsh -NoProfile -NonInteractive -File .\Start-KbBuildAll.ps1 -KbPath 'C:\KBs\MinhaKB' -ParallelKbRoot 'C:\Dev\Prod\MinhaKB' -EnvironmentName 'NETPostgreSQL' -StartWatcher -MonitorLogPath 'C:\Dev\Prod\MinhaKB\Temp\build-monitor.log' -PostImportDeployValidation
#>
param(
    [Parameter(Mandatory = $true)]
    [string]$KbPath,

    [Parameter(Mandatory = $true)]
    [string]$ParallelKbRoot,

    [string]$WorkingDirectory,

    [string]$LogPath,

    [string]$EnvironmentName,

    [string]$KbMetadataPath,

    [string]$SharedSkillsRoot = 'C:\CAMINHO\PARA\GeneXus-XPZ-Skills',

    [string]$GeneXusDir,

    [string]$MsBuildPath,

    [string]$VersionName,

    [ValidateSet('true', 'false')]
    [string]$ForceRebuild = 'false',

    [ValidateSet('true', 'false')]
    [string]$CompileMains = 'false',

    [ValidateSet('true', 'false')]
    [string]$DetailedNavigation = 'false',

    [ValidateSet('Release', 'Debug', 'Performance Test')]
    [string]$Configuration,

    [ValidateSet('true', 'false')]
    [string]$FailIfReorg = 'true',

    [ValidateSet('true', 'false')]
    [string]$DoNotExecuteReorg = 'false',

    [switch]$AllowReorg,

    [switch]$ConfirmReorg,

    [switch]$AllowWideRebuild,

    [switch]$ConfirmWideRebuild,

    [switch]$AllowCostlyBuildOptions,

    [switch]$ConfirmCostlyBuildOptions,

    [int]$TimeoutSeconds = 0,

    [string]$MonitorLogPath,

    [switch]$StartWatcher,

    [ValidateRange(1, 60)]
    [int]$WatcherIntervalSeconds = 5,

    [ValidateRange(30, 3600)]
    [int]$WatcherSilenceThresholdSeconds = 120,

    [switch]$VerboseLog,

    [switch]$PostImportDeployValidation,

    [switch]$SkipDeployBinCheck,

    [switch]$StrictDeployBinCheck
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$enginePath = Join-Path $SharedSkillsRoot 'scripts\Invoke-GeneXusKbBuildAll.ps1'
if (-not (Test-Path -LiteralPath $enginePath -PathType Leaf)) {
    throw "Motor de build nao encontrado: $enginePath. Ajuste -SharedSkillsRoot ao caminho local do GeneXus-XPZ-Skills."
}

if ([string]::IsNullOrWhiteSpace($WorkingDirectory)) {
    $runId = (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + ([guid]::NewGuid().ToString('N').Substring(0, 8))
    # Combine, e não Join-Path: unidade inexistente precisa chegar ao motor, que responde com exit 46.
    $WorkingDirectory = [System.IO.Path]::Combine($ParallelKbRoot, 'Temp\xpz-build-' + $runId)
}

if ([string]::IsNullOrWhiteSpace($LogPath)) {
    $LogPath = [System.IO.Path]::Combine($WorkingDirectory, 'build-all.log')
}

$engineArgs = @{
    KbPath                         = $KbPath
    ParallelKbRoot                 = $ParallelKbRoot
    WorkingDirectory               = $WorkingDirectory
    LogPath                        = $LogPath
    ForceRebuild                   = $ForceRebuild
    CompileMains                   = $CompileMains
    DetailedNavigation             = $DetailedNavigation
    FailIfReorg                    = $FailIfReorg
    DoNotExecuteReorg              = $DoNotExecuteReorg
    TimeoutSeconds                 = $TimeoutSeconds
    WatcherIntervalSeconds         = $WatcherIntervalSeconds
    WatcherSilenceThresholdSeconds = $WatcherSilenceThresholdSeconds
}

# Texto opcional só entra quando informado: -Configuration vazio seria recusado pelo motor.
if (-not [string]::IsNullOrWhiteSpace($EnvironmentName)) { $engineArgs['EnvironmentName'] = $EnvironmentName }
if (-not [string]::IsNullOrWhiteSpace($KbMetadataPath)) { $engineArgs['KbMetadataPath'] = $KbMetadataPath }
if (-not [string]::IsNullOrWhiteSpace($GeneXusDir)) { $engineArgs['GeneXusDir'] = $GeneXusDir }
if (-not [string]::IsNullOrWhiteSpace($MsBuildPath)) { $engineArgs['MsBuildPath'] = $MsBuildPath }
if (-not [string]::IsNullOrWhiteSpace($VersionName)) { $engineArgs['VersionName'] = $VersionName }
if (-not [string]::IsNullOrWhiteSpace($Configuration)) { $engineArgs['Configuration'] = $Configuration }
if (-not [string]::IsNullOrWhiteSpace($MonitorLogPath)) { $engineArgs['MonitorLogPath'] = $MonitorLogPath }

if ($AllowReorg.IsPresent) { $engineArgs['AllowReorg'] = $true }
if ($ConfirmReorg.IsPresent) { $engineArgs['ConfirmReorg'] = $true }
if ($AllowWideRebuild.IsPresent) { $engineArgs['AllowWideRebuild'] = $true }
if ($ConfirmWideRebuild.IsPresent) { $engineArgs['ConfirmWideRebuild'] = $true }
if ($AllowCostlyBuildOptions.IsPresent) { $engineArgs['AllowCostlyBuildOptions'] = $true }
if ($ConfirmCostlyBuildOptions.IsPresent) { $engineArgs['ConfirmCostlyBuildOptions'] = $true }
if ($StartWatcher.IsPresent) { $engineArgs['StartWatcher'] = $true }
if ($VerboseLog.IsPresent) { $engineArgs['VerboseLog'] = $true }
if ($PostImportDeployValidation.IsPresent) { $engineArgs['PostImportDeployValidation'] = $true }
if ($SkipDeployBinCheck.IsPresent) { $engineArgs['SkipDeployBinCheck'] = $true }
if ($StrictDeployBinCheck.IsPresent) { $engineArgs['StrictDeployBinCheck'] = $true }

# O exit do motor chamado com & encerra só o motor; o código chega por LASTEXITCODE.
$global:LASTEXITCODE = $null
try {
    & $enginePath @engineArgs
    $lastCommandSucceeded = $?
}
catch {
    # Sem consultar LASTEXITCODE: um processo filho pode tê-lo deixado em 0 antes da falha.
    [Console]::Error.WriteLine("Falha ao executar o motor de build: $($_.Exception.Message)")
    exit 1
}

$lastExitCodeVariable = Get-Variable -Name LASTEXITCODE -Scope Global -ErrorAction SilentlyContinue
if ($null -ne $lastExitCodeVariable -and $lastExitCodeVariable.Value -is [int]) {
    exit $lastExitCodeVariable.Value
}
if (-not $lastCommandSucceeded) {
    exit 1
}
exit 0
