param([string]$Only='')
# Testes do Bloco D. Requer Windows PowerShell 5.1, COM WScript.Shell e Git.
# Carrega somente funcoes/constantes por AST; nunca executa a entrada do instalador.
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
$repo=Split-Path -Parent $PSScriptRoot
# Esta suite reproduz a release v1.2.1, incluindo nomes historicos.
function Get-PublishedBlob([string]$Id) {
    $psi=New-Object Diagnostics.ProcessStartInfo
    $psi.FileName='git'
    $psi.Arguments='cat-file blob '+$Id
    $psi.WorkingDirectory=$repo
    $psi.UseShellExecute=$false
    $psi.RedirectStandardOutput=$true
    $proc=[Diagnostics.Process]::Start($psi)
    $stream=New-Object IO.MemoryStream
    try {
        $proc.StandardOutput.BaseStream.CopyTo($stream)
        $proc.WaitForExit()
        if($proc.ExitCode -ne 0){throw 'Blob historico indisponivel.'}
        return ,$stream.ToArray()
    } finally {$stream.Dispose();$proc.Dispose()}
}
$published=@{
    'Instalar_TROCA_LOJAS.ps1'=(Get-PublishedBlob '6fc7415436ce780f4dabbdb0496904f27b86e20f')
    'CCP_TROCA_ARQ_AFM3000_Gerenciador_v2.2.1.ps1'=(Get-PublishedBlob '5017589cfa83952b70f47e3f010b2dd4cff5faed')
    'CCP_TROCA_ARQ_AFM3000_ResolverPasta_INI_F_v0.1.ps1'=(Get-PublishedBlob '44b7b920381f140df983c3c6751e34c9bc8c68cd')
}
$script:functions=@{}
foreach($file in @('CCP_TROCA_ARQ_AFM3000_ResolverPasta_INI_F_v0.1.ps1','Instalar_TROCA_LOJAS.ps1')){
    $tokens=$null;$errors=$null
    $text=[Text.Encoding]::UTF8.GetString($published[$file]).TrimStart([char]0xFEFF)
    $ast=[Management.Automation.Language.Parser]::ParseInput($text,[ref]$tokens,[ref]$errors)
    if(@($errors).Count){throw ($errors|Out-String)}
    foreach($statement in $ast.EndBlock.Statements){
        if($statement -is [Management.Automation.Language.AssignmentStatementAst] -and $statement.Left.Extent.Text -in @('$gerenciador','$resolvedor','$arquivos','$hashes','$gerenciadorAnterior','$hashAnterior','$hashesAnteriores')){
            . ([scriptblock]::Create($statement.Extent.Text))
        }
    }
    foreach($fn in $ast.FindAll({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst]},$false)){
        . ([scriptblock]::Create($fn.Extent.Text)); $script:functions[$fn.Name]=(Get-Item ('Function:'+$fn.Name)).ScriptBlock
    }
}
# Obter bytes originais da baseline Git sem conversao de BOM/finais de linha.
$psi=New-Object Diagnostics.ProcessStartInfo
$psi.FileName='git';$psi.Arguments='show d3bab0fcf8c85dc4b11aaf4a75f47dfdd3f82488' # Blob imutavel da v2.1; independente do HEAD futuro.
$psi.WorkingDirectory=$repo;$psi.UseShellExecute=$false;$psi.RedirectStandardOutput=$true;$psi.CreateNoWindow=$true
$process=[Diagnostics.Process]::Start($psi);$memory=New-Object IO.MemoryStream
$process.StandardOutput.BaseStream.CopyTo($memory);$process.WaitForExit()
if($process.ExitCode -ne 0){throw 'Baseline Git indisponivel'}
$script:baseline=$memory.ToArray();$memory.Dispose();$process.Dispose()
$shell=New-Object -ComObject WScript.Shell
$powershell=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$icone=Join-Path $env:SystemRoot 'System32\shell32.dll'
function Assert-D {param([bool]$Ok,[string]$Message) if(-not $Ok){throw $Message}}
function Assert-DThrows {param([scriptblock]$Action,[string]$Pattern='*') $blocked=$false;try{& $Action|Out-Null}catch{$blocked=$_.Exception.Message -like $Pattern};Assert-D $blocked ('Bloqueio esperado: '+$Pattern)}
function Snapshot-D([string]$Path){
    $items=@{}
    foreach($e in @(Get-ChildItem -LiteralPath $Path -Force)){
        if($e.Attributes -band [IO.FileAttributes]::ReparsePoint){$items[$e.FullName]='LINK:'+([string]$e.Target)}
        elseif($e.PSIsContainer){$nested=Snapshot-D $e.FullName;foreach($key in $nested.Keys){$items[$key]=$nested[$key]}}
        else{$items[$e.FullName]=(Get-FileHash -LiteralPath $e.FullName -Algorithm SHA256).Hash}
    }
    return $items
}
function Remove-D([string]$Path){
    $full=[IO.Path]::GetFullPath($Path);$temp=[IO.Path]::GetTempPath().TrimEnd('\')+'\'
    if(-not $full.StartsWith($temp,[StringComparison]::OrdinalIgnoreCase)){throw 'Limpeza fora de TEMP'}
    foreach($e in @(Get-ChildItem -LiteralPath $full -Force)){
        if($e.Attributes -band [IO.FileAttributes]::ReparsePoint){[IO.Directory]::Delete($e.FullName,$false)}
        elseif($e.PSIsContainer){Remove-D $e.FullName}else{[IO.File]::Delete($e.FullName)}
    }
    [IO.Directory]::Delete($full,$false)
}
function Case-D([string]$CaseName,[string]$Type,[scriptblock]$Body){
    if($Only -ne '' -and $CaseName -notmatch $Only){return}
    foreach($fnName in $script:functions.Keys){Set-Item -Path ('Function:local:'+$fnName) -Value $script:functions[$fnName]}
    function Assert-AfmClosed {}
    function Assert-ManagerClosed {}
    function Write-Host {param([Parameter(ValueFromRemainingArguments=$true)]$Values)}
    function Read-Host {param($Prompt) return 'INSTALAR'}
    $root=Join-Path ([IO.Path]::GetTempPath()) ('ccp-d-'+[Guid]::NewGuid().ToString('N'))
    $afm=Join-Path $root 'AFM';$destino=Join-Path $root 'TOOLS';$package=Join-Path $root 'PACOTE';$desktop=Join-Path $root 'DESKTOP'
    $shortcut=Join-Path $desktop 'CCP - Troca de Lojas AFM-3000.lnk'
    $HabilitarTroca=$true;$HabilitarCadastroAutomatico=$true
    $config=Join-Path $afm 'TROCA_ARQ\CONFIG';$logs=Join-Path $afm 'TROCA_ARQ\LOGS';$clients=Join-Path $afm 'ARQ-CLIENTES'
    $map=Join-Path $afm 'TROCA_ARQ\lojas_map.csv';$journal=Join-Path $config 'instalacao_pendente.txt'
    $link=Join-Path $afm 'ARQ';$active=Join-Path $clients '00012345678901\ARQ'
    try{
        foreach($d in @($afm,$package,$desktop)){[void][IO.Directory]::CreateDirectory($d)}
        if($Type -eq 'NOVA'){$destino=Join-Path $root 'TOOLS_PARENT\TROCA_LOJAS'}
        else{[void][IO.Directory]::CreateDirectory($destino)}
        foreach($name in $arquivos){[IO.File]::WriteAllBytes((Join-Path $package $name),$published[$name])}
        foreach($exe in @('GERENCIA.EXE','BOCA.EXE')){[IO.File]::WriteAllText((Join-Path $afm $exe),'EXECUTAVEL SINTETICO NAO EXECUTAR')}
        $ini="[Empresa]`r`nNomeLoja=CLIENTE SINTETICO`r`nCNPJ=00012345678901`r`n"
        if($Type -eq 'NOVA'){$active=$link;[void][IO.Directory]::CreateDirectory($active)}
        else{
            foreach($d in @($active,$config,$logs)){[void][IO.Directory]::CreateDirectory($d)}
            [void](New-Item -ItemType Junction -Path $link -Target $active)
            [IO.File]::WriteAllText($map,"LOJA,CNPJ,NOME`r`n01,00012345678901,CLIENTE SINTETICO`r`n")
            [IO.File]::WriteAllText((Join-Path $config 'initialized.flag'),'MARCADOR PRESERVAR')
            [IO.File]::WriteAllText((Join-Path $config 'troca_execucao.lock'),'')
            [IO.File]::WriteAllText((Join-Path $logs 'historico.log'),'LOG ANTERIOR PRESERVAR')
            if($Type -eq 'ANTIGA22'){
                $oldName='CCP_TROCA_ARQ_AFM3000_Gerenciador_v2.2.ps1'
                # Reconstituicao inversa somente do nome/rotulo, aceita apenas se o hash homologado coincidir.
                $oldText=[IO.File]::ReadAllText((Join-Path $package $gerenciador)).Replace('CCP_TROCA_ARQ_AFM3000_Gerenciador_v2.2.1.ps1',$oldName).Replace("-Right 'GERENCIADOR  v2.2.1'","-Right 'GERENCIADOR  v2.2'")
                [IO.File]::WriteAllText((Join-Path $destino $oldName),$oldText,(New-Object Text.UTF8Encoding($true)))
                Assert-FileHash (Join-Path $destino $oldName) $hashesAnteriores[$oldName]
                $name=$oldName
            }elseif($Type -eq 'ANTIGA'){
                [IO.File]::WriteAllBytes((Join-Path $destino $gerenciadorAnterior),$script:baseline)
                Assert-FileHash (Join-Path $destino $gerenciadorAnterior) $hashAnterior
                $name=$gerenciadorAnterior
            }else{[IO.File]::Copy((Join-Path $package $gerenciador),(Join-Path $destino $gerenciador),$false);$name=$gerenciador}
            [IO.File]::Copy((Join-Path $package $resolvedor),(Join-Path $destino $resolvedor),$false)
            $lnk=$shell.CreateShortcut($shortcut);$lnk.TargetPath=$powershell;$lnk.WorkingDirectory=$destino;$lnk.IconLocation="$icone,46"
            $lnk.Arguments=Get-ManagerArguments $name $false $true;$lnk.Description='DESCRICAO PRESERVAR';$lnk.WindowStyle=3;$lnk.Save()
        }
        [IO.File]::WriteAllText((Join-Path $active 'CCPinfo.ini'),$ini)
        [IO.File]::WriteAllText((Join-Path $active 'ABCFARMA.DAT'),'DAT SINTETICO')
        if($Type -ne 'NOVA'){
            [IO.File]::WriteAllText((Join-Path $active 'CCPinfo-ORG.ini'),$ini)
            $before=Snapshot-D $afm
        }else{$before=@{}}
        $run={
            $plan=Get-DistributionPlan $package $shortcut $shell
            Initialize-Afm -Distribute {Install-Distribution $package $shortcut $shell $plan}
        }
        & $Body
        foreach($key in $before.Keys){
            if($before[$key] -like 'LINK:*'){Assert-D ([string](Get-Entry $key).Target -ceq $before[$key].Substring(5)) 'Junction mudou'}
            else{Assert-D ((Get-FileHash -LiteralPath $key -Algorithm SHA256).Hash -ceq $before[$key]) ('Dado/configuracao alterado: '+$key)}
        }
        Write-Output ('PASS D: '+$CaseName)
    }finally{if([IO.Directory]::Exists($root)){Remove-D $root}}
}
Case-D 'instalacao nova sintetica e atalho v2.2.1' 'NOVA' {
    & $run
    Assert-D ([IO.File]::Exists($map) -and [IO.File]::Exists((Join-Path $config 'initialized.flag'))) 'Provisionamento incompleto'
    Assert-Junction $link (Join-Path $clients '00012345678901\ARQ')
    foreach($name in $arquivos){Assert-FileHash (Join-Path $destino $name) $hashes[$name]}
    Assert-D ($shell.CreateShortcut($shortcut).Arguments -ceq (Get-ManagerArguments $gerenciador $true $true)) 'Atalho novo incorreto'
}
Case-D 'atualizacao v2.1, arquivo anterior e configuracao preservados' 'ANTIGA' {
    $oldShortcutHash=(Get-FileHash -LiteralPath $shortcut).Hash
    & $run
    Assert-D (-not [IO.File]::Exists((Join-Path $destino $gerenciadorAnterior))) 'Script antigo nao arquivado'
    $archive=@(Get-ChildItem -LiteralPath (Join-Path $destino 'CONTINGENCIA') -Directory)[0].FullName
    Assert-FileHash (Join-Path $archive $gerenciadorAnterior) $hashAnterior
    Assert-FileHash (Join-Path $archive 'atalho_anterior.lnk') $oldShortcutHash
    $lnk=$shell.CreateShortcut($shortcut)
    Assert-D ($lnk.Arguments -ceq (Get-ManagerArguments $gerenciador $false $true) -and $lnk.Description -ceq 'DESCRICAO PRESERVAR' -and $lnk.WindowStyle -eq 3) 'Configuracao do atalho perdida'
    Assert-D (-not [IO.File]::Exists($journal)) 'Pendencia apos sucesso'
}
Case-D 'reinstalacao v2.2.1 idempotente e atalho byte a byte' 'ATUAL' {
    $shortcutHash=(Get-FileHash -LiteralPath $shortcut).Hash
    & $run
    & $run
    Assert-FileHash $shortcut $shortcutHash
    Assert-D (@(Get-ChildItem -LiteralPath (Join-Path $destino 'CONTINGENCIA') -Directory).Count -eq 2) 'Contingencias nao separadas'
}
foreach($scenario in @('ANTIGA','ATUAL','RESOLVEDOR','PACOTE','ATALHO')){
    Case-D ('bloqueia adulteracao '+$scenario) 'ANTIGA' {
        switch($scenario){
            'ANTIGA'{[IO.File]::AppendAllText((Join-Path $destino $gerenciadorAnterior),'ALTERADO')}
            'ATUAL'{[IO.File]::WriteAllText((Join-Path $destino $gerenciador),'ALTERADO')}
            'RESOLVEDOR'{[IO.File]::AppendAllText((Join-Path $destino $resolvedor),'ALTERADO')}
            'PACOTE'{[IO.File]::AppendAllText((Join-Path $package $gerenciador),'ALTERADO')}
            'ATALHO'{$l=$shell.CreateShortcut($shortcut);$l.Arguments+=' -ParametroDesconhecido';$l.Save()}
        }
        Assert-DThrows $run
        Assert-D (-not [IO.Directory]::Exists((Join-Path $destino 'CONTINGENCIA'))) 'Distribuicao iniciada antes de validar'
    }
}
Case-D 'pendencia de exclusao bloqueia instalador' 'ANTIGA' {
    [IO.File]::WriteAllText((Join-Path $config 'exclusao_pendente.txt'),'INVALIDO TAMBEM BLOQUEIA')
    Assert-DThrows $run '*Pendencia existente*'
}
Case-D 'temporario orfao de exclusao bloqueia instalador' 'ANTIGA' {
    [void][IO.Directory]::CreateDirectory((Join-Path $clients '_CCP_EXCLUSAO_TESTE'))
    Assert-DThrows $run '*Temporario de exclusao*'
}
Case-D 'lock compartilhado permanece exclusivo na distribuicao' 'ANTIGA' {
    $plan=Get-DistributionPlan $package $shortcut $shell
    Initialize-Afm -Distribute {
        Assert-DThrows {$h=[IO.File]::Open((Join-Path $config 'troca_execucao.lock'),[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None);$h.Dispose()}
        Install-Distribution $package $shortcut $shell $plan
    }
}
Case-D 'falha antes de publicar atalho conserva original e pendencias' 'ANTIGA' {
    $oldShortcutHash=(Get-FileHash -LiteralPath $shortcut).Hash
    function Publish-ManagerShortcut {throw 'FALHA ATALHO INDUZIDA'}
    Assert-DThrows $run '*FALHA ATALHO*'
    Assert-FileHash $shortcut $oldShortcutHash
    Assert-FileHash (Join-Path $destino $gerenciadorAnterior) $hashAnterior
    Assert-D ([IO.File]::Exists($journal)) 'Pendencia nao persistida'
    Assert-DThrows $run '*Pendencia existente*'
}
Case-D 'falha apos publicar atalho mantem novo script valido e contingencia' 'ANTIGA' {
    function Publish-ManagerShortcut {
        param($ShortcutPath,$Shell,$Plan)
        & $script:functions['Publish-ManagerShortcut'] @PSBoundParameters
        throw 'FALHA APOS ATALHO'
    }
    Assert-DThrows $run '*FALHA APOS ATALHO*'
    Assert-FileHash (Join-Path $destino $gerenciador) $hashes[$gerenciador]
    Assert-FileHash (Join-Path $destino $gerenciadorAnterior) $hashAnterior
    Assert-D ([IO.File]::Exists($journal) -and $shell.CreateShortcut($shortcut).Arguments -ceq (Get-ManagerArguments $gerenciador $false $true)) 'Estado parcial nao preservado'
}
Case-D 'falha de distribuicao apos instalacao nova nao desfaz base validada' 'NOVA' {
    function Publish-ManagerShortcut {throw 'FALHA NOVA DISTRIBUICAO'}
    Assert-DThrows $run '*FALHA NOVA DISTRIBUICAO*'
    Assert-Junction $link (Join-Path $clients '00012345678901\ARQ')
    Assert-D ([IO.File]::Exists((Join-Path $config 'initialized.flag')) -and [IO.File]::Exists($journal)) 'Migracao valida revertida indevidamente'
}
Case-D 'base nao ativa ausente preservada durante atualizacao' 'ANTIGA' {
    [IO.File]::AppendAllText($map,"02,00000000000002,AUSENTE`r`n")
    $before[$map]=(Get-FileHash -LiteralPath $map -Algorithm SHA256).Hash
    & $run
    Assert-D (@(Read-LojaMap $map).Count -eq 2) 'Cadastro ausente alterado'
}
Case-D 'destino reparse point bloqueado' 'ANTIGA' {
    [void](New-Item -ItemType Junction -Path (Join-Path $destino 'CONTINGENCIA') -Target $desktop)
    Assert-DThrows $run '*Caminho fisico invalido*'
}
Case-D 'gerenciador em execucao bloqueia distribuicao' 'ANTIGA' {
    function Assert-ManagerClosed {throw 'GERENCIADOR ABERTO SINTETICO'}
    Assert-DThrows $run '*GERENCIADOR ABERTO*'
    Assert-D (-not [IO.File]::Exists($journal)) 'Distribuicao iniciada com gerenciador aberto'
}
function Create-ClientsLinkTest([string]$Path,[string]$Target,[string]$Icon) {
    $l=$shell.CreateShortcut($Path)
    $l.TargetPath=$Target;$l.Arguments='';$l.IconLocation=$Icon;$l.Description='CLIENTES PRESERVAR';$l.WindowStyle=3;$l.Save()
}
function Assert-ClientsLinkTest([string]$Path) {
    $l=$shell.CreateShortcut($Path)
    Assert-D ($l.TargetPath.TrimEnd('\') -ieq $clients.TrimEnd('\') -and $l.Arguments -ceq '' -and
        [Environment]::ExpandEnvironmentVariables($l.IconLocation) -ieq ($icone+',194')) 'ARQ CLIENTES com destino/icone incorreto'
}
Case-D 'ADENDO instalacao nova cria dois atalhos' 'NOVA' {
    & $run
    Assert-ClientsLinkTest (Join-Path $desktop 'ARQ CLIENTES.lnk')
    Assert-D ($shell.CreateShortcut($shortcut).Arguments -ceq (Get-ManagerArguments $gerenciador $true $true)) 'Atalho gerenciador incorreto'
    Assert-D (-not [IO.File]::Exists($journal)) 'Pendencia apos sucesso'
}
foreach($previousType in @('ANTIGA','ANTIGA22')){
    Case-D ('ADENDO atualizacao segura de '+$previousType) $previousType {
        $previousName=if($previousType -ceq 'ANTIGA'){$gerenciadorAnterior}else{'CCP_TROCA_ARQ_AFM3000_Gerenciador_v2.2.ps1'}
        $oldShortcut=(Get-FileHash -LiteralPath $shortcut).Hash
        & $run
        Assert-ClientsLinkTest (Join-Path $desktop 'ARQ CLIENTES.lnk')
        $archive=@(Get-ChildItem -LiteralPath (Join-Path $destino 'CONTINGENCIA') -Directory)[0].FullName
        Assert-FileHash (Join-Path $archive $previousName) $hashesAnteriores[$previousName]
        Assert-FileHash (Join-Path $archive 'atalho_anterior.lnk') $oldShortcut
        Assert-D (-not [IO.File]::Exists((Join-Path $destino $previousName)) -and $shell.CreateShortcut($shortcut).Arguments -ceq (Get-ManagerArguments $gerenciador $false $true)) 'Versao/configuracao nao atualizada'
    }
}
Case-D 'ADENDO reinstalacao cria ausente e preserva compativel byte a byte' 'ATUAL' {
    $path=Join-Path $desktop 'ARQ CLIENTES.lnk'
    & $run
    Assert-ClientsLinkTest $path
    $l=$shell.CreateShortcut($path);$l.Description='PERSONALIZADO PRESERVAR';$l.WindowStyle=3;$l.Save()
    $hash=(Get-FileHash -LiteralPath $path).Hash
    & $run
    Assert-FileHash $path $hash
    $archive=@(Get-ChildItem -LiteralPath (Join-Path $destino 'CONTINGENCIA') -Directory | Sort-Object Name)[-1].FullName
    Assert-FileHash (Join-Path $archive 'ARQ_CLIENTES_anterior.lnk') $hash
}
Case-D 'ADENDO atualizacao preserva ARQ CLIENTES compativel existente' 'ANTIGA22' {
    $path=Join-Path $desktop 'ARQ CLIENTES.lnk'
    Create-ClientsLinkTest $path ($clients+'\') ($icone+',194')
    $hash=(Get-FileHash -LiteralPath $path).Hash
    & $run
    Assert-FileHash $path $hash
    Assert-ClientsLinkTest $path
}
Case-D 'ADENDO atalhos divergentes bloqueiam antes da migracao sem sobrescrever' 'NOVA' {
    $path=Join-Path $desktop 'ARQ CLIENTES.lnk'
    foreach($kind in @('DESTINO','ICONE','ARGUMENTOS')){
        $target=if($kind -ceq 'DESTINO'){$desktop}else{$clients}
        $icon=if($kind -ceq 'ICONE'){$icone+',193'}else{$icone+',194'}
        Create-ClientsLinkTest $path $target $icon
        if($kind -ceq 'ARGUMENTOS'){$l=$shell.CreateShortcut($path);$l.Arguments='INDEVIDO';$l.Save()}
        $hash=(Get-FileHash -LiteralPath $path).Hash
        Assert-DThrows $run '*ARQ CLIENTES divergente*'
        Assert-FileHash $path $hash
        Assert-D ((Get-Entry $link).LinkType -ne 'Junction' -and -not [IO.File]::Exists($map)) 'Migracao iniciada apesar do atalho divergente'
        [IO.File]::Delete($path)
    }
}
foreach($previousType in @('ANTIGA','ANTIGA22')){
    Case-D ('ADENDO bloqueia hash adulterado de '+$previousType) $previousType {
        $previousName=if($previousType -ceq 'ANTIGA'){$gerenciadorAnterior}else{'CCP_TROCA_ARQ_AFM3000_Gerenciador_v2.2.ps1'}
        [IO.File]::AppendAllText((Join-Path $destino $previousName),'ADULTERADO')
        Assert-DThrows $run '*SHA256 divergente*'
        Assert-D (-not [IO.File]::Exists((Join-Path $desktop 'ARQ CLIENTES.lnk'))) 'Publicou atalho antes de validar versao anterior'
    }
}
Case-D 'ADENDO falha ao criar ARQ CLIENTES deixa journal e anteriores integros' 'ANTIGA22' {
    function Publish-ClientsShortcut {throw 'FALHA ARQ CLIENTES INDUZIDA'}
    Assert-DThrows $run '*FALHA ARQ CLIENTES*'
    Assert-D ([IO.File]::Exists($journal) -and -not [IO.File]::Exists((Join-Path $desktop 'ARQ CLIENTES.lnk'))) 'Pendencia/atalho inesperado'
    Assert-FileHash (Join-Path $destino 'CCP_TROCA_ARQ_AFM3000_Gerenciador_v2.2.ps1') $hashesAnteriores['CCP_TROCA_ARQ_AFM3000_Gerenciador_v2.2.ps1']
    Assert-DThrows $run '*Pendencia existente*'
}
Case-D 'ADENDO falha apos criar ARQ CLIENTES mantem evidencia' 'ANTIGA' {
    function Publish-ClientsShortcut {
        param($Shell,$Plan)
        & $script:functions['Publish-ClientsShortcut'] @PSBoundParameters
        throw 'FALHA APOS ARQ CLIENTES'
    }
    Assert-DThrows $run '*FALHA APOS ARQ CLIENTES*'
    Assert-ClientsLinkTest (Join-Path $desktop 'ARQ CLIENTES.lnk')
    Assert-D ([IO.File]::Exists($journal)) 'Journal removido indevidamente'
    Assert-FileHash (Join-Path $destino $gerenciadorAnterior) $hashAnterior
}
Case-D 'ADENDO mudanca concorrente do atalho cancela sob lock' 'ANTIGA22' {
    $plan=Get-DistributionPlan $package $shortcut $shell
    $path=Join-Path $desktop 'ARQ CLIENTES.lnk'
    Create-ClientsLinkTest $path $clients ($icone+',194')
    $hash=(Get-FileHash -LiteralPath $path).Hash
    Assert-DThrows {Initialize-Afm -Distribute {Install-Distribution $package $shortcut $shell $plan}} '*mudou apos a previa*'
    Assert-FileHash $path $hash
    Assert-D (-not [IO.Directory]::Exists((Join-Path $destino 'CONTINGENCIA'))) 'Publicacao iniciada apos mudanca concorrente'
}
Write-Output 'SUITE INSTALADOR v1.2.1 CONCLUIDA'