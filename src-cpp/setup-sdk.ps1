$Url = "https://www.nuget.org/api/v2/package/Microsoft.Web.WebView2"
$Dest = "webview2.zip"
Write-Host "Downloading WebView2 NuGet package..."
Invoke-WebRequest -Uri $Url -OutFile $Dest -UseBasicParsing
Write-Host "Extracting package..."
if (Test-Path "webview2_sdk") {
    Remove-Item "webview2_sdk" -Recurse -Force
}
Expand-Archive -Path $Dest -DestinationPath "webview2_sdk" -Force
Remove-Item $Dest
Write-Host "WebView2 SDK setup completed."
