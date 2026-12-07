# ============================================================================
# Projeto : CCP_TROCA_ARQ_AFM-3000
# Etapa   : INI-F v0.1 - Resolucao SOMENTE LEITURA da pasta fisica
# Ambiente: Windows PowerShell 5.1 / PowerShell 7
# Escopo  : identifica unico ARQ fisico para CNPJ logico de 11-14 digitos
#          Nao altera Junction, lojas_map.csv, arquivos INI ou bases de cliente.
# ============================================================================
[CmdletBinding()]
param(
    [string]$BasePath = 'C:\AFM-3000',
    [Parameter(Mandatory = $true)][string]$CNPJ,
    [switch]$SomenteFuncoes
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

function Assert-DiretorioFisicoINI-F {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Descricao
    )
    if (-not [System.IO.Directory]::Exists($Path)) {
        throw "$Descricao nao encontrado: $Path"
    }
    $item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
    if (-not $item.PSIsContainer) { throw "$Descricao nao e diretorio: $Path" }
    if (($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw "$Descricao e link/reparse point: $Path"
    }
}

function ConvertTo-CNPJLogicoINI-F {
    param([Parameter(Mandatory = $true)][string]$Valor)
    $limpo = $Valor.Trim()
    if ($limpo -cnotmatch '^[0-9]{11,14}$') {
        throw 'Identificador esperado: 11 a 14 digitos numericos. DV nao e validado.'
    }
    return $limpo.PadLeft(14, '0')
}

function Resolve-PastaFisicaINI-F {
    param(
        [Parameter(Mandatory = $true)][string]$Base,
        [Parameter(Mandatory = $true)][string]$Identificador
    )

    $cnpjLogico = ConvertTo-CNPJLogicoINI-F -Valor $Identificador
    $raiz = [System.IO.Path]::GetFullPath($Base)
    Assert-DiretorioFisicoINI-F -Path $raiz -Descricao 'Pasta base'
    $clientes = Join-Path $raiz 'ARQ-CLIENTES'
    Assert-DiretorioFisicoINI-F -Path $clientes -Descricao 'Pasta ARQ-CLIENTES'

    # Compara somente NOMES de diretorios, sem abrir arquivos DAT/INI.
    $candidatos = @()
    foreach ($pasta in @(Get-ChildItem -LiteralPath $clientes -Directory -Force -ErrorAction Stop)) {
        if ($pasta.Name -cnotmatch '^[0-9]{11,14}$') { continue }
        if ($pasta.Name.PadLeft(14, '0') -cne $cnpjLogico) { continue }
        if (($pasta.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
            throw ('Pasta candidata e link/reparse point: ' + $pasta.FullName)
        }
        $candidatos += $pasta
    }

    if ($candidatos.Count -eq 0) {
        throw "PASTA NAO ENCONTRADA: nenhuma pasta fisica corresponde a $cnpjLogico."
    }
    if ($candidatos.Count -ne 1) {
        $nomes = (@($candidatos | ForEach-Object { $_.Name }) -join ', ')
        throw "PASTAS AMBIGUAS: $nomes correspondem ao mesmo identificador $cnpjLogico. Nenhum caminho sera escolhido."
    }

    $arq = Join-Path $candidatos[0].FullName 'ARQ'
    Assert-DiretorioFisicoINI-F -Path $arq -Descricao 'Pasta ARQ da loja'

    return [PSCustomObject]@{
        Estado          = 'UNICA_PASTA_FISICA'
        CNPJLogico      = $cnpjLogico
        NomePastaFisica = [string]$candidatos[0].Name
        PastaArq        = [System.IO.Path]::GetFullPath($arq).TrimEnd('\')
    }
}

# O switch permite ao teste isolado carregar a funcao sem consultar bases reais.
if ($SomenteFuncoes) { return }

try {
    Write-Host 'CCP TROCA ARQ | ETAPA INI-F v0.1 - RESOLUCAO SOMENTE LEITURA'
    $r = Resolve-PastaFisicaINI-F -Base $BasePath -Identificador $CNPJ
    Write-Host ('ESTADO : ' + $r.Estado) -ForegroundColor Green
    Write-Host ('CNPJ   : ' + $r.CNPJLogico)
    Write-Host ('PASTA  : ' + $r.NomePastaFisica)
    Write-Host ('DESTINO: ' + $r.PastaArq)
    Write-Host 'Nenhum Junction, CSV, INI ou DAT foi alterado.'
    Write-Host 'RESULTADO: RESOLUCAO DA PASTA CONCLUIDA.' -ForegroundColor Green
    $r
}
catch {
    Write-Host ('BLOQUEADO: ' + $_.Exception.Message) -ForegroundColor Red
    Write-Host 'RESULTADO: RESOLUCAO NAO CONCLUIDA.' -ForegroundColor Red
    exit 1
}
