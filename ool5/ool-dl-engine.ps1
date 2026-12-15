$ErrorActionPreference = 'Continue'
$dir = 'F:\backup\AI\llama-b13171-cuda13.5'
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$z1 = "$dir\llama.zip"; $z2 = "$dir\cudart.zip"
& curl.exe -L -f -s -o $z1 'https://github.com/ggml-org/llama.cpp/releases/download/b13171/llama-b13171-bin-win-cuda-13.5-x64.zip'
& curl.exe -L -f -s -o $z2 'https://github.com/ggml-org/llama.cpp/releases/download/b13171/cudart-llama-bin-win-cuda-13.5-x64.zip'
"llama.zip: $((Get-Item $z1 -ErrorAction SilentlyContinue).Length) / 236039904"
"cudart.zip: $((Get-Item $z2 -ErrorAction SilentlyContinue).Length) / 426314199"
if ((Get-Item $z1).Length -eq 236039904 -and (Get-Item $z2).Length -eq 426314199) {
  Expand-Archive -Path $z1 -DestinationPath $dir -Force
  Expand-Archive -Path $z2 -DestinationPath $dir -Force
  Remove-Item $z1, $z2 -Force
  & "$dir\llama-server.exe" --version 2>&1 | Out-String | Set-Content "$dir\version-check.txt"
  "EXTRACTED OK"
} else { "DOWNLOAD INCOMPLETE - not extracting" }