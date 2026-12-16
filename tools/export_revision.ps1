$ErrorActionPreference = 'Stop'
$root = 'E:\kuliah\Project'
$input = Join-Path $root 'ManualBookMobileRevisionFresh.docx'
$pdf = Join-Path $root 'manual_revision_check.pdf'
$xps = Join-Path $root 'manual_revision_check.xps'

$ownsWord = $false
try {
    $word = [System.Runtime.InteropServices.Marshal]::GetActiveObject('Word.Application')
}
catch {
    $word = New-Object -ComObject Word.Application
    $word.Visible = $false
    $ownsWord = $true
}
$oldAlerts = $word.DisplayAlerts
$word.DisplayAlerts = 0
$doc = $null
try {
    $doc = $word.Documents.Open($input, $false, $true)
    $doc.SaveAs2($xps, 18)
}
finally {
    if ($doc) { $doc.Close($false) }
    $word.DisplayAlerts = $oldAlerts
    if ($ownsWord) { $word.Quit() }
    [System.Runtime.InteropServices.Marshal]::ReleaseComObject($word) | Out-Null
    [GC]::Collect()
    [GC]::WaitForPendingFinalizers()
}

Write-Output $xps
