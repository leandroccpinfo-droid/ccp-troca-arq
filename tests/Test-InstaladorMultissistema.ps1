param([string]$Only='')
# Bloco C: dados, ZIP/manifesto e atalhos operacionais reais ficam fora destes testes.
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
$repo=Split-Path -Parent $PSScriptRoot
. (Join-Path $repo 'CCP_TROCA_ARQ_Contexto.ps1')
. (Join-Path $repo 'CCP_TROCA_ARQ_ResolverPasta_INI_F.ps1') -CNPJ 00000000000000 -SomenteFuncoes
$tokens=$null;$errors=$null
$ast=[Management.Automation.Language.Parser]::ParseFile((Join-Path $repo 'Instalar_TROCA_LOJAS.ps1'),[ref]$tokens,[ref]$errors)
if($errors.Count){throw ($errors | Out-String)}
foreach($statement in $ast.EndBlock.Statements){
    if($statement -is [Management.Automation.Language.AssignmentStatementAst] -and $statement.Left.Extent.Text -in @('$gerenciador','$resolvedor','$contexto','$arquivos','$hashResolvedor','$resolvedorAnterior','$hashesAnteriores')){
        . ([scriptblock]::Create($statement.Extent.Text))
    }
}
foreach($fn in $ast.FindAll({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst]},$false)){
    . ([scriptblock]::Create($fn.Extent.Text))
}
$shell=New-Object -ComObject WScript.Shell
$powershell=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$icone=Join-Path $env:SystemRoot 'System32\shell32.dll'
$HabilitarTroca=$true;$HabilitarCadastroAutomatico=$true
function Assert-Test([bool]$Condition,[string]$Message){if(-not $Condition){throw $Message}}
function Assert-Bloqueado([scriptblock]$Run,[string]$Pattern){
    try{& $Run;throw 'OPERACAO LIBERADA'}catch{Assert-Test ($_.Exception.Message -like $Pattern) $_.Exception.Message}
}
function Write-Host {param([Parameter(ValueFromRemainingArguments=$true)]$Values)}
function Get-CimInstance {
    param($ClassName,$Filter)
    if($Filter -like '*powershell*'){$script:legacyProcesses}
}
function Read-Host { param($Prompt)
    if($Prompt -like 'Escolha*'){
        if($script:choice -eq ''){throw 'Menu aberto para sistema unico'}
        return $script:choice
    }
    if($Prompt -like '*ATUALIZAR*'){return 'ATUALIZAR'}
    return 'INSTALAR'
}
function Remove-Fixture([string]$Path,[string]$Root){
    $full=[IO.Path]::GetFullPath($Path)
    if($full -ine $Root -and -not $full.StartsWith($Root+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Fora da fixture'}
    foreach($item in Get-ChildItem -LiteralPath $full -Force){
        if($item.PSIsContainer -and -not ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){Remove-Fixture $item.FullName $Root}
        elseif($item.PSIsContainer){[IO.Directory]::Delete($item.FullName,$false)}
        else{[IO.File]::Delete($item.FullName)}
    }
    [IO.Directory]::Delete($full,$false)
}
function New-System([string]$Id){
    $base=$roots[$Id]
    [void][IO.Directory]::CreateDirectory((Join-Path $base 'ARQ'))
    foreach($name in @('GERENCIA.EXE','BOCA.EXE','ARQ\BASE.DAT')){[IO.File]::WriteAllText((Join-Path $base $name),$Id)}
    $nl=[Environment]::NewLine
    [IO.File]::WriteAllText((Join-Path $base 'ARQ\CCPinfo.ini'),("[Empresa]"+$nl+"NomeLoja=Cliente $Id"+$nl+'CNPJ=00000000000001'+$nl))
}
function Assert-System([string]$Id){
    $base=$roots[$Id]
    $map=Join-Path $base 'TROCA_ARQ\lojas_map.csv'
    $row=Read-LojaMap $map
    Assert-Test ($row.CNPJ -ceq '00000000000001' -and $row.NOME -ceq "Cliente $Id") 'Cadastro cruzado'
    $target=Join-Path $base 'ARQ-CLIENTES\00000000000001\ARQ'
    Assert-Junction (Join-Path $base 'ARQ') $target
    Assert-Test ([IO.File]::ReadAllText((Join-Path $target 'BASE.DAT')) -ceq $Id) 'Base cruzada'
    $m=$shell.CreateShortcut((Join-Path $desktop "Troca de Lojas $Id-3000.lnk"))
    $c=$shell.CreateShortcut((Join-Path $desktop "ARQ CLIENTES - $Id-3000.lnk"))
    $idx=if($Id -eq 'AFM'){120}else{121}
    Assert-Test ($m.Arguments -like "*-Sistema $Id*" -and $m.IconLocation -ieq "$icone,46") 'Atalho de gerenciador incorreto'
    Assert-Test ($c.TargetPath.TrimEnd('\') -ieq (Join-Path $base 'ARQ-CLIENTES') -and $c.IconLocation -ieq "$icone,$idx") 'Atalho de pasta incorreto'
}
function Run-Install { Invoke-InstalacaoMultissistema $roots $package $desktop $shell $hashes }
function Case([string]$Label,[scriptblock]$Body){
    if($Only -ne '' -and $Label -notmatch $Only){return}
    $root=Join-Path ([IO.Path]::GetTempPath()) ('ccp-instalacao-c-'+[Guid]::NewGuid().ToString('N'))
    $roots=@{AFM=(Join-Path $root 'AFM');SGL=(Join-Path $root 'SGL')}
    $package=Join-Path $root 'pacote'
    $desktop=Join-Path $root 'desktop'
    $destino=Join-Path $root 'scripts'
    $script:choice=''
    $script:legacyProcesses=@()
    try{
        foreach($path in @($package,$desktop,$destino)){[void][IO.Directory]::CreateDirectory($path)}
        foreach($name in @($arquivos)+@('Instalar_TROCA_LOJAS.ps1')){
            [IO.File]::Copy((Join-Path $repo $name),(Join-Path $package $name))
        }
        $lines=foreach($name in @($arquivos)+@('Instalar_TROCA_LOJAS.ps1')){
            $name+'  '+(Get-FileHash -LiteralPath (Join-Path $package $name)).Hash
        }
        [IO.File]::WriteAllLines((Join-Path $package 'SHA256_PS1.txt'),[string[]]$lines)
        $hashes=Get-PackageHashes $package
        & $Body
        Write-Output "PASS C: $Label"
    }finally{if([IO.Directory]::Exists($root)){Remove-Fixture $root $root}}
}
function Add-Legacy {
    # Fixture usa os bytes publicados, nunca uma reconstrucao do gerenciador atual.
    $name='CCP_TROCA_ARQ_AFM3000_Gerenciador_v2.2.1.ps1'
    $psi=New-Object Diagnostics.ProcessStartInfo
    $psi.FileName='git'
    $psi.Arguments='cat-file blob 5017589cfa83952b70f47e3f010b2dd4cff5faed'
    $psi.WorkingDirectory=$repo
    $psi.UseShellExecute=$false
    $psi.RedirectStandardOutput=$true
    $proc=[Diagnostics.Process]::Start($psi)
    $out=[IO.File]::Create((Join-Path $destino $name))
    try{$proc.StandardOutput.BaseStream.CopyTo($out);$proc.WaitForExit();Assert-Test ($proc.ExitCode -eq 0) 'Blob legado ausente'}
    finally{$out.Dispose();$proc.Dispose()}
    Assert-FileHash (Join-Path $destino $name) $hashesAnteriores[$name]
    [IO.File]::Copy((Join-Path $package $resolvedor),(Join-Path $destino $resolvedorAnterior))
    $m=$shell.CreateShortcut((Join-Path $desktop 'CCP - Troca de Lojas AFM-3000.lnk'))
    $m.TargetPath=$powershell;$m.Arguments=Get-ManagerArguments $name $false $true
    $m.WorkingDirectory=$destino;$m.IconLocation="$icone,46";$m.Save()
    $c=$shell.CreateShortcut((Join-Path $desktop 'ARQ CLIENTES.lnk'))
    $c.TargetPath=Join-Path $roots.AFM 'ARQ-CLIENTES';$c.IconLocation="$icone,194";$c.Save()
    return $name
}

Case 'AFM exclusivo e sistema inexistente preservado' {
    New-System AFM;Run-Install;Assert-System AFM
    Assert-Test (-not [IO.Directory]::Exists($roots.SGL) -and @(Get-ChildItem -LiteralPath $desktop).Count -eq 2) 'SGL criado'
}
Case 'SGL exclusivo e sistema inexistente preservado' {
    New-System SGL;Run-Install;Assert-System SGL
    Assert-Test (-not [IO.Directory]::Exists($roots.AFM) -and @(Get-ChildItem -LiteralPath $desktop).Count -eq 2) 'AFM criado'
}
Case 'instalacao conjunta e isolamento com CNPJ igual' {
    New-System AFM;New-System SGL;$script:choice='AMBOS';Run-Install
    Assert-System AFM;Assert-System SGL
    Assert-Test (@(Get-ChildItem -LiteralPath $desktop).Count -eq 4) 'Faltam atalhos'
}
Case 'inclusao posterior e reinstalacao preservam atalho e mapa' {
    New-System AFM;Run-Install
    $shortcut=Join-Path $desktop 'Troca de Lojas AFM-3000.lnk'
    $hash=(Get-FileHash -LiteralPath $shortcut).Hash
    $map=Join-Path $roots.AFM 'TROCA_ARQ\lojas_map.csv'
    $csv=(Get-FileHash -LiteralPath $map).Hash
    New-System SGL;$script:choice='SGL';Run-Install;Run-Install
    Assert-System AFM;Assert-System SGL
    Assert-FileHash $shortcut $hash;Assert-FileHash $map $csv
}
Case 'nenhum sistema valido' {Assert-Bloqueado {Run-Install} '*Nenhum sistema valido*'}
Case 'raiz incompleta nao abre menu quando ha apenas um sistema valido' {
    New-System AFM
    New-System SGL
    [IO.File]::Delete((Join-Path $roots.SGL 'ARQ\CCPinfo.ini'))
    Run-Install;Assert-System AFM
    Assert-Test ((Get-Entry (Join-Path $roots.SGL 'ARQ')).LinkType -ne 'Junction') 'Ambiente invalido alterado'
}
Case 'v2.2.1 migra atalhos e arquiva bytes oficiais mesmo selecionando SGL' {
    New-System AFM;Run-Install
    foreach($link in Get-ChildItem -LiteralPath $desktop -Filter '*.lnk'){[IO.File]::Delete($link.FullName)}
    foreach($name in $arquivos){[IO.File]::Delete((Join-Path $destino $name))}
    $legacyName=Add-Legacy
    New-System SGL;$script:choice='SGL';Run-Install
    Assert-System AFM;Assert-System SGL
    $m=$shell.CreateShortcut((Join-Path $desktop 'Troca de Lojas AFM-3000.lnk'))
    Assert-Test ($m.Arguments -cnotmatch ' -HabilitarTroca') 'Configuracao legada perdida'
    Assert-Test (-not [IO.File]::Exists((Join-Path $desktop 'ARQ CLIENTES.lnk')) -and -not [IO.File]::Exists((Join-Path $destino $legacyName))) 'Legado oficial residual'
    $archives=@(Get-ChildItem -LiteralPath (Join-Path $destino 'CONTINGENCIA') -Directory | Where-Object {Test-Path -LiteralPath (Join-Path $_.FullName $legacyName)})
    Assert-Test ($archives.Count -eq 1) 'Contingencia legada ausente'
    Assert-FileHash (Join-Path $archives[0].FullName $legacyName) $hashesAnteriores[$legacyName]
}
Case 'atalho desconhecido preservado e colisao divergente bloqueada' {
    New-System SGL
    $path=Join-Path $desktop 'Personalizado.lnk';[IO.File]::WriteAllText($path,'PRESERVAR')
    $hash=(Get-FileHash -LiteralPath $path).Hash
    $collision=Join-Path $desktop 'ARQ CLIENTES - SGL-3000.lnk'
    $c=$shell.CreateShortcut($collision);$c.TargetPath=$desktop;$c.IconLocation="$icone,193";$c.Save()
    $ch=(Get-FileHash -LiteralPath $collision).Hash
    Assert-Bloqueado {Run-Install} '*Atalho divergente*'
    Assert-FileHash $path $hash;Assert-FileHash $collision $ch
    [IO.File]::Delete($collision)
    Run-Install;Assert-FileHash $path $hash
}
Case 'sessao atual bloqueia distribuicao' {
    New-System AFM
    $lock=Join-Path $destino 'ccp_troca_arq_distribuicao.lock'
    $h=[IO.File]::Open($lock,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::ReadWrite)
    try{Assert-Bloqueado {Run-Install} '*lock*'}finally{$h.Dispose()}
}
Case 'sessao legada bloqueia atualizacao' {
    New-System AFM;Run-Install
    foreach($link in Get-ChildItem -LiteralPath $desktop -Filter '*.lnk'){[IO.File]::Delete($link.FullName)}
    $name=Add-Legacy
    $script:legacyProcesses=@([PSCustomObject]@{CommandLine=('powershell -File '+$name);ProcessId=42})
    Assert-Bloqueado {Run-Install} '*gerenciador legado*'
    Assert-FileHash (Join-Path $destino $name) $hashesAnteriores[$name]
}
Case 'lock do sistema configurado nao selecionado impede distribuicao' {
    New-System AFM;Run-Install;New-System SGL;$script:choice='SGL'
    $h=Enter-AmbienteLock $roots.AFM
    try{Assert-Bloqueado {Run-Install} '*troca_execucao.lock*'}finally{$h.Dispose()}
    Assert-Test ((Get-Entry (Join-Path $roots.SGL 'ARQ')).LinkType -ne 'Junction') 'SGL mudou antes da guarda'
}
Case 'falha parcial mantem journal compartilhado, por raiz e contingencia' {
    New-System AFM;New-System SGL;$script:choice='AMBOS'
    function Publish-OfficialShortcut {throw 'FALHA SINTETICA DE ATALHO'}
    Assert-Bloqueado {Run-Install} '*FALHA SINTETICA*'
    Assert-Test ([IO.File]::Exists((Join-Path $destino 'ccp_troca_arq_distribuicao_pendente.txt'))) 'Journal compartilhado ausente'
    foreach($id in @('AFM','SGL')){
        Assert-Test ([IO.File]::Exists((Join-Path $roots[$id] 'TROCA_ARQ\CONFIG\instalacao_pendente.txt'))) 'Journal local ausente'
    }
    Assert-Bloqueado {Run-Install} '*Distribuicao pendente*'
}
Case 'manifesto e referencias internas com nomes definitivos' {
    Assert-Test ($hashes.Count -eq 4 -and $arquivos.Count -eq 3) 'Manifesto errado'
    & (Join-Path $PSScriptRoot 'Test-Integridade.ps1') -PackagePath $package
    $body=[IO.File]::ReadAllText((Join-Path $package $gerenciador))
    foreach($name in @($contexto,$resolvedor)){Assert-Test ($body.Contains($name)) 'Dependencia nao referenciada'}
    [IO.File]::AppendAllText((Join-Path $package $contexto),'ALTERADO')
    Assert-Bloqueado {Get-PackageHashes $package} '*SHA256 divergente*'
}
Case 'entrada renomeada abre e o journal de distribuicao impede nova sessao' {
    New-System SGL
    Run-Install
    $installed=Join-Path $destino $gerenciador
    $exe=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $output=& $exe -NoProfile -ExecutionPolicy Bypass -File $installed -Sistema SGL -BasePath $roots.SGL -SemMenu -Ascii
    Assert-Test ($LASTEXITCODE -eq 0 -and ($output | Out-String) -like '*SGL-3000*') 'Gerenciador renomeado nao iniciou'
    Write-InstallPending (Join-Path $destino 'ccp_troca_arq_distribuicao_pendente.txt') 'FALHA SINTETICA'
    $prev=$ErrorActionPreference
    try {
        $ErrorActionPreference='Continue'
        $output=& $exe -NoProfile -ExecutionPolicy Bypass -File $installed -Sistema SGL -BasePath $roots.SGL -SemMenu -Ascii 2>&1
        $exitCode=$LASTEXITCODE
    } finally {$ErrorActionPreference=$prev}
    Assert-Test ($exitCode -ne 0 -and ($output | Out-String) -like '*Distribuicao compartilhada pendente*') 'Sessao abriu durante pendencia'
}
