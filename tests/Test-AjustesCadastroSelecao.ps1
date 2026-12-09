# Testes exclusivos dos ajustes de cadastro e selecao; sem executar bases reais.
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
$p=Join-Path (Split-Path -Parent $PSScriptRoot) 'CCP_TROCA_LOJAS.ps1'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'CCP_TROCA_ARQ_Contexto.ps1')
$tokens=$null;$errors=$null
$ast=[Management.Automation.Language.Parser]::ParseFile($p,[ref]$tokens,[ref]$errors)
if(@($errors).Count){throw ($errors | Out-String)}
foreach($fn in $ast.FindAll({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst]},$false)){
    . ([scriptblock]::Create($fn.Extent.Text))
}
$main=@($ast.EndBlock.Statements | Where-Object {$_ -is [Management.Automation.Language.TryStatementAst]})[-1]
function Assert-Adjustment {param([bool]$Ok,[string]$Message) if(-not $Ok){throw $Message}}
function Write-Host {param([Parameter(ValueFromRemainingArguments=$true)]$Values)}
function Test-CadastroBlocking {
    param([string]$Mode,[string]$Failure)
    $Demo=$false
    $script:checks=0; $script:saves=0; $script:lockCalls=0; $script:confirmations=0
    $script:messages=New-Object 'Collections.Generic.List[string]'
    $lockPath=Join-Path ([IO.Path]::GetTempPath()) ('ccp-adjustment-'+[Guid]::NewGuid().ToString('N')+'.lock')
    $script:answers=New-Object 'Collections.Generic.Queue[string]'
    foreach($answer in @($Mode,'09')){$script:answers.Enqueue($answer)}
    if($Mode -eq 'M'){$script:answers.Enqueue('00000000000009');$script:answers.Enqueue('NOVO CLIENTE')}
    else {
        $script:answers.Clear()
        foreach($answer in @('I','1','09')){$script:answers.Enqueue($answer)}
    }
    $script:answers.Enqueue('CADASTRAR')
    function Write-Host {param([Parameter(ValueFromRemainingArguments=$true)]$Values) $script:messages.Add(($Values -join ' '))}
    function Read-Host {param($Prompt) if($Prompt -like '*Digite CADASTRAR*'){$script:confirmations++}; return $script:answers.Dequeue()}
    function Resolve-PastaFisicaINI-F {param($Base,$Identificador) return [PSCustomObject]@{PastaArq=[IO.Path]::GetTempPath()}}
    function Get-INI-CandidatosCadastro {param($Base,$Existentes) return [PSCustomObject]@{CNPJ='00000000000009';PastaArq=[IO.Path]::GetTempPath()}}
    function Read-INI-CadastroPreservado {
        param($PastaArq,$CnpjEsperado)
        return [PSCustomObject]@{CNPJ='00000000000009';CNPJInformado='00000000000009';NomeLoja='NOVO CLIENTE';Fonte=(Join-Path ([IO.Path]::GetTempPath()) 'SINTETICO.ini')}
    }
    function Enter-CadastroLock {
        param($Base)
        $script:lockCalls++
        if($Failure -eq 'lock'){throw 'LOCK INDISPONIVEL SINTETICO'}
        return [IO.File]::Open($lockPath,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
    }
    function Assert-NoCadastroPending {
        param($Base)
        $script:checks++
        if($Failure -eq 'antes' -or ($Failure -eq 'depois' -and $script:checks -eq 2)){throw 'PENDENCIA SINTETICA'}
    }
    function Save-LojaCadastro {$script:saves++;throw 'GRAVACAO NAO DEVERIA SER ALCANCADA'}
    try {
        $result=Invoke-CadastroLoja -Base ([IO.Path]::GetTempPath()) -Existentes @()
        Assert-Adjustment ($null -eq $result -and $script:saves -eq 0 -and $script:lockCalls -eq 1) 'Falha escapou ou cadastro tentou gravar'
        Assert-Adjustment (($script:messages -join ' ') -like '*CADASTRO BLOQUEADO*') 'Bloqueio nao informado localmente'
        if($Failure -eq 'depois') {Assert-Adjustment ($script:checks -eq 2 -and $script:confirmations -eq 1) 'Nao verificou pendencia apos confirmar'}
        else {Assert-Adjustment ($script:confirmations -eq 0) 'Pediu confirmacao apesar do bloqueio inicial'}
        if($Failure -ne 'lock'){
            $probe=[IO.File]::Open($lockPath,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
            $probe.Dispose()
        }
        Write-Output ('PASS: cadastro '+$Mode+' / '+$Failure+' retorna localmente e libera lock')
    }
    finally {if([IO.File]::Exists($lockPath)){[IO.File]::Delete($lockPath)}}
}
foreach($mode in @('M','I')){foreach($failure in @('lock','antes','depois')){Test-CadastroBlocking $mode $failure}}
function Test-SelectionReset {
    param([string]$Command,[bool]$Success)
    $BasePath=[IO.Path]::GetTempPath();$Pagina=1;$SemMenu=$false;$Demo=$false;$HabilitarTroca=$true
    $script:LastMessage='';$script:excluded=0
    $script:states=New-Object 'Collections.Generic.List[object]'
    $script:commands=New-Object 'Collections.Generic.Queue[string]'
    foreach($commandValue in @('SELECT',$Command,'EXCLUIR','Q')){$script:commands.Enqueue($commandValue)}
    function Read-Host {param($Prompt) return ''}
    function Read-UICommand {return $script:commands.Dequeue()}
    function Show-Overview {
        param($Base,$RequestedPage,$FocusIndex,$SelectedKey)
        $script:states.Add([PSCustomObject]@{Key=$SelectedKey;Explicit=$explicitSelection})
        return [PSCustomObject]@{Page=1;FocusIndex=0;Total=1;PageSize=10;Stores=@([PSCustomObject]@{LOJA='02';CNPJ='00000000000002'});TwoColumns=$true;PageCount=1}
    }
    function Invoke-PreValidarTroca {param($Base,$SelectedKey,[switch]$ReturnResult) return [PSCustomObject]@{Ok=$Success;LojaOrigem=[PSCustomObject]@{LOJA='01'}}}
    function Invoke-TrocaReal {param($Base,$SelectedKey) return $Success}
    function Invoke-ExclusaoCadastro {param($Base,$SelectedKey) $script:excluded++;return [PSCustomObject]@{Changed=$false;Message='MOCK'}}
    # O consumidor AST inicializa o contexto que a entrada real resolve antes do loop.
    $script:ContextoSistema=Resolve-SistemaContexto -BasePath $BasePath
    . ([scriptblock]::Create($main.Extent.Text))
    Assert-Adjustment ($script:states[1].Key -ne '' -and $script:states[1].Explicit) 'ENTER nao marcou selecao explicita'
    if($Success){
        Assert-Adjustment ($script:states[2].Key -eq '' -and -not $script:states[2].Explicit -and $script:excluded -eq 0) 'Sucesso nao limpou selecao/explicitSelection ou E dispensou ENTER'
    }
    else{
        Assert-Adjustment ($script:states[2].Key -ne '' -and $script:states[2].Explicit -and $script:excluded -eq 1) 'Falha mudou a selecao existente'
    }
    Write-Output ('PASS: '+$Command+' / sucesso='+$Success+' / selecao e autorizacao de E')
}
foreach($commandValue in @('PREVALIDAR','TROCAR')){foreach($successValue in @($true,$false)){Test-SelectionReset $commandValue $successValue}}
# Toda atribuicao de chave vazia deve limpar tambem a selecao explicita.
foreach($assignment in $main.FindAll({param($n) $n -is [Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -eq '$selectedKey' -and $n.Right.Extent.Text -eq "''"},$true)){
    $tail=$main.Extent.Text.Substring($assignment.Extent.EndOffset-$main.Extent.StartOffset)
    Assert-Adjustment ($tail -match '^\s*\$explicitSelection = \$false') 'Existe limpeza de selectedKey sem explicitSelection=false'
}
Write-Output 'OK: 10 cenarios direcionados e todas as limpezas de selectedKey verificadas.'