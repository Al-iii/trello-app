$ErrorActionPreference = 'Stop'
$input = 'E:\kuliah\Project\Manual Book Aplikasi PROCODE Trello - Revisi 2026-10-22.docx'
$output = 'E:\kuliah\Project\manual_revision_print.pdf'
$word = New-Object -ComObject Word.Application
$word.Visible = $false
$word.DisplayAlerts = 0
$doc = $null
try {
    $word.ActivePrinter = 'Microsoft Print to PDF'
    $doc = $word.Documents.Open($input, $false, $true)
    $args = [object[]]@($false, $output, $true)
    $names = [string[]]@('Background', 'OutputFileName', 'PrintToFile')
    $doc.GetType().InvokeMember('PrintOut', [Reflection.BindingFlags]::InvokeMethod, $null, $doc, $args, $null, $null, $names) | Out-Null
}
finally {
    if ($doc) { $doc.Close($false) }
    $word.Quit()
    [System.Runtime.InteropServices.Marshal]::ReleaseComObject($word) | Out-Null
    [GC]::Collect()
    [GC]::WaitForPendingFinalizers()
}
Write-Output $output
