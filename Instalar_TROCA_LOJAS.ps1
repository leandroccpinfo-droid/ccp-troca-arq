# CCP_TROCA_ARQ v2.3.0 FINAL
# Instalador v1.3.1 - instalacao, atualizacao verificada e reinstalacao
# Windows PowerShell 5.1
[CmdletBinding()]
param([switch]$HabilitarTroca = $true, [switch]$HabilitarCadastroAutomatico = $true)
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
$destino = 'C:\TOOLSCCP\TROCA_LOJAS'
$gerenciador = 'CCP_TROCA_LOJAS.ps1'
$resolvedor = 'CCP_TROCA_ARQ_ResolverPasta_INI_F.ps1'
$contexto = 'CCP_TROCA_ARQ_Contexto.ps1'
$arquivos = @($contexto,$resolvedor,$gerenciador)
$hashResolvedor = '536FE5D4B1098450E5BBE99FE0D5F2DF10CB2673AE01413E0ECE38EED65EADFC'
$resolvedorAnterior = 'CCP_TROCA_ARQ_AFM3000_ResolverPasta_INI_F_v0.1.ps1'
$hashesAnteriores = @{
    'CCP_TROCA_ARQ_AFM3000_Gerenciador_v2.1.ps1' = 'E1FD951602D1EF862BAA1E35287E711E8A299547892182012315A6B74595FBD0'
    'CCP_TROCA_ARQ_AFM3000_Gerenciador_v2.2.ps1' = 'AB53261E4539A7E3C1EB99591B4ABE547D49D755B2FDF340DF7A807FCD8DD9FA'
    'CCP_TROCA_ARQ_AFM3000_Gerenciador_v2.2.1.ps1' = '5E1987ABE17BE5BB83F221D5A7D9954744B4C88CE24633F094EB2D008AAE274D'
}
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
function Assert-NoPending {
    foreach ($p in @($pending,$installPending,(Join-Path (Split-Path -Parent $pending) 'exclusao_pendente.txt'))) { if ($null -ne (Get-Entry $p)) { throw "Pendencia existente: $p. Acione o suporte." } }
    if (@(Get-ChildItem -LiteralPath $afm -Force | Where-Object { $_.Name -like '_CCP_TROCA_*' }).Count -gt 0) { throw 'Links auxiliares existentes. Conferencia manual necessaria.' }
    $clientes=Join-Path $afm 'ARQ-CLIENTES'
    if ($null -ne (Get-Entry $clientes)) {
        Assert-Physical $clientes
        if (@(Get-ChildItem -LiteralPath $clientes -Force | Where-Object { $_.Name -like '_CCP_EXCLUSAO_*' }).Count -gt 0) { throw 'Temporario de exclusao existente. Use V e acione suporte.' }
    }
}
function Initialize-Ambiente {
    param([string]$afm,[System.Collections.IDictionary]$Locks)
    $null=Get-CaminhoFisicoContexto -Path $afm
    if (([IO.DriveInfo]::new([IO.Path]::GetPathRoot($afm))).DriveFormat -ne 'NTFS') { throw 'A unidade do sistema deve usar NTFS.' }
    foreach ($exe in @('GERENCIA.EXE','BOCA.EXE')) { Assert-Physical (Join-Path $afm $exe) $false }
    Assert-ProcessosSistemaFechados -Base $afm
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
        Assert-ProcessosSistemaFechados -Base $afm
        $null = Test-ExclusiveAccess -DirectoryPath $arq
        foreach ($dir in @($clients,$troca,$config,$logs)) { New-PhysicalDir $dir }
    }
    if ($null -ne (Get-Entry $lockPath)) { Assert-Physical $lockPath $false }
    if(-not $Locks.Contains($afm)){ $Locks.Add($afm,(Enter-AmbienteLock $afm)) }
    Assert-NoPending
    Assert-ProcessosSistemaFechados -Base $afm
    $installLog = Join-Path $logs ('Instalacao_' + [Guid]::NewGuid().ToString('N') + '.log')
    Write-InstallLog ("Inicio da validacao: "+$afm)
    if ($existing) {
        $null=Get-CaminhoFisicoContexto -Path $map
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

        return
    }
    Assert-Physical $arq
    foreach ($p in @($map,$flag,$targetParent)) { if ($null -ne (Get-Entry $p)) { throw "Caminho surgiu durante validacao: $p" } }
    if (@(Get-ChildItem -LiteralPath $clients -Force).Count) { throw 'ARQ-CLIENTES mudou durante validacao.' }
    if ((Get-FileHash -LiteralPath $ini -Algorithm SHA256).Hash -ne $iniHash) { throw 'INI mudou durante validacao.' }
    $null = Test-ExclusiveAccess -DirectoryPath $arq
    Assert-ProcessosSistemaFechados -Base $afm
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
        Assert-ProcessosSistemaFechados -Base $afm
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
            Assert-ProcessosSistemaFechados -Base $afm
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

}

