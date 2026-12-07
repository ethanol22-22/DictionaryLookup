# Dictionary-Lookup (PowerShell)

This is a terminal based dictionary lookup tool written in PowerShell that searches the dictionary displays the parts of speech, definitions, synonyms and the word in ASCII panels.

## Features

- **Direct mode:** Look up a single word from the command line.
- **Interactive mode:** Loops the command which allows for muitiple searches.
- **Random word:** Grabs a random word from the dictionary.
- **Word of the day:** Grabs the word of the day from the current time.
- **Synonyms Only:** Provides only the synonyms of the word searched.

## Requirements

- PowerShell (Windows PowerShell 5.1 or Powershell 7+)
- Internet connection to reach 'https://api.datamuse.com'

## Installation

### Option 1: Clone with Git
```powershell
git clone [https://github.com/ethanol22-22/DictionaryLookup.git](https://github.com/ethanol22-22/DictionaryLookup.git)
cd DictionaryLookup
.\Dict-lookup.ps1
```

### Option 2: Direct Download (Single File)
```powershell
Invoke-WebRequest -Uri "[https://raw.githubusercontent.com/ethanol22-22/DictionaryLookup/main/Dict-lookup.ps1](https://raw.githubusercontent.com/ethanol22-22/DictionaryLookup/main/Dict-lookup.ps1)" -OutFile "Dict-lookup.ps1"
.\Dict-lookup.ps1
```

### Option 3: Direct Download from GitHub

1. Go to the [Releases](https://github.com/ethanol22-22/DictionaryLookup/releases) page (or click **Code > Download ZIP** on the main repository page).
2. Download `Dict-lookup.ps1` (or extract the downloaded ZIP archive).
3. Open PowerShell in the folder containing `Dict-Lookup.ps1`.

## Usage

Open the PowerShell in the project directory ('dict-lookup-ps')

### Direct word lookup
```powershell
.\Dict-lookup.ps1 lexicon
```

### Interactive mode
```powershell
.\Dict-lookup.ps1
```

### Random word
```powershell
.\Dict-lookup.ps1 -Random
```

### Word of the day
```powershell
.\Dict-lookup.ps1 -WordOfTheDay
```

### Synonyms only (Direct or Interactive)

Direct
```powershell
.\Dict-lookup.ps1 lexicon -SynonymsOnly
```

Interactive
```powershell
.\Dict-lookup.ps1 -SynonymsOnly
```

*(Note: If your default branch ends up named `master` instead of `main`, swap `main` for `master` in the Option 2 `raw.githubusercontent.com` URL.)*