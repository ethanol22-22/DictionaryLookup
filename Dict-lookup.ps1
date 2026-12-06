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

#Main Part
function Render-TtyCard {
    param ($Entries)
    $entry = @($Entries) | Select-Object -First 1
    if (-not $entry -or [string]::IsNullOrWhiteSpace($entry.word)) {
        Write-Host "$Yellow No valid entry to display.$Reset"
        return
    }
    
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
    $leftLines.Add("-" * ($leftWidth - 2))

    $posValues = @(
        foreach ($m in @($entry.meanings)) {
            if (-not [string]::IsNullOrWhiteSpace($m.partOfSpeech)) {
                $m.partOfSpeech.Trim()
            }
        }
    ) | Select-Object -Unique

    $posList = if ($posValues.Count -gt 0) { $posValues -join ", " } else { "unknown" }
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

#Fun Part
$CuratedWords = @(
    "lexicon", "ephemeral", "ubiquitous", "cacophony", "ameliorate",
    "loquacious", "perspicacious", "sanguine", "fastidious", "obfuscate",
    "serendipity", "quintessential", "laconic", "surreptitious", "ebullient"
)

#Random Word
function Resolve-RandomWord {
    $idx = Get-Random -Minimum 0 -Maximum $CuratedWords.Count
    return $CuratedWords[$idx]
}

#WOTD
function Resolve-WordOfTheDay {
    $today = Get-Date
    $seed = ($today.Year * 1000) + $today.DayOfYear
    $idx = $seed % $CuratedWords.Count
    return $CuratedWords[$idx]
}

#Synonyms
function Get-DatamuseSynonyms {
    param ([string]$Query)
    if ([string]::IsNullOrWhiteSpace($Query)) { return @() }
    $cleanQuery = $Query.Trim().ToLower()
    $encoded = [Uri]::EscapeDataString($cleanQuery)
    $uri = "https://api.datamuse.com/words?rel_syn=$encoded&max=12"
    try {
        $items = @(Invoke-RestMethod -Uri $uri -Method Get -ErrorAction Stop)
        $seen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
        $words = [System.Collections.Generic.List[string]]::new()
        foreach ($item in $items) {
            if ($null -eq $item) { continue }
            foreach ($wRaw in @($item.word)) {
                $w = $wRaw.Trim()
                if (-not [string]::IsNullOrWhiteSpace($w) -and $seen.Add($w)) {
                    $words.Add($w)
                }
            }
        }
        return ,$words.ToArray()
    } catch {
        Write-host "$Dim API error: $($_.Exception.Message)$Reset"
        return @()
    }
}

function Render-SynonymsCard {
    param ([string]$TargetWord, [string[]]$Synonyms)
    $width = 64
    $maxInner = $width - 2
    $border = "+" + ("-" * $width) + "+"
    $lines = [System.Collections.Generic.List[string]]::new()
    $lines.Add("SYNONYMS FOR: $($TargetWord.ToUpper())")
    $lines.Add("-" * $maxInner)
    if ($Synonyms.Count -eq 0) {
        $lines.Add("No synonyms found.")
    } else {
        foreach ($s in $Synonyms) {
            $lines.Add(" * $s") 
        }
    }
    
    Write-Host "$Cyan$border$Reset"
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $raw = $lines[$i]
        if ($raw.Length -gt $maxInner) {
            $raw = $raw.Substring(0, [Math]::Max(0, $maxInner - 3)) + "..."
        }
        $pad = $raw.PadRight($width - 2)
        if ($i -eq 0) { $pad = "$Bold$Yellow$pad$Reset" }
        Write-Host "$Cyan|$Reset $pad $Cyan|$Reset"
    }
    Write-Host "$Cyan$border$Reset"
}

$target = $null
if ($Random) {
    $target = Resolve-RandomWord
} elseif ($WordOfTheDay) {
    $target = Resolve-WordOfTheDay
} elseif ($Word) {
    $target = $Word
}

if ($target) {
    if ($SynonymsOnly) {
        $syns = Get-DatamuseSynonyms -Query $target
        Render-SynonymsCard -TargetWord $target -Synonyms $syns
    } else {
        $data = Get-DefinitionData -Query $target
        if ($data) {
            Render-TtyCard -Entries $data
        } else {
            Write-Host "$Yellow No entry found for '$target'.$Reset"
        }
    }
}

if (-not $target) {
    while ($true) {
        $inputWord = Read-Host "Enter a word (or 'q' to quit)"
        if ([string]::IsNullOrWhiteSpace($inputWord)) { continue }
        if ($inputWord.Trim().ToLower() -in @("q", "quit", "exit")) { break }

        if ($SynonymsOnly) {
            $syns = Get-DatamuseSynonyms -Query $inputWord
            Render-SynonymsCard -TargetWord $inputWord -Synonyms $syns
        } else {
            $data = Get-DefinitionData -Query $inputWord
            if ($data) {
                Render-TtyCard -Entries $data
            } else {
                Write-Host "$Yellow No entry found for '$inputWord'.$Reset"
            }
        }
    }
}