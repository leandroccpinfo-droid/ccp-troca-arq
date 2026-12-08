# Executar com powershell.exe -NoProfile -File .\tests\Test-ExclusaoFisica.ps1
# Somente fixtures sinteticas em TEMP; nao executa o corpo dos scripts operacionais.
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
$repo=Split-Path -Parent $PSScriptRoot
$script:originals=@{}
foreach($file in @('CCP_TROCA_ARQ_AFM3000_ResolverPasta_INI_F_v0.1.ps1','CCP_TROCA_ARQ_AFM3000_Gerenciador_v2.2.1.ps1')) {
    $tokens=$null; $errors=$null
    $ast=[Management.Automation.Language.Parser]::ParseFile((Join-Path $repo $file),[ref]$tokens,[ref]$errors)
    if(@($errors).Count){throw ($errors | Out-String)}
    foreach($fn in $ast.FindAll({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst]},$false)) {
        . ([scriptblock]::Create($fn.Extent.Text))
        $script:originals[$fn.Name]=(Get-Item ('Function:'+ $fn.Name)).ScriptBlock
    }
}
$Demo=$false; $SemMenu=$false
function Write-Host { param([Parameter(ValueFromRemainingArguments=$true)]$Values) }
function Read-Host { param($Prompt) return $script:answers.Dequeue() }
function Assert-Test { param([bool]$Condition,[string]$Message) if(-not $Condition){throw $Message} }
function Assert-Blocked { param([scriptblock]$Action,[string]$Expected='*') $blocked=$false; try { & $Action | Out-Null } catch {$blocked=($_.Exception.Message -like $Expected)}; Assert-Test $blocked ('Bloqueio esperado: '+$Expected) }
function Remove-FixtureTree {
    param([string]$Path)
    $root=[IO.Path]::GetFullPath($Path)
    $temp=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\')+'\'
    if(-not $root.StartsWith($temp,[StringComparison]::OrdinalIgnoreCase)){throw 'Limpeza fora de TEMP'}
    foreach($entry in @(Get-ChildItem -LiteralPath $root -Force)) {
        if($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) { [IO.Directory]::Delete($entry.FullName,$false) }
        elseif($entry.PSIsContainer){Remove-FixtureTree $entry.FullName}
        else{[IO.File]::Delete($entry.FullName)}
    }
    [IO.Directory]::Delete($root,$false)
}
function Invoke-Case {
    param([string]$Name,[scriptblock]$Case)
    # Cada cenario recebe funcoes reais novas; mocks valem apenas neste escopo.
    foreach($functionName in $script:originals.Keys){Set-Item -Path ('Function:local:'+ $functionName) -Value $script:originals[$functionName]}
    function Write-Host { param([Parameter(ValueFromRemainingArguments=$true)]$Values) }
    $script:answers=New-Object 'Collections.Generic.Queue[string]'
    $root=Join-Path ([IO.Path]::GetTempPath()) ('ccp-b-test-'+[Guid]::NewGuid().ToString('N'))
    $clients=Join-Path $root 'ARQ-CLIENTES'
    $source=Join-Path $clients '12345678901\ARQ'
    $active=Join-Path $clients '00000000000003\ARQ'
    $survivor=Join-Path $clients '00000000000002\ARQ'
    $config=Join-Path $root 'TROCA_ARQ\CONFIG'
    $logs=Join-Path $root 'TROCA_ARQ\LOGS'
    $map=Join-Path $root 'TROCA_ARQ\lojas_map.csv'
    $journal=Join-Path $config 'exclusao_pendente.txt'
    $link=Join-Path $root 'ARQ'
    try {
        foreach($d in @($source,$active,$survivor,$config,$logs,(Join-Path $source 'SUB'))){[void][IO.Directory]::CreateDirectory($d)}
        foreach($d in @($source,$active,$survivor)){
            [IO.File]::WriteAllText((Join-Path $d 'ABCFARMA.DAT'),'SINTETICO')
            [IO.File]::WriteAllText((Join-Path $d 'OUTRO.DAT'),'DADOS SINTETICOS')
        }
        [IO.File]::WriteAllText((Join-Path $source 'SUB\CCPinfo.ini'),'INI SINTETICO')
        [void](New-Item -ItemType Junction -Path $link -Target $active)
        $text="LOJA,CNPJ,NOME`r`n07,00000000000003,ATIVA`r`n01,00012345678901,ALVO`r`n03,00000000000002,SOBREVIVENTE`r`n"
        [IO.File]::WriteAllText($map,$text,(New-Object Text.UTF8Encoding($true)))
        $before=[IO.File]::ReadAllBytes($map)
        $activeHash=(Get-FileHash -LiteralPath (Join-Path $active 'OUTRO.DAT')).Hash
        $survivorHash=(Get-FileHash -LiteralPath (Join-Path $survivor 'OUTRO.DAT')).Hash
        & $Case
        Assert-ExpectedJunction -Path $link -ExpectedTarget $active
        Assert-Test ((Get-FileHash -LiteralPath (Join-Path $active 'OUTRO.DAT')).Hash -ceq $activeHash) 'Base ativa alterada'
        Assert-Test ((Get-FileHash -LiteralPath (Join-Path $survivor 'OUTRO.DAT')).Hash -ceq $survivorHash) 'Base sobrevivente alterada'
        Write-Output ('PASS: '+$Name)
    }
    finally { if([IO.Directory]::Exists($root)){Remove-FixtureTree $root} }
}
function Run-Physical {
    $script:answers.Enqueue('2'); $script:answers.Enqueue('00012345678901')
    return (Invoke-ExclusaoCadastro -Base $root -SelectedKey '01|00012345678901')
}
Invoke-Case 'sucesso, pasta legada, pai vazio, CSV e backup' {
    $r=Run-Physical
    Assert-Test ($r.Changed -and $r.Message -like 'Cadastro e ARQ excluidos*') $r.Message
    Assert-Test (-not [IO.Directory]::Exists((Split-Path -Parent $source))) 'Pai vazio nao removido'
    Assert-Test (-not [IO.File]::Exists($journal)) 'Journal residual inesperado'
    $rows=@(Read-LojaMap -MapPath $map)
    Assert-Test ($rows.Count -eq 2 -and $rows[0].CNPJ -ceq '00000000000002' -and $rows[1].LOJA -ceq '02') 'Renumeracao incorreta'
    $backup=@(Get-ChildItem -LiteralPath (Split-Path -Parent $map) -Filter '*.bak_*')
    Assert-Test ($backup.Count -eq 1 -and (Get-ExclusaoHash ([IO.File]::ReadAllBytes($backup[0].FullName))) -ceq (Get-ExclusaoHash $before)) 'Backup diferente'
}
Invoke-Case 'preserva arquivos irmaos da ARQ' {
    $sibling=Join-Path (Split-Path -Parent $source) 'PRESERVAR.txt'; [IO.File]::WriteAllText($sibling,'IRMAO')
    $r=Run-Physical
    Assert-Test ($r.Message -like 'Cadastro e ARQ excluidos*' -and [IO.File]::ReadAllText($sibling) -ceq 'IRMAO') $r.Message
}
Invoke-Case 'bloqueio ativa e ambiguidade' {
    $script:answers.Enqueue('2')
    $r=Invoke-ExclusaoCadastro -Base $root -SelectedKey '07|00000000000003'
    Assert-Test (-not $r.Changed -and $r.Message -like '*ativa bloqueada*') $r.Message
    [void][IO.Directory]::CreateDirectory((Join-Path $clients '00012345678901\ARQ'))
    $r=Run-Physical
    Assert-Test (-not $r.Changed -and $r.Message -like '*AMBIGUAS*') $r.Message
}
Invoke-Case 'ABCFARMA aberto bloqueia sem excecao' {
    $handle=[IO.File]::Open((Join-Path $source 'ABCFARMA.DAT'),[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::None)
    try { $r=Run-Physical; Assert-Test (-not $r.Changed -and $r.Message -like '*exclusiva*') $r.Message }
    finally { $handle.Dispose() }
}
Invoke-Case 'reparse point interno bloqueia' {
    [void](New-Item -ItemType Junction -Path (Join-Path $source 'LINK') -Target $survivor)
    $r=Run-Physical; Assert-Test (-not $r.Changed -and $r.Message -like '*reparse point*') $r.Message
}
Invoke-Case 'base ausente permite somente cadastro' {
    Remove-FixtureTree $source
    $r=Run-Physical; Assert-Test (-not $r.Changed) 'Exclusao fisica aceitou ausencia'
    $script:answers.Clear(); $script:answers.Enqueue('1'); $script:answers.Enqueue('00012345678901')
    $r=Invoke-ExclusaoCadastro -Base $root -SelectedKey '01|00012345678901'
    Assert-Test ($r.Changed -and $r.Message -like 'Cadastro excluido*') $r.Message
}
Invoke-Case 'CNPJ exato, rejeicao dos prefixos e cancelamento nas duas modalidades' {
    $script:messages=New-Object 'Collections.Generic.List[string]'
    $script:prompts=New-Object 'Collections.Generic.List[string]'
    function Write-Host { param([Parameter(ValueFromRemainingArguments=$true)]$Values) $script:messages.Add(($Values -join ' ')) }
    function Read-Host { param($Prompt) $script:prompts.Add([string]$Prompt); return $script:answers.Dequeue() }
    foreach($mode in @('1','2')) {
        foreach($invalid in @('','Q','q','0001234567890','000123456789010','00012345678902','00.012.345/6789-01','EXCLUIR CADASTRO 00012345678901','EXCLUIR BASE 00012345678901',' 00012345678901','00012345678901 ')) {
            $script:messages.Clear(); $script:prompts.Clear()
            $script:answers.Enqueue($mode); $script:answers.Enqueue($invalid)
            $r=Invoke-ExclusaoCadastro -Base $root -SelectedKey '01|00012345678901'
            Assert-Test (-not $r.Changed -and $r.Message -ceq 'Exclusao cancelada.' -and [IO.Directory]::Exists($source) -and -not [IO.File]::Exists($journal)) 'Confirmacao inadequada aceita'
            Assert-Test ((Get-ExclusaoHash ([IO.File]::ReadAllBytes($map))) -ceq (Get-ExclusaoHash $before)) 'Cancelamento alterou CSV'
            Assert-Test ($script:prompts[1] -like '*CNPJ completo (14 digitos)*' -and $script:prompts[1] -like '*Q cancela*' -and $script:prompts[1] -notlike '*EXCLUIR*') 'Prompt nao solicita apenas CNPJ'
            $expected=if($mode -ceq '2'){'*MODALIDADE: EXCLUIR CADASTRO E BASE FISICA*'}else{'*MODALIDADE: EXCLUIR SOMENTE CADASTRO*'}
            Assert-Test (($script:messages -join ' ') -like $expected) 'Modalidade escolhida nao identificada'
            if($mode -ceq '2'){Assert-Test (($script:messages -join ' ') -like '*ARQ A EXCLUIR DEFINITIVAMENTE*') 'Aviso definitivo ausente'}
        }
    }
}
Invoke-Case 'CNPJ sem prefixo confirma cadastro com base presente e preserva INI' {
    $ini=Join-Path $source 'SUB\CCPinfo.ini'
    $iniHash=(Get-FileHash -LiteralPath $ini).Hash
    $script:answers.Enqueue('1'); $script:answers.Enqueue('00012345678901')
    $r=Invoke-ExclusaoCadastro -Base $root -SelectedKey '01|00012345678901'
    Assert-Test ($r.Changed -and $r.Message -like 'Cadastro excluido*' -and [IO.Directory]::Exists($source) -and (Get-FileHash -LiteralPath $ini).Hash -ceq $iniHash) $r.Message
}
Invoke-Case 'pendencia criada durante confirmacao' {
    function Read-Host {
        param($Prompt)
        if($Prompt -like '*Digite*'){[IO.File]::WriteAllText($journal,'INVALIDO')}
        return $script:answers.Dequeue()
    }
    $r=Run-Physical; Assert-Test (-not $r.Changed -and $r.Message -like '*Pendencia existente*') $r.Message
    $d=Get-DiagnosticoPendencia -Base $root
    Assert-Test ($d.Bloqueado -and $d.Estado -ceq 'EXCLUSAO INCONSISTENTE') 'V aceitou journal invalido'
}
Invoke-Case 'falha apos mover antes do CSV reverte somente ARQ completa' {
    function Save-LojaMapReorganizado { throw 'FALHA CSV INDUZIDA' }
    $r=Run-Physical
    Assert-Test (-not $r.Changed -and [IO.Directory]::Exists($source) -and [IO.File]::Exists($journal)) $r.Message
    Assert-Test ((Get-DiagnosticoPendencia -Base $root).Estado -like '*REVERTIDA*') 'Diagnostico de reversao incorreto'
    Assert-Blocked { Assert-NoCadastroPending -Base $root }
}
Invoke-Case 'Replace efetivado seguido de erro nao reverte base' {
    function Save-LojaMapReorganizado {
        param($MapPath,$Original,$Lojas,$BackupPath)
        & $script:originals['Save-LojaMapReorganizado'] @PSBoundParameters
        throw 'ERRO APOS REPLACE'
    }
    $r=Run-Physical
    Assert-Test ($r.Changed -and -not [IO.Directory]::Exists($source)) $r.Message
    Assert-Test ((Get-DiagnosticoPendencia -Base $root).Estado -like '*LIMPEZA PENDENTE*') 'V nao identificou CSV novo'
}
Invoke-Case 'falha parcial de remocao nao restaura cadastro nem base' {
    function Remove-ExclusaoTemporary {
        param($Base,$Record)
        [IO.File]::Delete((Join-Path $Record.TEMPORARIO 'OUTRO.DAT'))
        throw 'FALHA PARCIAL INDUZIDA'
    }
    $r=Run-Physical
    Assert-Test ($r.Changed -and -not [IO.Directory]::Exists($source)) $r.Message
    Assert-Test (@(Read-LojaMap -MapPath $map | Where-Object {$_.CNPJ -ceq '00012345678901'}).Count -eq 0) 'Cadastro restaurado para base incompleta'
    $hash=(Get-FileHash -LiteralPath $journal).Hash
    $d=Get-DiagnosticoPendencia -Base $root
    Assert-Test ($d.Estado -like '*LIMPEZA PENDENTE*' -and (Get-FileHash -LiteralPath $journal).Hash -ceq $hash) 'V modificou journal'
    Assert-Blocked { Assert-NoCadastroPending -Base $root }
    $t=Invoke-PreValidarTroca -Base $root -SelectedKey '01|00000000000002' -ReturnResult
    Assert-Test (-not $t.Ok) 'T nao bloqueou pendencia'
}
Invoke-Case 'falha de journal impede qualquer movimentacao' {
    function Write-ExclusaoJournal { throw 'JOURNAL INDISPONIVEL' }
    $r=Run-Physical
    Assert-Test (-not $r.Changed -and [IO.Directory]::Exists($source) -and (Get-ExclusaoHash ([IO.File]::ReadAllBytes($map))) -ceq (Get-ExclusaoHash $before)) $r.Message
}
Invoke-Case 'temporario orfao bloqueia e V diagnostica' {
    [void][IO.Directory]::CreateDirectory((Join-Path $clients ('_CCP_EXCLUSAO_'+[Guid]::NewGuid().ToString('N'))))
    Assert-Blocked { Assert-NoCadastroPending -Base $root }
    Assert-Test ((Get-DiagnosticoPendencia -Base $root).Estado -ceq 'EXCLUSAO SEM JOURNAL') 'V nao identificou orfao'
}
Invoke-Case 'erro apos Move detecta movimento e reverte' {
    function Move-ExclusaoDirectory {
        param($Source,$Destination)
        & $script:originals['Move-ExclusaoDirectory'] @PSBoundParameters
        if($Destination -like '*_CCP_EXCLUSAO_*'){throw 'ERRO APOS MOVE'}
    }
    $r=Run-Physical
    Assert-Test (-not $r.Changed -and [IO.Directory]::Exists($source)) $r.Message
    Assert-Test ((Get-DiagnosticoPendencia -Base $root).Estado -like '*REVERTIDA*') 'Move efetivado nao detectado'
}
Invoke-Case 'rollback indisponivel preserva temporario e CSV antigo' {
    function Save-LojaMapReorganizado { throw 'FALHA CSV' }
    function Move-ExclusaoDirectory {
        param($Source,$Destination)
        if($Source -like '*_CCP_EXCLUSAO_*'){throw 'FALHA ROLLBACK'}
        & $script:originals['Move-ExclusaoDirectory'] @PSBoundParameters
    }
    $r=Run-Physical
    Assert-Test (-not [IO.Directory]::Exists($source) -and [IO.File]::Exists($journal)) $r.Message
    Assert-Test ((Get-ExclusaoHash ([IO.File]::ReadAllBytes($map))) -ceq (Get-ExclusaoHash $before)) 'CSV antigo alterado'
    Assert-Test ((Get-DiagnosticoPendencia -Base $root).Estado -ceq 'EXCLUSAO ANTES DO CSV') 'Diagnostico antes CSV incorreto'
}
Invoke-Case 'falha apos remocao conserva journal residual' {
    function Write-SwitchLog {
        param($LogPath,$Message)
        if($Message -like 'SUCESSO FISICO*'){throw 'FALHA LOG FINAL'}
        & $script:originals['Write-SwitchLog'] @PSBoundParameters
    }
    $r=Run-Physical
    Assert-Test ($r.Changed -and -not [IO.Directory]::Exists($source) -and [IO.File]::Exists($journal)) $r.Message
    Assert-Test ((Get-DiagnosticoPendencia -Base $root).Estado -ceq 'EXCLUSAO COM REGISTRO RESIDUAL') 'Residual nao reconhecido'
}
Invoke-Case 'CSV alterado externamente antes de Replace conserva evidencia' {
    function Save-LojaMapReorganizado {
        param($MapPath,$Original,$Lojas,$BackupPath)
        [IO.File]::AppendAllText($MapPath,"09,00000000000009,EXTERNA`r`n")
        & $script:originals['Save-LojaMapReorganizado'] @PSBoundParameters
    }
    $r=Run-Physical
    Assert-Test ($r.Changed -and -not [IO.Directory]::Exists($source) -and [IO.File]::Exists($journal)) $r.Message
    Assert-Test ((Get-DiagnosticoPendencia -Base $root).Estado -ceq 'EXCLUSAO INCONSISTENTE') 'Alteracao externa nao identificada'
}
Invoke-Case 'journal com caminho adulterado bloqueia V sem escrita' {
    function Remove-ExclusaoTemporary { throw 'PARADA ANTES DE REMOVER' }
    $r=Run-Physical
    $record=[IO.File]::ReadAllText($journal) | ConvertFrom-Json
    $record.TEMPORARIO=$active
    [IO.File]::WriteAllText($journal,($record | ConvertTo-Json))
    $hash=(Get-FileHash -LiteralPath $journal).Hash
    $d=Get-DiagnosticoPendencia -Base $root
    Assert-Test ($d.Estado -ceq 'EXCLUSAO INCONSISTENTE' -and (Get-FileHash -LiteralPath $journal).Hash -ceq $hash) 'Caminho adulterado aceito/modificado'
}
Invoke-Case 'pendencia bloqueia M, I, A e X antes de gravar' {
    [IO.File]::WriteAllText($journal,'PENDENCIA SINTETICA')
    $script:answers.Enqueue('M'); $script:answers.Enqueue('09'); $script:answers.Enqueue('00000000000009'); $script:answers.Enqueue('NOVO CLIENTE')
    $cadastro=Invoke-CadastroLoja -Base $root -Existentes @(Read-LojaMap -MapPath $map)
    Assert-Test ($null -eq $cadastro) 'Cadastro deveria retornar ao menu por pendencia'
    $script:answers.Clear()
    $import=Join-Path $clients '00000000000009\ARQ'; [void][IO.Directory]::CreateDirectory($import)
    $ini="[Empresa]`r`nNomeLoja=NOVO CLIENTE`r`nCNPJ=00000000000009`r`n"
    [IO.File]::WriteAllText((Join-Path $import 'CCPinfo-ORG.ini'),$ini)
    $script:answers.Enqueue('I'); $script:answers.Enqueue('1'); $script:answers.Enqueue('09')
    $cadastro=Invoke-CadastroLoja -Base $root -Existentes @(Read-LojaMap -MapPath $map)
    Assert-Test ($null -eq $cadastro) 'Cadastro deveria retornar ao menu por pendencia'
    Remove-FixtureTree (Split-Path -Parent $import)
    $loose=Join-Path $clients 'ARQ'; [void][IO.Directory]::CreateDirectory($loose)
    [IO.File]::WriteAllText((Join-Path $loose 'CCPinfo.ini'),$ini)
    [IO.File]::WriteAllText((Join-Path $loose 'OUTRO.DAT'),'TESTE')
    $HabilitarCadastroAutomatico=$true
    $script:answers.Clear(); $script:answers.Enqueue(''); $script:answers.Enqueue('ORGANIZAR'); $script:answers.Enqueue('')
    $r=Invoke-CadastroAutomatico -Base $root -Existentes @(Read-LojaMap -MapPath $map)
    Assert-Test ($null -eq $r -and [IO.Directory]::Exists($loose) -and -not [IO.File]::Exists((Join-Path $loose 'CCPinfo-ORG.ini'))) 'A gravou apesar de pendencia'
    $HabilitarTroca=$true
    $r=Invoke-TrocaReal -Base $root -SelectedKey '03|00000000000002'
    Assert-Test (-not $r) 'X ignorou pendencia'
    Assert-Test ((Get-ExclusaoHash ([IO.File]::ReadAllBytes($map))) -ceq (Get-ExclusaoHash $before)) 'Outro fluxo alterou CSV'
}
Invoke-Case 'lock compartilhado, Demo e SemMenu bloqueiam E' {
    $lock=Enter-CadastroLock -Base $root
    try { $r=Run-Physical; Assert-Test (-not $r.Changed) 'E ignorou lock' }
    finally { $lock.Dispose() }
    $Demo=$true
    $r=Invoke-ExclusaoCadastro -Base $root -SelectedKey '01|00012345678901'
    Assert-Test (-not $r.Changed) 'Demo gravou'
    $Demo=$false; $SemMenu=$true
    $r=Invoke-ExclusaoCadastro -Base $root -SelectedKey '01|00012345678901'
    Assert-Test (-not $r.Changed) 'SemMenu gravou'
}
Write-Output 'SUITE BLOCO B CONCLUIDA'