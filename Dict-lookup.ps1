# Flags
[CmdletBinding(DefaultParameterSetName = 'Word')]
param(
    [Parameter(ParameterSetName = 'Word', Position = 0)]
    [string]$Word,

    [Parameter(ParameterSetName = 'Random')]
    [switch]$Random,

    [Parameter(ParameterSetName = 'WOTD')]
    [switch]$WordOfTheDay,

    [switch]$SynonymsOnly
)

# ANSI colors
$ESC = [char]27
$Cyan = "$ESC[36m"
$Yellow = "$ESC[33m"
$Green = "$ESC[32m"
$Magenta = "$ESC[35m"
$Dim = "$ESC[90m"
$Bold = "$ESC[1m"
$Reset = "$ESC[0m"

function Get-DefinitionData {
    param ([string]$Query)
    if ([string]::IsNullOrWhiteSpace($Query)) { return $null }
    $encoded = [Uri]::EscapeDataString($Query.Trim().ToLower())
    $uri = "https://api.datamuse.com/words?sp=$encoded&md=d&max=1"
    try {
        $raw = Invoke-RestMethod -Uri $uri -Method Get -ErrorAction Stop
        $match = $raw | Where-Object { $_.word -ieq $Query.Trim() } | Select-Object -First 1
        if (-not $match) { $match = $raw | Select-Object -First 1 }
        if (-not $match -or -not $match.defs) { return $null }

        $posMap = @{
            "n" = "noun"
            "v" = "verb"
            "adj" = "adjective"
            "adv" = "adverb"
            "u" = "other"
        }

        $grouped = @{}
        foreach ($d in $match.defs) {
            $parts = $d -split "`t", 2
            $posCode = $parts[0]
            $defText = if ($parts.Count -gt 1) { $parts[1] } else { $d }
            $posName = if ($posMap.ContainsKey($posCode)) { $posMap[$posCode] } else { $posCode }

            if (-not $grouped.ContainsKey($posName)) {
                $grouped[$posName] = [System.Collections.Generic.List[object]]::new() 
            }
            $grouped[$posName].Add([PSCustomObject]@{
                definition = $defText
                example = $null
            })
        }

        $meanings = foreach ($k in $grouped.Keys) {
            [PSCustomObject]@{
                partOfSpeech = $k
                definitions = $grouped[$k]
                synonyms = @()
                antonyms = @()
            }
        }

        return @([PSCustomObject]@{
            word = $match.word
            phonetic = ""
            phonetics = @()
            meanings = @($meanings)
        })
    } catch {
        Write-Host "$Dim API error: $($_.Exception.Message)$Reset"
        return $null
    }
}

if ($Word) {
    $res = Get-DefinitionData -Query $Word
    if ($res) {
        Write-Host "$Green Found '$($res[0].word)' with $($res[0].meanings.Count) part(s) of speech.$Reset"
    } else {
        Write-Host "$Yellow No entry found for '$Word'.$Reset"
    }
}

function Wrap-Text {
    param ([string]$Text, [int]$Width)
    if ([string]::IsNullOrWhiteSpace($Text)) { return @() }
    $words = $Text -split '\s+'
    $lines = [System.Collections.Generic.List[string]]::new()
    $current = ""
    foreach ($w in $words) {
        if (($current.Length + $w.Length + 1) -le $Width) {
            $current = if ($current) { "$current $w" } else { $w }
        } else {
            if ($current) { $lines.Add($current) }
            $current = $w
        }
    }
    if ($current) { $lines.Add($current) }
    return $lines
}

function Render-TtyCard {
    param ($Entries)
    $entry = $Entries[0]
    $leftWidth = 28
    $rightWidth = 54

    $leftLines = [System.Collections.Generic.List[string]]::new()
    $leftLines.Add("WORD: $($entry.word.ToUpper())")
    $phonetic = if ($entry.phonetic) {
        $entry.phonetic
    } else {
        ($entry.phonetics | Where-Object { $_.text } | Select-Object -First 1).text
    }
    if ($phonetic) { $leftLines.Add("IPA : $phonetic") }
    $leftLines.Add("POS : $posList")

    $rightLines = [System.Collections.Generic.List[string]]::new()
    foreach ($meaning in $entry.meanings) {
        $rightLines.Add("[$($meaning.partOfSpeech.ToUpper())]")
        $idx = 1
        foreach ($def in ($meaning.definitions | Select-Object -First 3)) {
            $wrapped = Wrap-Text -Text "$idx. $($def.definition)" -Width ($rightWidth - 2)
            foreach ($wl in $wrapped) { $rightLines.Add($wl) }
            $idx++
        }
        $rightLines.Add("")
    }

    $maxRows = [Math]::Max($leftLines.Count, $rightLines.Count)
    $topBorder = "+$("-" * $leftWidth)+$("-" * $rightWidth)+"
    Write-Host "$Cyan$topBorder$Reset"

    for ($i = 0; $i -lt $maxRows; $i++) {
        $lRaw = if ($i -lt $leftLines.Count) { $leftLines[$i] } else { "" }
        $rRaw = if ($i -lt $rightLines.Count) { $rightLines[$i] } else { "" }

        if ($lRaw.Length -gt ($leftWidth - 2)) { $lRaw = $lRaw.Substring(0, $leftWidth - 5) + "..."}
        if ($rRaw.Length -gt ($rightWidth - 2)) { $rRaw = $rRaw.Substring(0, $rightWidth - 5) + "..."}

        $lPad = $lRaw.PadRight($leftWidth - 2)
        $rPad = $rRaw.PadRight($rightWidth - 2)

        Write-Host "$Cyan|$Reset $lPad $Cyan|$Reset $rPad $Cyan|$Reset"
    }

    Write-Host "$Cyan$topBorder$Reset"

}

if ($Word) {
    $data = Get-DefinitionData -Query $Word
    if ($data) {
        Render-TtyCard -Entries $data
    } else {
        Write-Host "$Yellow No entry found for '$Word'.$Reset"
    }
}