# CCP - Instalador da TROCA_LOJAS v2.2.1
# Instalador v1.2.1 - instalacao, atualizacao verificada e reinstalacao
# Windows PowerShell 5.1
[CmdletBinding()]
param([switch]$HabilitarTroca = $true, [switch]$HabilitarCadastroAutomatico = $true)
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
$destino = 'C:\TOOLSCCP\TROCA_LOJAS'
$gerenciador = 'CCP_TROCA_ARQ_AFM3000_Gerenciador_v2.2.1.ps1'
$resolvedor = 'CCP_TROCA_ARQ_AFM3000_ResolverPasta_INI_F_v0.1.ps1'
$arquivos = @($gerenciador, $resolvedor)
$hashes = @{
    'CCP_TROCA_ARQ_AFM3000_Gerenciador_v2.2.1.ps1' = '5E1987ABE17BE5BB83F221D5A7D9954744B4C88CE24633F094EB2D008AAE274D'
    'CCP_TROCA_ARQ_AFM3000_ResolverPasta_INI_F_v0.1.ps1' = '536FE5D4B1098450E5BBE99FE0D5F2DF10CB2673AE01413E0ECE38EED65EADFC'
}
$gerenciadorAnterior = 'CCP_TROCA_ARQ_AFM3000_Gerenciador_v2.1.ps1'
$hashAnterior = 'E1FD951602D1EF862BAA1E35287E711E8A299547892182012315A6B74595FBD0'
$hashesAnteriores = @{
    'CCP_TROCA_ARQ_AFM3000_Gerenciador_v2.1.ps1' = 'E1FD951602D1EF862BAA1E35287E711E8A299547892182012315A6B74595FBD0'
    'CCP_TROCA_ARQ_AFM3000_Gerenciador_v2.2.ps1' = 'AB53261E4539A7E3C1EB99591B4ABE547D49D755B2FDF340DF7A807FCD8DD9FA'
}
$afm = 'C:\AFM-3000'
function Read-LojaMap {
    param([Parameter(Mandatory=$true)][string]$MapPath)

    if (-not (Test-Path -LiteralPath $MapPath -PathType Leaf)) {
        throw "Mapa de lojas nao encontrado: $MapPath"
    }
    $lines = [System.IO.File]::ReadAllLines($MapPath)
    if ($lines.Count -lt 1) { throw 'lojas_map.csv esta vazio.' }
    $header = $lines[0].TrimStart([char]0xFEFF).Trim()
    if ($header -cne 'LOJA,CNPJ,NOME') {
        throw 'Cabecalho inesperado em lojas_map.csv. Esperado: LOJA,CNPJ,NOME.'
    }

    $records = @(Import-Csv -LiteralPath $MapPath -Encoding UTF8 -Delimiter ',')
    $seenLoja = @{}
    $seenCnpj = @{}
    $result = @()
    foreach ($r in $records) {
        $numero = ([string]$r.LOJA).Trim()
        $cnpj = ([string]$r.CNPJ).Trim()
        $nome = ([string]$r.NOME).Trim()

        if ($numero -notmatch '^[0-9]{2}$') {
            throw "Numero LOJA invalido no mapa: '$numero' (esperado: 2 digitos)."
        }
        if ($cnpj -notmatch '^[0-9]{14}$') {
            throw "CNPJ invalido no mapa: '$cnpj' (esperado: 14 digitos)."
        }
        if ([string]::IsNullOrWhiteSpace($nome)) {
            throw "Nome vazio para a loja $numero."
        }
        if ($seenLoja.ContainsKey($numero)) {
            throw "Numero LOJA duplicado no mapa: $numero."
        }
        if ($seenCnpj.ContainsKey($cnpj)) {
            throw "CNPJ duplicado no mapa: $cnpj."
        }
        $seenLoja[$numero] = $true
        $seenCnpj[$cnpj] = $true
        $result += [PSCustomObject]@{ LOJA=$numero; CNPJ=$cnpj; NOME=$nome }
    }
    return @($result)
}
function Assert-INI-ArquivoNormal {
    param([Parameter(Mandatory = $true)][string]$Path)

    if (-not [System.IO.File]::Exists($Path)) { throw "Arquivo nao encontrado: $Path" }
    $item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
    if (($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw "Arquivo link/reparse point bloqueado: $Path"
    }
    if ($item.Length -gt 2097152) {
        throw "INI maior que 2 MiB; verificacao manual necessaria: $Path"
    }
}
function Read-INI-Bytes {
    param([Parameter(Mandatory = $true)][string]$Path)
    Assert-INI-ArquivoNormal -Path $Path
    $bytes = [System.IO.File]::ReadAllBytes($Path)

    if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and
        $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) {
        $utf8 = [System.Text.UTF8Encoding]::new($false, $true)
        return $utf8.GetString($bytes, 3, $bytes.Length - 3)
    }
    if ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE) {
        return [System.Text.Encoding]::Unicode.GetString($bytes, 2, $bytes.Length - 2)
    }
    if ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFE -and $bytes[1] -eq 0xFF) {
        return [System.Text.Encoding]::BigEndianUnicode.GetString($bytes, 2, $bytes.Length - 2)
    }
    if ($bytes.Length -ge 4 -and $bytes[0] -eq 0x00 -and $bytes[1] -eq 0x00 -and
        $bytes[2] -eq 0xFE -and $bytes[3] -eq 0xFF) {
        throw 'Codificacao UTF-32 nao suportada neste teste.'
    }

    $strictUtf8 = [System.Text.UTF8Encoding]::new($false, $true)
    try { return $strictUtf8.GetString($bytes) }
    catch [System.Text.DecoderFallbackException] {
        # Windows PowerShell 5.1: usa a pagina de codigo ANSI do Windows.
        return [System.Text.Encoding]::Default.GetString($bytes)
    }
}
function Read-INI-Empresa {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [string]$CnpjPasta = ''
    )
    $texto = Read-INI-Bytes -Path $Path
    $secao = ''
    $valores = @{}
    foreach ($linha in ($texto -split '\r\n|\n|\r')) {
        if ($linha -match '^\s*\[([^\]]+)\]\s*$') {
            $secao = $matches[1].Trim()
            continue
        }
        if ($secao -ine 'Empresa') { continue }
        if ($linha -match '^\s*([^=;#\s]+)\s*=(.*)$') {
            $chave = $matches[1].Trim()
            $valorLido = $matches[2].Trim()
        }
        else { continue }
        if ($chave -ine 'NomeLoja' -and $chave -ine 'CNPJ') { continue }
        if ($valores.ContainsKey($chave)) { throw "Campo duplicado em [Empresa]: $chave" }
        $valores[$chave] = $valorLido
    }
    if (-not $valores.ContainsKey('NomeLoja') -or -not $valores.ContainsKey('CNPJ')) {
        throw 'INI nao contem NomeLoja e CNPJ na secao [Empresa].'
    }
    $nome = [string]$valores['NomeLoja']
    $cnpjInformado = ([string]$valores['CNPJ']) -replace '[\.\-/\s]', ''
    if ($nome.Length -lt 2 -or $nome.Length -gt 80 -or
        $nome -match '[,\r\n"\x00-\x1F]' -or $nome -match '^[=+@-]') {
        throw 'NomeLoja nao atende ao formato aceito pelo cadastro atual.'
    }
    $cnpj = ConvertTo-CNPJLogicoINI-F -Valor $cnpjInformado
    # A importacao I passa o nome da pasta para validar a correspondencia.
    # A opcao A le um ARQ solto, que ainda nao possui pasta CNPJ.
    if (-not [string]::IsNullOrWhiteSpace($CnpjPasta)) {
        $pastaLogica = ConvertTo-CNPJLogicoINI-F -Valor $CnpjPasta
        if ($cnpj -cne $pastaLogica) {
            throw "CNPJ do INI nao corresponde a pasta fisica ($CnpjPasta). Cadastro bloqueado."
        }
    }
    return [PSCustomObject]@{
        NomeLoja=$nome; CNPJ=$cnpj; CNPJInformado=$cnpjInformado
    }
}
function Test-ExclusiveAccess {
    param([Parameter(Mandatory=$true)][string]$DirectoryPath, [switch]$IgnorarABCFarma)
    # Leitura exclusiva de todos os arquivos, sem escrever bytes.
    # Evita percorrer links internos e diretórios inesperados.
    $queue = New-Object 'System.Collections.Generic.Queue[string]'
    $queue.Enqueue($DirectoryPath)
    $total = 0
    while ($queue.Count -gt 0) {
        $folderPath = $queue.Dequeue()
        foreach ($entry in @(Get-ChildItem -LiteralPath $folderPath -Force -ErrorAction Stop)) {
            if (($entry.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
                throw ('Link/reparse point encontrado na base: ' + $entry.FullName)
            }
            if ($entry.PSIsContainer) {
                $queue.Enqueue($entry.FullName)
                continue
            }
            if ($IgnorarABCFarma -and $entry.Name -ieq "ABCFARMA.DAT") {
                Write-Host ("  EXCECAO : acesso exclusivo dispensado: " + $entry.FullName) -ForegroundColor Yellow
                continue
            }
            $stream = $null
            try {
                $stream = [System.IO.File]::Open($entry.FullName,
                    [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read,
                    [System.IO.FileShare]::None)
                $total++
            }
            catch {
                throw ('Arquivo indisponivel para leitura exclusiva: ' + $entry.FullName +
                    ' | ' + $_.Exception.Message)
            }
            finally { if ($null -ne $stream) { $stream.Dispose() } }
        }
    }
    return $total
}

function Get-Entry([string]$Path) {
    $parent = [IO.Path]::GetDirectoryName($Path)
    if (-not [IO.Directory]::Exists($parent)) { return $null }
    Get-ChildItem -LiteralPath $parent -Force | Where-Object { $_.Name -ieq [IO.Path]::GetFileName($Path) }
}
function Assert-Physical([string]$Path, [bool]$Directory = $true) {
    $i = Get-Entry $Path
    if ($null -eq $i -or $i.PSIsContainer -ne $Directory -or ($i.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "Caminho fisico invalido: $Path" }
}
function Assert-AfmClosed {
    foreach ($proc in @(Get-CimInstance Win32_Process -Filter "Name='GERENCIA.EXE' OR Name='BOCA.EXE'" -ErrorAction Stop)) {
        if (-not $proc.ExecutablePath) { throw "Nao foi possivel verificar caminho do processo $($proc.Name), PID $($proc.ProcessId)." }
        if ($proc.ExecutablePath -ieq (Join-Path $afm $proc.Name)) { throw "AFM em execucao: $($proc.ExecutablePath). Feche antes de continuar." }
    }
}
function Assert-Junction([string]$Path,[string]$Target) {
    $i = Get-Entry $Path
    if ($null -eq $i -or $i.LinkType -ne 'Junction' -or @($i.Target).Count -ne 1 -or [string]$i.Target -ine $Target) { throw "Junction inesperado: $Path" }
    Assert-Physical $Target
}
function Write-InstallLog([string]$Message) {
    Add-Content -LiteralPath $installLog -Value (('{0:yyyy-MM-dd HH:mm:ss} {1}' -f (Get-Date),$Message)) -Encoding UTF8 -ErrorAction Stop
    Write-Host $Message
}
function New-PhysicalDir([string]$Path) {
    if ($null -eq (Get-Entry $Path)) { New-Item -ItemType Directory -Path $Path -ErrorAction Stop | Out-Null }
    Assert-Physical $Path
}
function Assert-PhysicalChain([string]$Path) {
    $cursor = [IO.DirectoryInfo]::new([IO.Path]::GetFullPath($Path))
    while ($null -ne $cursor) {
        if ($null -ne (Get-Entry $cursor.FullName)) { Assert-Physical $cursor.FullName }
        $cursor = $cursor.Parent
    }
}
function Assert-FileHash([string]$Path,[string]$Expected) {
    Assert-PhysicalChain ([IO.Path]::GetDirectoryName($Path))
    Assert-Physical $Path $false
    if ((Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -cne $Expected) { throw "SHA256 divergente: $Path" }
}
function Get-ManagerArguments([string]$Name,[bool]$Troca,[bool]$Cadastro) {
    $argsText = '-NoProfile -ExecutionPolicy Bypass -File "' + (Join-Path $destino $Name) + '"'
    if ($Troca) { $argsText += ' -HabilitarTroca' }
    if ($Cadastro) { $argsText += ' -HabilitarCadastroAutomatico' }
    return $argsText
}
function Get-ClientsShortcutPlan([string]$ShortcutPath,[object]$Shell) {
    Assert-PhysicalChain ([IO.Path]::GetDirectoryName($ShortcutPath))
    $target = [IO.Path]::GetFullPath((Join-Path $afm 'ARQ-CLIENTES')).TrimEnd('\')
    $icon = '%SystemRoot%\System32\shell32.dll,194'
    $hash = ''
    if ($null -ne (Get-Entry $ShortcutPath)) {
        Assert-Physical $ShortcutPath $false
        $hash = (Get-FileHash -LiteralPath $ShortcutPath -Algorithm SHA256).Hash
        $link = $Shell.CreateShortcut($ShortcutPath)
        $actualTarget = [IO.Path]::GetFullPath([Environment]::ExpandEnvironmentVariables($link.TargetPath)).TrimEnd('\')
        $actualIcon = [Environment]::ExpandEnvironmentVariables($link.IconLocation)
        if ($actualTarget -ine $target -or $link.Arguments -cne '' -or $actualIcon -ine [Environment]::ExpandEnvironmentVariables($icon)) {
            throw 'Atalho ARQ CLIENTES divergente. Preserve o existente; nenhuma sobrescrita automatica autorizada.'
        }
        Assert-FileHash $ShortcutPath $hash
    }
    return [PSCustomObject]@{ Path=$ShortcutPath; Target=$target; Icon=$icon; ShortcutHash=$hash }
}
function Publish-ClientsShortcut([object]$Shell,[object]$Plan) {
    Assert-PhysicalChain $Plan.Target
    Assert-Physical $Plan.Target
    $current=Get-ClientsShortcutPlan $Plan.Path $Shell
    if ($current.ShortcutHash -cne $Plan.ShortcutHash -or $current.Target -ine $Plan.Target) { throw 'Atalho ARQ CLIENTES mudou apos a previa.' }
    # Atalho compativel e mantido byte a byte, inclusive propriedades adicionais.
    if ($Plan.ShortcutHash -ne '') { return }
    $temp=Join-Path (Split-Path -Parent $Plan.Path) ('CCP_ARQ_CLIENTES_' + [Guid]::NewGuid().ToString('N') + '.lnk')
    try {
        if ($null -ne (Get-Entry $temp)) { throw 'Temporario de atalho ocupado.' }
        $link=$Shell.CreateShortcut($temp)
        $link.TargetPath=$Plan.Target + '\'
        $link.Arguments=''
        $link.WorkingDirectory=$Plan.Target
        $link.IconLocation=$Plan.Icon
        $link.Description='ARQ CLIENTES - AFM-3000'
        $link.Save()
        $prepared=Get-ClientsShortcutPlan $temp $Shell
        # Move sem sobrescrita: um atalho surgido concorrentemente permanece intacto.
        [IO.File]::Move($temp,$Plan.Path)
        $published=Get-ClientsShortcutPlan $Plan.Path $Shell
        if ($published.ShortcutHash -cne $prepared.ShortcutHash) { throw 'Atalho ARQ CLIENTES publicado divergente.' }
    } finally { if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) } }
}

function Get-DistributionPlan([string]$PackagePath,[string]$ShortcutPath,[object]$Shell) {
    Assert-PhysicalChain $PackagePath
    Assert-PhysicalChain $destino
    foreach ($name in $arquivos) { Assert-FileHash (Join-Path $PackagePath $name) $hashes[$name] }
    $previousNames = @()
    foreach ($name in @($hashesAnteriores.Keys | Sort-Object)) {
        $oldPath = Join-Path $destino $name
        if ($null -ne (Get-Entry $oldPath)) {
            Assert-FileHash $oldPath $hashesAnteriores[$name]
            $previousNames += $name
        }
    }
    $newPath = Join-Path $destino $gerenciador
    $resolverPath = Join-Path $destino $resolvedor
    $hasOld = ($previousNames.Count -gt 0)
    $hasNew = $null -ne (Get-Entry $newPath)
    if ($hasNew) { Assert-FileHash $newPath $hashes[$gerenciador] }
    if ($null -ne (Get-Entry $resolverPath)) { Assert-FileHash $resolverPath $hashes[$resolvedor] }
    elseif ($hasOld -or $hasNew) { throw 'Instalacao parcial: resolvedor ausente.' }
    $mode = if ($hasOld) { 'ATUALIZAR' } elseif ($hasNew) { 'REINSTALAR' } else { 'INSTALAR' }
    $argsText = Get-ManagerArguments $gerenciador ([bool]$HabilitarTroca) ([bool]$HabilitarCadastroAutomatico)
    $shortcutHash = ''
    Assert-PhysicalChain ([IO.Path]::GetDirectoryName($ShortcutPath))
    if ($null -ne (Get-Entry $ShortcutPath)) {
        Assert-Physical $ShortcutPath $false
        $shortcutHash = (Get-FileHash -LiteralPath $ShortcutPath -Algorithm SHA256).Hash
        $link = $Shell.CreateShortcut($ShortcutPath)
        if ($link.TargetPath -ine $powershell -or $link.WorkingDirectory -ine $destino -or $link.IconLocation -ine "$icone,46") {
            throw 'Atalho divergente. Nenhuma alteracao automatica autorizada.'
        }
        $recognized = $false
        foreach ($name in @($previousNames) + @($gerenciador)) {
            if ($name -ceq $gerenciador -and -not $hasNew) { continue }
            foreach ($trocaSwitch in @($false,$true)) { foreach ($cadastroSwitch in @($false,$true)) {
                if ($link.Arguments -ceq (Get-ManagerArguments $name $trocaSwitch $cadastroSwitch)) {
                    # Preserva a configuracao do atalho existente, inclusive switches desabilitados.
                    $argsText = Get-ManagerArguments $gerenciador $trocaSwitch $cadastroSwitch
                    $recognized = $true
                }
            } }
        }
        if (-not $recognized) { throw 'Argumentos do atalho nao reconhecidos. Preserve e acione suporte.' }
    }
    return [PSCustomObject]@{ Mode=$mode; HasOld=$hasOld; HasNew=$hasNew; Arguments=$argsText; ShortcutHash=$shortcutHash; PreviousNames=@($previousNames); ClientsShortcut=(Get-ClientsShortcutPlan (Join-Path (Split-Path -Parent $ShortcutPath) 'ARQ CLIENTES.lnk') $Shell) }
}
function Assert-ManagerClosed {
    foreach ($proc in @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe' OR Name='pwsh.exe'" -ErrorAction Stop)) {
        foreach ($name in @($hashesAnteriores.Keys) + @($gerenciador)) {
            if ($proc.CommandLine -and $proc.CommandLine.IndexOf((Join-Path $destino $name),[StringComparison]::OrdinalIgnoreCase) -ge 0) {
                throw "Feche o gerenciador instalado antes de continuar (PID $($proc.ProcessId))."
            }
        }
    }
}
function Test-MissingLoja([string]$Cnpj,[string]$Clients) {
    $candidates = @(Get-ChildItem -LiteralPath $Clients -Directory -Force | Where-Object { $_.Name -cmatch '^[0-9]{11,14}$' -and $_.Name.PadLeft(14,'0') -ceq $Cnpj })
    if ($candidates.Count -eq 0) { return $true }
    if ($candidates.Count -ne 1) { return $false }
    Assert-Physical $candidates[0].FullName
    return ($null -eq (Get-Entry (Join-Path $candidates[0].FullName 'ARQ')))
}
function Publish-DistributionFile([string]$Source,[string]$Target,[string]$Expected) {
    Assert-FileHash $Source $Expected
    if ($null -ne (Get-Entry $Target)) { Assert-FileHash $Target $Expected; return }
    $temp = $Target + '.tmp_' + [Guid]::NewGuid().ToString('N')
    try {
        [IO.File]::Copy($Source,$temp,$false)
        Assert-FileHash $temp $Expected
        [IO.File]::Move($temp,$Target)
        Assert-FileHash $Target $Expected
    } finally { if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) } }
}
function Publish-ManagerShortcut([string]$ShortcutPath,[object]$Shell,[object]$Plan) {
    $temp = Join-Path (Split-Path -Parent $ShortcutPath) ('CCP_TROCA_' + [Guid]::NewGuid().ToString('N') + '.lnk')
    $previous = $temp + '.anterior'
    try {
        if ($Plan.ShortcutHash -ne '') {
            Assert-FileHash $ShortcutPath $Plan.ShortcutHash
            [IO.File]::Copy($ShortcutPath,$temp,$false)
        }
        if ($Plan.ShortcutHash -ne '' -and $Shell.CreateShortcut($ShortcutPath).Arguments -ceq $Plan.Arguments) { return }
        $link = $Shell.CreateShortcut($temp)
        if ($Plan.ShortcutHash -eq '') {
            $link.TargetPath=$powershell; $link.WorkingDirectory=$destino; $link.IconLocation="$icone,46"
            $link.WindowStyle=1; $link.Description='CCP - Gerenciador de lojas AFM-3000'
        }
        $link.Arguments=$Plan.Arguments
        $link.Save()
        $check=$Shell.CreateShortcut($temp)
        if ($check.TargetPath -ine $powershell -or $check.Arguments -cne $Plan.Arguments -or $check.WorkingDirectory -ine $destino -or $check.IconLocation -ine "$icone,46") { throw 'Falha ao preparar atalho.' }
        if ($Plan.ShortcutHash -ne '') {
            Assert-FileHash $ShortcutPath $Plan.ShortcutHash
            [IO.File]::Replace($temp,$ShortcutPath,$previous)
        } else { [IO.File]::Move($temp,$ShortcutPath) }
        $check=$Shell.CreateShortcut($ShortcutPath)
        if ($check.Arguments -cne $Plan.Arguments) { throw 'Atalho publicado divergente.' }
    } finally {
        foreach ($path in @($temp,$previous)) { if ([IO.File]::Exists($path)) { [IO.File]::Delete($path) } }
    }
}
function Install-Distribution([string]$PackagePath,[string]$ShortcutPath,[object]$Shell,[object]$ExpectedPlan) {
    # Executada exclusivamente pelo callback de Initialize-Afm, sob lock compartilhado.
    Assert-NoPending
    Assert-AfmClosed
    Assert-ManagerClosed
    $plan=Get-DistributionPlan $PackagePath $ShortcutPath $Shell
    if ($plan.Mode -cne $ExpectedPlan.Mode -or $plan.ShortcutHash -cne $ExpectedPlan.ShortcutHash -or $plan.Arguments -cne $ExpectedPlan.Arguments -or
        ($plan.PreviousNames -join '|') -cne ($ExpectedPlan.PreviousNames -join '|') -or
        $plan.ClientsShortcut.ShortcutHash -cne $ExpectedPlan.ClientsShortcut.ShortcutHash) { throw 'Distribuicao mudou apos a previa.' }
    New-PhysicalDir $destino
    $archiveRoot=Join-Path $destino 'CONTINGENCIA'
    New-PhysicalDir $archiveRoot
    $archive=Join-Path $archiveRoot ('v1.2.1_' + (Get-Date -Format 'yyyyMMdd_HHmmss') + '_' + [Guid]::NewGuid().ToString('N'))
    New-PhysicalDir $archive
    foreach ($name in @($plan.PreviousNames) + @($gerenciador,$resolvedor)) {
        $source=Join-Path $destino $name
        if ($null -ne (Get-Entry $source)) {
            $hash=if($hashesAnteriores.ContainsKey($name)){$hashesAnteriores[$name]}else{$hashes[$name]}
            Assert-FileHash $source $hash
            [IO.File]::Copy($source,(Join-Path $archive $name),$false)
            Assert-FileHash (Join-Path $archive $name) $hash
        }
    }
    if ($plan.ShortcutHash -ne '') {
        [IO.File]::Copy($ShortcutPath,(Join-Path $archive 'atalho_anterior.lnk'),$false)
        Assert-FileHash (Join-Path $archive 'atalho_anterior.lnk') $plan.ShortcutHash
    }
    if ($plan.ClientsShortcut.ShortcutHash -ne '') {
        Assert-FileHash $plan.ClientsShortcut.Path $plan.ClientsShortcut.ShortcutHash
        [IO.File]::Copy($plan.ClientsShortcut.Path,(Join-Path $archive 'ARQ_CLIENTES_anterior.lnk'),$false)
        Assert-FileHash (Join-Path $archive 'ARQ_CLIENTES_anterior.lnk') $plan.ClientsShortcut.ShortcutHash
    }
    $record=[PSCustomObject]@{ VERSAO='1.2.1'; INICIO=(Get-Date -Format s); MODO=$plan.Mode; CONTINGENCIA=$archive; ATALHO=$ShortcutPath; ARGUMENTOS=$plan.Arguments; ATALHO_CLIENTES=$plan.ClientsShortcut.Path; DESTINO_CLIENTES=$plan.ClientsShortcut.Target }
    $text=($record | ConvertTo-Json)+"`r`n"
    [IO.File]::WriteAllText((Join-Path $archive 'distribuicao.json'),$text,(New-Object Text.UTF8Encoding($false)))
    $stream=$null
    try {
        $stream=[IO.File]::Open($installPending,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
        $bytes=(New-Object Text.UTF8Encoding($false)).GetBytes($text)
        $stream.Write($bytes,0,$bytes.Length); $stream.Flush($true); $stream.Dispose(); $stream=$null
        $stream=[IO.File]::Open($pending,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
        $bytes=[Text.Encoding]::UTF8.GetBytes('INSTALACAO_DISTRIBUICAO_PENDENTE')
        $stream.Write($bytes,0,$bytes.Length); $stream.Flush($true); $stream.Dispose(); $stream=$null
        Write-InstallLog ('Distribuicao iniciada: ' + $plan.Mode + ' | CONTINGENCIA=' + $archive)
        foreach($name in $arquivos){ Publish-DistributionFile (Join-Path $PackagePath $name) (Join-Path $destino $name) $hashes[$name] }
        Publish-ManagerShortcut $ShortcutPath $Shell $plan
        Publish-ClientsShortcut $Shell $plan.ClientsShortcut
        foreach($name in $arquivos){ Assert-FileHash (Join-Path $destino $name) $hashes[$name] }
        foreach($name in $plan.PreviousNames){
            Assert-FileHash (Join-Path $archive $name) $hashesAnteriores[$name]
            Assert-FileHash (Join-Path $destino $name) $hashesAnteriores[$name]
            [IO.File]::Delete((Join-Path $destino $name))
        }
        Write-InstallLog ('Distribuicao concluida: gerenciador v2.2.1 / instalador v1.2.1 | CONTINGENCIA=' + $archive)
        [IO.File]::Delete($installPending)
        [IO.File]::Delete($pending)
    } catch {
        Write-Host ('Distribuicao incompleta. Preserve pendencias e contingencia: ' + $archive) -ForegroundColor Red
        throw
    } finally { if($null -ne $stream){$stream.Dispose()} }
}

function Assert-NoPending {
    foreach ($p in @($pending,$installPending,(Join-Path (Split-Path -Parent $pending) 'exclusao_pendente.txt'))) { if ($null -ne (Get-Entry $p)) { throw "Pendencia existente: $p. Acione o suporte." } }
    if (@(Get-ChildItem -LiteralPath $afm -Force | Where-Object { $_.Name -like '_CCP_TROCA_*' }).Count -gt 0) { throw 'Links auxiliares existentes. Conferencia manual necessaria.' }
    $clientes=Join-Path $afm 'ARQ-CLIENTES'
    if ($null -ne (Get-Entry $clientes)) {
        Assert-Physical $clientes
        if (@(Get-ChildItem -LiteralPath $clientes -Force | Where-Object { $_.Name -like '_CCP_EXCLUSAO_*' }).Count -gt 0) { throw 'Temporario de exclusao existente. Use V e acione suporte.' }
    }
}
function Initialize-Afm {
    param([scriptblock]$Distribute)
    Assert-Physical $afm
    if (([IO.DriveInfo]::new('C:\')).DriveFormat -ne 'NTFS') { throw 'Unidade C: deve usar NTFS.' }
    foreach ($exe in @('GERENCIA.EXE','BOCA.EXE')) { Assert-Physical (Join-Path $afm $exe) $false }
    Assert-AfmClosed
    $arq = Join-Path $afm 'ARQ'
    $clients = Join-Path $afm 'ARQ-CLIENTES'
    $troca = Join-Path $afm 'TROCA_ARQ'
    $config = Join-Path $troca 'CONFIG'
    $logs = Join-Path $troca 'LOGS'
    $map = Join-Path $troca 'lojas_map.csv'
    $flag = Join-Path $config 'initialized.flag'
    $pending = Join-Path $config 'troca_pendente.txt'
    $installPending = Join-Path $config 'instalacao_pendente.txt'
    $lockPath = Join-Path $config 'troca_execucao.lock'
    $current = Get-Entry $arq
    if ($null -eq $current -or -not $current.PSIsContainer) { throw 'ARQ ausente ou invalido. Nenhuma migracao autorizada.' }
    foreach ($dir in @($clients,$troca,$config,$logs)) { if ($null -ne (Get-Entry $dir)) { Assert-Physical $dir } }
    Assert-NoPending
    $existing = ($current.LinkType -eq 'Junction')
    if ($existing) {
        foreach ($dir in @($clients,$troca,$config,$logs)) { Assert-Physical $dir }
        Assert-Physical $flag $false
        Assert-Physical $map $false
    } else {
        Assert-Physical $arq
        foreach ($p in @($map,$flag)) { if ($null -ne (Get-Entry $p)) { throw "Instalacao parcial: $p" } }
        if ((Test-Path -LiteralPath $clients) -and @(Get-ChildItem -LiteralPath $clients -Force).Count -ne 0) { throw 'ARQ-CLIENTES nao vazio em instalacao nova. Conferencia manual necessaria.' }
        if (Test-Path -LiteralPath $troca) {
            if (@(Get-ChildItem -LiteralPath $troca -Force | Where-Object { $_.Name -notin @('CONFIG','LOGS') }).Count) { throw 'TROCA_ARQ contem dados preexistentes.' }
        }
        if (Test-Path -LiteralPath $config) {
            if (@(Get-ChildItem -LiteralPath $config -Force | Where-Object { $_.Name -ne 'troca_execucao.lock' }).Count) { throw 'CONFIG contem dados preexistentes.' }
        }
        $ini = Join-Path $arq 'CCPinfo.ini'
        $org = Join-Path $arq 'CCPinfo-ORG.ini'
        $identity = Read-INI-Empresa -Path $ini
        if ($null -ne (Get-Entry $org)) {
            $oldIdentity = Read-INI-Empresa -Path $org
            if ($oldIdentity.CNPJ -ne $identity.CNPJ) { throw 'CNPJ divergente entre INIs.' }
        }
        $iniHash = (Get-FileHash -LiteralPath $ini -Algorithm SHA256).Hash
        $targetParent = Join-Path $clients $identity.CNPJ
        $target = Join-Path $targetParent 'ARQ'
        Write-Host "Cliente: $($identity.NomeLoja) | CNPJ: $($identity.CNPJ)"
        Write-Host "Migracao: $arq -> $target"
        Write-Host 'Confirme backup externo da ARQ e ausencia de usuarios. Nenhum processo sera encerrado.' -ForegroundColor Yellow
        if ((Read-Host 'Digite INSTALAR para autorizar a migracao') -cne 'INSTALAR') { throw 'Instalacao cancelada pelo operador.' }
        Assert-AfmClosed
        $null = Test-ExclusiveAccess -DirectoryPath $arq
        foreach ($dir in @($clients,$troca,$config,$logs)) { New-PhysicalDir $dir }
    }
    if ($null -ne (Get-Entry $lockPath)) { Assert-Physical $lockPath $false }
    $lock = [IO.File]::Open($lockPath,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
    try {
        Assert-NoPending
        Assert-AfmClosed
        $installLog = Join-Path $logs ('Instalacao_' + [Guid]::NewGuid().ToString('N') + '.log')
        Write-InstallLog 'Inicio da validacao AFM.'
        if ($existing) {
            $rows = @(Read-LojaMap -MapPath $map)
            if ($rows.Count -eq 0) { throw 'Mapa sem lojas.' }
            $current=Get-Entry $arq
            $activeCount = 0
            foreach ($row in $rows) {
                try { $r = Resolve-PastaFisicaINI-F -Base $afm -Identificador $row.CNPJ }
                catch {
                    if (Test-MissingLoja $row.CNPJ $clients) { Write-InstallLog ('Loja nao ativa com base ausente preservada: ' + $row.LOJA); continue }
                    throw
                }
                if ([string]$current.Target -ieq $r.PastaArq) { Assert-Junction $arq $r.PastaArq; $activeCount++ }
            }
            if ($activeCount -ne 1) { throw 'Junction nao corresponde a uma unica loja cadastrada.' }
            Write-InstallLog 'Ambiente existente validado. Bases, CSV e Junction preservados.'
            if ($null -ne $Distribute) { & $Distribute }
            return
        }
        Assert-Physical $arq
        foreach ($p in @($map,$flag,$targetParent)) { if ($null -ne (Get-Entry $p)) { throw "Caminho surgiu durante validacao: $p" } }
        if (@(Get-ChildItem -LiteralPath $clients -Force).Count) { throw 'ARQ-CLIENTES mudou durante validacao.' }
        if ((Get-FileHash -LiteralPath $ini -Algorithm SHA256).Hash -ne $iniHash) { throw 'INI mudou durante validacao.' }
        $null = Test-ExclusiveAccess -DirectoryPath $arq
        Assert-AfmClosed
        $madeMap = $false; $madeFlag = $false; $moved = $false; $madeLink = $false; $madeParent = $false
        # Journal is written before moving any base; standard pending blocks manager operations.
        [IO.File]::WriteAllText($installPending,"ORIGEM=$arq`r`nDESTINO=$target`r`nINICIO=$(Get-Date -Format s)")
        [IO.File]::WriteAllText($pending,'INSTALACAO_INICIAL_PENDENTE')
        try {
            New-Item -ItemType Directory -Path $targetParent -ErrorAction Stop | Out-Null
            $madeParent = $true
            if ($null -eq (Get-Entry $org)) {
                [IO.File]::Copy($ini,$org,$false)
                if ((Get-FileHash -LiteralPath $org -Algorithm SHA256).Hash -ne $iniHash) { throw 'Falha na copia do INI original.' }
            } else {
                if ((Read-INI-Empresa -Path $org).CNPJ -ne $identity.CNPJ) { throw 'INI preservado divergente.' }
            }
            Assert-AfmClosed
            [IO.Directory]::Move($arq,$target); $moved = $true
            Write-InstallLog "ARQ original movida para $target"
            New-Item -ItemType Junction -Path $arq -Target $target -ErrorAction Stop | Out-Null
            $madeLink = $true
            Assert-Junction $arq $target
            $csv = "LOJA,CNPJ,NOME`r`n01,$($identity.CNPJ),$($identity.NomeLoja)`r`n"
            $stream = [IO.File]::Open($map,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
            $madeMap = $true
            try { [byte[]]$bytes = [Text.Encoding]::UTF8.GetPreamble() + [Text.Encoding]::UTF8.GetBytes($csv); $stream.Write($bytes,0,$bytes.Length) } finally { $stream.Dispose() }
            $rows = @(Read-LojaMap -MapPath $map)
            $r = Resolve-PastaFisicaINI-F -Base $afm -Identificador $identity.CNPJ
            if ($rows.Count -ne 1 -or $rows[0].CNPJ -ne $identity.CNPJ -or $r.PastaArq -ine $target) { throw 'Validacao do cadastro inicial falhou.' }
            if ((Get-FileHash -LiteralPath (Join-Path $target 'CCPinfo.ini') -Algorithm SHA256).Hash -ne $iniHash) { throw 'INI original alterado.' }
            $f = [IO.File]::Open($flag,[IO.FileMode]::CreateNew); $madeFlag = $true; $f.Dispose()
            Write-InstallLog 'Migracao inicial validada; LOJA 01 cadastrada.'
            [IO.File]::Delete($installPending)
            [IO.File]::Delete($pending)
        } catch {
            $failure = $_.Exception.Message
            try {
                Assert-AfmClosed
                if ($madeLink) { Assert-Junction $arq $target; [IO.Directory]::Delete($arq,$false) }
                if ($moved) {
                    if ($null -ne (Get-Entry $arq)) { throw 'ARQ ocupado; restauracao manual necessaria.' }
                    Assert-Physical $target
                    [IO.Directory]::Move($target,$arq)
                }
                Assert-Physical $arq
                if ($madeFlag) { [IO.File]::Delete($flag) }
                if ($madeMap) { [IO.File]::Delete($map) }
                if ($madeParent) { [IO.Directory]::Delete($targetParent,$false) }
                Write-InstallLog "Falha: $failure | ARQ fisica restaurada. INI preservado, se criado, mantido."
                [IO.File]::Delete($installPending); [IO.File]::Delete($pending)
            } catch {
                Write-Host "ROLLBACK INCOMPLETO: $($_.Exception.Message). Preserve registros e bases; acione suporte." -ForegroundColor Red
            }
            throw "Migracao nao concluida: $failure"
        }
        if ($null -ne $Distribute) { & $Distribute }
    } finally { $lock.Dispose() }
}

$mutex=$null; $ownsMutex=$false
try {
    $mutex=[Threading.Mutex]::new($false,'Global\CCP_TROCA_LOJAS_INSTALACAO')
    try { $ownsMutex=$mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $ownsMutex=$true }
    if(-not $ownsMutex){throw 'Outro instalador em execucao.'}
    $desktop=[Environment]::GetFolderPath([Environment+SpecialFolder]::DesktopDirectory)
    Assert-Physical $desktop
    $atalho=Join-Path $desktop 'CCP - Troca de Lojas AFM-3000.lnk'
    $powershell=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $icone=Join-Path $env:SystemRoot 'System32\shell32.dll'
    foreach($path in @($powershell,$icone)){Assert-Physical $path $false}
    $shell=New-Object -ComObject WScript.Shell
    $plan=Get-DistributionPlan $PSScriptRoot $atalho $shell
    Assert-ManagerClosed
    Write-Host ('Modo: ' + $plan.Mode + ' | Gerenciador v2.2.1 / Instalador v1.2.1') -ForegroundColor Cyan
    if($plan.Mode -ceq 'ATUALIZAR'){
        Write-Host 'Bases, CSV, Junction, INIs, logs e configuracao do atalho serao preservados.'
        if((Read-Host 'Digite ATUALIZAR para preservar a versao anterior em contingencia e instalar a v2.2.1') -cne 'ATUALIZAR'){throw 'Atualizacao cancelada.'}
    }
    . (Join-Path $PSScriptRoot $resolvedor) -BasePath $afm -CNPJ '00000000000000' -SomenteFuncoes
    Initialize-Afm -Distribute { Install-Distribution $PSScriptRoot $atalho $shell $plan }
    Write-Host 'Instalacao concluida. Ambiente AFM validado.' -ForegroundColor Green
    Write-Host ('Atalho: ' + $atalho)
    Write-Host ('Atalho: ' + $plan.ClientsShortcut.Path)
} catch {
    Write-Host ('ERRO: ' + $_.Exception.Message) -ForegroundColor Red
    Write-Host 'Instalacao nao concluida. Preserve logs, pendencias e CONTINGENCIA; acione suporte antes de repetir.' -ForegroundColor Yellow
    exit 1
} finally {
    if($null -ne $mutex){if($ownsMutex){$mutex.ReleaseMutex()};$mutex.Dispose()}
}
