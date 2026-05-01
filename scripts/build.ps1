Param(
  [string]$OutDir = "build"
)

$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $MyInvocation.MyCommand.Path | Split-Path -Parent
$build = Join-Path $root $OutDir
$docsSrc = Join-Path $root "docs"
$assetsSrc = Join-Path $root "assets"
$docsDst = Join-Path $build "docs"
$assetsDst = Join-Path $build "assets"

New-Item -ItemType Directory -Force -Path $build, $docsDst, $assetsDst | Out-Null

# Copy docs + assets into build output
Copy-Item -Path (Join-Path $docsSrc "*") -Destination $docsDst -Recurse -Force
Copy-Item -Path (Join-Path $assetsSrc "*") -Destination $assetsDst -Recurse -Force

# Generate a simple landing page
$indexPath = Join-Path $build "index.html"
$indexHtml = @"
<!doctype html>
<html lang="en">
  <head>
    <meta charset="utf-8" />
    <title>Narrow Gate — Local Build</title>
    <meta name="viewport" content="width=device-width, initial-scale=1" />
    <style>
      body { font-family: Arial, sans-serif; margin: 2rem; }
      h1 { margin-bottom: 0.25rem; }
      .muted { color: #666; }
      ul { line-height: 1.6; }
      code { background: #f4f4f4; padding: 0.1rem 0.3rem; border-radius: 4px; }
    </style>
  </head>
  <body>
    <h1>Narrow Gate</h1>
    <p class="muted">Local build output</p>
    <h2>Docs</h2>
    <ul>
      <li><a href="docs/INDEX.md">Documentation Index</a></li>
      <li><a href="docs/Project.md">Project Overview</a></li>
      <li><a href="docs/Software-Requirements.md">Software Requirements</a></li>
      <li><a href="docs/Architecture-Diagram.md">Architecture Diagram (text)</a></li>
      <li><a href="docs/Component-Interactions.md">Component Interactions</a></li>
      <li><a href="docs/Performance-Optimizations.md">Performance Optimizations</a></li>
      <li><a href="docs/Notes.md">Notes</a></li>
    </ul>
    <h2>Assets</h2>
    <ul>
      <li><a href="assets/">assets/</a></li>
    </ul>
    <p class="muted">Built from local files. No external dependencies.</p>
  </body>
</html>
"@

Set-Content -Path $indexPath -Value $indexHtml -Encoding UTF8

Write-Host "Build complete: $build"
