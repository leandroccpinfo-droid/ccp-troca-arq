# CCP - Instalador da TROCA_LOJAS v2.1 FINAL
# Instalador v1.1 - provisionamento inicial
# Windows PowerShell 5.1
[CmdletBinding()]
param([switch]$HabilitarTroca = $true, [switch]$HabilitarCadastroAutomatico = $true)
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
$destino = 'C:\TOOLSCCP\TROCA_LOJAS'
$gerenciador = 'CCP_TROCA_ARQ_AFM3000_Gerenciador_v2.1.ps1'
$resolvedor = 'CCP_TROCA_ARQ_AFM3000_ResolverPasta_INI_F_v0.1.ps1'
$arquivos = @($gerenciador, $resolvedor)
$hashes = @{
    'CCP_TROCA_ARQ_AFM3000_Gerenciador_v2.1.ps1' = 'E1FD951602D1EF862BAA1E35287E711E8A299547892182012315A6B74595FBD0'
    'CCP_TROCA_ARQ_AFM3000_ResolverPasta_INI_F_v0.1.ps1' = '536FE5D4B1098450E5BBE99FE0D5F2DF10CB2673AE01413E0ECE38EED65EADFC'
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
function Assert-NoPending {
    foreach ($p in @($pending,$installPending)) { if ($null -ne (Get-Entry $p)) { throw "Pendencia existente: $p. Acione o suporte." } }
    if (@(Get-ChildItem -LiteralPath $afm -Force | Where-Object { $_.Name -like '_CCP_TROCA_*' }).Count -gt 0) { throw 'Links auxiliares existentes. Conferencia manual necessaria.' }
}
function Initialize-Afm {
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
            $activeCount = 0
            foreach ($row in $rows) {
                $r = Resolve-PastaFisicaINI-F -Base $afm -Identificador $row.CNPJ
                if ([string]$current.Target -ieq $r.PastaArq) { Assert-Junction $arq $r.PastaArq; $activeCount++ }
            }
            if ($activeCount -ne 1) { throw 'Junction nao corresponde a uma unica loja cadastrada.' }
            Write-InstallLog 'Ambiente existente validado. Bases, CSV e Junction preservados.'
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
    } finally { $lock.Dispose() }
}

$mutex = $null
$ownsMutex = $false
try {
    $mutex = [System.Threading.Mutex]::new($false, 'Global\CCP_TROCA_LOJAS_INSTALACAO')
    try { $ownsMutex = $mutex.WaitOne(0) } catch [System.Threading.AbandonedMutexException] { $ownsMutex = $true }
    if (-not $ownsMutex) { throw 'Outro instalador em execucao.' }
    foreach ($arquivo in $arquivos) {
        $origem = Join-Path $PSScriptRoot $arquivo
        if (-not (Test-Path -LiteralPath $origem -PathType Leaf)) { throw "Arquivo ausente: $origem" }
        if ((Get-FileHash -LiteralPath $origem -Algorithm SHA256).Hash -ne $hashes[$arquivo]) { throw "SHA256 divergente: $arquivo" }
    }
    foreach ($pasta in @('C:\TOOLSCCP', $destino)) {
        if (Test-Path -LiteralPath $pasta) {
            $item = Get-Item -LiteralPath $pasta -Force
            if (-not $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "Destino nao e pasta fisica comum: $pasta" }
        }
    }
    $desktop = [Environment]::GetFolderPath([Environment+SpecialFolder]::DesktopDirectory)
    if (-not $desktop -or -not (Test-Path -LiteralPath $desktop -PathType Container)) { throw 'Area de trabalho nao localizada.' }
    $atalho = Join-Path $desktop 'CCP - Troca de Lojas AFM-3000.lnk'
    $powershell = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $icone = Join-Path $env:SystemRoot 'System32\shell32.dll'
    foreach ($p in @($powershell,$icone)) { if (-not (Test-Path -LiteralPath $p -PathType Leaf)) { throw "Arquivo do Windows ausente: $p" } }
    foreach ($arquivo in $arquivos) {
        $alvo = Join-Path $destino $arquivo
        if (Test-Path -LiteralPath $alvo) {
            $item = Get-Item -LiteralPath $alvo -Force
            if ($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "Arquivo de destino invalido: $alvo" }
            if ((Get-FileHash -LiteralPath $alvo -Algorithm SHA256).Hash -ne $hashes[$arquivo]) { throw "Arquivo diferente ja instalado. Nenhuma sobrescrita autorizada: $alvo" }
        }
    }
    $argumentos = '-NoProfile -ExecutionPolicy Bypass -File "' + (Join-Path $destino $gerenciador) + '"'
    if ($HabilitarTroca) { $argumentos += ' -HabilitarTroca' }
    if ($HabilitarCadastroAutomatico) { $argumentos += ' -HabilitarCadastroAutomatico' }
    $shell = New-Object -ComObject WScript.Shell
    if (Test-Path -LiteralPath $atalho) {
        $item = Get-Item -LiteralPath $atalho -Force
        if ($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "Atalho invalido: $atalho" }
        $existente = $shell.CreateShortcut($atalho)
        if ($existente.TargetPath -ne $powershell -or $existente.Arguments -ne $argumentos -or $existente.WorkingDirectory -ne $destino -or $existente.IconLocation -ne "$icone,46") { throw "Atalho existente diferente. Preserve ou renomeie antes de reinstalar: $atalho" }
    }
    . (Join-Path $PSScriptRoot $resolvedor) -BasePath $afm -CNPJ '00000000000000' -SomenteFuncoes
    Initialize-Afm
    New-Item -ItemType Directory -Path $destino -Force | Out-Null
    foreach ($arquivo in $arquivos) {
        $alvo = Join-Path $destino $arquivo
        if (-not (Test-Path -LiteralPath $alvo)) { [IO.File]::Copy((Join-Path $PSScriptRoot $arquivo), $alvo, $false) }
        if ((Get-FileHash -LiteralPath $alvo -Algorithm SHA256).Hash -ne $hashes[$arquivo]) { throw "Falha na verificacao da copia: $alvo" }
        Write-Host "OK: $alvo" -ForegroundColor Green
    }
    if (-not (Test-Path -LiteralPath $atalho)) {
        $link = $shell.CreateShortcut($atalho)
        $link.TargetPath = $powershell
        $link.Arguments = $argumentos
        $link.WorkingDirectory = $destino
        $link.IconLocation = "$icone,46"
        $link.WindowStyle = 1
        $link.Description = 'CCP - Gerenciador de lojas AFM-3000'
        $link.Save()
    }
    $verificado = $shell.CreateShortcut($atalho)
    if ($verificado.TargetPath -ne $powershell -or $verificado.Arguments -ne $argumentos -or $verificado.WorkingDirectory -ne $destino -or $verificado.IconLocation -ne "$icone,46") { throw 'Falha na verificacao do atalho.' }
    Write-Host "OK: $atalho" -ForegroundColor Green
    Write-Host 'Instalacao concluida. Ambiente AFM validado.' -ForegroundColor Green
    Write-Host "Troca real habilitada no atalho: $([bool]$HabilitarTroca)"
    Write-Host "Cadastro automatico habilitado no atalho: $([bool]$HabilitarCadastroAutomatico)"
} catch {
    Write-Host "ERRO: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host 'Instalacao nao concluida. Confira mensagens, logs e registros de pendencia antes de repetir.' -ForegroundColor Yellow
    exit 1
}

finally { if ($null -ne $mutex) { if ($ownsMutex) { $mutex.ReleaseMutex() }; $mutex.Dispose() } }