function Get-PackageHashes([string]$PackagePath) {
    $manifest=Join-Path $PackagePath 'SHA256_PS1.txt'
    Assert-Physical $manifest $false
    $result=@{}
    foreach($line in [IO.File]::ReadAllLines($manifest)){
        if($line -notmatch '^([A-Za-z0-9_.-]+\.ps1)\s+([A-Fa-f0-9]{64})$' -or $result.ContainsKey($Matches[1])){
            throw 'Manifesto de distribuicao invalido.'
        }
        $result.Add($Matches[1],$Matches[2].ToUpperInvariant())
    }
    $expected=@($arquivos)+@('Instalar_TROCA_LOJAS.ps1')
    if($result.Count -ne $expected.Count){throw 'Manifesto incompleto ou de outra versao.'}
    foreach($name in $expected){
        if(-not $result.ContainsKey($name)){throw "Manifesto sem $name. Use o manifesto da distribuicao correspondente."}
        Assert-FileHash (Join-Path $PackagePath $name) $result[$name]
    }
    if($result[$resolvedor] -cne $hashResolvedor){throw 'Resolvedor diferente da baseline homologada.'}
    return $result
}

function Open-InstallLock([string]$Path) {
    $parent=Split-Path -Parent $Path
    $null=Get-CaminhoFisicoContexto -Path $parent
    if($null -ne (Get-Entry $Path)){
        Assert-Physical $Path $false
        $null=Get-CaminhoFisicoContexto -Path $Path
    }
    return [IO.File]::Open($Path,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
}

function Enter-AmbienteLock([string]$Base) {
    return Open-InstallLock (Join-Path $Base 'TROCA_ARQ\CONFIG\troca_execucao.lock')
}

function Get-AmbientesInstalacao([hashtable]$Raizes) {
    foreach($id in @('AFM','SGL')){
        $base=$Raizes[$id]
        if($null -eq (Get-Entry $base)){continue}
        $null=Get-CaminhoFisicoContexto -Path $base
        $signals=@('TROCA_ARQ','ARQ-CLIENTES') | Where-Object {$null -ne (Get-Entry (Join-Path $base $_))}
        $arq=Get-Entry (Join-Path $base 'ARQ')
        $configurado=$null -ne $arq -and $arq.LinkType -eq 'Junction'
        try{
            foreach($name in @('GERENCIA.EXE','BOCA.EXE')){Assert-Physical (Join-Path $base $name) $false}
            if($configurado){
                Assert-ArvoreOperacionalContexto -Base $base
                Assert-Physical (Join-Path $base 'TROCA_ARQ\CONFIG\initialized.flag') $false
                Assert-Physical (Join-Path $base 'TROCA_ARQ\lojas_map.csv') $false
            }else{
                $source=Join-Path $base 'ARQ'
                Assert-Physical $source
                $null=Read-INI-Empresa -Path (Join-Path $source 'CCPinfo.ini')
            }
        }catch{
            if($configurado -or @($signals).Count -gt 0){throw "Ambiente $id configurado ou parcial invalido. $($_.Exception.Message)"}
            Write-Warning "Ambiente $id indisponivel: $($_.Exception.Message)"
            continue
        }
        [PSCustomObject]@{Id=$id; Base=$base; Configurado=$configurado}
    }
}

function Select-AmbientesInstalacao([object[]]$Ambientes) {
    if($Ambientes.Count -eq 0){throw 'Nenhum sistema valido encontrado.'}
    if($Ambientes.Count -eq 1){return $Ambientes[0]}
    $resposta=(Read-Host 'Escolha AFM, SGL ou AMBOS').Trim().ToUpperInvariant()
    if($resposta -notin @('AFM','SGL','AMBOS')){throw 'Selecao invalida ou cancelada.'}
    return $Ambientes | Where-Object {$resposta -eq 'AMBOS' -or $_.Id -eq $resposta}
}

function Get-ManagerArguments([string]$Name,[bool]$Troca,[bool]$Cadastro,[string]$Sistema='') {
    $argsText = '-NoProfile -ExecutionPolicy Bypass -File "' + (Join-Path $destino $Name) + '"'
    if ($Sistema -ne '') { $argsText += ' -Sistema ' + $Sistema }
    if ($Troca) { $argsText += ' -HabilitarTroca' }
    if ($Cadastro) { $argsText += ' -HabilitarCadastroAutomatico' }
    return $argsText
}

# A excecao de nuvem vale somente no caminho do Desktop oficial.
function Get-OneDriveDesktopRoot([string]$Desktop) {
    $sid=[Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    $machine=[Microsoft.Win32.RegistryKey]::OpenBaseKey('LocalMachine','Registry64')
    try {
        $manager=$machine.OpenSubKey('SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\SyncRootManager')
        if($null -eq $manager){throw 'Registro de sincronizacao do Windows indisponivel.'}
        try {
            $roots=@(foreach($id in $manager.GetSubKeyNames()){
                $users=$manager.OpenSubKey("$id\UserSyncRoots")
                if($null -eq $users){continue}
                try {$folder=$users.GetValue($sid)} finally {$users.Dispose()}
                if($folder -isnot [string] -or $folder -notmatch '^[A-Za-z]:\\'){continue}
                $root=[IO.Path]::GetFullPath($folder).TrimEnd('\')
                if(-not $Desktop.StartsWith($root+'\',[StringComparison]::OrdinalIgnoreCase)){continue}
                if(($id -ine "OneDrive!$sid" -and $id -notlike "OneDrive!$sid!?*") -or $root.Length -le 2){
                    throw "Provedor ou raiz de sincronizacao inesperada: $Desktop"
                }
                $root
            })
        } finally {$manager.Dispose()}
    } finally {$machine.Dispose()}
    if($roots.Count -ne 1){throw "Raiz OneDrive ausente ou ambigua para a conta atual: $Desktop"}
    return $roots[0]
}

function Assert-CloudDirectory([string]$Path) {
    if(-not ('CCP.DesktopCloud' -as [type])){
        Add-Type -TypeDefinition @'
using System;
using System.ComponentModel;
using System.IO;
using System.Runtime.InteropServices;
namespace CCP {
    public static class DesktopCloud {
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        private struct FindData {
            public FileAttributes Attributes;
            public System.Runtime.InteropServices.ComTypes.FILETIME Creation, Access, Write;
            public uint SizeHigh, SizeLow, ReparseTag, Reserved;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 260)] public string Name;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 14)] public string AlternateName;
        }
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        private static extern IntPtr FindFirstFile(string path, out FindData data);
        [DllImport("kernel32.dll")]
        private static extern bool FindClose(IntPtr handle);

        public static bool IsCloudDirectory(string path) {
            FindData data;
            IntPtr handle = FindFirstFile(path, out data);
            if (handle == new IntPtr(-1)) throw new Win32Exception(Marshal.GetLastWin32Error());
            try {
                const FileAttributes required = FileAttributes.Directory | FileAttributes.ReparsePoint;
                // IO_REPARSE_TAG_CLOUD e variantes CLOUD_1 a CLOUD_F.
                return (data.Attributes & required) == required &&
                       (data.ReparseTag & 0xFFFF0FFFu) == 0x9000001Au;
            } finally { FindClose(handle); }
        }
    }
}
'@
    }
    if(-not [CCP.DesktopCloud]::IsCloudDirectory($Path)){throw "Reparse point nao autorizado no Desktop: $Path"}
}

function Assert-OfficialDesktop([string]$Desktop) {
    $official=[Environment]::GetFolderPath([Environment+SpecialFolder]::DesktopDirectory)
    if([string]::IsNullOrWhiteSpace($official) -or
       -not [string]::Equals($Desktop,$official,[StringComparison]::OrdinalIgnoreCase)){
        throw 'Area de trabalho oficial ausente ou divergente.'
    }
    $cursor=[IO.DirectoryInfo]::new($Desktop)
    if($null -eq $cursor.Parent -or -not [string]::Equals($cursor.FullName,$Desktop,[StringComparison]::OrdinalIgnoreCase)){
        throw "Caminho do Desktop invalido: $Desktop"
    }
    # Valide de cima para baixo, antes de consultar cada descendente.
    $chain=[Collections.Generic.Stack[string]]::new()
    while($null -ne $cursor){$chain.Push($cursor.FullName); $cursor=$cursor.Parent}
    $root=$null
    foreach($dir in $chain){
        $attributes=[IO.File]::GetAttributes($dir)
        if(-not ($attributes -band [IO.FileAttributes]::Directory)){throw "Diretorio do Desktop invalido: $dir"}
        if($attributes -band [IO.FileAttributes]::ReparsePoint){
            if($null -eq $root){$root=Get-OneDriveDesktopRoot $Desktop}
            if(-not ($dir+'\').StartsWith($root+'\',[StringComparison]::OrdinalIgnoreCase)){
                throw "Redirecionamento acima do OneDrive: $dir"
            }
            Assert-CloudDirectory $dir
        }
    }
}

function Assert-DesktopShortcutPath([string]$Path) {
    if([IO.Path]::GetExtension($Path) -ine '.lnk'){throw "Extensao de atalho invalida: $Path"}
    Assert-OfficialDesktop ([IO.Path]::GetDirectoryName($Path))
}

function Assert-DesktopShortcutHash([string]$Path,[string]$Expected) {
    Assert-DesktopShortcutPath $Path
    Assert-Physical $Path $false
    if((Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -cne $Expected){throw "SHA256 divergente: $Path"}
}

function Get-OfficialShortcut([string]$Path,[object]$Shell,[string]$Target,[string]$Icon,[string]$WorkingDirectory,[string[]]$Arguments) {
    Assert-DesktopShortcutPath $Path
    if($null -eq (Get-Entry $Path)){return $null}
    Assert-Physical $Path $false
    $hash=(Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
    $link=$Shell.CreateShortcut($Path)
    if($link.TargetPath.TrimEnd('\') -ine $Target.TrimEnd('\') -or
        [Environment]::ExpandEnvironmentVariables($link.IconLocation) -ine [Environment]::ExpandEnvironmentVariables($Icon) -or
        ($WorkingDirectory -ne '' -and $link.WorkingDirectory -ine $WorkingDirectory) -or
        $link.Arguments -cnotin $Arguments){
        throw "Atalho divergente preservado: $Path"
    }
    Assert-DesktopShortcutHash $Path $hash
    return [PSCustomObject]@{Path=$Path; Hash=$hash; Arguments=[string]$link.Arguments}
}

function Get-ShortcutPlan([object[]]$Ambientes,[string]$Desktop,[object]$Shell,[object]$Legacy) {
    Assert-OfficialDesktop $Desktop
    $legacyManagerPath=Join-Path $Desktop 'CCP - Troca de Lojas AFM-3000.lnk'
    $legacyClientsPath=Join-Path $Desktop 'ARQ CLIENTES.lnk'
    if(-not @($Ambientes | Where-Object Id -eq 'AFM').Count){
        if($null -ne (Get-Entry $legacyManagerPath) -or $null -ne (Get-Entry $legacyClientsPath)){
            throw 'Atalhos legados presentes sem ambiente AFM confirmado. Preserve-os para analise.'
        }
    }
    foreach($envInfo in $Ambientes){
        $id=$envInfo.Id
        $target=Join-Path $envInfo.Base 'ARQ-CLIENTES'
        $idx=if($id -eq 'AFM'){120}else{121}
        $clientIcon="$icone,$idx"
        $path=Join-Path $Desktop ("Troca de Lojas $id-3000.lnk")
        $clientPath=Join-Path $Desktop ("ARQ CLIENTES - $id-3000.lnk")
        $variants=@(foreach($t in @($false,$true)){foreach($c in @($false,$true)){Get-ManagerArguments $gerenciador $t $c $id}})
        $current=Get-OfficialShortcut $path $Shell $powershell "$icone,46" $destino $variants
        $client=Get-OfficialShortcut $clientPath $Shell $target $clientIcon '' @('')
        $old=$null
        $oldClient=$null
        if($id -eq 'AFM'){
            $oldArgs=@(foreach($name in $Legacy.Keys){foreach($t in @($false,$true)){foreach($c in @($false,$true)){Get-ManagerArguments $name $t $c}}})
            $old=Get-OfficialShortcut $legacyManagerPath $Shell $powershell "$icone,46" $destino $oldArgs
            $oldClient=Get-OfficialShortcut $legacyClientsPath $Shell $target "$icone,194" '' @('')
        }
        $argsText=Get-ManagerArguments $gerenciador ([bool]$HabilitarTroca) ([bool]$HabilitarCadastroAutomatico) $id
        if($null -ne $old){
            $argsText=Get-ManagerArguments $gerenciador ($old.Arguments -match ' -HabilitarTroca(?: |$)') ($old.Arguments -match ' -HabilitarCadastroAutomatico$') $id
        }
        if($null -ne $current){
            if($null -ne $old -and $current.Arguments -cne $argsText){throw 'Configuracoes do atalho atual e legado divergem.'}
            $argsText=$current.Arguments
        }
        [PSCustomObject]@{Path=$path;Target=$powershell;Icon="$icone,46";Working=$destino;Arguments=$argsText;Current=$current;Legacy=$old}
        [PSCustomObject]@{Path=$clientPath;Target=$target;Icon=$clientIcon;Working='';Arguments='';Current=$client;Legacy=$oldClient}
    }
}

function Publish-OfficialShortcut([object]$Plan,[object]$Shell) {
    if($null -ne $Plan.Current){Assert-DesktopShortcutHash $Plan.Path $Plan.Current.Hash;return}
    if($Plan.Working -eq ''){$null=Get-CaminhoFisicoContexto -Path $Plan.Target}
    $temp=Join-Path (Split-Path -Parent $Plan.Path) ('CCP_'+[Guid]::NewGuid().ToString('N')+'.lnk')
    Assert-DesktopShortcutPath $temp
    if($null -ne (Get-Entry $temp)){throw "Arquivo temporario ja existente: $temp"}
    $created=$false
    try{
        if($null -ne $Plan.Legacy){
            Assert-DesktopShortcutHash $Plan.Legacy.Path $Plan.Legacy.Hash
            [IO.File]::Copy($Plan.Legacy.Path,$temp,$false)
            $created=$true
            Assert-DesktopShortcutHash $temp $Plan.Legacy.Hash
        }
        $link=$Shell.CreateShortcut($temp)
        $link.TargetPath=$Plan.Target
        $link.IconLocation=$Plan.Icon
        $link.Arguments=$Plan.Arguments
        if($Plan.Working -ne ''){$link.WorkingDirectory=$Plan.Working}
        else{$link.WorkingDirectory=$Plan.Target}
        $link.Save()
        $created=$true
        $saved=Get-OfficialShortcut $temp $Shell $Plan.Target $Plan.Icon $Plan.Working @($Plan.Arguments)
        if($null -eq $saved){throw "Atalho temporario ausente: $temp"}
        Assert-DesktopShortcutPath $Plan.Path
        [IO.File]::Move($temp,$Plan.Path)
        $created=$false
        Assert-DesktopShortcutHash $Plan.Path $saved.Hash
        $null=Get-OfficialShortcut $Plan.Path $Shell $Plan.Target $Plan.Icon $Plan.Working @($Plan.Arguments)
    }finally{
        if($created){
            Assert-DesktopShortcutPath $temp
            if($null -ne (Get-Entry $temp)){
                Assert-Physical $temp $false
                [IO.File]::Delete($temp)
            }
        }
    }
}

function Get-ShaBytes([byte[]]$Bytes) {
    $sha=[Security.Cryptography.SHA256]::Create()
    try{return ([BitConverter]::ToString($sha.ComputeHash($Bytes))).Replace('-','')}
    finally{$sha.Dispose()}
}

function Assert-LegacyManagersClosed {
    foreach($proc in @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe' OR Name='pwsh.exe' OR Name='powershell_ise.exe'" -ErrorAction Stop)){
        if(-not $proc.CommandLine){throw "Linha de comando PowerShell indisponivel (PID $($proc.ProcessId))."}
        foreach($name in $hashesAnteriores.Keys){
            if($proc.CommandLine.IndexOf($name,[StringComparison]::OrdinalIgnoreCase) -ge 0){
                throw "Feche o gerenciador legado (PID $($proc.ProcessId))."
            }
        }
    }
}

function Write-InstallPending([string]$Path,[string]$Text){
    $stream=[IO.File]::Open($Path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try{
        $bytes=[Text.Encoding]::UTF8.GetBytes($Text)
        $stream.Write($bytes,0,$bytes.Length)
        $stream.Flush($true)
    }finally{$stream.Dispose()}
}

function Invoke-InstalacaoMultissistema([hashtable]$Raizes,[string]$PackagePath,[string]$Desktop,[object]$Shell,[hashtable]$PackageHashes) {
    # A entrada de producao conserva o mutex antigo. A coordenacao aqui e
    # exclusiva, sem espera e anterior a qualquer mutacao por sistema.
    New-PhysicalDir $destino
    $distribution=Open-InstallLock (Join-Path $destino 'ccp_troca_arq_distribuicao.lock')
    $locks=[ordered]@{}
    $legacy=@{}
    $legacyResolver=$null
    $sharedJournal=Join-Path $destino 'ccp_troca_arq_distribuicao_pendente.txt'
    try{
        if($null -ne (Get-Entry $sharedJournal)){throw 'Distribuicao pendente. Preserve a contingencia.'}
        $available=@(Get-AmbientesInstalacao $Raizes)
        $selected=@(Select-AmbientesInstalacao $available)
        $included=@($available | Where-Object {$_.Configurado -or $_.Id -in $selected.Id} | Sort-Object Id)
        foreach($entry in @(Get-ChildItem -LiteralPath $destino -Filter '*.ps1' -Force)){
            $name=$entry.Name
            if($name -in $arquivos){Assert-FileHash $entry.FullName $PackageHashes[$name]; continue}
            if($name -ieq $resolvedorAnterior){
                Assert-FileHash $entry.FullName $hashResolvedor
                $legacyResolver=$entry.FullName
                continue
            }
            if(-not $hashesAnteriores.ContainsKey($name)){throw "Script instalado desconhecido: $name"}
            Assert-Physical $entry.FullName $false
            $null=Get-CaminhoFisicoContexto -Path $entry.FullName
            # Nega novas leituras durante a verificacao das sessoes legadas.
            # Delete e permitido para desativar o nome antigo ao concluir.
            $handle=[IO.File]::Open($entry.FullName,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Delete)
            try{
                $memory=New-Object IO.MemoryStream
                try{$handle.CopyTo($memory);$bytes=$memory.ToArray()}finally{$memory.Dispose()}
                if((Get-ShaBytes $bytes) -cne $hashesAnteriores[$name]){throw "SHA256 legado divergente: $name"}
                $legacy.Add($name,[PSCustomObject]@{Handle=$handle;Bytes=$bytes;Path=$entry.FullName})
            }catch{$handle.Dispose();throw}
        }
        if($legacy.Count -gt 0){
            if($null -eq $legacyResolver -or -not @($included | Where-Object {$_.Id -eq 'AFM' -and $_.Configurado}).Count){
                throw 'Distribuicao legada sem dependencias ou ambiente AFM confirmado.'
            }
            Assert-LegacyManagersClosed
        }
        $installedCount=@($arquivos | Where-Object {$null -ne (Get-Entry (Join-Path $destino $_))}).Count
        if($installedCount -ne 0 -and $installedCount -ne $arquivos.Count){throw 'Scripts compartilhados em estado parcial.'}
        $plans=@(Get-ShortcutPlan $included $Desktop $Shell $legacy)
        $mode=if($legacy.Count -gt 0){'ATUALIZAR'}elseif($installedCount -gt 0){'REINSTALAR'}else{'INSTALAR'}
        Write-Host ('CCP_TROCA_ARQ v2.3.0 FINAL | Instalador v1.3.1 | Modo: '+$mode+' | Sistemas: '+($included.Id -join ', '))
        if($legacy.Count -gt 0 -and (Read-Host 'Digite ATUALIZAR para migrar a distribuicao legada') -cne 'ATUALIZAR'){
            throw 'Atualizacao cancelada.'
        }
        # Reserva primeiro todas as raizes configuradas, inclusive nao selecionadas.
        foreach($envInfo in @($included | Where-Object Configurado)){
            $locks.Add($envInfo.Base,(Enter-AmbienteLock $envInfo.Base))
        }
        foreach($envInfo in @($included | Where-Object Configurado)){
            Initialize-Ambiente -afm $envInfo.Base -Locks $locks
        }
        foreach($envInfo in @($included | Where-Object {-not $_.Configurado})){
            Initialize-Ambiente -afm $envInfo.Base -Locks $locks
        }
        if($legacy.Count -gt 0){Assert-LegacyManagersClosed}
        $archiveRoot=Join-Path $destino 'CONTINGENCIA'
        New-PhysicalDir $archiveRoot
        $archive=Join-Path $archiveRoot ('distribuicao_'+(Get-Date -Format 'yyyyMMdd_HHmmss')+'_'+[Guid]::NewGuid().ToString('N'))
        New-PhysicalDir $archive
        foreach($name in $legacy.Keys){
            $backup=Join-Path $archive $name
            [IO.File]::WriteAllBytes($backup,$legacy[$name].Bytes)
            Assert-FileHash $backup $hashesAnteriores[$name]
        }
        if($null -ne $legacyResolver){
            $backup=Join-Path $archive $resolvedorAnterior
            [IO.File]::Copy($legacyResolver,$backup,$false)
            Assert-FileHash $backup $hashResolvedor
        }
        foreach($name in $arquivos){
            $source=Join-Path $destino $name
            if($null -ne (Get-Entry $source)){
                $backup=Join-Path $archive $name
                [IO.File]::Copy($source,$backup,$false)
                Assert-FileHash $backup $PackageHashes[$name]
            }
        }
        foreach($plan in $plans){
            foreach($link in @($plan.Current,$plan.Legacy)){
                if($null -eq $link){continue}
                Assert-DesktopShortcutHash $link.Path $link.Hash
                $backup=Join-Path $archive (Split-Path -Leaf $link.Path)
                [IO.File]::Copy($link.Path,$backup,$false)
                Assert-FileHash $backup $link.Hash
            }
        }
        $record=[PSCustomObject]@{
            INICIO=(Get-Date -Format s)
            MODO=$mode
            CONTINGENCIA=$archive
            AMBIENTES=@($included.Base)
            ATALHOS=@($plans.Path)
            LEGADOS=@($legacy.Keys)
        }
        $journalText=$record | ConvertTo-Json
        Write-InstallPending (Join-Path $archive 'distribuicao.json') $journalText
        Write-InstallPending $sharedJournal $journalText
        $records=@(foreach($envInfo in $included){
            $config=Join-Path $envInfo.Base 'TROCA_ARQ\CONFIG'
            $installPending=Join-Path $config 'instalacao_pendente.txt'
            $pending=Join-Path $config 'troca_pendente.txt'
            Write-InstallPending $installPending $journalText
            Write-InstallPending $pending 'INSTALACAO_DISTRIBUICAO_PENDENTE'
            $installPending
            $pending
        })
        foreach($name in $arquivos){
            Publish-DistributionFile (Join-Path $PackagePath $name) (Join-Path $destino $name) $PackageHashes[$name]
        }
        foreach($plan in $plans){Publish-OfficialShortcut $plan $Shell}
        foreach($name in $arquivos){Assert-FileHash (Join-Path $destino $name) $PackageHashes[$name]}
        foreach($plan in $plans){
            if($null -eq (Get-OfficialShortcut $plan.Path $Shell $plan.Target $plan.Icon $plan.Working @($plan.Arguments))){throw "Atalho publicado ausente: $($plan.Path)"}
        }
        foreach($plan in $plans){
            if($null -ne $plan.Legacy){
                Assert-DesktopShortcutHash $plan.Legacy.Path $plan.Legacy.Hash
                [IO.File]::Delete($plan.Legacy.Path)
            }
        }
        foreach($name in $legacy.Keys){[IO.File]::Delete($legacy[$name].Path)}
        if($null -ne $legacyResolver){Assert-FileHash $legacyResolver $hashResolvedor;[IO.File]::Delete($legacyResolver)}
        foreach($path in $records){[IO.File]::Delete($path)}
        [IO.File]::Delete($sharedJournal)
        Write-Host ('Distribuicao concluida. Contingencia: '+$archive) -ForegroundColor Green
    }finally{
        # Libera as raizes em ordem inversa de aquisicao, depois as reservas
        # de scripts legados e, por ultimo, o lock de distribuicao.
        $roots=@($locks.Keys); [Array]::Reverse($roots)
        foreach($root in $roots){$locks[$root].Dispose()}
        foreach($item in $legacy.Values){$item.Handle.Dispose()}
        $distribution.Dispose()
    }
}

$mutex=$null
$ownsMutex=$false
try{
    $mutex=[Threading.Mutex]::new($false,'Global\CCP_TROCA_LOJAS_INSTALACAO')
    try{$ownsMutex=$mutex.WaitOne(0)}catch [Threading.AbandonedMutexException]{$ownsMutex=$true}
    if(-not $ownsMutex){throw 'Outro instalador em execucao.'}
    Assert-PhysicalChain $PSScriptRoot
    Assert-PhysicalChain $destino
    $packageHashes=Get-PackageHashes $PSScriptRoot
    . (Join-Path $PSScriptRoot $contexto)
    $raizes=@{}
    foreach($id in @('AFM','SGL')){$raizes[$id]=(Resolve-SistemaContexto -Sistema $id)['RaizOficial']}
    . (Join-Path $PSScriptRoot $resolvedor) -BasePath $raizes.AFM -CNPJ '00000000000000' -SomenteFuncoes
    $desktop=[Environment]::GetFolderPath([Environment+SpecialFolder]::DesktopDirectory)
    Assert-OfficialDesktop $desktop
    $powershell=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $icone=Join-Path $env:SystemRoot 'System32\shell32.dll'
    foreach($path in @($powershell,$icone)){Assert-Physical $path $false}
    $shell=New-Object -ComObject WScript.Shell
    Invoke-InstalacaoMultissistema $raizes $PSScriptRoot $desktop $shell $packageHashes
}catch{
    Write-Host ('ERRO: '+$_.Exception.Message) -ForegroundColor Red
    Write-Host 'Instalacao nao concluida. Confira logs, pendencias e CONTINGENCIA antes de repetir.' -ForegroundColor Yellow
    exit 1
}finally{
    if($null -ne $mutex){if($ownsMutex){$mutex.ReleaseMutex()};$mutex.Dispose()}
}
